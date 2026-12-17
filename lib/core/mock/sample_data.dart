import '../../models/app_user.dart';
import '../../models/chat_message.dart';
import '../../models/social_post.dart';
import '../enums/app_enums.dart';

/// Données fictives partagées pour développer les UI sans backend.
///
/// Les Membres 3 et 4 peuvent importer ce fichier dès aujourd'hui :
/// `import 'package:easy_chat/core/mock/sample_data.dart';`
/// Aucun appel réseau, aucune permission micro, aucune traduction nécessaire.
abstract final class SampleData {
  static final DateTime now = DateTime.now();

  static const me = AppUser(
    id: 'me',
    name: 'Moi',
    email: 'moi@easychat.test',
    preferredLang: AppLanguage.fr,
    preferredMode: InteractionMode.text,
  );

  static final List<AppUser> users = [
    me,
    const AppUser(
      id: 'u1',
      name: 'Léa Martin',
      email: 'lea@easychat.test',
      preferredLang: AppLanguage.fr,
    ),
    const AppUser(
      id: 'u2',
      name: 'John Carter',
      email: 'john@easychat.test',
      preferredLang: AppLanguage.en,
    ),
  ];

  static final List<SocialPost> posts = [
    SocialPost(
      id: 'p1',
      authorId: 'u1',
      authorName: 'Léa Martin',
      originalText:
          'Bonjour tout le monde ! EasyChat est en train de naître 🎉',
      translatedText: 'Hello everyone! EasyChat is being born 🎉',
      originalLang: AppLanguage.fr,
      targetLang: AppLanguage.en,
      createdAt: now.subtract(const Duration(minutes: 5)),
    ),
    SocialPost(
      id: 'p2',
      authorId: 'u2',
      authorName: 'John Carter',
      originalText: 'Voice notes make conversations feel human.',
      translatedText:
          'Les messages vocaux rendent les conversations plus humaines.',
      originalLang: AppLanguage.en,
      targetLang: AppLanguage.fr,
      type: PostType.voice,
      likedBy: const ['me', 'u1'],
      createdAt: now.subtract(const Duration(hours: 2)),
    ),
  ];

  static final List<ChatMessage> messages = [
    ChatMessage(
      id: 'm1',
      conversationId: 'c1',
      senderId: 'u1',
      senderName: 'Léa Martin',
      originalText: 'Salut ! On se teste en français ?',
      translatedText: 'Hi! Shall we test in French?',
      originalLang: AppLanguage.fr,
      targetLang: AppLanguage.en,
      createdAt: now.subtract(const Duration(minutes: 12)),
    ),
    ChatMessage(
      id: 'm2',
      conversationId: 'c1',
      senderId: 'u2',
      senderName: 'John Carter',
      originalText: 'Sure, let me try a voice note.',
      translatedText: 'Bien sûr, je vais essayer un message vocal.',
      originalLang: AppLanguage.en,
      targetLang: AppLanguage.fr,
      type: MessageType.voice,
      createdAt: now.subtract(const Duration(minutes: 10)),
    ),
  ];
}
