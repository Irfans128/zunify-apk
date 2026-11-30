import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Zunify v3.0 Dual-Deck MediaSession & Notification Handler
/// - Runs two synchronized `AudioPlayer` decks (`deckA` & `deckB`) to enable
///   true zero-glitch overlapping DJ Automix Crossfade (incoming song plays on
///   top of outgoing outro, then seamlessly swaps active deck without reloading).
/// - Guarantees Android 12–15 Media Notification always renders crisp controls,
///   interactive seekbar, and Bluetooth/TWS hardware button support.
class ZunifyAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer deckA = AudioPlayer();
  final AudioPlayer deckB = AudioPlayer();
  bool _useDeckB = false;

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
    await deckA.stop();
    await deckB.stop();
    return super.stop();
  }
}
