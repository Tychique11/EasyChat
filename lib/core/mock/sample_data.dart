import '../../models/app_user.dart';
import '../../models/chat_message.dart';
import '../../models/social_post.dart';
import '../enums/app_enums.dart';

/// Données fictives partagées pour développer les UI sans backend.
///
/// Inclut les comptes de l'équipe (mot de passe commun pour les tests : 123456).
/// Les IDs correspondent aux UID Firebase Auth pour permettre le test temps réel.
abstract final class SampleData {
  static final DateTime now = DateTime.now();

  static const me = AppUser(
    id: '62Y3AfLHu7gawHuQwLzSHS9tVTS2',
    name: 'Tychique AHISSOU',
    email: 'tychiqueahissou@gmail.com',
    preferredLang: AppLanguage.fr,
    preferredMode: InteractionMode.text,
  );

  static final List<AppUser> users = [
    me,
    const AppUser(
      id: 'Uxl2q8r20sShlE0Om1qWCws7ooX2',
      name: 'Bradley Hounkpe',
      email: 'princebradley.hounkpe@gmail.com',
      preferredLang: AppLanguage.fr,
    ),
    const AppUser(
      id: '4utASV6mqzZK4x6HxYIZwrhcCCl2',
      name: 'Liamidi Ahouansou',
      email: 'liamidiahouansoumachekourath@gmail.com',
      preferredLang: AppLanguage.fr,
    ),
    const AppUser(
      id: 'pQka4y0CgWeNOJ3pwYn2cpbb3k73',
      name: 'Mirabelle DKP',
      email: 'mirabelledkp2@gmail.com',
      preferredLang: AppLanguage.fr,
    ),
    const AppUser(
      id: '01wv2lRD1ZNrpKLeEd8cuelBhlt2',
      name: 'Mouchfiq Atchade',
      email: 'mouchfiqatchade2@gmail.com',
      preferredLang: AppLanguage.fr,
    ),
  ];

  static final List<SocialPost> posts = [
    SocialPost(
      id: 'p1',
      authorId: 'Uxl2q8r20sShlE0Om1qWCws7ooX2',
      authorName: 'Bradley Hounkpe',
      originalText: 'Bonjour tout le monde ! EasyChat est prêt pour la démo 🎉',
      translatedText: 'Hello everyone! EasyChat is ready for the demo 🎉',
      originalLang: AppLanguage.fr,
      targetLang: AppLanguage.en,
      createdAt: now.subtract(const Duration(minutes: 5)),
    ),
    SocialPost(
      id: 'p2',
      authorId: 'pQka4y0CgWeNOJ3pwYn2cpbb3k73',
      authorName: 'Mirabelle DKP',
      originalText: 'Voice notes make conversations feel human.',
      translatedText:
          'Les messages vocaux rendent les conversations plus humaines.',
      originalLang: AppLanguage.en,
      targetLang: AppLanguage.fr,
      type: PostType.voice,
      likedBy: const [
        '62Y3AfLHu7gawHuQwLzSHS9tVTS2',
        '4utASV6mqzZK4x6HxYIZwrhcCCl2',
      ],
      createdAt: now.subtract(const Duration(hours: 2)),
    ),
  ];

  static final List<ChatMessage> messages = [
    ChatMessage(
      id: 'm1',
      conversationId:
          '62Y3AfLHu7gawHuQwLzSHS9tVTS2_Uxl2q8r20sShlE0Om1qWCws7ooX2',
      senderId: 'Uxl2q8r20sShlE0Om1qWCws7ooX2',
      senderName: 'Bradley Hounkpe',
      originalText: 'Salut ! On teste la messagerie en temps réel ?',
      translatedText: 'Hi! Shall we test real-time messaging?',
      originalLang: AppLanguage.fr,
      targetLang: AppLanguage.en,
      createdAt: now.subtract(const Duration(minutes: 12)),
    ),
    ChatMessage(
      id: 'm2',
      conversationId:
          '62Y3AfLHu7gawHuQwLzSHS9tVTS2_Uxl2q8r20sShlE0Om1qWCws7ooX2',
      senderId: '62Y3AfLHu7gawHuQwLzSHS9tVTS2',
      senderName: 'Tychique AHISSOU',
      originalText: 'Yes, I receive your messages instantly.',
      translatedText: 'Oui, je reçois tes messages instantanément.',
      originalLang: AppLanguage.en,
      targetLang: AppLanguage.fr,
      createdAt: now.subtract(const Duration(minutes: 10)),
    ),
  ];
}
