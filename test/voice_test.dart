import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/services/voice/voice_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:mocktail/mocktail.dart';

class _MockFlutterTts extends Mock implements FlutterTts {}

void _stubTts(
  _MockFlutterTts mockTts, {
  bool available = true,
  bool installed = true,
}) {
  when(() => mockTts.setSpeechRate(any())).thenAnswer((_) async => 1);
  when(() => mockTts.awaitSpeakCompletion(any())).thenAnswer((_) async => 1);
  when(
    () => mockTts.isLanguageAvailable(any()),
  ).thenAnswer((_) async => available);
  when(
    () => mockTts.isLanguageInstalled(any()),
  ).thenAnswer((_) async => installed);
  when(() => mockTts.setLanguage(any())).thenAnswer((_) async => 1);
  when(() => mockTts.speak(any())).thenAnswer((_) async => 1);
}

void main() {
  group('VoiceService', () {
    test('localeFor maps AppLanguage to expected TTS locales', () {
      expect(VoiceService.localeFor(AppLanguage.fr), 'fr-FR');
      expect(VoiceService.localeFor(AppLanguage.en), 'en-US');
      expect(VoiceService.localeFor(AppLanguage.zh), 'zh-CN');
      expect(VoiceService.localeFor(AppLanguage.ko), 'ko-KR');
    });

    test('speak does not call TTS when text is empty or whitespace', () async {
      final mockTts = _MockFlutterTts();
      final service = VoiceService(flutterTts: mockTts);

      await service.speak('   ', language: AppLanguage.fr);

      verifyNever(() => mockTts.setLanguage(any()));
      verifyNever(() => mockTts.speak(any()));
    });

    test('speak sélectionne la voix de chaque langue avant lecture', () async {
      final mockTts = _MockFlutterTts();
      _stubTts(mockTts);
      final service = VoiceService(flutterTts: mockTts);

      expect(
        await service.speak('Bonjour tout le monde', language: AppLanguage.fr),
        isTrue,
      );
      expect(
        await service.speak('Hello everyone', language: AppLanguage.en),
        isTrue,
      );

      verifyInOrder(<dynamic Function()>[
        () => mockTts.setLanguage('fr-FR'),
        () => mockTts.speak('Bonjour tout le monde'),
        () => mockTts.setLanguage('en-US'),
        () => mockTts.speak('Hello everyone'),
      ]);
    });

    test('un texte français n’est jamais lu avec une voix anglaise', () async {
      final mockTts = _MockFlutterTts();
      _stubTts(mockTts);
      final service = VoiceService(flutterTts: mockTts);

      expect(
        await service.speak('Bonjour, je suis là.', language: AppLanguage.fr),
        isTrue,
      );

      verify(() => mockTts.setLanguage('fr-FR')).called(1);
      verifyNever(() => mockTts.setLanguage('en-US'));
      verify(() => mockTts.speak('Bonjour, je suis là.')).called(1);
    });

    test('prévient (retourne false) si la voix n’est pas installée', () async {
      final mockTts = _MockFlutterTts();
      _stubTts(mockTts, available: true, installed: false);
      final service = VoiceService(flutterTts: mockTts);

      expect(await service.speak('Bonjour', language: AppLanguage.fr), isFalse);
      verifyNever(() => mockTts.setLanguage(any()));
      verifyNever(() => mockTts.speak(any()));
    });

    test(
      'prévient si la langue n’est pas prise en charge par le moteur',
      () async {
        final mockTts = _MockFlutterTts();
        _stubTts(mockTts, available: false);
        final service = VoiceService(flutterTts: mockTts);

        expect(
          await service.speak('Bonjour', language: AppLanguage.fr),
          isFalse,
        );
        verifyNever(() => mockTts.speak(any()));
      },
    );

    test('stopSpeaking delegates to FlutterTts.stop', () async {
      final mockTts = _MockFlutterTts();
      when(() => mockTts.stop()).thenAnswer((_) async => 1);

      final service = VoiceService(flutterTts: mockTts);
      await service.stopSpeaking();

      verify(() => mockTts.stop()).called(1);
    });
  });
}
