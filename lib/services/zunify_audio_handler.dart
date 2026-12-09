import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Zunify v3.0 Dual-Deck MediaSession & Centralized AudioFocus Handler
/// - Runs two synchronized `AudioPlayer` decks (`deckA` & `deckB`) with
///   `handleAudioSessionActivation: false` and `handleInterruptions: false`
///   so `outgoingDeck.stop()` NEVER abandons Android AudioFocus in the
///   background while `incomingDeck` is playing!
/// - Manages a single unified `AudioSession` (`AudioSessionConfiguration.music`)
///   so background playback, lockscreen controls, TWS/headset unplugging, and
///   transient interruptions (WhatsApp voice note / Maps) never silence audio.
class ZunifyAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer deckA = AudioPlayer(
    handleInterruptions: false,
    handleAudioSessionActivation: false,
  );
  final AudioPlayer deckB = AudioPlayer(
    handleInterruptions: false,
    handleAudioSessionActivation: false,
  );
  bool _useDeckB = false;

  AudioSession? _audioSession;
  bool _sessionConfigured = false;
  bool _resumeAfterTransientInterruption = false;

  AudioPlayer get player => _useDeckB ? deckB : deckA;
  AudioPlayer get standbyPlayer => _useDeckB ? deckA : deckB;
  bool get isUsingDeckB => _useDeckB;

  AsyncCallback? onPlayCallback;
  AsyncCallback? onPauseCallback;
  AsyncCallback? onSkipToNextCallback;
  AsyncCallback? onSkipToPreviousCallback;

  ZunifyAudioHandler() {
    _bindDeckListeners(deckA);
    _bindDeckListeners(deckB);
    unawaited(_initAudioSession());
  }

  Future<void> _initAudioSession() async {
    if (_sessionConfigured) return;
    _sessionConfigured = true;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _audioSession = session;

      // Auto-pause cleanly when headphones/TWS disconnect
      session.becomingNoisyEventStream.listen((_) {
        if (player.playing) {
          unawaited(pause());
        }
      });

      // Unified interruption & ducking handler (zero dual-deck focus fight!)
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (player.playing) {
                unawaited(player.setVolume(0.28));
              }
              break;
            case AudioInterruptionType.pause:
              if (player.playing) {
                _resumeAfterTransientInterruption = true;
                unawaited(pause());
              }
              break;
            case AudioInterruptionType.unknown:
              _resumeAfterTransientInterruption = false;
              if (player.playing) {
                unawaited(pause());
              }
              break;
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (player.playing) {
                unawaited(player.setVolume(1.0));
              }
              break;
            case AudioInterruptionType.pause:
              if (_resumeAfterTransientInterruption) {
                _resumeAfterTransientInterruption = false;
                unawaited(
                  ensureAudioSessionActive().then((ok) async {
                    if (!ok) return;
                    await player.setVolume(1.0);
                    await play();
                  }),
                );
              }
              break;
            case AudioInterruptionType.unknown:
              _resumeAfterTransientInterruption = false;
              break;
          }
        }
      });
    } catch (_) {}
  }

  /// Acquires/re-confirms Android AudioFocus before starting or swapping playback.
  Future<bool> ensureAudioSessionActive() async {
    try {
      if (!_sessionConfigured) {
        await _initAudioSession();
      }
      final session = _audioSession ?? await AudioSession.instance;
      _audioSession = session;
      return await session.setActive(true);
    } catch (_) {
      return true;
    }
  }

  void _bindDeckListeners(AudioPlayer deck) {
    deck.playbackEventStream.listen((event) {
      if (identical(deck, player)) {
        _broadcastState(event);
      }
    });
    deck.playerStateStream.listen((_) {
      if (identical(deck, player)) {
        _broadcastState(deck.playbackEvent);
      }
    });
    deck.durationStream.listen((duration) {
      if (!identical(deck, player)) return;
      final current = mediaItem.value;
      if (current != null && duration != null && duration > Duration.zero) {
        mediaItem.add(current.copyWith(duration: duration));
      }
    });
  }

  /// Seamlessly promotes the pre-cued standby deck to the active primary deck
  void swapActiveDeck() {
    _useDeckB = !_useDeckB;
    unawaited(ensureAudioSessionActive());
    _broadcastState(player.playbackEvent);
  }

  void updateNowPlayingMediaItem(MediaItem item) {
    mediaItem.add(item);
    _broadcastState(player.playbackEvent);
  }

  void _broadcastState(PlaybackEvent event) {
    final active = player;
    final playing = active.playing;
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
        }[active.processingState]!,
        playing: playing,
        updatePosition: active.position,
        bufferedPosition: active.bufferedPosition,
        speed: active.speed,
        queueIndex: event.currentIndex ?? 0,
      ),
    );
  }

  @override
  Future<void> play() async {
    _resumeAfterTransientInterruption = false;
    await ensureAudioSessionActive();
    if (onPlayCallback != null) {
      await onPlayCallback!();
    } else {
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
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (onSkipToNextCallback != null) {
      await onSkipToNextCallback!();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (onSkipToPreviousCallback != null) {
      await onSkipToPreviousCallback!();
    }
  }

  @override
  Future<void> stop() async {
    _resumeAfterTransientInterruption = false;
    await deckA.stop();
    await deckB.stop();
    try {
      await _audioSession?.setActive(false);
    } catch (_) {}
    return super.stop();
  }
}
