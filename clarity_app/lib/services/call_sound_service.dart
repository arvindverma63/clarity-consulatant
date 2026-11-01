import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';

class CallSoundService {
  static final CallSoundService _instance = CallSoundService._internal();
  factory CallSoundService() => _instance;
  CallSoundService._internal();

  AudioPlayer? _player;
  bool _isPlaying = false;

  bool get isPlaying => _isPlaying;

  Future<void> _initPlayer() async {
    _player ??= AudioPlayer();
    try {
      await _player?.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: true,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.voiceCommunicationSignalling,
            audioFocus: AndroidAudioFocus.gainTransientExclusive,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playAndRecord,
            options: {
              AVAudioSessionOptions.defaultToSpeaker,
              AVAudioSessionOptions.allowBluetooth,
            },
          ),
        ),
      );
    } catch (e) {
      debugPrint('CallSoundService init warning: $e');
    }
  }

  /// Plays incoming WhatsApp marimba call ringtone on continuous loop
  Future<void> playIncomingRingtone() async {
    try {
      await stopAllSounds();
      await _initPlayer();
      await _player?.setReleaseMode(ReleaseMode.loop);
      await _player?.setVolume(1.0);
      await _player?.play(AssetSource('sounds/whatsapp_ringtone.wav'));
      _isPlaying = true;
      debugPrint('Started playing incoming WhatsApp ringtone');
    } catch (e) {
      debugPrint('Error playing incoming ringtone: $e');
    }
  }

  /// Plays outgoing WhatsApp dialing/ringing tone ("tuuu... tuuu...") on loop
  Future<void> playOutgoingDialing() async {
    try {
      await stopAllSounds();
      await _initPlayer();
      await _player?.setReleaseMode(ReleaseMode.loop);
      await _player?.setVolume(0.85);
      await _player?.play(AssetSource('sounds/whatsapp_dialing.wav'));
      _isPlaying = true;
      debugPrint('Started playing outgoing WhatsApp dialing tone');
    } catch (e) {
      debugPrint('Error playing outgoing dialing tone: $e');
    }
  }

  /// Stops all active ringtones and dial tones
  Future<void> stopAllSounds() async {
    if (_player != null) {
      try {
        await _player?.stop();
      } catch (e) {
        debugPrint('Error stopping audio player: $e');
      }
      _isPlaying = false;
    }
  }

  /// Dispose the player when app shuts down
  Future<void> dispose() async {
    await stopAllSounds();
    await _player?.dispose();
    _player = null;
  }
}
