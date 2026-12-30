import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_tracker/services/sound_service.dart';

void main() {
  group('SoundService WAV builders', () {
    test('produce non-empty RIFF/WAVE buffers', () {
      final Uint8List bell = SoundService.buildBellWav();
      final Uint8List warning = SoundService.buildWarningWav();
      final Uint8List tick = SoundService.buildTickWav();

      for (final Uint8List buffer in <Uint8List>[bell, warning, tick]) {
        expect(buffer, isNotEmpty);
        expect(
          buffer.sublist(0, 4),
          <int>[0x52, 0x49, 0x46, 0x46], // "RIFF"
        );
        expect(
          buffer.sublist(8, 12),
          <int>[0x57, 0x41, 0x56, 0x45], // "WAVE"
        );
      }

      // Longer cues must contain more sample data than shorter ones.
      expect(bell.length, greaterThan(warning.length));
      expect(warning.length, greaterThan(tick.length));
    });

    test('buildBrownNoiseWav produces a valid loopable 16-bit mono buffer', () {
      final Uint8List buffer = SoundService.buildBrownNoiseWav();

      // RIFF/WAVE header.
      expect(buffer.sublist(0, 4), <int>[0x52, 0x49, 0x46, 0x46]); // "RIFF"
      expect(buffer.sublist(8, 12), <int>[0x57, 0x41, 0x56, 0x45]); // "WAVE"

      // Exact length: 44-byte header + 22050 Hz * 4 s * 2 bytes (16-bit mono).
      const int expectedLength = 44 + 22050 * 4 * 2;
      expect(buffer.length, expectedLength);

      // Decode the 16-bit little-endian PCM samples that follow the header.
      final ByteData data = ByteData.sublistView(buffer);
      final int sampleCount = (buffer.length - 44) ~/ 2;
      final List<double> samples = List<double>.generate(
        sampleCount,
        (int i) => data.getInt16(44 + i * 2, Endian.little) / 32767.0,
      );

      // Peak amplitude is normalised near 0.7 (and the crossfade can only
      // blend, never exceed, that ceiling).
      double peak = 0.0;
      for (final double sample in samples) {
        final double magnitude = sample.abs();
        if (magnitude > peak) {
          peak = magnitude;
        }
      }
      expect(peak, greaterThan(0.3));
      expect(peak, lessThanOrEqualTo(0.75));

      // The loop seam is crossfaded so the first and last samples match,
      // which makes ReleaseMode.loop repeat without a click.
      expect((samples.first - samples.last).abs(), lessThan(0.02));
    });
  });

  group('SoundService (disabled)', () {
    test('play and dispose complete cleanly without platform channels',
        () async {
      final SoundService service = SoundService(enabled: false);

      await service.playAlarm(0.5);
      await service.playOneMinuteWarning(0.5);
      await service.playTick(0.5);
      await service.playAlarm(0.0);

      await service.dispose();
    });

    test('ambient start/set/stop/dispose are clean no-ops', () async {
      final SoundService service = SoundService(enabled: false);

      expect(service.isAmbientPlaying, isFalse);
      await service.startAmbientNoise(volume: 0.5);
      expect(service.isAmbientPlaying, isFalse);
      await service.setAmbientVolume(0.8);
      await service.stopAmbientNoise();
      expect(service.isAmbientPlaying, isFalse);
      await service.dispose();
    });
  });
}
