import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

import 'package:easy_chat/core/mock/demo_store.dart';
import 'package:easy_chat/core/mock/sample_data.dart';
import 'package:easy_chat/features/chat/chat_screen.dart';
import 'package:easy_chat/features/chat/chat_service.dart';
import 'package:easy_chat/models/chat_message.dart';
import 'package:easy_chat/services/voice/firebase_live_transcription_service.dart';
import 'package:easy_chat/services/voice/local_audio_recorder.dart';
import 'package:easy_chat/services/voice/voice_note_codec.dart';
import 'package:easy_chat/theme/easy_chat_chrome.dart';

class _FakeLiveTranscription extends FirebaseLiveTranscriptionService {
  final StreamController<String> transcriptController =
      StreamController<String>.broadcast();
  final StreamController<Object?> errorController =
      StreamController<Object?>.broadcast();
  int finishCalls = 0;
  int disconnectCalls = 0;

  @override
  Stream<String> get transcript => transcriptController.stream;

  @override
  Stream<Object?> get errors => errorController.stream;

  @override
  Future<bool> connect({String? systemInstruction}) async => true;

  @override
  Future<void> sendPcm(Uint8List pcmChunk) async {}

  @override
  Future<void> finish({
    Duration timeout = const Duration(seconds: 4),
    Duration initialDelay = const Duration(milliseconds: 1200),
    Duration quietPeriod = const Duration(milliseconds: 500),
  }) async {
    finishCalls++;
  }

  @override
  void resetTranscript() {}

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await transcriptController.close();
    await errorController.close();
  }
}

class _FakeRecorder extends LocalAudioRecorder {
  _FakeRecorder(this.session);

  final LocalVoiceRecording session;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int stopCalls = 0;
  int cancelCalls = 0;

  @override
  Future<LocalVoiceRecording?> start() async => session;

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<String?> stop() async {
    stopCalls++;
    return null;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<void> dispose() async {
    await cancel();
  }
}

class _CapturingChatService extends Fake implements ChatService {
  final List<ChatMessage> sent = <ChatMessage>[];
  final List<VoiceNote?> sentNotes = <VoiceNote?>[];

  @override
  void resetMessagesPagination([String? conversationId]) {}

  @override
  Stream<List<ChatMessage>> watchMessages(
    String conversationId, {
    String? viewerId,
  }) => Stream<List<ChatMessage>>.value(
    DemoStore.messages
        .where((message) => message.conversationId == conversationId)
        .toList(),
  );

  @override
  Future<List<ChatMessage>> loadMessagesPage(
    String conversationId, {
    int limit = 30,
    String? viewerId,
  }) async => const <ChatMessage>[];

  @override
  Future<ChatMessage> sendMessage(
    ChatMessage message, {
    VoiceNote? voiceNote,
  }) async {
    sent.add(message);
    sentNotes.add(voiceNote);
    return message.copyWith(id: 'saved-${sent.length}');
  }
}

Future<void> _startHeldRecording(
  WidgetTester tester, {
  required ChatScreen screen,
}) async {
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pump();
  final gesture = await tester.startGesture(
    tester.getCenter(find.byIcon(Icons.mic_none_rounded)),
  );
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump();
  // Le geste reste enfoncé : l'enregistrement est en cours.
  addTearDown(() async {
    await gesture.up();
    await tester.pump();
  });
}

void main() {
  setUp(DemoStore.reset);

  test('WAV PCM 16 kHz mono : en-tête et durée réelle', () {
    final pcm = Uint8List(VoiceNoteCodec.bytesPerSecond);
    final wav = VoiceNoteCodec.pcmToWav(pcm);
    expect(wav.length, 44 + pcm.length);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');

    expect(
      VoiceNoteCodec.durationOfPcm(Uint8List(32000)),
      const Duration(seconds: 1),
    );
    expect(
      VoiceNoteCodec.durationOfPcm(Uint8List(16000)),
      const Duration(milliseconds: 500),
    );
  });

  test('découpage compressé sous 900 Ko et reconstruction exacte', () {
    final wav = Uint8List(VoiceNoteCodec.maxChunkBytes * 2 + 12345);
    for (var i = 0; i < wav.length; i++) {
      wav[i] = (i * 31 + (i ~/ 7)) & 0xff;
    }
    final chunks = VoiceNoteCodec.encode(wav);
    expect(chunks, hasLength(3));
    for (final chunk in chunks) {
      expect(chunk.encoding, 'gzip');
      expect(
        chunk.bytes.length,
        lessThanOrEqualTo(VoiceNoteCodec.maxStoredChunkBytes),
      );
    }
    expect(VoiceNoteCodec.decode(chunks.reversed), wav);
  });

  test(
    'transcription Live accumule les fragments et se réinitialise',
    () async {
      final service = FirebaseLiveTranscriptionService();
      final received = <String>[];
      final sub = service.transcript.listen(received.add);

      service.handleServerMessage(
        LiveServerContent(
          inputTranscription: const Transcription(text: 'Bonjour '),
        ),
      );
      service.handleServerMessage(
        LiveServerContent(
          inputTranscription: const Transcription(text: 'le monde'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(received, <String>['Bonjour ', 'Bonjour le monde']);

      service.resetTranscript();
      service.handleServerMessage(
        LiveServerContent(
          inputTranscription: const Transcription(text: 'Salut'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(received.last, 'Salut');

      expect(
        FirebaseLiveTranscriptionService.buildLiveConfig().responseModalities,
        const <ResponseModalities>[ResponseModalities.audio],
      );
      expect(
        FirebaseLiveTranscriptionService.buildSystemInstruction('  '),
        isNull,
      );
      expect(
        FirebaseLiveTranscriptionService.buildSystemInstruction('Traduire'),
        isNotNull,
      );

      await sub.cancel();
      await service.dispose();
    },
  );

  test('PCM reçu avant connexion est mis en tampon puis vidé', () async {
    final service = FirebaseLiveTranscriptionService();
    await service.sendPcm(Uint8List(320));
    await service.sendPcm(Uint8List(160));
    expect(service.pendingPcmBytesForTest, 480);
    expect(service.pendingPcmChunksForTest, 2);

    await service.disconnect();
    expect(service.pendingPcmBytesForTest, 0);
    expect(service.pendingPcmChunksForTest, 0);
    await service.dispose();
  });

  test('envoi démo d’une note vocale conserve audio et durée', () async {
    final service = ChatService(demo: true);
    final wav = VoiceNoteCodec.pcmToWav(Uint8List(64000));
    final saved = await service.sendMessage(
      ChatMessage(
        id: 'pending',
        conversationId: 'conv-voice',
        senderId: SampleData.me.id,
        senderName: SampleData.me.name,
        originalText: 'Bonjour',
        originalLang: SampleData.me.preferredLang,
        type: MessageType.voice,
      ),
      voiceNote: VoiceNote(wavBytes: wav, duration: const Duration(seconds: 2)),
    );

    expect(saved.id, startsWith('local-'));
    expect(saved.audioDurationMs, 2000);
    expect(saved.audioSizeBytes, wav.length);
    expect(saved.audioMimeType, 'audio/wav');
    expect(saved.audioChunkCount, 1);
    expect(saved.audioUrl, startsWith('demo://voice/'));
    expect(await service.loadVoiceNote(saved), wav);
  });

  testWidgets(
    'panneau vocal : texte modifiable, onde réelle, envoi texte/vocal, pause',
    (tester) async {
      final recording = LocalVoiceRecording(
        startedAt: DateTime(2026),
        recorder: AudioRecorder(),
      );
      final recorder = _FakeRecorder(recording);
      final live = _FakeLiveTranscription();
      final chat = _CapturingChatService();

      await _startHeldRecording(
        tester,
        screen: ChatScreen(
          conversationId: 'conv-ui',
          peerId: 'peer-1',
          peerName: 'Bradley Hounkpe',
          chatService: chat,
          audioRecorder: recorder,
          liveTranscription: live,
        ),
      );

      // Nouvelle disposition et infobulles.
      expect(find.byTooltip('Envoyer le texte'), findsOneWidget);
      expect(find.byTooltip('Envoyer le vocal'), findsOneWidget);
      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(find.byTooltip('Annuler'), findsOneWidget);
      expect(find.text('En vocal'), findsNothing);
      expect(find.text('En texte'), findsNothing);
      expect(find.text('0:00'), findsOneWidget);

      // Transcription en direct dans un champ modifiable.
      live.transcriptController.add('Bonjour');
      await tester.pump();
      final transcriptField = tester.widget<TextField>(
        find.byType(TextField).first,
      );
      expect(transcriptField.controller?.text, 'Bonjour');
      await tester.enterText(find.byType(TextField).first, 'Bonjour corrigé');
      await tester.pump();
      expect(transcriptField.controller?.text, 'Bonjour corrigé');
      // Un nouveau fragment s'ajoute après la correction manuelle.
      live.transcriptController.add('Bonjour monde');
      await tester.pump();
      expect(transcriptField.controller?.text, 'Bonjour corrigé monde');

      // Onde et durée réelles.
      recording.addPcm(
        Uint8List.fromList(List<int>.generate(3200, (i) => i % 200)),
      );
      recording.tick(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('0:05'), findsOneWidget);
      final wave = tester.widget<EasyChatWaveform>(
        find.byType(EasyChatWaveform).last,
      );
      expect(wave.bars, hasLength(34));

      // Pause / reprise.
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      expect(recorder.pauseCalls, 1);
      expect(find.byTooltip('Lecture'), findsOneWidget);

      await tester.tap(find.byTooltip('Lecture'));
      await tester.pump();
      expect(recorder.resumeCalls, 1);
      expect(find.byTooltip('Pause'), findsOneWidget);

      // Envoi vocal : WAV réel + durée, champ vidé après succès.
      await tester.tap(find.byTooltip('Envoyer le vocal'));
      await tester.pump();
      await tester.pump();
      expect(recorder.stopCalls, 1);
      expect(live.finishCalls, 1);
      expect(chat.sent, hasLength(1));
      expect(chat.sent.single.type, MessageType.voice);
      expect(chat.sent.single.originalText, 'Bonjour corrigé monde');
      final note = chat.sentNotes.single;
      expect(note, isNotNull);
      expect(note!.duration, const Duration(milliseconds: 100));
      expect(String.fromCharCodes(note.wavBytes.sublist(0, 4)), 'RIFF');
      expect(transcriptField.controller?.text, isEmpty);

      await recording.close();
      await live.dispose();
    },
  );

  testWidgets('panneau vocal : Envoyer le texte envoie le texte sans audio', (
    tester,
  ) async {
    final recording = LocalVoiceRecording(
      startedAt: DateTime(2026),
      recorder: AudioRecorder(),
    );
    final recorder = _FakeRecorder(recording);
    final live = _FakeLiveTranscription();
    final chat = _CapturingChatService();

    await _startHeldRecording(
      tester,
      screen: ChatScreen(
        conversationId: 'conv-ui-3',
        peerId: 'peer-3',
        peerName: 'Mirabelle DKP',
        chatService: chat,
        audioRecorder: recorder,
        liveTranscription: live,
      ),
    );

    live.transcriptController.add('Texte envoyé');
    await tester.pump();
    await tester.tap(find.byTooltip('Envoyer le texte'));
    await tester.pump();
    await tester.pump();

    expect(recorder.stopCalls, 1);
    expect(live.finishCalls, 1);
    expect(chat.sent, hasLength(1));
    expect(chat.sent.single.type, MessageType.text);
    expect(chat.sent.single.originalText, 'Texte envoyé');
    expect(chat.sentNotes.single, isNull);
    expect(find.byTooltip('Envoyer le texte'), findsNothing);
    expect(find.byTooltip('Envoyer le vocal'), findsNothing);

    await recording.close();
    await live.dispose();
  });

  testWidgets('panneau vocal : Annuler arrête sans envoyer', (tester) async {
    final recording = LocalVoiceRecording(
      startedAt: DateTime(2026),
      recorder: AudioRecorder(),
    );
    final recorder = _FakeRecorder(recording);
    final live = _FakeLiveTranscription();
    final chat = _CapturingChatService();

    await _startHeldRecording(
      tester,
      screen: ChatScreen(
        conversationId: 'conv-ui-2',
        peerId: 'peer-2',
        peerName: 'Mirabelle DKP',
        chatService: chat,
        audioRecorder: recorder,
        liveTranscription: live,
      ),
    );

    live.transcriptController.add('À annuler');
    await tester.pump();
    await tester.tap(find.byTooltip('Annuler'));
    await tester.pumpAndSettle();

    expect(recorder.cancelCalls, 1);
    expect(chat.sent, isEmpty);
    expect(find.byTooltip('Envoyer le vocal'), findsNothing);
    expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);

    await recording.close();
    await live.dispose();
  });
}
