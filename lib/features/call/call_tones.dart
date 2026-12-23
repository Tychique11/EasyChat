import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Tonalités d'appel synthétisées localement (aucun fichier tiers, aucun droit).
///
/// - [startRingback] boucle la tonalité d'attente côté appelant ;
/// - [startRingtone] boucle la sonnerie côté appelé.
///
/// Toutes les erreurs plateforme sont ignorées : sur un environnement sans
/// moteur audio (tests), l'appel continue sans tonalité.
abstract class CallTonePlayer {
  Future<void> startRingback();
  Future<void> startRingtone();
  Future<void> stop();
  Future<void> dispose();
}

/// Tonalités générées en mémoire (WAV PCM 16 bits) et lues en boucle.
class SynthCallTonePlayer implements CallTonePlayer {
  AudioPlayer? _player;
  String? _current;
  bool _disposed = false;

  static const int _sampleRate = 16000;

  static Uint8List? _ringbackBytes;
  static Uint8List? _ringtoneBytes;

  Uint8List get _ringback => _ringbackBytes ??= _buildRingback();
  Uint8List get _ringtone => _ringtoneBytes ??= _buildRingtone();

  @override
  Future<void> startRingback() => _start('ringback', _ringback);

  @override
  Future<void> startRingtone() => _start('ringtone', _ringtone);

  Future<void> _start(String key, Uint8List wav) async {
    if (_disposed || _current == key) return;
    await stop();
    if (_disposed) return;
    _current = key;
    final player = AudioPlayer(playerId: 'easychat-tone-$key');
    _player = player;
    try {
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(
        BytesSource(wav, mimeType: 'audio/wav'),
        volume: 0.35,
      );
    } catch (error) {
      debugPrint('[EasyChat] tonalité indisponible : $error');
      if (identical(_player, player)) {
        _player = null;
        _current = null;
      }
      await _safeDispose(player);
    }
  }

  @override
  Future<void> stop() async {
    _current = null;
    final player = _player;
    _player = null;
    if (player == null) return;
    try {
      await player.stop();
    } catch (_) {}
    await _safeDispose(player);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
  }

  static Future<void> _safeDispose(AudioPlayer player) async {
    try {
      await player.dispose();
    } catch (_) {}
  }

  /// Tonalité d'attente (appelant) : 440 Hz pendant 1,2 s puis silence 3,8 s.
  static Uint8List _buildRingback() {
    final samples = <double>[];
    _appendTone(samples, 440, 1.2);
    _appendSilence(samples, 3.8);
    return _encodeWav(samples);
  }

  /// Sonnerie (appelé) : motif de deux notes douces sans droits particuliers.
  static Uint8List _buildRingtone() {
    final samples = <double>[];
    for (var i = 0; i < 2; i++) {
      _appendTone(samples, 880, 0.32);
      _appendSilence(samples, 0.14);
      _appendTone(samples, 660, 0.32);
      _appendSilence(samples, 0.14);
    }
    _appendSilence(samples, 1.4);
    return _encodeWav(samples);
  }

  static void _appendTone(
    List<double> samples,
    double frequency,
    double seconds, {
    double amplitude = 0.42,
  }) {
    final count = (seconds * _sampleRate).round();
    final fadeCount = (_sampleRate * 0.012).round().clamp(1, count ~/ 2);
    for (var i = 0; i < count; i++) {
      var envelope = 1.0;
      if (i < fadeCount) {
        envelope = i / fadeCount;
      } else if (i >= count - fadeCount) {
        envelope = (count - i) / fadeCount;
      }
      final value =
          amplitude *
          envelope *
          _sin(2 * 3.141592653589793 * frequency * i / _sampleRate);
      samples.add(value);
    }
  }

  static void _appendSilence(List<double> samples, double seconds) {
    final count = (seconds * _sampleRate).round();
    samples.addAll(List<double>.filled(count, 0));
  }

  static Uint8List _encodeWav(List<double> samples) {
    const headerLength = 44;
    final dataLength = samples.length * 2;
    final bytes = ByteData(headerLength + dataLength);

    void writeAscii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    bytes.setUint32(4, 36 + dataLength, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little); // PCM
    bytes.setUint16(22, 1, Endian.little); // mono
    bytes.setUint32(24, _sampleRate, Endian.little);
    bytes.setUint32(28, _sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    writeAscii(36, 'data');
    bytes.setUint32(40, dataLength, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      final value = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      bytes.setInt16(headerLength + i * 2, value, Endian.little);
    }
    return bytes.buffer.asUint8List();
  }

  /// Approximation sinusoïdale sans dépendance à `dart:math` côté web tests.
  static double _sin(double x) {
    // Réduction dans [-pi, pi] puis série de Taylor suffisante pour un bip.
    const twoPi = 2 * 3.141592653589793;
    var value = x % twoPi;
    if (value > 3.141592653589793) value -= twoPi;
    final x2 = value * value;
    return value *
        (1 -
            x2 / 6 *
                (1 -
                    x2 / 20 *
                        (1 - x2 / 42 * (1 - x2 / 72 * (1 - x2 / 110)))));
  }
}
