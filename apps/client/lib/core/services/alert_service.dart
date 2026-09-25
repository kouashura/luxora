import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:vibration/vibration.dart';

/// Service de sonnerie + vibration pour les alertes client.
///
/// Utilisé pour prévenir le client quand le chauffeur arrive (status 'arrived').
class AlertService {
  AlertService() : _player = AudioPlayer();

  final AudioPlayer _player;
  bool _isPlaying = false;

  /// Joue la sonnerie d'arrivée + vibration 3x courte.
  Future<void> playArrivalAlert() async {
    if (_isPlaying) return;
    _isPlaying = true;

    try {
      // 1. Vibration : pattern 3x courte
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator) {
        // Pattern : [attendre 0ms, vibrer 200ms, pause 100ms, vibrer 200ms, pause 100ms, vibrer 200ms]
        await Vibration.vibrate(
          pattern: [0, 200, 100, 200, 100, 200],
          intensities: [0, 128, 0, 128, 0, 128],
        );
      }

      // 2. Son : bip discret Luxora
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.play(AssetSource('sounds/arrival_alert.wav'));
    } catch (e) {
      debugPrint('❌ AlertService.playArrivalAlert error: $e');
    } finally {
      // Reset après un délai (le son dure ~700ms)
      Future.delayed(const Duration(milliseconds: 1000), () {
        _isPlaying = false;
      });
    }
  }

  /// Arrête la sonnerie.
  Future<void> stop() async {
    try {
      await _player.stop();
      await Vibration.cancel();
      _isPlaying = false;
    } catch (e) {
      debugPrint('❌ AlertService.stop error: $e');
    }
  }

  /// Libère les ressources.
  Future<void> dispose() async {
    await _player.dispose();
  }
}
