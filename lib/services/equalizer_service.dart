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
      name: 'Loudness',
      subtitle: 'Punchy, hangat & detail di semua volume',
      bandLevelsMilliBels: [550, 320, -80, 380, 520],
      bassBoostStrength: 420,
      virtualizerStrength: 380,
    ),
    EqPreset(
      name: 'Bass Boost',
      subtitle: 'Sub-bass dalam tanpa menutupi vokal',
      bandLevelsMilliBels: [1050, 720, -100, 220, 380],
      bassBoostStrength: 880,
      virtualizerStrength: 350,
    ),
    EqPreset(
      name: 'Spatial 3D',
      subtitle: 'Panggung suara luas & imersif',
      bandLevelsMilliBels: [620, 280, 120, 540, 780],
      bassBoostStrength: 480,
      virtualizerStrength: 920,
    ),
    EqPreset(
      name: 'Vokal & Akustik',
      subtitle: 'Vokal penyanyi & petikan gitar lebih jernih',
      bandLevelsMilliBels: [-180, 80, 680, 720, 340],
      bassBoostStrength: 160,
      virtualizerStrength: 450,
    ),
    EqPreset(
      name: 'Pop',
      subtitle: 'Seimbang untuk Pop Indonesia & Global',
      bandLevelsMilliBels: [380, 460, 150, 480, 420],
      bassBoostStrength: 380,
      virtualizerStrength: 500,
    ),
    EqPreset(
      name: 'Rock',
      subtitle: 'Gebukan drum & gitar lebih bertenaga',
      bandLevelsMilliBels: [780, 420, -180, 520, 820],
      bassBoostStrength: 620,
      virtualizerStrength: 450,
    ),
    EqPreset(
      name: 'EDM',
      subtitle: 'Tendangan bass maksimal & treble tajam',
      bandLevelsMilliBels: [1150, 680, -220, 420, 850],
      bassBoostStrength: 950,
      virtualizerStrength: 780,
    ),
    EqPreset(
      name: 'Lo-Fi Chill',
      subtitle: 'Hangat & lembut untuk santai malam hari',
      bandLevelsMilliBels: [450, 520, 180, -240, -450],
      bassBoostStrength: 400,
      virtualizerStrength: 600,
    ),
  ];

  static EqPreset? findPresetByName(String name) {
    final norm = name.toLowerCase().trim();
    for (final p in presets) {
      if (p.name.toLowerCase() == norm) return p;
    }
    if (norm.contains('loudness')) return presets[1];
    if (norm.contains('bass')) return presets[2];
    if (norm.contains('spatial') || norm.contains('dolby')) return presets[3];
    if (norm.contains('vokal') || norm.contains('akustik')) return presets[4];
    if (norm.contains('pop')) return presets[5];
    if (norm.contains('rock')) return presets[6];
    if (norm.contains('edm') || norm.contains('jedag')) return presets[7];
    if (norm.contains('lo-fi') || norm.contains('lofi')) return presets[8];
    return null;
  }

  void _cancelPendingSliders() {
    for (final t in _bandTimers.values) {
      t?.cancel();
    }
    _bandTimers.clear();
    _bassTimer?.cancel();
    _bassTimer = null;
    _virtTimer?.cancel();
    _virtTimer = null;
  }

  /// Atomically syncs the entire DSP pipeline (EQ, Bass, 3D, Loudness, Reverb, Balance)
  /// in a single native MethodChannel call so pending slider timers can never clobber presets.
  Future<Map<String, dynamic>> applyFullDspState({
    int? sessionId,
    required bool enabled,
    required List<int> bandLevelsMilliBels,
    required int bassBoostStrength,
    required int virtualizerStrength,
    required bool loudnessEnabled,
    required int loudnessGainMb,
    required int reverbPreset,
    required double stereoBalance,
  }) async {
    _cancelPendingSliders();
    _balanceTimer?.cancel();
    _balanceTimer = null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('applyFullDspState', {
        if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
        'enabled': enabled,
        'bands': bandLevelsMilliBels.take(5).toList(),
        'bassBoost': bassBoostStrength.clamp(0, 1000),
        'virtualizer': virtualizerStrength.clamp(0, 1000),
        'loudnessEnabled': loudnessEnabled,
        'loudnessGainMb': loudnessGainMb.clamp(0, 750),
        'reverbPreset': reverbPreset.clamp(0, 6),
        'stereoBalance': stereoBalance.clamp(-1.0, 1.0),
      });
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } catch (_) {}
    return const {};
  }

  Future<Map<String, dynamic>> bindAudioSession(
    int sessionId, {
    bool enabled = true,
  }) async {
    _cancelPendingSliders();
    try {
      final raw = await _channel.invokeMethod<dynamic>('initAudioEffects', {
        'sessionId': sessionId,
        'enabled': enabled,
      });
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } catch (_) {}
    return const {};
  }

  Future<Map<String, dynamic>> getDspStatus() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('getDspStatus');
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } catch (_) {}
    return const {};
  }

  Future<void> setEnabled(bool enabled, {int? sessionId}) async {
    _cancelPendingSliders();
    try {
      await _channel.invokeMethod('setEnabled', {
        'enabled': enabled,
        if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
      });
    } catch (_) {}
  }

  Future<void> setBandLevel(
    int bandIndex,
    int levelMilliBels, {
    int? sessionId,
  }) async {
    _bandTimers[bandIndex]?.cancel();
    _bandTimers[bandIndex] = Timer(const Duration(milliseconds: 16), () async {
      try {
        await _channel.invokeMethod('setBandLevel', {
          'band': bandIndex,
          'level': levelMilliBels,
          if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
        });
      } catch (_) {}
    });
  }

  Future<void> setBassBoost(int strength, {int? sessionId}) async {
    _bassTimer?.cancel();
    _bassTimer = Timer(const Duration(milliseconds: 16), () async {
      try {
        await _channel.invokeMethod('setBassBoost', {
          'strength': strength,
          if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
        });
      } catch (_) {}
    });
  }

  Future<void> setVirtualizer(int strength, {int? sessionId}) async {
    _virtTimer?.cancel();
    _virtTimer = Timer(const Duration(milliseconds: 16), () async {
      try {
        await _channel.invokeMethod('setVirtualizer', {
          'strength': strength,
          if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
        });
      } catch (_) {}
    });
  }

  Future<void> applyPreset(EqPreset preset, {int? sessionId}) async {
    _cancelPendingSliders();
    for (int i = 0; i < preset.bandLevelsMilliBels.length; i++) {
      try {
        await _channel.invokeMethod('setBandLevel', {
          'band': i,
          'level': preset.bandLevelsMilliBels[i],
          if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
        });
      } catch (_) {}
    }
    try {
      await _channel.invokeMethod('setBassBoost', {
        'strength': preset.bassBoostStrength,
        if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
      });
      await _channel.invokeMethod('setVirtualizer', {
        'strength': preset.virtualizerStrength,
        if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
      });
    } catch (_) {}
  }

  /// Hardware Android `LoudnessEnhancer` for Audio Normalization / Volume Leveling
  Future<void> setLoudnessEnhancer({
    required bool enabled,
    required int gainMb,
    int? sessionId,
  }) async {
    try {
      await _channel.invokeMethod('setLoudnessEnhancer', {
        'enabled': enabled,
        'gainMb': gainMb.clamp(0, 750),
        if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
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

  Future<void> setReverbPreset(int presetCode, {int? sessionId}) async {
    try {
      await _channel.invokeMethod('setReverbPreset', {
        'preset': presetCode.clamp(0, 6),
        if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
      });
    } catch (_) {}
  }

  Future<void> setStereoBalance(double balance, {int? sessionId}) async {
    _balanceTimer?.cancel();
    _balanceTimer = Timer(const Duration(milliseconds: 20), () async {
      try {
        await _channel.invokeMethod('setStereoBalance', {
          'balance': balance.clamp(-1.0, 1.0),
          if (sessionId != null && sessionId > 0) 'sessionId': sessionId,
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
