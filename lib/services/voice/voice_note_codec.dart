import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Note vocale prête à être stockée ou lue : fichier WAV complet et durée
/// réelle de l'audio capturé.
class VoiceNote {
  const VoiceNote({required this.wavBytes, required this.duration});

  final Uint8List wavBytes;
  final Duration duration;
}

/// Morceau compressé d'une note vocale, destiné à un document Firestore.
///
/// Le flux global est découpé en tranches de moins de 900 Ko, puis chaque
/// tranche est compressée séparément (gzip) pour rester sous la limite d'un
/// document Firestore (1 Mio).
class VoiceNoteChunk {
  const VoiceNoteChunk({
    required this.index,
    required this.bytes,
    required this.rawSize,
    this.encoding = 'gzip',
  });

  final int index;
  final Uint8List bytes;
  final int rawSize;
  final String encoding;
}

/// Encodage PCM 16 kHz mono -> WAV, compression et découpage sans Firebase
/// Storage.
abstract final class VoiceNoteCodec {
  static const int sampleRate = 16000;
  static const int channels = 1;
  static const int bitsPerSample = 16;
  static const int bytesPerSecond =
      sampleRate * channels * (bitsPerSample ~/ 8);

  /// Taille maximale d'une tranche avant compression. Même si gzip ajoute
  /// quelques octets d'en-tête, le Blob stocké reste sous 900 Ko.
  static const int maxChunkBytes = 850 * 1024;

  /// Limite imposée par l'utilisateur pour chaque morceau Firestore.
  static const int maxStoredChunkBytes = 900 * 1024;

  /// Convertit un flux PCM 16 bits little-endian en fichier WAV jouable.
  static Uint8List pcmToWav(
    Uint8List pcm, {
    int sampleRate = sampleRate,
    int channels = channels,
    int bitsPerSample = bitsPerSample,
  }) {
    final blockAlign = channels * (bitsPerSample ~/ 8);
    final byteRate = sampleRate * blockAlign;
    final dataSize = pcm.length;
    final out = Uint8List(44 + dataSize);
    final header = ByteData.view(out.buffer, 0, 44);

    void writeAscii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        out[offset + i] = value.codeUnitAt(i);
      }
    }

    writeAscii(0, 'RIFF');
    header.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little); // PCM
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bitsPerSample, Endian.little);
    writeAscii(36, 'data');
    header.setUint32(40, dataSize, Endian.little);

    out.setRange(44, 44 + dataSize, pcm);
    return out;
  }

  /// Durée exacte correspondant au nombre d'octets PCM capturés.
  static Duration durationOfPcm(Uint8List pcm) {
    if (pcm.isEmpty) return Duration.zero;
    final micros =
        (pcm.length * Duration.microsecondsPerSecond) ~/ bytesPerSecond;
    return Duration(microseconds: micros);
  }

  /// Découpe [wavBytes] en morceaux indexés, chacun compressé en gzip.
  static List<VoiceNoteChunk> encode(
    Uint8List wavBytes, {
    int maxChunkBytes = maxChunkBytes,
  }) {
    if (wavBytes.isEmpty) return const <VoiceNoteChunk>[];
    final chunks = <VoiceNoteChunk>[];
    var index = 0;
    for (var start = 0; start < wavBytes.length; start += maxChunkBytes) {
      final end = math.min(start + maxChunkBytes, wavBytes.length);
      final raw = Uint8List.sublistView(wavBytes, start, end);
      final compressed = Uint8List.fromList(GZipEncoder().encode(raw));
      if (compressed.length > maxStoredChunkBytes) {
        throw StateError('Morceau audio trop volumineux pour Firestore.');
      }
      chunks.add(
        VoiceNoteChunk(index: index++, bytes: compressed, rawSize: raw.length),
      );
    }
    return chunks;
  }

  /// Reconstruit le WAV d'origine à partir des morceaux Firestore.
  static Uint8List decode(Iterable<VoiceNoteChunk> chunks) {
    final ordered = chunks.toList()..sort((a, b) => a.index.compareTo(b.index));
    final builder = BytesBuilder(copy: false);
    final gzip = GZipDecoder();
    for (final chunk in ordered) {
      if (chunk.bytes.isEmpty) continue;
      if (chunk.encoding == 'gzip') {
        builder.add(gzip.decodeBytes(chunk.bytes));
      } else {
        builder.add(chunk.bytes);
      }
    }
    return builder.takeBytes();
  }
}
