import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/features/friends/friend_service.dart';
import 'package:easy_chat/features/friends/friendship.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FriendService friends;
  late ChatService chat;

  setUp(() {
    DemoStore.reset();
    friends = FriendService(demo: true);
    chat = ChatService(demo: true, friendService: friends);
  });

  ChatMessage message(String text) => ChatMessage(
    id: '',
    conversationId: 'u1',
    senderId: SampleData.me.id,
    senderName: SampleData.me.name,
    originalText: text,
    createdAt: DateTime.now(),
  );

  test('la demande est envoyée chez l’un et reçue chez l’autre', () async {
    await friends.sendRequest(
      from: SampleData.me,
      to: SampleData.users.firstWhere((user) => user.id == 'u1'),
      introMessage: 'Bonjour Léa !',
    );

    expect(
      await friends.statusBetween('me', 'u1'),
      FriendshipStatus.pendingSent,
    );
    expect(
      await friends.statusBetween('u1', 'me'),
      FriendshipStatus.pendingReceived,
    );
  });

  test('un seul message est autorisé avant l’amitié', () async {
    await friends.sendRequest(
      from: SampleData.me,
      to: SampleData.users.firstWhere((user) => user.id == 'u1'),
      introMessage: 'Bonjour, je voudrais discuter.',
    );
    await chat.sendMessage(
      message('Bonjour, je voudrais discuter.'),
      intro: true,
    );

    expect(
      chat.sendMessage(message('Encore un message.')),
      throwsA(isA<ChatLockedException>()),
    );

    final request = DemoStore.friendships.single;
    await friends.acceptRequest(request);

    expect(await friends.statusBetween('me', 'u1'), FriendshipStatus.friends);
    await chat.sendMessage(message('Maintenant on peut parler.'));
    expect(DemoStore.messages.length, SampleData.messages.length + 2);
  });

  test(
    'un message depuis la conversation crée la demande puis verrouille',
    () async {
      await chat.sendMessage(message('Bonjour Léa !'));

      expect(DemoStore.friendships, hasLength(1));
      expect(DemoStore.friendships.single.introMessage, 'Bonjour Léa !');
      expect(
        await friends.statusBetween('me', 'u1'),
        FriendshipStatus.pendingSent,
      );
      expect(
        chat.sendMessage(message('Encore un message.')),
        throwsA(isA<ChatLockedException>()),
      );
    },
  );

  test('accepter débloque la conversation des deux côtés', () async {
    await friends.sendRequest(
      from: SampleData.me,
      to: SampleData.users.firstWhere((user) => user.id == 'u2'),
    );
    await friends.acceptRequest(DemoStore.friendships.single);

    expect(await friends.statusBetween('me', 'u2'), FriendshipStatus.friends);
    expect(await friends.statusBetween('u2', 'me'), FriendshipStatus.friends);
  });
}
