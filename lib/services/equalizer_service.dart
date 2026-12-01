import 'dart:async';
import 'package:flutter/services.dart';

class EqPreset {
  final String name;
  final String subtitle;
  final List<int> bandLevelsMilliBels; // 5 bands: 60Hz, 230Hz, 910Hz, 3.6kHz, 14kHz
  final int bassBoostStrength; // 0 .. 1000
  final int virtualizerStrength; // 0 .. 1000

  const EqPreset({
    required this.name,
    this.subtitle = '',
    required this.bandLevelsMilliBels,
    required this.bassBoostStrength,
    required this.virtualizerStrength,
  });
}

/// Hardware DSP Equalizer Service for Zunify
/// Connects to Android's native `Equalizer`, `BassBoost`, and `Virtualizer`
/// via `com.fannz.zunify/equalizer` MethodChannel with non-blocking throttling.
class EqualizerService {
  static const MethodChannel _channel = MethodChannel('com.fannz.zunify/equalizer');

  static const List<String> bandLabels = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];
  static const List<String> bandSubLabels = ['Sub', 'Bass', 'Mid', 'Presence', 'Air'];

  final Map<int, Timer?> _bandTimers = {};
  Timer? _bassTimer;
  Timer? _virtTimer;

  static const List<EqPreset> presets = [
    EqPreset(
      name: 'Normal',
      subtitle: 'Suara rata & murni studio',
      bandLevelsMilliBels: [0, 0, 0, 0, 0],
      bassBoostStrength: 0,
      virtualizerStrength: 0,
    ),
    EqPreset(
      name: 'Spotify Loudness ✨',
      subtitle: 'Punchy, hangat & detail di semua volume',
      bandLevelsMilliBels: [550, 320, -80, 380, 520],
      bassBoostStrength: 420,
      virtualizerStrength: 380,
    ),
    EqPreset(
      name: 'Bass Boost Pro 🔥',
      subtitle: 'Sub-bass dalam tanpa menutupi vokal',
      bandLevelsMilliBels: [1050, 720, -100, 220, 380],
      bassBoostStrength: 880,
      virtualizerStrength: 350,
    ),
    EqPreset(
      name: 'Dolby Spatial 3D 🎧',
      subtitle: 'Panggung suara luas & imersif',
      bandLevelsMilliBels: [620, 280, 120, 540, 780],
      bassBoostStrength: 480,
      virtualizerStrength: 920,
    ),
    EqPreset(
      name: 'Vokal & Akustik 🎙️',
      subtitle: 'Vokal penyanyi & petikan gitar super jernih',
      bandLevelsMilliBels: [-180, 80, 680, 720, 340],
      bassBoostStrength: 160,
      virtualizerStrength: 450,
    ),
    EqPreset(
      name: 'Pop Modern',
      subtitle: 'Seimbang untuk Pop Indonesia & Global',
      bandLevelsMilliBels: [380, 460, 150, 480, 420],
      bassBoostStrength: 380,
      virtualizerStrength: 500,
    ),
    EqPreset(
      name: 'Rock & Band',
      subtitle: 'Gebukan drum & distorsi gitar bertenaga',
      bandLevelsMilliBels: [780, 420, -180, 520, 820],
      bassBoostStrength: 620,
      virtualizerStrength: 450,
    ),
    EqPreset(
      name: 'EDM & Jedag Jedug',
      subtitle: 'Tendangan bass maksimal & treble kristal',
      bandLevelsMilliBels: [1150, 680, -220, 420, 850],
      bassBoostStrength: 950,
      virtualizerStrength: 780,
    ),
    EqPreset(
      name: 'Lo-Fi Chill',
      subtitle: 'Hangat & lembut untuk dengar malam hari',
      bandLevelsMilliBels: [450, 520, 180, -240, -450],
      bassBoostStrength: 400,
      virtualizerStrength: 600,
    ),
  ];

  Future<void> bindAudioSession(int sessionId, {bool enabled = true}) async {
    try {
      await _channel.invokeMethod('initAudioEffects', {
        'sessionId': sessionId,
        'enabled': enabled,
      });
    } catch (_) {}
  }

  Future<void> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod('setEnabled', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> setBandLevel(int bandIndex, int levelMilliBels) async {
    _bandTimers[bandIndex]?.cancel();
    _bandTimers[bandIndex] = Timer(const Duration(milliseconds: 24), () async {
      try {
        await _channel.invokeMethod('setBandLevel', {
          'band': bandIndex,
          'level': levelMilliBels,
        });
      } catch (_) {}
    });
  }

  Future<void> setBassBoost(int strength) async {
    _bassTimer?.cancel();
    _bassTimer = Timer(const Duration(milliseconds: 24), () async {
      try {
        await _channel.invokeMethod('setBassBoost', {'strength': strength});
      } catch (_) {}
    });
  }

  Future<void> setVirtualizer(int strength) async {
    _virtTimer?.cancel();
    _virtTimer = Timer(const Duration(milliseconds: 24), () async {
      try {
        await _channel.invokeMethod('setVirtualizer', {'strength': strength});
      } catch (_) {}
    });
  }

  Future<void> applyPreset(EqPreset preset) async {
    for (int i = 0; i < preset.bandLevelsMilliBels.length; i++) {
      try {
        await _channel.invokeMethod('setBandLevel', {
          'band': i,
          'level': preset.bandLevelsMilliBels[i],
        });
      } catch (_) {}
    }
    try {
      await _channel.invokeMethod('setBassBoost', {
        'strength': preset.bassBoostStrength,
      });
      await _channel.invokeMethod('setVirtualizer', {
        'strength': preset.virtualizerStrength,
      });
    } catch (_) {}
  }

  /// Hardware Android `LoudnessEnhancer` for Audio Normalization / Volume Leveling
  Future<void> setLoudnessEnhancer({
    required bool enabled,
    required int gainMb,
  }) async {
    try {
      await _channel.invokeMethod('setLoudnessEnhancer', {
        'enabled': enabled,
        'gainMb': gainMb.clamp(0, 750),
      });
    } catch (_) {}
  }

  /// Queries real Android 14+ USB DAC & Bit-Perfect Mixer availability
  Future<Map<String, dynamic>> getUsbDacStatus() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('getUsbDacStatus');
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } catch (_) {}
    return const {
      'supportedApi': false,
      'usbConnected': false,
      'dacName': '',
      'bitPerfectSupported': false,
      'bitPerfectActive': false,
      'maxSampleRate': 48000,
    };
  }

  static const List<(int, String)> reverbPresets = [
    (0, 'Mati'),
    (1, 'Kamar'),
    (2, 'Studio'),
    (3, 'Ruang Luas'),
    (4, 'Konser Hall'),
    (5, 'Gedung Megah'),
    (6, 'Plate Studio'),
  ];

  Timer? _balanceTimer;

  Future<void> setReverbPreset(int presetCode) async {
    try {
      await _channel.invokeMethod('setReverbPreset', {
        'preset': presetCode.clamp(0, 6),
      });
    } catch (_) {}
  }

  Future<void> setStereoBalance(double balance) async {
    _balanceTimer?.cancel();
    _balanceTimer = Timer(const Duration(milliseconds: 22), () async {
      try {
        await _channel.invokeMethod('setStereoBalance', {
          'balance': balance.clamp(-1.0, 1.0),
        });
      } catch (_) {}
    });
  }

  Future<bool> getSystemMonoAudio() async {
    try {
      return (await _channel.invokeMethod<bool>('getSystemMonoAudio')) == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> openMonoAudioSettings() async {
    try {
      await _channel.invokeMethod('openMonoAudioSettings');
    } catch (_) {}
  }

  /// Toggles Android 14+ `AudioMixerAttributes.MIXER_BEHAVIOR_BIT_PERFECT` on connected USB DAC
  Future<Map<String, dynamic>> setBitPerfectUsbDac(bool enabled) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'setBitPerfectUsbDac',
        {'enabled': enabled},
      );
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } catch (_) {}
    return getUsbDacStatus();
  }
}
