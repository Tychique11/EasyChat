import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/core/routes.dart';
import 'package:easy_chat/features/auth/auth_service.dart';
import 'package:easy_chat/features/auth/auth_validators.dart';
import 'package:easy_chat/features/auth/login_screen.dart';
import 'package:easy_chat/features/auth/register_screen.dart';
import 'package:easy_chat/features/auth/splash_screen.dart';
import 'package:easy_chat/features/profile/initials.dart';
import 'package:easy_chat/features/profile/language_controller.dart';
import 'package:easy_chat/features/profile/profile_screen.dart';
import 'package:easy_chat/features/settings/settings_screen.dart';
import 'package:easy_chat/features/settings/theme_controller.dart';
import 'package:easy_chat/theme/app_theme.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUserCredential extends Mock implements UserCredential {}

class _MockUser extends Mock implements User {}

class _MockFirebaseFirestore extends Mock implements FirebaseFirestore {}

// Les mocks mocktail implémentent des types `@sealed` de cloud_firestore 7.
// ignore: subtype_of_sealed_class
class _MockCollectionReference extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

// ignore: subtype_of_sealed_class
class _MockDocumentReference extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

Widget _app(Widget home) {
  return MaterialApp(
    theme: AppTheme.light,
    home: home,
    routes: {
      AppRoutes.login: (_) => const Scaffold(body: Text('route-login')),
      AppRoutes.register: (_) => const Scaffold(body: Text('route-register')),
      AppRoutes.feed: (_) => const Scaffold(body: Text('route-feed')),
      AppRoutes.profile: (_) => const Scaffold(body: Text('route-profile')),
      AppRoutes.settings: (_) => const Scaffold(body: Text('route-settings')),
    },
    onUnknownRoute: (_) => MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('route-inconnue')),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AuthValidators', () {
    test('refuse un e-mail vide ou invalide, accepte un e-mail correct', () {
      expect(AuthValidators.email(null), 'Entre ton adresse e-mail.');
      expect(AuthValidators.email('   '), 'Entre ton adresse e-mail.');
      expect(AuthValidators.email('pas-un-email'), isNotNull);
      expect(AuthValidators.email('lea@easychat'), isNotNull);
      expect(AuthValidators.email('lea@easychat.test'), isNull);
      expect(AuthValidators.email('  lea.martin+test@easy-chat.fr '), isNull);
    });

    test('refuse un mot de passe trop court, accepte 6 caractères', () {
      expect(AuthValidators.password(''), 'Entre ton mot de passe.');
      expect(
        AuthValidators.password('12345'),
        'Le mot de passe doit contenir au moins 6 caractères.',
      );
      expect(AuthValidators.password('123456'), isNull);
    });

    test('valide le nom affiché', () {
      expect(AuthValidators.name(' '), 'Entre ton nom affiché.');
      expect(AuthValidators.name('A'), isNotNull);
      expect(AuthValidators.name('Léa Martin'), isNull);
      expect(AuthValidators.name('a' * 41), isNotNull);
    });
  });

  group('initialsFor', () {
    test('produit les initiales attendues', () {
      expect(initialsFor('Léa Martin'), 'LM');
      expect(initialsFor('Moi'), 'M');
      expect(initialsFor('john carter'), 'JC');
      expect(initialsFor('   '), '?');
    });
  });

  group('AuthService', () {
    test('associe des messages français aux codes Firebase', () {
      expect(
        AuthService.messageForAuthCode('weak-password'),
        contains('faible'),
      );
      expect(
        AuthService.messageForAuthCode('email-already-in-use'),
        contains('déjà utilisée'),
      );
      expect(
        AuthService.messageForAuthCode('invalid-credential'),
        'E-mail ou mot de passe incorrect.',
      );
      expect(
        AuthService.messageForAuthCode('invalid-email'),
        'Adresse e-mail invalide.',
      );
      expect(
        AuthService.messageForAuthCode('inconnu'),
        'Connexion impossible. Réessaie dans un instant.',
      );
    });

    test('signIn traduit invalid-credential en AuthException', () async {
      final auth = _MockFirebaseAuth();
      when(
        () => auth.signInWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(
        FirebaseAuthException(code: 'invalid-credential', message: 'bad'),
      );

      final service = AuthService(auth: auth);

      await expectLater(
        service.signIn(email: 'lea@easychat.test', password: 'mauvais'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'E-mail ou mot de passe incorrect.',
          ),
        ),
      );
    });

    test('register crée le compte et écrit users/{uid}', () async {
      final auth = _MockFirebaseAuth();
      final firestore = _MockFirebaseFirestore();
      final credential = _MockUserCredential();
      final user = _MockUser();
      final collection = _MockCollectionReference();
      final doc = _MockDocumentReference();

      when(
        () => auth.createUserWithEmailAndPassword(
          email: 'lea@easychat.test',
          password: 'secret123',
        ),
      ).thenAnswer((_) async => credential);
      when(() => credential.user).thenReturn(user);
      when(() => user.uid).thenReturn('uid-1');
      when(() => firestore.collection('users')).thenReturn(collection);
      when(() => collection.doc('uid-1')).thenReturn(doc);
      when(() => doc.set(any())).thenAnswer((_) async {});

      final service = AuthService(auth: auth, firestore: firestore);
      final result = await service.register(
        email: '  Lea@EasyChat.Test ',
        password: 'secret123',
        name: ' Léa Martin ',
        language: AppLanguage.es,
      );

      expect(result, isNotNull);
      expect(result!.id, 'uid-1');
      expect(result.name, 'Léa Martin');
      expect(result.email, 'lea@easychat.test');
      expect(result.preferredLang, AppLanguage.es);
      expect(result.preferredMode, InteractionMode.text);

      final written =
          verify(() => doc.set(captureAny())).captured.single
              as Map<String, dynamic>;
      expect(written['name'], 'Léa Martin');
      expect(written['email'], 'lea@easychat.test');
      expect(written['preferredLang'], 'es');
      expect(written['preferredMode'], 'text');
    });

    test('register traduit weak-password en AuthException française', () async {
      final auth = _MockFirebaseAuth();
      when(
        () => auth.createUserWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(FirebaseAuthException(code: 'weak-password'));

      final service = AuthService(auth: auth);

      await expectLater(
        service.register(
          email: 'lea@easychat.test',
          password: '123',
          name: 'Léa',
        ),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            contains('faible'),
          ),
        ),
      );
    });
  });

  group('Contrôleurs', () {
    test('ThemeController change et restaure le mode enregistré', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final controller = ThemeController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.mode, ThemeMode.system);
      await controller.setMode(ThemeMode.dark);
      expect(controller.mode, ThemeMode.dark);
      expect(notifications, 1);
      expect(
        (await SharedPreferences.getInstance()).getString(
          ThemeController.preferenceKey,
        ),
        'dark',
      );
      controller.dispose();

      final restored = ThemeController();
      await restored.load();
      expect(restored.mode, ThemeMode.dark);
      restored.dispose();
    });

    test(
      'LanguageController met à jour langue et mode (profil mock)',
      () async {
        final controller = LanguageController();
        var notifications = 0;
        controller.addListener(() => notifications++);

        await controller.load(SampleData.me);
        expect(controller.isLoaded, isTrue);
        expect(controller.language, AppLanguage.fr);
        expect(controller.mode, InteractionMode.text);

        await controller.setLanguage(AppLanguage.en);
        expect(controller.language, AppLanguage.en);
        expect(controller.user!.preferredLang, AppLanguage.en);

        await controller.setMode(InteractionMode.voice);
        expect(controller.mode, InteractionMode.voice);
        expect(controller.user!.preferredMode, InteractionMode.voice);
        // load + setLanguage + setMode = 3 notifications.
        expect(notifications, 3);
        controller.dispose();
      },
    );
  });

  group('LoginScreen', () {
    testWidgets('affiche les erreurs pour e-mail invalide et mot de passe '
        'trop court', (tester) async {
      await tester.pumpWidget(_app(const LoginScreen()));

      expect(find.text('Bon retour !'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'pas-un-email');
      await tester.enterText(find.byType(TextFormField).at(1), '123');
      await tester.tap(find.text('Se connecter'));
      await tester.pump();

      expect(
        find.text('Adresse e-mail invalide (ex. nom@domaine.com).'),
        findsOneWidget,
      );
      expect(
        find.text('Le mot de passe doit contenir au moins 6 caractères.'),
        findsOneWidget,
      );
    });
  });

  group('RegisterScreen', () {
    testWidgets('refuse un formulaire vide', (tester) async {
      await tester.pumpWidget(_app(const RegisterScreen()));

      expect(find.text('Créer ton compte'), findsOneWidget);
      expect(find.text('Google'), findsNothing);

      await tester.tap(find.text("S'inscrire"));
      await tester.pump();

      expect(find.text('Entre ton nom affiché.'), findsOneWidget);
      expect(find.text('Entre ton adresse e-mail.'), findsOneWidget);
      expect(find.text('Entre ton mot de passe.'), findsOneWidget);
    });
  });

  group('ProfileScreen', () {
    testWidgets('affiche le profil mock et sauvegarde la langue native', (
      tester,
    ) async {
      final controller = LanguageController();
      await tester.pumpWidget(
        _app(ProfileScreen(user: SampleData.me, controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(find.text('TA'), findsOneWidget);
      expect(find.text('Tychique AHISSOU'), findsOneWidget);
      expect(find.text('tychiqueahissou@gmail.com'), findsOneWidget);
      expect(find.text('Français'), findsOneWidget);
      expect(find.text('English'), findsNothing);
      expect(find.text('Langue native'), findsOneWidget);
      expect(controller.language, AppLanguage.fr);

      // Le mode Texte / Vocal n'est pas demandé au démarrage sur le profil :
      // il se choisit dans la conversation, comme sur WhatsApp.
      expect(find.text('Mode de discussion'), findsNothing);
      expect(find.text('Mode par défaut'), findsNothing);
      expect(find.text('Texte'), findsNothing);
      expect(find.text('Vocal'), findsNothing);

      await tester.ensureVisible(
        find.byType(DropdownButtonFormField<AppLanguage>),
      );
      await tester.tap(find.byType(DropdownButtonFormField<AppLanguage>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();
      expect(controller.language, AppLanguage.en);
      expect(controller.mode, InteractionMode.text);
    });

    testWidgets('« Continuer » donne accès à l’application (fil)', (
      tester,
    ) async {
      final controller = LanguageController();
      await tester.pumpWidget(
        _app(ProfileScreen(user: SampleData.me, controller: controller)),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Continuer'));
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();

      expect(find.text('route-feed'), findsOneWidget);
      expect(find.text('Continuer'), findsNothing);
    });
  });

  group('SettingsScreen', () {
    testWidgets('change le thème via ThemeController', (tester) async {
      final theme = ThemeController();
      final language = LanguageController();
      await language.load(SampleData.me);

      await tester.pumpWidget(
        _app(
          SettingsScreen(themeController: theme, languageController: language),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Paramètres'), findsOneWidget);
      expect(find.text('Informations personnelles'), findsOneWidget);
      expect(find.text('Langue'), findsOneWidget);
      expect(find.text('Thème'), findsOneWidget);
      expect(theme.mode, ThemeMode.system);

      await tester.tap(find.text('Thème'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sombre'));
      await tester.pumpAndSettle();
      expect(theme.mode, ThemeMode.dark);

      theme.dispose();
      language.dispose();
    });
  });

  group('SplashScreen', () {
    testWidgets('affiche la marque puis ouvre l’onboarding', (tester) async {
      var finished = false;
      await tester.pumpWidget(
        _app(
          SplashScreen(
            delay: Duration.zero,
            isAuthenticated: false,
            onFinished: () => finished = true,
          ),
        ),
      );

      expect(find.text('EasyChat'), findsOneWidget);
      expect(
        find.text('Des langues différentes, toujours proches.'),
        findsOneWidget,
      );

      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();

      expect(finished, isTrue);
      expect(find.text('Parle ta langue'), findsOneWidget);
      expect(find.text('Passer'), findsOneWidget);
      expect(find.text('Suivant'), findsOneWidget);
    });
  });
}
