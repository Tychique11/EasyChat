import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/mock/demo_store.dart';
import '../../models/app_user.dart';
import 'friendship.dart';

/// Gestion des demandes d'amitié et de la règle « un message avant l'ajout ».
///
/// En mode démo, tout reste dans [DemoStore] : une demande envoyée par "me"
/// apparaît immédiatement comme reçue du côté de l'autre profil et inversement.
class FriendService {
  FriendService({this.firestore, this.demo = false});

  final FirebaseFirestore? firestore;
  final bool demo;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('friendships');

  /// Toutes les relations impliquant [viewerId].
  Stream<List<Friendship>> watchFriendships(String viewerId) {
    if (demo) {
      return Stream<List<Friendship>>.multi((controller) {
        controller.add(
          List<Friendship>.of(
            DemoStore.friendships.where((f) => f.involves(viewerId)),
          ),
        );
        final timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
          controller.add(
            List<Friendship>.of(
              DemoStore.friendships.where((f) => f.involves(viewerId)),
            ),
          );
        });
        controller.onCancel = timer.cancel;
      });
    }
    return _collection
        .where('participants', arrayContains: viewerId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Friendship.fromMap(doc.data()))
              .toList(),
        );
  }

  /// Relations où [viewerId] est le destinataire d'une demande en attente.
  Stream<List<Friendship>> watchIncoming(String viewerId) =>
      watchFriendships(viewerId).map(
        (list) => list
            .where(
              (f) => f.statusFor(viewerId) == FriendshipStatus.pendingReceived,
            )
            .toList(),
      );

  /// Relation complète entre deux utilisateurs, ou `null` si aucune demande
  /// n'existe encore. Le message d'introduction sert de marqueur de la règle
  /// « un seul message avant l'amitié ».
  Future<Friendship?> requestBetween(String viewerId, String peerId) async {
    final id = Friendship.pairId(viewerId, peerId);
    if (demo) {
      for (final friendship in DemoStore.friendships) {
        if (friendship.id == id) {
          return friendship;
        }
      }
      return null;
    }
    try {
      final doc = await _collection.doc(id).get();
      if (!doc.exists) {
        return null;
      }
      return Friendship.fromMap(doc.data()!);
    } catch (_) {
      return null;
    }
  }

  /// État courant de la relation, du point de vue de [viewerId].
  Future<FriendshipStatus> statusBetween(String viewerId, String peerId) async {
    final relation = await requestBetween(viewerId, peerId);
    return relation?.statusFor(viewerId) ?? FriendshipStatus.none;
  }

  /// Envoie (ou renvoie) une demande d'amitié, avec un message d'introduction
  /// facultatif qui consomme le message autorisé avant l'ajout.
  Future<Friendship> sendRequest({
    required AppUser from,
    required AppUser to,
    String? introMessage,
  }) async {
    final now = DateTime.now();
    final previousId = Friendship.pairId(from.id, to.id);
    final previous = await requestBetween(from.id, to.id);

    final request = Friendship(
      id: previousId,
      fromId: from.id,
      toId: to.id,
      status: FriendshipStatus.pendingSent,
      introMessage: introMessage?.trim().isNotEmpty == true
          ? introMessage!.trim()
          : previous?.introMessage,
      createdAt: previous?.createdAt ?? now,
      updatedAt: now,
    );

    await _write(request);
    return request;
  }

  /// Enregistre le premier message envoyé directement depuis une conversation :
  /// il crée une demande d'amitié et verrouille la suite jusqu'à acceptation.
  Future<Friendship> recordIntroMessage({
    required String fromId,
    required String toId,
    required String message,
  }) async {
    final existing = await requestBetween(fromId, toId);
    if (existing != null && existing.fromId != fromId) {
      // Une demande reçue ne peut pas être prolongée par l'autre message.
      return existing;
    }
    final now = DateTime.now();
    final relation = Friendship(
      id: Friendship.pairId(fromId, toId),
      fromId: fromId,
      toId: toId,
      status: existing?.status == FriendshipStatus.friends
          ? FriendshipStatus.friends
          : FriendshipStatus.pendingSent,
      introMessage: message.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    await _write(relation);
    return relation;
  }

  /// Accepte une demande reçue : la conversation se débloque pour les deux.
  Future<void> acceptRequest(Friendship request) async {
    await _write(
      request.copyWith(
        status: FriendshipStatus.friends,
        updatedAt: DateTime.now(),
      ),
    );
  }

  /// Refuse une demande reçue.
  Future<void> declineRequest(Friendship request) async {
    if (demo) {
      DemoStore.friendships.removeWhere((f) => f.id == request.id);
      return;
    }
    await _collection.doc(request.id).delete();
  }

  /// Amis de [viewerId] parmi un annuaire connu (mode démo / tests).
  List<String> friendIds(String viewerId, List<String> directory) => directory
      .where((id) => id != viewerId)
      .where(
        (id) => DemoStore.friendships.any(
          (f) =>
              f.id == Friendship.pairId(viewerId, id) &&
              f.status == FriendshipStatus.friends,
        ),
      )
      .toList();

  Future<void> _write(Friendship friendship) async {
    if (demo) {
      DemoStore.friendships.removeWhere((f) => f.id == friendship.id);
      DemoStore.friendships.add(friendship);
      return;
    }
    await _collection.doc(friendship.id).set(friendship.toMap());
  }
}
