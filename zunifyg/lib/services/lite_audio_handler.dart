import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Ultra-stable MediaSession, Game Mix AudioFocus & Notification Handler for ZunifyG.
/// - Mode Game (default ON): does not steal exclusive Android audio focus and ignores
///   game / in-game voice-chat focus loss so music keeps playing seamlessly alongside games.
/// - Still auto-pauses when TWS/headset is disconnected (becomingNoisy).
/// - Uses lean ExoPlayer AndroidLoadControl buffer settings for low-RAM devices.
class LiteAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer player = AudioPlayer(
    handleInterruptions: false,
    androidApplyAudioAttributes: true,
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 12),
        maxBufferDuration: Duration(seconds: 25),
        bufferForPlaybackDuration: Duration(milliseconds: 1200),
        bufferForPlaybackAfterRebufferDuration: Duration(milliseconds: 2500),
      ),
    ),
  );

  AsyncCallback? onPlayCallback;
  AsyncCallback? onPauseCallback;
  AsyncCallback? onNextCallback;
  AsyncCallback? onPreviousCallback;
  Future<void> Function(Duration position)? onSeekCallback;

  AudioSession? _session;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration?>? _durationSub;

  bool _gameMixMode = true;
  bool _sessionReady = false;
  Future<void>? _sessionInitFuture;
  bool _isDucked = false;
  double _userVolume = 1.0;

  LiteAudioHandler() {
    _playbackEventSub = player.playbackEventStream.listen(_broadcast);
    _playerStateSub = player.playerStateStream.listen((state) {
      _broadcast(player.playbackEvent);
      if (state.playing) {
        unawaited(_syncSessionFocusForPlayback());
      }
    });
    _durationSub = player.durationStream.listen((dur) {
      final cur = mediaItem.value;
      if (cur != null && dur != null && dur > Duration.zero) {
        mediaItem.add(cur.copyWith(duration: dur));
      }
    });
    unawaited(_initAudioSession());
  }

  Future<void> _initAudioSession() {
    if (_sessionReady) return Future<void>.value();
    return _sessionInitFuture ??= _doInitAudioSession();
  }

  Future<void> _doInitAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _session = session;
      _sessionReady = true;

      // Always pause cleanly when TWS / wired headset disconnects
      _noisySub = session.becomingNoisyEventStream.listen((_) {
        if (player.playing) {
          if (onPauseCallback != null) {
            unawaited(onPauseCallback!());
          } else {
            unawaited(player.pause());
          }
        }
      });

      // Respect interruptions only when Game Mix Mode is OFF
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (_gameMixMode) return;
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              _isDucked = true;
              unawaited(player.setVolume((_userVolume * 0.30).clamp(0.05, 1.0)));
              break;
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              if (player.playing) {
                if (onPauseCallback != null) {
                  unawaited(onPauseCallback!());
                } else {
                  unawaited(player.pause());
                }
              }
              break;
          }
        } else {
          if (event.type == AudioInterruptionType.duck && _isDucked) {
            _isDucked = false;
            unawaited(player.setVolume(_userVolume));
          }
        }
      });

      await _syncSessionFocusForPlayback();
    } catch (_) {
      _sessionInitFuture = null;
      // Ignore AudioSession init failures on heavily modified ROMs
    }
  }

  Future<void> _syncSessionFocusForPlayback() async {
    final session = _session;
    if (session == null) return;
    try {
      if (_gameMixMode) {
        if (_isDucked) {
          _isDucked = false;
          await player.setVolume(_userVolume);
        }
        await session.setActive(false);
      } else if (player.playing) {
        await session.setActive(true);
      }
    } catch (_) {}
  }

  Future<void> setGameMixMode(bool enabled) async {
    _gameMixMode = enabled;
    if (!_sessionReady) {
      await _initAudioSession();
    }
    await _syncSessionFocusForPlayback();
  }

  Future<void> setUserVolume(double volume) async {
    _userVolume = volume.clamp(0.0, 1.0);
    if (!_isDucked || _gameMixMode) {
      try {
        await player.setVolume(_userVolume);
      } catch (_) {}
    }
  }

  void updateTrack(MediaItem item) {
    mediaItem.add(item);
    _broadcast(player.playbackEvent);
  }

  void _broadcast(PlaybackEvent event) {
    final playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.skipToPrevious,
          MediaAction.skipToNext,
          MediaAction.playPause,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[player.processingState]!,
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: event.currentIndex ?? 0,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (onPlayCallback != null) {
      await onPlayCallback!();
    } else {
      await _syncSessionFocusForPlayback();
      await player.play();
    }
  }

  @override
  Future<void> pause() async {
    if (onPauseCallback != null) {
      await onPauseCallback!();
    } else {
      await player.pause();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    if (onSeekCallback != null) {
      await onSeekCallback!(position);
    } else {
      await player.seek(position);
    }
  }

  @override
  Future<void> skipToNext() async {
    if (onNextCallback != null) await onNextCallback!();
  }

  @override
  Future<void> skipToPrevious() async {
    if (onPreviousCallback != null) await onPreviousCallback!();
  }

  @override
  Future<void> stop() async {
    await player.stop();
    try {
      await _session?.setActive(false);
    } catch (_) {}
    return super.stop();
  }

  Future<void> disposeHandler() async {
    await _interruptionSub?.cancel();
    await _noisySub?.cancel();
    await _playbackEventSub?.cancel();
    await _playerStateSub?.cancel();
    await _durationSub?.cancel();
    await player.dispose();
  }
}
