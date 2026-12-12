import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vibration/vibration.dart';

/// Sonnerie + vibration en boucle pour une nouvelle course.
class RideAlertService {
  final AudioPlayer _player = AudioPlayer();
  Timer? _autoStop;
  bool _ringing = false;

  bool get isRinging => _ringing;

  Future<void> start() async {
    if (_ringing) return;
    _ringing = true;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            usageType: AndroidUsageType.alarm,
            contentType: AndroidContentType.sonification,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );
      await _player.play(AssetSource('sounds/ride_ring.wav'), volume: 1.0);

      if (await Vibration.hasVibrator() ?? false) {
        Vibration.vibrate(pattern: [0, 800, 600], repeat: 0);
      }
    } catch (_) {}

    // Sécurité : arrêt automatique après 60 s
    _autoStop?.cancel();
    _autoStop = Timer(const Duration(seconds: 60), stop);
  }

  Future<void> stop() async {
    if (!_ringing) return;
    _ringing = false;
    _autoStop?.cancel();
    try {
      await _player.stop();
      await Vibration.cancel();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}

final rideAlertServiceProvider = Provider<RideAlertService>((ref) {
  final service = RideAlertService();
  ref.onDispose(service.dispose);
  return service;
});
