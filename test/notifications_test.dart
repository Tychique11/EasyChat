import 'package:easy_chat/services/notifications/push_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationIntent', () {
    test('message notification opens the right conversation', () {
      final intent = NotificationIntent.fromData(<String, dynamic>{
        'type': 'message',
        'conversationId': 'uid-a_uid-b',
        'peerId': 'uid-a',
        'peerName': 'Awa',
      });

      expect(intent, isNotNull);
      expect(intent!.conversationId, 'uid-a_uid-b');
      expect(intent.peerId, 'uid-a');
      expect(intent.peerName, 'Awa');
    });

    test('incoming and missed calls preserve the call route', () {
      for (final type in <String>['call', 'missed_call']) {
        final intent = NotificationIntent.fromData(<String, dynamic>{
          'type': type,
          'callId': 'call-123',
          'peerId': 'caller-uid',
          'peerName': 'Tychique',
        });

        expect(intent, isNotNull);
        expect(intent!.type, type);
        expect(intent.callId, 'call-123');
        expect(intent.peerId, 'caller-uid');
      }
    });

    test('ignores malformed and unrelated payloads', () {
      expect(
        NotificationIntent.fromData(<String, dynamic>{'type': 'message'}),
        isNull,
      );
      expect(
        NotificationIntent.fromData(<String, dynamic>{
          'type': 'call',
          'callId': '',
        }),
        isNull,
      );
      expect(
        NotificationIntent.fromData(<String, dynamic>{'type': 'other'}),
        isNull,
      );
    });
  });
}
