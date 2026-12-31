import 'dart:async' show runZonedGuarded;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show MissingPluginException;

/// Generates and plays short synthesized audio cues.
///
/// All cues are built in pure Dart as 16-bit mono PCM WAV buffers, so no
/// bundled asset files are needed. The underlying [AudioPlayer] is created
/// strictly lazily (only on an actual play request) and every platform call
/// is guarded, so headless or test environments where the native plugin is
/// missing never crash and never retry.
class SoundService {
  SoundService({this.enabled = true});

  /// When false, playback is skipped entirely and no [AudioPlayer] is created.
  final bool enabled;

  static const int _sampleRate = 44100;

  AudioPlayer? _player;

  /// Set once a platform call reports a missing plugin, to avoid retrying.
  bool _disabledForSession = false;

  /// Dedicated lazy player for the looping brown-noise ambience, kept
  /// separate from [_player] so chimes and warnings never interrupt it.
  AudioPlayer? _ambientPlayer;

  /// Cached 16-bit mono PCM buffer for the brown-noise loop, built once.
  Uint8List? _brownNoiseBytes;

  /// Whether the ambient loop is currently playing.
  bool _isAmbientPlaying = false;

  /// Whether the ambient brown-noise loop is currently playing.
  bool get isAmbientPlaying => _isAmbientPlaying;

  /// Plays the decaying two-tone bell used to signal a completed phase.
  Future<void> playAlarm(double volume) => _play(buildBellWav(), volume);

  /// Plays the warm ascending two-note chime for a finished focus phase.
  Future<void> playFocusComplete(double volume) =>
      _play(buildFocusDoneWav(), volume);

  /// Plays the crisp rising arpeggio for a finished break phase.
  Future<void> playBreakOver(double volume) =>
      _play(buildBreakOverWav(), volume);

  /// Plays the soft ping used for the one-minute warning.
  Future<void> playOneMinuteWarning(double volume) =>
      _play(buildWarningWav(), volume);

  /// Plays the ultra-short click used for the ticking sound.
  Future<void> playTick(double volume) => _play(buildTickWav(), volume);

  /// Starts (or re-volumes) the looping brown-noise ambience.
  ///
  /// A no-op when the service is disabled. The dedicated [_ambientPlayer]
  /// is created lazily and switched to loop mode, so repeated calls while
  /// already playing only update the volume and never restart the buffer.
  Future<void> startAmbientNoise({required double volume}) async {
    if (!enabled || _disabledForSession) {
      return;
    }
    final double clamped = volume.clamp(0.0, 1.0).toDouble();
    try {
      await runZonedGuarded(
        () async {
          final AudioPlayer player = _ambientPlayer ??= AudioPlayer();
          await player.setVolume(clamped);
          if (_isAmbientPlaying) {
            return; // Already looping; the volume update is sufficient.
          }
          await player.setReleaseMode(ReleaseMode.loop);
          final Uint8List bytes = _brownNoiseBytes ??= buildBrownNoiseWav();
          await player.play(BytesSource(bytes));
          _isAmbientPlaying = true;
        },
        (Object error, StackTrace _) {
          if (error is MissingPluginException) {
            _disabledForSession = true;
          }
        },
      );
    } on MissingPluginException {
      // No native audio plugin (e.g. unit/widget tests): stop trying.
      _disabledForSession = true;
    } catch (_) {
      // Unsupported platform or transient playback failure: ignore.
    }
  }

  /// Updates the volume of the ambient loop when one has been created.
  Future<void> setAmbientVolume(double volume) async {
    final AudioPlayer? player = _ambientPlayer;
    if (player == null || _disabledForSession) {
      return;
    }
    final double clamped = volume.clamp(0.0, 1.0).toDouble();
    try {
      await runZonedGuarded(
        () async {
          await player.setVolume(clamped);
        },
        (Object error, StackTrace _) {
          if (error is MissingPluginException) {
            _disabledForSession = true;
          }
        },
      );
    } on MissingPluginException {
      _disabledForSession = true;
    } catch (_) {
      // Unsupported platform or transient playback failure: ignore.
    }
  }

  /// Stops the ambient loop and resets the playing flag.
  Future<void> stopAmbientNoise() async {
    _isAmbientPlaying = false;
    final AudioPlayer? player = _ambientPlayer;
    if (player == null || _disabledForSession) {
      return;
    }
    try {
      await runZonedGuarded(
        () async {
          await player.stop();
        },
        (Object error, StackTrace _) {
          if (error is MissingPluginException) {
            _disabledForSession = true;
          }
        },
      );
    } on MissingPluginException {
      _disabledForSession = true;
    } catch (_) {
      // Unsupported platform or transient playback failure: ignore.
    }
  }

  Future<void> _play(Uint8List wav, double volume) async {
    final double clamped = volume.clamp(0.0, 1.0).toDouble();
    if (!enabled || _disabledForSession || clamped <= 0.0) {
      return;
    }
    try {
      await runZonedGuarded(
        () async {
          final AudioPlayer player = _player ??= AudioPlayer();
          await player.setVolume(clamped);
          await player.play(BytesSource(wav));
        },
        (Object error, StackTrace _) {
          // audioplayers' EventChannel emits plugin errors on an unawaited
          // future; catch them here so playback disables cleanly.
          if (error is MissingPluginException) {
            _disabledForSession = true;
          }
        },
      );
    } on MissingPluginException {
      // No native audio plugin (e.g. unit/widget tests): stop trying.
      _disabledForSession = true;
    } catch (_) {
      // Unsupported platform or transient playback failure: ignore.
    }
  }

  Future<void> dispose() async {
    _isAmbientPlaying = false;
    final AudioPlayer? player = _player;
    if (player != null) {
      try {
        await player.dispose();
      } catch (_) {
        // Ignore teardown failures.
      }
    }
    _player = null;
    final AudioPlayer? ambient = _ambientPlayer;
    if (ambient != null) {
      try {
        await ambient.dispose();
      } catch (_) {
        // Ignore teardown failures.
      }
    }
    _ambientPlayer = null;
  }

  /// A warm, rewarding ~0.9s ascending two-note chime (E5 then B5) for a
  /// finished focus phase. Each note has a 5ms raised-cosine attack and an
  /// exponential decay (tau ~0.22s) plus a quiet second harmonic for body;
  /// the summed peak is normalized to 0.85 so the cue never clips.
  static Uint8List buildFocusDoneWav() {
    const double duration = 0.9;
    const double attack = 0.005;
    const double tau = 0.22;
    final List<(double freq, double start)> notes = <(double, double)>[
      (659.25, 0.0), // E5
      (987.77, 0.18), // B5
    ];
    return _normalizedChime(duration, notes, attack, tau, harmonic: 0.25);
  }

  /// A crisp, energizing ~0.55s rising arpeggio (A4, C#5, E5) for a
  /// finished break phase. Shorter notes (tau ~0.12s) read as brighter and
  /// more urgent than the focus chime; peak normalized to 0.85.
  static Uint8List buildBreakOverWav() {
    const double duration = 0.55;
    const double attack = 0.005;
    const double tau = 0.12;
    final List<(double freq, double start)> notes = <(double, double)>[
      (440.0, 0.0), // A4
      (554.37, 0.09), // C#5
      (659.25, 0.18), // E5
    ];
    return _normalizedChime(duration, notes, attack, tau, harmonic: 0.0);
  }

  /// Synthesizes [notes] (each `(frequencyHz, startSeconds)`) over
  /// [duration] seconds with a raised-cosine [attack], exponential decay
  /// with time constant [tau], an optional sine [harmonic] at twice the
  /// frequency, and normalizes the summed peak to 0.85.
  static Uint8List _normalizedChime(
    double duration,
    List<(double, double)> notes,
    double attack,
    double tau, {
    required double harmonic,
  }) {
    final int count = (duration * _sampleRate).round();
    final List<double> samples = List<double>.filled(count, 0.0);
    for (final (double freq, double start) in notes) {
      final int startIdx = (start * _sampleRate).round();
      for (int i = startIdx; i < count; i++) {
        final double t = (i - startIdx) / _sampleRate;
        final double attackRamp = (t / attack).clamp(0.0, 1.0);
        final double envelope =
            (1 - math.cos(math.pi * attackRamp)) / 2 * math.exp(-t / tau);
        double tone = math.sin(2 * math.pi * freq * t);
        if (harmonic > 0.0) {
          tone += harmonic * math.sin(4 * math.pi * freq * t);
        }
        samples[i] += tone * envelope;
      }
    }
    double peak = 0.0;
    for (final double sample in samples) {
      final double magnitude = sample.abs();
      if (magnitude > peak) {
        peak = magnitude;
      }
    }
    if (peak > 0.0) {
      final double gain = 0.85 / peak;
      for (int i = 0; i < count; i++) {
        samples[i] *= gain;
      }
    }
    return _buildWav(samples);
  }

  /// A pleasant ~0.6s chime with an exponentially decaying envelope.
  static Uint8List buildBellWav() {
    const double duration = 0.6;
    final int count = (duration * _sampleRate).round();
    final List<double> samples = <double>[];
    for (int i = 0; i < count; i++) {
      final double t = i / _sampleRate;
      final double envelope = math.exp(-4.0 * t);
      final double tone = math.sin(2 * math.pi * 880.0 * t) * 0.7 +
          math.sin(2 * math.pi * 1320.0 * t) * 0.3;
      samples.add(tone * envelope * 0.8);
    }
    return _buildWav(samples);
  }

  /// A short, soft ~0.25s ping.
  static Uint8List buildWarningWav() {
    const double duration = 0.25;
    final int count = (duration * _sampleRate).round();
    final List<double> samples = <double>[];
    for (int i = 0; i < count; i++) {
      final double t = i / _sampleRate;
      final double envelope = math.exp(-12.0 * t);
      samples.add(math.sin(2 * math.pi * 660.0 * t) * envelope * 0.6);
    }
    return _buildWav(samples);
  }

  /// An ultra-short ~0.025s subtle click.
  static Uint8List buildTickWav() {
    const double duration = 0.025;
    final int count = (duration * _sampleRate).round();
    final List<double> samples = <double>[];
    for (int i = 0; i < count; i++) {
      final double t = i / _sampleRate;
      final double envelope = math.exp(-140.0 * t);
      samples.add(math.sin(2 * math.pi * 2000.0 * t) * envelope * 0.5);
    }
    return _buildWav(samples);
  }

  /// Builds a deterministic, seamlessly loopable brown-noise buffer.
  ///
  /// White noise from a fixed-seed [math.Random] is fed through a leaky
  /// integrator to warm it into brown noise, the peak is normalised to
  /// ~0.7, and a short linear crossfade blends the final 5% of samples
  /// into a time-aligned copy of the first 5% so the loop seam is
  /// click-free. Output is 16-bit mono PCM at [sampleRate].
  static Uint8List buildBrownNoiseWav({
    int sampleRate = 22050,
    int durationSeconds = 4,
  }) {
    final int count = sampleRate * durationSeconds;
    final math.Random random = math.Random(42);

    final List<double> samples = List<double>.filled(count, 0.0);
    double last = 0.0;
    for (int i = 0; i < count; i++) {
      final double white = random.nextDouble() * 2.0 - 1.0;
      last = (last + 0.02 * white) / 1.02;
      samples[i] = last;
    }

    // Normalise the peak amplitude to ~0.7 so the loop sits at a
    // comfortable listening level regardless of the random seed.
    double peak = 0.0;
    for (final double sample in samples) {
      final double magnitude = sample.abs();
      if (magnitude > peak) {
        peak = magnitude;
      }
    }
    if (peak > 0.0) {
      final double gain = 0.7 / peak;
      for (int i = 0; i < count; i++) {
        samples[i] *= gain;
      }
    }

    // Crossfade the loop seam. The tail region's final sample is blended
    // fully into samples[0] (and the region in between against the head in
    // reverse order), which makes the last PCM sample equal the first so
    // ReleaseMode.loop repeats without a click. The head region is only
    // ever read, never written, so there is no aliasing.
    final int fade = (count * 0.05).round();
    if (fade > 1) {
      final int denominator = fade - 1;
      for (int i = 0; i < fade; i++) {
        final double alpha = i / denominator;
        final int endIdx = count - fade + i;
        final int headIdx = fade - 1 - i;
        samples[endIdx] =
            samples[endIdx] * (1.0 - alpha) + samples[headIdx] * alpha;
      }
    }

    return _buildWav(samples, sampleRate);
  }

  /// Wraps [samples] (range `-1.0..1.0`) in a standard 16-bit mono PCM
  /// header sampled at [sampleRate] (defaults to the shared [_sampleRate]).
  static Uint8List _buildWav(
    List<double> samples, [int sampleRate = _sampleRate]) {
    const int numChannels = 1;
    const int bitsPerSample = 16;
    const int bytesPerSample = bitsPerSample ~/ 8;
    final int dataSize = samples.length * bytesPerSample * numChannels;
    final int byteRate = sampleRate * numChannels * bytesPerSample;
    final int blockAlign = numChannels * bytesPerSample;

    final ByteData data = ByteData(44 + dataSize);
    int offset = 0;

    void writeAscii(String value) {
      for (final int codeUnit in value.codeUnits) {
        data.setUint8(offset++, codeUnit);
      }
    }

    writeAscii('RIFF');
    data.setUint32(offset, 36 + dataSize, Endian.little);
    offset += 4;
    writeAscii('WAVE');

    writeAscii('fmt ');
    data.setUint32(offset, 16, Endian.little);
    offset += 4;
    data.setUint16(offset, 1, Endian.little); // PCM
    offset += 2;
    data.setUint16(offset, numChannels, Endian.little);
    offset += 2;
    data.setUint32(offset, sampleRate, Endian.little);
    offset += 4;
    data.setUint32(offset, byteRate, Endian.little);
    offset += 4;
    data.setUint16(offset, blockAlign, Endian.little);
    offset += 2;
    data.setUint16(offset, bitsPerSample, Endian.little);
    offset += 2;

    writeAscii('data');
    data.setUint32(offset, dataSize, Endian.little);
    offset += 4;

    for (final double sample in samples) {
      final int value = (sample.clamp(-1.0, 1.0) * 32767).round();
      data.setInt16(offset, value, Endian.little);
      offset += 2;
    }

    return data.buffer.asUint8List();
  }
}
