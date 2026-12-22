/// État d'une relation entre deux utilisateurs.
///
/// `pendingSent` / `pendingReceived` sont vus du point de vue de l'utilisateur
/// courant : la même demande est "envoyée" chez l'un et "reçue" chez l'autre.
enum FriendshipStatus { none, pendingSent, pendingReceived, friends }

extension FriendshipStatusX on FriendshipStatus {
  String get code => switch (this) {
    FriendshipStatus.none => 'none',
    FriendshipStatus.pendingSent => 'pending_sent',
    FriendshipStatus.pendingReceived => 'pending_received',
    FriendshipStatus.friends => 'friends',
  };

  String get label => switch (this) {
    FriendshipStatus.none => 'Ajouter',
    FriendshipStatus.pendingSent => 'Envoyée',
    FriendshipStatus.pendingReceived => 'Reçue',
    FriendshipStatus.friends => 'Amis',
  };

  static FriendshipStatus fromCode(String? code) => switch (code) {
    'pending_sent' => FriendshipStatus.pendingSent,
    'pending_received' => FriendshipStatus.pendingReceived,
    'friends' => FriendshipStatus.friends,
    _ => FriendshipStatus.none,
  };
}

/// Demande d'amitié, éventuellement accompagnée d'un unique message
/// d'introduction (la règle "un message avant l'ajout").
class Friendship {
  const Friendship({
    required this.id,
    required this.fromId,
    required this.toId,
    required this.status,
    this.introMessage,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String fromId;
  final String toId;
  final FriendshipStatus status;
  final String? introMessage;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Clé stable, identique dans les deux sens, pour Firestore et le mode démo.
  static String pairId(String a, String b) {
    final ids = <String>[a, b]..sort();
    return '${ids.first}|${ids.last}';
  }

  bool involves(String uid) => uid == fromId || uid == toId;

  /// État tel que le voit [viewerId].
  FriendshipStatus statusFor(String viewerId) {
    if (status == FriendshipStatus.friends) {
      return FriendshipStatus.friends;
    }
    return fromId == viewerId
        ? FriendshipStatus.pendingSent
        : FriendshipStatus.pendingReceived;
  }

  String peerIdOf(String viewerId) => fromId == viewerId ? toId : fromId;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': id,
    'fromId': fromId,
    'toId': toId,
    'participants': <String>[fromId, toId],
    'status': status.code,
    if (introMessage != null) 'introMessage': introMessage,
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };

  factory Friendship.fromMap(Map<String, dynamic> map) {
    final from = map['fromId']?.toString() ?? '';
    final to = map['toId']?.toString() ?? '';
    return Friendship(
      id: map['id']?.toString() ?? pairId(from, to),
      fromId: from,
      toId: to,
      status: FriendshipStatusX.fromCode(map['status']?.toString()),
      introMessage: map['introMessage']?.toString(),
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(map['updatedAt']?.toString() ?? ''),
    );
  }

  Friendship copyWith({
    FriendshipStatus? status,
    String? introMessage,
    DateTime? updatedAt,
  }) {
    return Friendship(
      id: id,
      fromId: fromId,
      toId: toId,
      status: status ?? this.status,
      introMessage: introMessage ?? this.introMessage,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
