import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Plays lightweight tactile study sound effects (`correct`, `wrong`, `streak`)
/// while failing silently in headless/test environments without audio plugins.
class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  AudioPlayer? _player;
  bool enabled = true;

  @visibleForTesting
  Future<void> Function(String relPath)? testHandler;

  bool get _isBindingReadyForAudio {
    try {
      final binding = ServicesBinding.instance;
      // Avoid creating platform channel streams during headless VM widget tests.
      if (binding.runtimeType.toString().contains('Test')) return false;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _playAsset(String relPath) async {
    if (!enabled) return;
    if (testHandler != null) {
      await testHandler!(relPath);
      return;
    }
    if (!_isBindingReadyForAudio) return;
    try {
      _player ??= AudioPlayer();
      await _player!.stop();
      await _player!.play(AssetSource(relPath), volume: 0.45);
    } catch (_) {
      // Safe no-op when audio backend is unavailable (e.g., restricted browser autoplay).
    }
  }

  Future<void> playCorrect() => _playAsset('sounds/correct.mp3');
  Future<void> playWrong() => _playAsset('sounds/wrong.mp3');
  Future<void> playStreak() => _playAsset('sounds/streak.mp3');
}
