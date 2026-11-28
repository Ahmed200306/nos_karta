import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'storage_service.dart';

class SoundService {
  static final SoundService instance = SoundService._();
  SoundService._();

  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<bool> isMuted = ValueNotifier<bool>(false);

  Future<void> init() async {
    isMuted.value = await StorageService.instance.getIsMuted();
  }

  Future<void> toggleMute() async {
    isMuted.value = !isMuted.value;
    await StorageService.instance.setIsMuted(isMuted.value);
  }

  Future<void> _play(String assetPath) async {
    if (isMuted.value) return;
    try {
      await _player.stop();
      await _player.play(AssetSource(assetPath));
    } catch (_) {
      // تجاهل الأخطاء الصوتية بصمت حتى لا تعطل اللعب
    }
  }

  Future<void> playTap() => _play('sounds/tap.wav');
  Future<void> playTick() => _play('sounds/tick.wav');
  Future<void> playAlarm() => _play('sounds/alarm.wav');
  Future<void> playReveal() => _play('sounds/reveal.wav');
  Future<void> playWin() => _play('sounds/win.wav');
}
