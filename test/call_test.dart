import 'package:flutter_test/flutter_test.dart';

import 'package:easy_chat/core/enums/app_enums.dart';
import 'package:easy_chat/features/call/call_service.dart';
import 'package:easy_chat/features/call/models/call_state.dart';

void main() {
  test('le flux démo démarre à idle puis passe en actif', () async {
    final service = CallService(demo: true);

    expect((await service.watchCall('c1').first).phase, CallPhase.idle);

    await service.startTranslatedCall(
      callId: 'c1',
      myLanguage: AppLanguage.fr,
    );

    final state = await service.watchCall('c1').first;
    expect(state.phase, CallPhase.active);
    expect(state.myLanguage, AppLanguage.fr);
    expect(state.remoteLanguage, AppLanguage.en);
  });

  test('transcription et fin d’appel restent dans le stockage local', () async {
    final service = CallService(demo: true);

    await service.startTranslatedCall(
      callId: 'c2',
      myLanguage: AppLanguage.fr,
    );
    await service.sendTranscription(
      callId: 'c2',
      text: 'Bonjour',
      language: AppLanguage.fr,
    );

    final speaking = service.currentState('c2');
    expect(speaking.localText, 'Bonjour');
    expect(speaking.remoteText, 'Bonjour');

    await service.endCall('c2');
    expect(service.currentState('c2').phase, CallPhase.ended);
  });
}
