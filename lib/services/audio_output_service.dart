import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AudioOutputDevice {
  final int id;
  final String name;
  final String category; // 'speaker' | 'bluetooth' | 'wired' | 'usb' | 'other'
  final bool isActive;
  final int maxSampleRate;

  const AudioOutputDevice({
    required this.id,
    required this.name,
    required this.category,
    required this.isActive,
    this.maxSampleRate = 48000,
  });

  factory AudioOutputDevice.fromMap(Map<dynamic, dynamic> m) =>
      AudioOutputDevice(
        id: (m['id'] as num?)?.toInt() ?? 0,
        name: (m['name'] ?? 'Speaker Ponsel').toString(),
        category: (m['category'] ?? 'speaker').toString(),
        isActive: m['isActive'] == true,
        maxSampleRate: (m['maxSampleRate'] as num?)?.toInt() ?? 48000,
      );
}

class AudioOutputState {
  final List<AudioOutputDevice> devices;
  final int activeDeviceId;
  final String activeDeviceName;
  final String activeCategory;
  final double volume;
  final int currentVolume;
  final int maxVolume;

  const AudioOutputState({
    this.devices = const [],
    this.activeDeviceId = -1,
    this.activeDeviceName = 'Speaker Ponsel',
    this.activeCategory = 'speaker',
    this.volume = 0.5,
    this.currentVolume = 7,
    this.maxVolume = 15,
  });

  factory AudioOutputState.fromMap(Map<dynamic, dynamic> m) {
    final rawDevices = m['devices'] as List<dynamic>? ?? const [];
    final parsedDevices = rawDevices
        .whereType<Map>()
        .map(AudioOutputDevice.fromMap)
        .toList();
    return AudioOutputState(
      devices: parsedDevices,
      activeDeviceId: (m['activeDeviceId'] as num?)?.toInt() ?? -1,
      activeDeviceName: (m['activeDeviceName'] ?? 'Speaker Ponsel').toString(),
      activeCategory: (m['activeCategory'] ?? 'speaker').toString(),
      volume: ((m['volume'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
      currentVolume: (m['currentVolume'] as num?)?.toInt() ?? 7,
      maxVolume: (m['maxVolume'] as num?)?.toInt() ?? 15,
    );
  }
}

/// Singleton bridge to Android's native AudioManager + MediaRouter2 Output Switcher.
/// Broadcasts live device connect/disconnect changes cleanly to UI widgets.
class AudioOutputService {
  AudioOutputService._();
  static final AudioOutputService instance = AudioOutputService._();

  static const MethodChannel _channel =
      MethodChannel('com.fannz.zunify/equalizer');
  static const MethodChannel _eventsChannel =
      MethodChannel('com.fannz.zunify/audio_output');

  final ValueNotifier<AudioOutputState> state =
      ValueNotifier<AudioOutputState>(const AudioOutputState());

  bool _initialized = false;

  void ensureInitialized() {
    if (_initialized) return;
    _initialized = true;
    _eventsChannel.setMethodCallHandler((call) async {
      if (call.method == 'onAudioDevicesChanged' && call.arguments is Map) {
        updateFromNativeMap(call.arguments as Map<dynamic, dynamic>);
      }
    });
    unawaited(refresh());
  }

  /// Called from any MethodChannel handler or refresh poll when devices change
  void updateFromNativeMap(Map<dynamic, dynamic> raw) {
    state.value = AudioOutputState.fromMap(raw);
  }

  Future<AudioOutputState> refresh() async {
    try {
      final res = await _channel.invokeMethod<dynamic>('getAudioOutputState');
      if (res is Map) {
        final next = AudioOutputState.fromMap(res);
        state.value = next;
        return next;
      }
    } catch (_) {}
    return state.value;
  }

  Future<void> setMediaVolume(double volumeRatio) async {
    final clamped = volumeRatio.clamp(0.0, 1.0);
    // Optimistically update slider for zero-lag tactile response
    final prev = state.value;
    state.value = AudioOutputState(
      devices: prev.devices,
      activeDeviceId: prev.activeDeviceId,
      activeDeviceName: prev.activeDeviceName,
      activeCategory: prev.activeCategory,
      volume: clamped,
      currentVolume: (clamped * prev.maxVolume).round(),
      maxVolume: prev.maxVolume,
    );
    try {
      final res = await _channel.invokeMethod<dynamic>(
        'setMediaVolume',
        {'volume': clamped},
      );
      if (res is Map) {
        state.value = AudioOutputState.fromMap(res);
      }
    } catch (_) {}
  }

  /// Opens the best available native Android Media Output Switcher.
  /// Returns mode: 'system_switcher' | 'volume_panel' | 'bluetooth_settings' | 'none'.
  Future<String> openSystemOutputSwitcher() async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('openSystemOutputSwitcher');
      String mode = 'none';
      if (raw is Map) {
        final opened = raw['opened'] == true;
        mode = opened ? (raw['mode'] ?? 'system_switcher').toString() : 'none';
      } else if (raw == true) {
        mode = 'system_switcher';
      }
      // Refresh after brief delays so active route updates once user picks device
      Future.delayed(const Duration(milliseconds: 900), () {
        unawaited(refresh());
      });
      Future.delayed(const Duration(milliseconds: 2200), () {
        unawaited(refresh());
      });
      return mode;
    } catch (_) {
      return 'none';
    }
  }

  Future<bool> openSoundSettings() async {
    try {
      final ok = await _channel.invokeMethod<bool>('openSoundSettings');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openBluetoothSettings() async {
    try {
      final ok = await _channel.invokeMethod<bool>('openBluetoothSettings');
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}
