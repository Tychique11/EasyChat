import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/services/voice/voice_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:speech_to_text/speech_to_text.dart';

class _MockSpeechToText extends Mock implements SpeechToText {}

class _MockFlutterTts extends Mock implements FlutterTts {}

void main() {
  group('VoiceService', () {
    test('localeFor maps AppLanguage to expected STT/TTS locales', () {
      expect(VoiceService.localeFor(AppLanguage.fr), 'fr_FR');
      expect(VoiceService.localeFor(AppLanguage.en), 'en_US');
    });

    test('speak does not call TTS when text is empty or whitespace', () async {
      final mockSpeech = _MockSpeechToText();
      final mockTts = _MockFlutterTts();
      final service = VoiceService(
        speechToText: mockSpeech,
        flutterTts: mockTts,
      );

      await service.speak('   ', language: AppLanguage.fr);

      verifyNever(() => mockTts.setLanguage(any()));
      verifyNever(() => mockTts.speak(any()));
    });

    test('stopSpeaking delegates to FlutterTts.stop', () async {
      final mockSpeech = _MockSpeechToText();
      final mockTts = _MockFlutterTts();
      when(() => mockTts.stop()).thenAnswer((_) async => 1);

      final service = VoiceService(
        speechToText: mockSpeech,
        flutterTts: mockTts,
      );

      await service.stopSpeaking();

      verify(() => mockTts.stop()).called(1);
    });
  });
}
