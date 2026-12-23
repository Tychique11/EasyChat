import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/features/call/call_service.dart';
import 'package:easy_chat/features/call/models/call_state.dart';
import 'package:easy_chat/features/call/webrtc_call_service.dart';

void main() {
  test(
    'le flux démo démarre à idle puis initiating, jamais active avant réponse',
    () async {
      final service = CallService(demo: true);

      expect((await service.watchCall('c1').first).phase, CallPhase.idle);

      await service.startTranslatedCall(
        callId: 'c1',
        myLanguage: AppLanguage.fr,
      );

      final initiating = await service.watchCall('c1').first;
      expect(initiating.phase, CallPhase.initiating);
      expect(initiating.myLanguage, AppLanguage.fr);
      expect(initiating.remoteLanguage, AppLanguage.en);

      await service.activateCall('c1');
      final active = await service.watchCall('c1').first;
      expect(active.phase, CallPhase.active);
    },
  );

  test('transcription et fin d’appel restent dans le stockage local', () async {
    final service = CallService(demo: true);

    await service.startTranslatedCall(callId: 'c2', myLanguage: AppLanguage.fr);
    await service.sendTranscription(
      callId: 'c2',
      text: 'Bonjour',
      language: AppLanguage.fr,
    );

    final speaking = service.currentState('c2');
    expect(speaking.phase, CallPhase.initiating);
    expect(speaking.localText, 'Bonjour');
    expect(speaking.remoteText, 'Bonjour');

    await service.endCall('c2');
    expect(service.currentState('c2').phase, CallPhase.ended);
  });

  test(
    'les serveurs TURN ne sont ajoutés que si les identifiants sont fournis',
    () {
      final stunOnly = WebRTCCallService.buildIceServers(
        turnUrl: '',
        turnUsername: '',
        turnCredential: '',
      );
      expect(stunOnly, hasLength(1));

      final withTurn = WebRTCCallService.buildIceServers(
        turnUrl: 'turn:relay.example.com:3478,turns:relay.example.com:5349',
        turnUsername: 'user',
        turnCredential: 'secret',
      );
      expect(withTurn, hasLength(3));
      expect(withTurn[1]['urls'], 'turn:relay.example.com:3478');
      expect(withTurn[1]['username'], 'user');
      expect(withTurn[1]['credential'], 'secret');
    },
  );
}
