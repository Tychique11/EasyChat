import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/entities/android_params.dart';
import 'package:flutter_callkit_incoming/entities/call_event.dart';
import 'package:flutter_callkit_incoming/entities/call_kit_params.dart';
import 'package:flutter_callkit_incoming/entities/notification_params.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/routes.dart';
import '../../firebase_options.dart';
import '../../features/call/call_service.dart';

const String _messageChannelId = 'easychat_messages';
const String _callChannelId = 'easychat_calls';
const String _pendingAcceptedCallKey = 'easychat.pending_accepted_call';

/// Data normalisée d'une notification ouvrant une discussion ou un appel.
@visibleForTesting
class NotificationIntent {
  const NotificationIntent({
    required this.type,
    this.conversationId,
    this.callId,
    this.peerId,
    this.peerName,
  });

  final String type;
  final String? conversationId;
  final String? callId;
  final String? peerId;
  final String? peerName;

  static NotificationIntent? fromData(Map<String, dynamic> data) {
    final type = data['type']?.toString();
    if (type == 'message') {
      final conversationId = data['conversationId']?.toString();
      if (conversationId == null || conversationId.isEmpty) return null;
      return NotificationIntent(
        type: type!,
        conversationId: conversationId,
        peerId: data['peerId']?.toString(),
        peerName: data['peerName']?.toString(),
      );
    }
    if (type == 'call' || type == 'missed_call') {
      final callId = data['callId']?.toString();
      if (callId == null || callId.isEmpty) return null;
      return NotificationIntent(
        type: type!,
        callId: callId,
        peerId: data['peerId']?.toString(),
        peerName: data['peerName']?.toString(),
      );
    }
    return null;
  }
}

/// Notifications FCM + notifications locales et appels plein écran Android.
///
/// L'URL du Worker Cloudflare est publique et peut être fournie avec
/// `--dart-define=PUSH_WORKER_URL=...`; aucune clé d'envoi FCM n'est embarquée.
class PushNotificationService {
  PushNotificationService({
    required this.navigatorKey,
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? localNotifications,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    http.Client? httpClient,
    this.workerUrl = const String.fromEnvironment('PUSH_WORKER_URL'),
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _local = localNotifications ?? FlutterLocalNotificationsPlugin(),
       _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _http = httpClient ?? http.Client();

  final GlobalKey<NavigatorState> navigatorKey;
  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _local;
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final http.Client _http;
  final String workerUrl;

  CallService? callService;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedSub;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<String>? _unregisteredSub;
  StreamSubscription<dynamic>? _callkitSub;
  String? _currentUid;
  String? _registeredToken;
  String? _latestToken;
  NotificationIntent? _pendingIntent;
  bool _initialized = false;

  Future<void> initialize({String? userId}) async {
    if (_initialized) {
      if (userId != null) await bindUser(userId);
      return;
    }
    _initialized = true;

    const initialization = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    try {
      await _local.initialize(
        settings: initialization,
        onDidReceiveNotificationResponse: _onLocalNotificationTap,
      );
      await _createAndroidChannels();
    } catch (error) {
      debugPrint('[EasyChat] initialisation notifications locales : $error');
    }

    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('[EasyChat] permission notifications : $error');
    }
    try {
      if (await FlutterCallkitIncoming.canUseFullScreenIntent() == false) {
        await FlutterCallkitIncoming.requestFullIntentPermission();
      }
      await FlutterCallkitIncoming.requestNotificationPermission(
        <String, String>{
          'title': 'Autoriser les appels EasyChat',
          'rationaleMessagePermission':
              'EasyChat doit afficher les appels entrants.',
          'postNotificationMessageRequired':
              'Autorisez les notifications dans les paramètres Android.',
        },
      );
    } catch (error) {
      debugPrint('[EasyChat] permission appel plein écran : $error');
    }

    _foregroundSub = FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(
      _openRemoteMessage,
    );
    _tokenSub = _messaging.onRegistered.listen((token) {
      _latestToken = token;
      unawaited(_storeToken(token));
    });
    _unregisteredSub = _messaging.onUnregistered.listen((token) {
      unawaited(_removeToken(token));
    });
    _callkitSub = FlutterCallkitIncoming.onEvent.listen(_onCallkitEvent);
    try {
      await _messaging.register();
    } catch (error) {
      debugPrint('[EasyChat] enregistrement FCM : $error');
    }

    try {
      final initial = await _messaging.getInitialMessage();
      if (initial != null) _openRemoteMessage(initial);
    } catch (error) {
      debugPrint('[EasyChat] notification initiale : $error');
    }
    try {
      final localLaunch = await _local.getNotificationAppLaunchDetails();
      final payload = localLaunch?.notificationResponse?.payload;
      if (localLaunch?.didNotificationLaunchApp == true && payload != null) {
        _openLocalPayload(payload);
      }
    } catch (error) {
      debugPrint('[EasyChat] lancement notification locale : $error');
    }
    if (userId != null) await bindUser(userId);
    await _restoreBackgroundCallAccept();
  }

  Future<void> _createAndroidChannels() async {
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        _messageChannelId,
        'Messages',
        description: 'Nouveaux messages EasyChat',
        importance: Importance.high,
      ),
    );
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        _callChannelId,
        'Appels',
        description: 'Appels entrants EasyChat',
        importance: Importance.max,
      ),
    );
  }

  Future<void> bindUser(String uid) async {
    if (uid.isEmpty) return;
    _currentUid = uid;
    final token = _latestToken;
    if (token != null && token.isNotEmpty) await _storeToken(token);
  }

  Future<void> _removeToken(String token) async {
    final uid = _currentUid;
    if (uid == null) return;
    final id = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('fcmTokens')
          .doc(id)
          .delete();
    } catch (error) {
      debugPrint('[EasyChat] suppression du token FCM renouvelé : $error');
    }
  }

  Future<void> unbindUser() async {
    final uid = _currentUid;
    final token = _registeredToken;
    _currentUid = null;
    _registeredToken = null;
    if (uid != null && token != null) {
      try {
        final id = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
        await _firestore
            .collection('users')
            .doc(uid)
            .collection('fcmTokens')
            .doc(id)
            .delete();
      } catch (error) {
        debugPrint('[EasyChat] suppression du token FCM : $error');
      }
    }
  }

  Future<void> _storeToken(String token) async {
    final uid = _currentUid ?? _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;
    final documentId = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('fcmTokens')
          .doc(documentId)
          .set(<String, dynamic>{
            'token': token,
            'platform': defaultTargetPlatform.name,
            'updatedAt': FieldValue.serverTimestamp(),
          });
      _currentUid = uid;
      _registeredToken = token;
    } catch (error) {
      debugPrint('[EasyChat] enregistrement du token FCM : $error');
    }
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    final intent = NotificationIntent.fromData(message.data);
    if (intent?.type == 'call') {
      await _showIncomingCall(message.data);
      return;
    }
    if (intent?.type == 'missed_call') {
      await _showMissedCall(message.data);
      return;
    }
    final notification = message.notification;
    if (notification == null) return;
    await _showMessageNotification(
      id: _notificationId(intent?.conversationId ?? message.messageId ?? ''),
      title:
          notification.title ??
          message.data['peerName']?.toString() ??
          'EasyChat',
      body: notification.body ?? message.data['preview']?.toString() ?? '',
      conversationId: intent?.conversationId,
      peerId: intent?.peerId,
      peerName: intent?.peerName ?? notification.title,
    );
  }

  Future<void> _showMessageNotification({
    required int id,
    required String title,
    required String body,
    String? conversationId,
    String? peerId,
    String? peerName,
  }) async {
    final person = Person(name: peerName ?? title);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _messageChannelId,
        'Messages',
        channelDescription: 'Nouveaux messages EasyChat',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.message,
        groupKey: 'conversation-${conversationId ?? 'general'}',
        styleInformation: MessagingStyleInformation(
          const Person(name: 'EasyChat'),
          conversationTitle: title,
          groupConversation: false,
          messages: <Message>[Message(body, DateTime.now(), person)],
        ),
      ),
      iOS: const DarwinNotificationDetails(
        threadIdentifier: 'easychat-messages',
      ),
    );
    await _local.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
      payload: jsonEncode(<String, dynamic>{
        'type': 'message',
        'conversationId': conversationId,
        'peerId': peerId,
        'peerName': peerName,
      }),
    );
  }

  Future<void> _showIncomingCall(Map<String, dynamic> data) async {
    final intent = NotificationIntent.fromData(data);
    if (intent == null || intent.callId == null) return;
    final caller =
        intent.peerName ?? data['callerName']?.toString() ?? 'EasyChat';
    final params = CallKitParams(
      id: intent.callId!,
      nameCaller: caller,
      appName: 'EasyChat',
      handle: caller,
      type: 0,
      duration: 40000,
      missedCallNotification: const NotificationParams(
        showNotification: true,
        isShowCallback: true,
        subtitle: 'Appel manqué',
        callbackText: 'Rappeler',
      ),
      extra: <String, dynamic>{
        'callId': intent.callId,
        'peerId': intent.peerId ?? data['callerUserId'],
        'peerName': caller,
      },
      android: const AndroidParams(
        isCustomNotification: true,
        isShowLogo: true,
        isFullScreen: true,
        ringtonePath: 'system_ringtone_default',
        incomingCallNotificationChannelName: 'Appels EasyChat',
        missedCallNotificationChannelName: 'Appels manqués EasyChat',
        isShowFullLockedScreen: true,
      ),
    );
    await FlutterCallkitIncoming.showCallkitIncoming(params);
  }

  Future<void> _showMissedCall(Map<String, dynamic> data) async {
    final intent = NotificationIntent.fromData(data);
    if (intent == null || intent.callId == null) return;
    final name = intent.peerName ?? 'EasyChat';
    await FlutterCallkitIncoming.showMissCallNotification(
      CallKitParams(
        id: intent.callId!,
        nameCaller: name,
        handle: name,
        type: 0,
        missedCallNotification: const NotificationParams(
          showNotification: true,
          isShowCallback: true,
          subtitle: 'Appel manqué',
          callbackText: 'Rappeler',
        ),
        extra: <String, dynamic>{
          'callId': intent.callId,
          'peerId': intent.peerId,
          'peerName': name,
        },
      ),
    );
  }

  void _openRemoteMessage(RemoteMessage message) {
    final intent = NotificationIntent.fromData(message.data);
    if (intent != null) _openIntent(intent);
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null) _openLocalPayload(payload);
  }

  void _openLocalPayload(String payload) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        final data = decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        final intent = NotificationIntent.fromData(data);
        if (intent != null) _openIntent(intent);
      }
    } catch (error) {
      debugPrint('[EasyChat] payload notification invalide : $error');
    }
  }

  void _openIntent(NotificationIntent intent, {bool caller = false}) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      _pendingIntent = intent;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _flushPendingIntent(),
      );
      return;
    }
    _pendingIntent = null;
    if (intent.type == 'message') {
      navigator.pushNamed(
        AppRoutes.chat,
        arguments: <String, dynamic>{
          'conversationId': intent.conversationId,
          'peerId': intent.peerId,
          'peerName': intent.peerName,
        },
      );
    } else if (intent.callId != null) {
      navigator.pushNamed(
        AppRoutes.call,
        arguments: <String, dynamic>{
          'callId': intent.callId,
          'peerId': intent.peerId,
          'peerName': intent.peerName,
          'isCaller': caller,
        },
      );
    }
  }

  void _flushPendingIntent() {
    final intent = _pendingIntent;
    if (intent != null && navigatorKey.currentState != null) {
      _openIntent(intent);
    }
  }

  Future<void> _onCallkitEvent(dynamic event) async {
    if (event is CallEventActionCallAccept) {
      final extra = event.callKitParams.extra ?? const <String, dynamic>{};
      final intent = NotificationIntent.fromData(<String, dynamic>{
        'type': 'call',
        ...extra,
      });
      if (intent != null) _openIntent(intent);
    } else if (event is CallEventActionCallDecline) {
      final extra = event.callKitParams.extra ?? const <String, dynamic>{};
      final callId = extra['callId']?.toString();
      if (callId != null) await callService?.endCall(callId);
    } else if (event is CallEventActionCallTimeout) {
      await callService?.endCall(event.id);
    } else if (event is CallEventActionCallCallback) {
      final active = await FlutterCallkitIncoming.activeCalls();
      final params = active.cast<CallKitParams?>().firstWhere(
        (call) => call?.id == event.id,
        orElse: () => null,
      );
      final extra = params?.extra ?? const <String, dynamic>{};
      final intent = NotificationIntent.fromData(<String, dynamic>{
        'type': 'call',
        ...extra,
      });
      if (intent != null) {
        _openIntent(intent, caller: true);
      } else {
        await _openCallHistoryEntry(event.id, caller: true);
      }
    }
  }

  Future<void> _openCallHistoryEntry(
    String callId, {
    required bool caller,
  }) async {
    try {
      final snapshot = await _firestore.collection('calls').doc(callId).get();
      final data = snapshot.data();
      if (data == null) return;
      final intent = NotificationIntent(
        type: 'call',
        callId: callId,
        peerId: (caller ? data['receivingUserId'] : data['callingUserId'])
            ?.toString(),
        peerName: (caller ? data['receivingUserName'] : data['callingUserName'])
            ?.toString(),
      );
      _openIntent(intent, caller: caller);
    } catch (error) {
      debugPrint('[EasyChat] chargement appel manqué : $error');
    }
  }

  Future<void> notifyMessageSent({
    required String messageId,
    required String recipientId,
  }) => _notifyWorker(<String, String>{
    'type': 'message',
    'messageId': messageId,
    'recipientId': recipientId,
  });

  Future<void> notifyCallStarted({required String callId}) =>
      _notifyWorker(<String, String>{'type': 'call', 'callId': callId});

  Future<void> markCallConnected(String callId) async {
    try {
      await FlutterCallkitIncoming.setCallConnected(callId);
    } catch (error) {
      debugPrint('[EasyChat] mise à jour CallKit : $error');
    }
  }

  Future<void> _notifyWorker(Map<String, String> payload) async {
    if (workerUrl.trim().isEmpty) return;
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      final token = await user.getIdToken();
      if (token == null || token.isEmpty) return;
      final response = await _http
          .post(
            Uri.parse(workerUrl),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          '[EasyChat] envoi notification refusé (${response.statusCode})',
        );
      }
    } catch (error) {
      // Une notification ne doit jamais faire échouer l'envoi du message/appel.
      debugPrint('[EasyChat] Worker notifications indisponible : $error');
    }
  }

  Future<void> _restoreBackgroundCallAccept() async {
    // Le callback natif sauvegarde l'acceptation avant que le moteur Flutter
    // soit recréé ; on la reprend ici pour ouvrir la bonne fiche d'appel.
    var restoredFromBackground = false;
    try {
      final preferences = await SharedPreferences.getInstance();
      final pending = preferences.getString(_pendingAcceptedCallKey);
      if (pending != null) {
        final decoded = jsonDecode(pending);
        if (decoded is Map) {
          final data = decoded.map(
            (key, value) => MapEntry(key.toString(), value),
          );
          final rawExtra = data['extra'];
          final extra = rawExtra is Map
              ? rawExtra.map((key, value) => MapEntry(key.toString(), value))
              : data;
          final intent = NotificationIntent.fromData(<String, dynamic>{
            'type': 'call',
            'callId': extra['callId'] ?? data['callId'] ?? data['id'],
            'peerId': extra['peerId'],
            'peerName': extra['peerName'] ?? data['nameCaller'],
          });
          await preferences.remove(_pendingAcceptedCallKey);
          if (intent != null) {
            _openIntent(intent);
            restoredFromBackground = true;
          }
        }
      }
    } catch (error) {
      debugPrint("[EasyChat] restauration de l'acceptation CallKit : $error");
    }
    if (restoredFromBackground) return;

    try {
      final active = await FlutterCallkitIncoming.activeCalls();
      for (final call in active) {
        if (!call.isAccepted) continue;
        final extra = call.extra ?? const <String, dynamic>{};
        final intent = NotificationIntent.fromData(<String, dynamic>{
          'type': 'call',
          ...extra,
        });
        if (intent != null) _openIntent(intent);
      }
    } catch (error) {
      debugPrint('[EasyChat] restauration appel CallKit : $error');
    }
  }

  Future<void> dispose() async {
    await _foregroundSub?.cancel();
    await _openedSub?.cancel();
    await _tokenSub?.cancel();
    await _unregisteredSub?.cancel();
    await _callkitSub?.cancel();
    _http.close();
  }

  static int _notificationId(String value) => value.hashCode & 0x7fffffff;
}

@pragma('vm:entry-point')
Future<void> easyChatFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final intent = NotificationIntent.fromData(message.data);
  if (intent?.type == 'call') {
    final caller =
        intent?.peerName ??
        message.data['callerName']?.toString() ??
        'EasyChat';
    await FlutterCallkitIncoming.showCallkitIncoming(
      CallKitParams(
        id: intent!.callId!,
        nameCaller: caller,
        appName: 'EasyChat',
        handle: caller,
        type: 0,
        duration: 40000,
        missedCallNotification: const NotificationParams(
          showNotification: true,
          isShowCallback: true,
          subtitle: 'Appel manqué',
          callbackText: 'Rappeler',
        ),
        extra: <String, dynamic>{
          'callId': intent.callId,
          'peerId': intent.peerId ?? message.data['callerUserId'],
          'peerName': caller,
        },
        android: const AndroidParams(
          isCustomNotification: true,
          isShowLogo: true,
          isFullScreen: true,
          ringtonePath: 'system_ringtone_default',
          incomingCallNotificationChannelName: 'Appels EasyChat',
          missedCallNotificationChannelName: 'Appels manqués EasyChat',
          isShowFullLockedScreen: true,
        ),
      ),
    );
  }
}

@pragma('vm:entry-point')
Future<void> easyChatCallkitAcceptBackgroundHandler(
  Map<dynamic, dynamic> data,
) async {
  // L'acceptation est conservée dans le moteur isolé avant le redémarrage du
  // Flutter UI. PushNotificationService la consomme après l'initialisation.
  try {
    final preferences = await SharedPreferences.getInstance();
    final serialized = data.map(
      (key, value) => MapEntry(key.toString(), value),
    );
    await preferences.setString(
      _pendingAcceptedCallKey,
      jsonEncode(serialized),
    );
  } catch (error) {
    debugPrint('[EasyChat] mémorisation acceptation CallKit : $error');
  }
}
