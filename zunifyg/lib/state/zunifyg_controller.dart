import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lite_song.dart';
import '../services/lite_audio_handler.dart';
import '../services/lite_download_service.dart';
import '../services/lite_ytm_service.dart';

/// Ultra-lean State Controller for ZunifyG.
/// - Mode Game (Mix Audio / Anti-Pause, default ON) + Independent Music Volume
/// - Offline-first atomic playback + Auto-retry / safe auto-skip recovery
/// - Scoped ValueNotifiers for download progress & volume to prevent mass UI rebuilds
class ZunifyGController extends ChangeNotifier {
  static const _kPrefQuality = 'zg_quality_tier';
  static const _kPrefRepeat = 'zg_repeat_mode';
  static const _kPrefAutoRadio = 'zg_auto_radio';
  static const _kPrefGameMix = 'zg_game_mix_mode';
  static const _kPrefVolume = 'zg_music_volume';
  static const _kPrefPlaylists = 'zg_playlists_v1';
  static const _kPrefDownloads = 'zg_downloads_v1';
  static const _kPrefHistory = 'zg_search_history_v1';
  static const _kPrefLastSong = 'zg_last_song_v1';
  static const _kPrefLastPosMs = 'zg_last_pos_ms';

  static const MethodChannel _sysChannel =
      MethodChannel('com.fannz.zunifyg/system');

  final LiteAudioHandler? _handler;
  late final AudioPlayer _player;
  final LiteYtmService ytm;
  final LiteDownloadService _downloader;

  List<LiteSong> _queue = [];
  int _currentIndex = -1;
  bool _isLoading = false;
  bool _isFetchingRadio = false;
  int _playToken = 0;
  int _consecutiveErrors = 0;

  // Spotify-style taste signals
  final List<String> _recentHistoryIds = [];
  final Map<String, int> _artistSkipPenalty = {};
  final Random _rng = Random();

  // Settings
  String _qualityTier = 'low';
  int _repeatMode = 0; // 0 = Off, 1 = Repeat All, 2 = Repeat One
  bool _autoRadioEnabled = true;
  bool _gameMixMode = true; // Default ON for gaming anti-pause
  double _musicVolume = 1.0;
  int _activeBitrateKbps = 64;

  // Playlists, Downloads & Search History
  List<LitePlaylist> _playlists = [];
  List<LiteSong> _downloadedSongs = [];
  final Map<String, double> _downloadProgress = {};
  final Set<String> _userCancelledDownloads = {};
  List<String> _searchHistory = [];

  // Scoped notifiers so fast updates never rebuild the whole widget tree
  final ValueNotifier<Map<String, double>> downloadProgressNotifier =
      ValueNotifier<Map<String, double>>(const {});
  final ValueNotifier<double> musicVolumeNotifier = ValueNotifier<double>(1.0);
  final ValueNotifier<String?> errorMessageNotifier =
      ValueNotifier<String?>(null);

  // Resume state & subscriptions
  Duration _savedResumePos = Duration.zero;
  bool _needsInitialLoadForResume = false;
  Timer? _posSaveTimer;
  StreamSubscription<PlayerState>? _playerStateSub;
  bool _lastReportedPlaying = false;
  ProcessingState _lastReportedProcessing = ProcessingState.idle;

  ZunifyGController({
    LiteAudioHandler? handler,
    required this.ytm,
    required LiteDownloadService downloader,
  })  : _handler = handler,
        _downloader = downloader {
    _player = _handler?.player ??
        AudioPlayer(
          handleInterruptions: false,
          androidApplyAudioAttributes: true,
        );
    _handler?.onPlayCallback = _handleRemotePlay;
    _handler?.onPauseCallback = _handleRemotePause;
    _handler?.onNextCallback = playNext;
    _handler?.onPreviousCallback = playPrevious;
    _handler?.onSeekCallback = seek;
    _bindListeners();
  }

  // Getters
  AudioPlayer get player => _player;
  List<LiteSong> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  LiteSong? get currentSong =>
      (_currentIndex >= 0 && _currentIndex < _queue.length)
          ? _queue[_currentIndex]
          : null;
  bool get isPlaying => _player.playing;
  bool get isLoading => _isLoading;
  bool get isFetchingRadio => _isFetchingRadio;
  String get qualityTier => _qualityTier;
  int get repeatMode => _repeatMode;
  bool get autoRadioEnabled => _autoRadioEnabled;
  bool get gameMixMode => _gameMixMode;
  double get musicVolume => _musicVolume;
  int get activeBitrateKbps => _activeBitrateKbps;
  List<LitePlaylist> get playlists => List.unmodifiable(_playlists);
  List<LiteSong> get downloadedSongs => List.unmodifiable(_downloadedSongs);
  List<String> get searchHistory => List.unmodifiable(_searchHistory);

  bool isDownloaded(String videoId) =>
      _downloadedSongs.any((s) => s.videoId == videoId);

  double? downloadProgressFor(String videoId) => _downloadProgress[videoId];

  LiteSong? _findDownloaded(String videoId) {
    for (final s in _downloadedSongs) {
      if (s.videoId == videoId) return s;
    }
    return null;
  }

  bool get isPendingResume => _needsInitialLoadForResume;
  Duration get position =>
      _needsInitialLoadForResume ? _savedResumePos : _player.position;
  Duration get duration =>
      _player.duration ??
      Duration(seconds: currentSong?.durationSeconds ?? 180);

  String get qualityShortLabel {
    switch (_qualityTier) {
      case 'low':
        return '64k';
      case 'standard':
        return '128k';
      default:
        return '160k';
    }
  }

  String get qualityLabelFull {
    switch (_qualityTier) {
      case 'low':
        return 'Hemat (64k)';
      case 'standard':
        return 'Normal (128k)';
      default:
        return 'Tinggi (160k)';
    }
  }

  String get repeatLabel {
    switch (_repeatMode) {
      case 1:
        return 'Ulang Semua';
      case 2:
        return 'Ulang 1 Lagu';
      default:
        return 'Ulang Mati';
    }
  }

  void clearErrorMessage() {
    if (errorMessageNotifier.value != null) {
      errorMessageNotifier.value = null;
    }
  }

  void _emitError(String msg) {
    errorMessageNotifier.value = null;
    errorMessageNotifier.value = msg;
  }

  void _bindListeners() {
    _playerStateSub = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _onTrackCompleted();
      }
      if (state.playing != _lastReportedPlaying ||
          state.processingState != _lastReportedProcessing) {
        _lastReportedPlaying = state.playing;
        _lastReportedProcessing = state.processingState;
        notifyListeners();
      }
    });

    _posSaveTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_player.playing && currentSong != null) {
        unawaited(_persistLastPlayback());
      }
    });
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _qualityTier = prefs.getString(_kPrefQuality) ?? 'low';
    _repeatMode = prefs.getInt(_kPrefRepeat) ?? 0;
    _autoRadioEnabled = prefs.getBool(_kPrefAutoRadio) ?? true;
    _gameMixMode = prefs.getBool(_kPrefGameMix) ?? true;
    _musicVolume = (prefs.getDouble(_kPrefVolume) ?? 1.0).clamp(0.0, 1.0);
    musicVolumeNotifier.value = _musicVolume;

    // Apply Game Mix & independent music volume immediately
    await _handler?.setGameMixMode(_gameMixMode);
    if (_handler != null) {
      await _handler!.setUserVolume(_musicVolume);
    } else {
      try {
        await _player.setVolume(_musicVolume);
      } catch (_) {}
    }

    // Clean any interrupted `.part` downloads left over from previous session
    unawaited(_downloader.cleanOrphanPartFiles());

    // Load Playlists
    final rawPl = prefs.getString(_kPrefPlaylists);
    if (rawPl != null && rawPl.isNotEmpty) {
      try {
        final list = jsonDecode(rawPl) as List<dynamic>;
        _playlists = list
            .whereType<Map>()
            .map((e) => LitePlaylist.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }

    // Load Downloaded Songs & verify files exist and are non-corrupt
    final rawDl = prefs.getString(_kPrefDownloads);
    if (rawDl != null && rawDl.isNotEmpty) {
      try {
        final list = jsonDecode(rawDl) as List<dynamic>;
        final verified = <LiteSong>[];
        bool pruned = false;
        for (final item in list.whereType<Map>()) {
          final song = LiteSong.fromJson(Map<String, dynamic>.from(item));
          if (song.localPath != null) {
            final f = File(song.localPath!);
            if (await f.exists() && await f.length() >= 4096) {
              verified.add(song.copyWith(isDownloaded: true));
              continue;
            }
          }
          pruned = true;
        }
        _downloadedSongs = verified;
        if (pruned) unawaited(_saveDownloads());
      } catch (_) {}
    }

    _searchHistory = prefs.getStringList(_kPrefHistory) ?? [];

    // Restore last played song & seed MediaSession metadata so TWS/notif Play works
    final rawLast = prefs.getString(_kPrefLastSong);
    final posMs = prefs.getInt(_kPrefLastPosMs) ?? 0;
    if (rawLast != null && rawLast.isNotEmpty) {
      try {
        final lastSong = LiteSong.fromJson(
          Map<String, dynamic>.from(jsonDecode(rawLast) as Map),
        );
        if (lastSong.videoId.isNotEmpty) {
          final resolvedLast = _findDownloaded(lastSong.videoId) ?? lastSong;
          _queue = [resolvedLast];
          _currentIndex = 0;
          _savedResumePos = Duration(milliseconds: posMs);
          _needsInitialLoadForResume = true;
          _handler?.updateTrack(
            MediaItem(
              id: resolvedLast.videoId,
              title: resolvedLast.title,
              artist: resolvedLast.artist,
              duration: resolvedLast.duration,
              artUri: resolvedLast.thumbnailUrl.isNotEmpty
                  ? Uri.tryParse(resolvedLast.thumbnailUrl)
                  : null,
            ),
          );
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Called when app moves to background (e.g., user switches into a game).
  void onAppBackgrounded() {
    ytm.clearSearchCache();
    if (_player.playing && currentSong != null) {
      unawaited(_persistLastPlayback());
    }
  }

  Future<void> requestNotificationPermissionIfNeeded() async {
    try {
      await _sysChannel.invokeMethod('requestNotifPermission');
    } catch (_) {}
  }

  Future<void> _persistLastPlayback() async {
    final s = currentSong;
    if (s == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefLastSong, jsonEncode(s.toJson()));
      await prefs.setInt(_kPrefLastPosMs, _player.position.inMilliseconds);
    } catch (_) {}
  }

  void _recordTasteHistory(LiteSong song) {
    _recentHistoryIds.remove(song.videoId);
    _recentHistoryIds.add(song.videoId);
    if (_recentHistoryIds.length > 40) {
      _recentHistoryIds.removeAt(0);
    }
  }

  // ---------------------------------------------------------------------------
  // 1. Gaming Audio Controls (Anti-Pause Mix + Independent Music Volume)
  // ---------------------------------------------------------------------------
  Future<void> toggleGameMixMode() async {
    _gameMixMode = !_gameMixMode;
    notifyListeners();
    await _handler?.setGameMixMode(_gameMixMode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPrefGameMix, _gameMixMode);
  }

  Future<void> setMusicVolume(double volume, {bool persist = false}) async {
    final clamped = volume.clamp(0.0, 1.0);
    _musicVolume = clamped;
    musicVolumeNotifier.value = clamped;
    if (_handler != null) {
      await _handler!.setUserVolume(clamped);
    } else {
      try {
        await _player.setVolume(clamped);
      } catch (_) {}
    }
    if (persist) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kPrefVolume, clamped);
    }
  }

  // ---------------------------------------------------------------------------
  // 2. Playback Controls (Offline-first + Auto-Retry + Safe Auto-Skip)
  // ---------------------------------------------------------------------------
  Future<void> _handleRemotePlay() async {
    if (currentSong == null) return;
    if (_needsInitialLoadForResume) {
      await togglePlayPause();
      return;
    }
    if (!_player.playing) {
      await _player.play();
    }
  }

  Future<void> _handleRemotePause() async {
    if (_player.playing) {
      await _player.pause();
      unawaited(_persistLastPlayback());
    }
  }

  Future<void> playSong(
    LiteSong song, {
    List<LiteSong>? queueList,
    bool triggerAlgorithm = true,
  }) async {
    _needsInitialLoadForResume = false;
    _savedResumePos = Duration.zero;
    _consecutiveErrors = 0;
    unawaited(requestNotificationPermissionIfNeeded());

    if (queueList != null && queueList.isNotEmpty) {
      _queue = List<LiteSong>.from(queueList);
      final idx = _queue.indexWhere((e) => e.videoId == song.videoId);
      if (idx >= 0) {
        _currentIndex = idx;
      } else {
        _queue.insert(0, song);
        _currentIndex = 0;
      }
    } else {
      _queue = [song];
      _currentIndex = 0;
    }

    await _loadAndPlayAt(_currentIndex);

    if (triggerAlgorithm &&
        _autoRadioEnabled &&
        _queue.length - _currentIndex <= 3) {
      unawaited(_appendSpotifyRadioRecommendations(song));
    }
  }

  Future<void> playAtIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _needsInitialLoadForResume = false;
    _savedResumePos = Duration.zero;
    _consecutiveErrors = 0;
    _currentIndex = index;
    await _loadAndPlayAt(index);

    final cur = currentSong;
    if (cur != null &&
        _autoRadioEnabled &&
        _queue.length - _currentIndex <= 3) {
      unawaited(_appendSpotifyRadioRecommendations(cur));
    }
  }

  Future<bool> _tryPlayStream(
    LiteAudioStream stream, {
    Duration? startPosition,
  }) async {
    try {
      await _player.setAudioSource(
        AudioSource.uri(stream.url, headers: stream.headers),
        initialPosition: startPosition,
      );
      return true;
    } catch (_) {
      if (stream.hlsUrl != null) {
        try {
          await _player.setAudioSource(
            AudioSource.uri(stream.hlsUrl!, headers: stream.headers),
            initialPosition: startPosition,
          );
          return true;
        } catch (_) {}
      }
      return false;
    }
  }

  Future<void> _loadAndPlayAt(
    int index, {
    Duration? startPosition,
    bool allowAutoSkip = false,
    bool autoPlay = true,
  }) async {
    if (index < 0 || index >= _queue.length) return;
    _needsInitialLoadForResume = false;
    _savedResumePos = Duration.zero;
    final rawSong = _queue[index];
    final dlMatch = _findDownloaded(rawSong.videoId);
    final song = dlMatch ?? rawSong;
    final token = ++_playToken;

    _isLoading = true;
    notifyListeners();
    _recordTasteHistory(song);

    _handler?.updateTrack(
      MediaItem(
        id: song.videoId,
        title: song.title,
        artist: song.artist,
        duration: song.duration,
        artUri: song.thumbnailUrl.isNotEmpty
            ? Uri.tryParse(song.thumbnailUrl)
            : null,
      ),
    );

    try {
      // 1) Offline playback first (0 KB internet, 0 ping impact)
      if (song.localPath != null) {
        final localFile = File(song.localPath!);
        if (await localFile.exists() && await localFile.length() >= 4096) {
          if (token != _playToken) return;
          await _player.setAudioSource(
            AudioSource.file(song.localPath!),
            initialPosition: startPosition,
          );
          if (token != _playToken) return;
          _consecutiveErrors = 0;
          _isLoading = false;
          notifyListeners();
          if (autoPlay) unawaited(_player.play());
          unawaited(_persistLastPlayback());
          return;
        }
      }

      // 2) Online stream resolution with 1x force-refresh retry on failure
      LiteAudioStream? stream = await ytm.resolveStream(
        song.videoId,
        qualityTier: _qualityTier,
      );
      if (token != _playToken) return;

      bool loaded = false;
      if (stream != null) {
        _activeBitrateKbps = stream.bitrateKbps;
        loaded = await _tryPlayStream(stream, startPosition: startPosition);
      }

      if (!loaded && token == _playToken) {
        ytm.invalidateStream(song.videoId);
        stream = await ytm.resolveStream(
          song.videoId,
          qualityTier: _qualityTier,
          forceRefresh: true,
        );
        if (token != _playToken) return;
        if (stream != null) {
          _activeBitrateKbps = stream.bitrateKbps;
          loaded = await _tryPlayStream(stream, startPosition: startPosition);
        }
      }

      if (token != _playToken) return;

      if (!loaded) {
        _isLoading = false;
        _consecutiveErrors++;
        notifyListeners();
        if (allowAutoSkip &&
            _consecutiveErrors < 3 &&
            _currentIndex + 1 < _queue.length) {
          _currentIndex++;
          unawaited(_loadAndPlayAt(_currentIndex, allowAutoSkip: true));
        } else {
          _emitError('Gagal memutar "${song.title}". Cek koneksi internet.');
        }
        return;
      }

      _consecutiveErrors = 0;
      _isLoading = false;
      notifyListeners();
      if (autoPlay) unawaited(_player.play());
      unawaited(_persistLastPlayback());

      if (_currentIndex + 1 < _queue.length) {
        final nextSong = _queue[_currentIndex + 1];
        if (!isDownloaded(nextSong.videoId)) {
          unawaited(ytm.prefetch(nextSong.videoId, qualityTier: _qualityTier));
        }
      }
    } catch (_) {
      if (token == _playToken) {
        _isLoading = false;
        _consecutiveErrors++;
        notifyListeners();
        if (allowAutoSkip &&
            _consecutiveErrors < 3 &&
            _currentIndex + 1 < _queue.length) {
          _currentIndex++;
          unawaited(_loadAndPlayAt(_currentIndex, allowAutoSkip: true));
        } else {
          _emitError('Gagal memutar "${song.title}". Cek koneksi internet.');
        }
      }
    }
  }

  Future<void> togglePlayPause() async {
    if (currentSong == null) return;
    if (_needsInitialLoadForResume) {
      _needsInitialLoadForResume = false;
      final resumeAt = _savedResumePos;
      await _loadAndPlayAt(_currentIndex, startPosition: resumeAt);
      if (_autoRadioEnabled && _queue.length <= 2 && currentSong != null) {
        unawaited(_appendSpotifyRadioRecommendations(currentSong!));
      }
      return;
    }
    if (_player.playing) {
      await _player.pause();
      unawaited(_persistLastPlayback());
    } else {
      await _player.play();
    }
    notifyListeners();
  }

  Future<void> seek(Duration pos) async {
    if (_needsInitialLoadForResume) {
      _savedResumePos = pos;
      notifyListeners();
      return;
    }
    await _player.seek(pos);
  }

  Future<void> playNext({bool userInitiated = true}) async {
    if (_queue.isEmpty) return;
    if (userInitiated) _consecutiveErrors = 0;

    // Spotify-style skip penalty: skipping within first 25s lowers artist weight
    if (userInitiated && currentSong != null && _player.position.inSeconds < 25) {
      final artKey = currentSong!.artist.toLowerCase();
      _artistSkipPenalty[artKey] = (_artistSkipPenalty[artKey] ?? 0) + 1;
    }

    if (_repeatMode == 2 && !userInitiated) {
      await _player.seek(Duration.zero);
      await _player.play();
      return;
    }

    if (_currentIndex + 1 < _queue.length) {
      _currentIndex++;
      await _loadAndPlayAt(_currentIndex, allowAutoSkip: !userInitiated);
      final cur = currentSong;
      if (cur != null &&
          _autoRadioEnabled &&
          _queue.length - _currentIndex <= 3) {
        unawaited(_appendSpotifyRadioRecommendations(cur));
      }
    } else if (_repeatMode == 1) {
      _currentIndex = 0;
      await _loadAndPlayAt(0, allowAutoSkip: !userInitiated);
    } else if (_autoRadioEnabled && currentSong != null) {
      await _appendSpotifyRadioRecommendations(currentSong!);
      if (_currentIndex + 1 < _queue.length) {
        _currentIndex++;
        await _loadAndPlayAt(_currentIndex, allowAutoSkip: !userInitiated);
      }
    }
  }

  Future<void> playPrevious() async {
    if (_queue.isEmpty) return;
    _consecutiveErrors = 0;
    if (position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    if (_currentIndex > 0) {
      _currentIndex--;
      await _loadAndPlayAt(_currentIndex);
    } else if (_repeatMode == 1) {
      _currentIndex = _queue.length - 1;
      await _loadAndPlayAt(_currentIndex);
    } else {
      await _player.seek(Duration.zero);
    }
  }

  void _onTrackCompleted() {
    if (_repeatMode == 2) {
      unawaited(_player.seek(Duration.zero).then((_) => _player.play()));
      return;
    }
    unawaited(playNext(userInitiated: false));
  }

  // ---------------------------------------------------------------------------
  // 3. Spotify-Style Radio Algorithm (Taste-Aware Scoring + Artist Diversity)
  // ---------------------------------------------------------------------------
  Future<void> _appendSpotifyRadioRecommendations(LiteSong seed) async {
    if (_isFetchingRadio) return;
    _isFetchingRadio = true;
    notifyListeners();
    try {
      final exclude = <String>{
        ..._queue.map((e) => e.videoId),
        ..._recentHistoryIds,
      };
      final rawRecs = await ytm.getRadioRecommendations(
        seed,
        excludeIds: exclude,
        tunerMode: 'AUTOMIX_SETTING_NORMAL',
      );
      if (rawRecs.isEmpty) return;

      final scored = List<LiteSong>.from(rawRecs);
      scored.sort((a, b) {
        final penA = _artistSkipPenalty[a.artist.toLowerCase()] ?? 0;
        final penB = _artistSkipPenalty[b.artist.toLowerCase()] ?? 0;
        if (penA != penB) return penA.compareTo(penB);
        return _rng.nextInt(3) - 1;
      });

      final ordered = <LiteSong>[];
      final deferred = <LiteSong>[];
      String lastArtist = currentSong?.artist.toLowerCase() ?? '';
      for (final item in scored) {
        final art = item.artist.toLowerCase();
        if (art == lastArtist) {
          deferred.add(item);
        } else {
          ordered.add(item);
          lastArtist = art;
        }
      }
      ordered.addAll(deferred);

      _queue.addAll(ordered.take(24));
      if (_queue.length > 48 && _currentIndex > 12) {
        final drop = _currentIndex - 8;
        _queue.removeRange(0, drop);
        _currentIndex -= drop;
      }

      if (_currentIndex + 1 < _queue.length) {
        final next = _queue[_currentIndex + 1];
        if (!isDownloaded(next.videoId)) {
          unawaited(ytm.prefetch(next.videoId, qualityTier: _qualityTier));
        }
      }
    } finally {
      _isFetchingRadio = false;
      notifyListeners();
    }
  }

  Future<void> toggleAutoRadio() async {
    _autoRadioEnabled = !_autoRadioEnabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPrefAutoRadio, _autoRadioEnabled);

    if (_autoRadioEnabled &&
        currentSong != null &&
        _queue.length - _currentIndex <= 2) {
      unawaited(_appendSpotifyRadioRecommendations(currentSong!));
    }
  }

  // ---------------------------------------------------------------------------
  // 4. Repeat & Quality Controls
  // ---------------------------------------------------------------------------
  Future<void> cycleRepeatMode() async {
    _repeatMode = (_repeatMode + 1) % 3;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kPrefRepeat, _repeatMode);
  }

  Future<void> setQualityTier(String tier) async {
    if (tier != 'low' && tier != 'standard' && tier != 'high') return;
    if (_qualityTier == tier) return;
    _qualityTier = tier;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefQuality, tier);

    if (currentSong != null &&
        !_needsInitialLoadForResume &&
        !isDownloaded(currentSong!.videoId)) {
      final pos = _player.position;
      final wasPlaying = _player.playing;
      await _loadAndPlayAt(
        _currentIndex,
        startPosition: pos,
        autoPlay: wasPlaying,
      );
    }
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length || index == _currentIndex) return;
    _queue.removeAt(index);
    if (index < _currentIndex) _currentIndex--;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 5. Private Atomic Offline Song Downloader
  // ---------------------------------------------------------------------------
  void _publishDownloadProgress() {
    downloadProgressNotifier.value = Map<String, double>.unmodifiable(
      Map<String, double>.from(_downloadProgress),
    );
  }

  Future<void> _saveDownloads() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kPrefDownloads,
      jsonEncode(_downloadedSongs.map((e) => e.toJson()).toList()),
    );
  }

  Future<bool> downloadSong(LiteSong song) async {
    if (isDownloaded(song.videoId) ||
        _downloadProgress.containsKey(song.videoId)) {
      return true;
    }
    _userCancelledDownloads.remove(song.videoId);
    _downloadProgress[song.videoId] = 0.02;
    _publishDownloadProgress();

    final saved = await _downloader.downloadSong(
      song,
      qualityTier: _qualityTier,
      onProgress: (p) {
        if (!_downloadProgress.containsKey(song.videoId)) return;
        _downloadProgress[song.videoId] = p;
        _publishDownloadProgress();
      },
    );

    _downloadProgress.remove(song.videoId);
    _publishDownloadProgress();

    if (_userCancelledDownloads.remove(song.videoId)) {
      return false;
    }

    if (saved != null) {
      _downloadedSongs.removeWhere((s) => s.videoId == saved.videoId);
      _downloadedSongs.insert(0, saved);
      notifyListeners();
      await _saveDownloads();
      return true;
    }
    _emitError('Download "${song.title}" gagal. Coba lagi.');
    return false;
  }

  void cancelDownload(String videoId) {
    if (!_downloadProgress.containsKey(videoId)) return;
    _userCancelledDownloads.add(videoId);
    _downloader.cancelDownload(videoId);
    _downloadProgress.remove(videoId);
    _publishDownloadProgress();
  }

  Future<void> deleteDownload(String videoId) async {
    _downloadedSongs.removeWhere((s) => s.videoId == videoId);
    for (int i = 0; i < _queue.length; i++) {
      if (_queue[i].videoId == videoId && _queue[i].localPath != null) {
        _queue[i] = _queue[i].copyWith(clearLocalPath: true, isDownloaded: false);
      }
    }
    notifyListeners();
    await _downloader.deleteSong(videoId);
    await _saveDownloads();
  }

  // ---------------------------------------------------------------------------
  // 6. Local Playlists
  // ---------------------------------------------------------------------------
  Future<void> _savePlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kPrefPlaylists,
      jsonEncode(_playlists.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> createPlaylist(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final pl = LitePlaylist(
      id: 'pl_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      songs: const [],
    );
    _playlists.insert(0, pl);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> deletePlaylist(String playlistId) async {
    _playlists.removeWhere((p) => p.id == playlistId);
    notifyListeners();
    await _savePlaylists();
  }

  Future<bool> addSongToPlaylist(String playlistId, LiteSong song) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return false;
    final pl = _playlists[idx];
    if (pl.songs.any((s) => s.videoId == song.videoId)) return false;
    _playlists[idx] = pl.copyWith(songs: [...pl.songs, song]);
    notifyListeners();
    await _savePlaylists();
    return true;
  }

  Future<void> removeSongFromPlaylist(String playlistId, String videoId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final pl = _playlists[idx];
    _playlists[idx] = pl.copyWith(
      songs: pl.songs.where((s) => s.videoId != videoId).toList(),
    );
    notifyListeners();
    await _savePlaylists();
  }

  // ---------------------------------------------------------------------------
  // 7. Search History
  // ---------------------------------------------------------------------------
  Future<void> addSearchHistory(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    _searchHistory.removeWhere((e) => e.toLowerCase() == q.toLowerCase());
    _searchHistory.insert(0, q);
    if (_searchHistory.length > 8) {
      _searchHistory = _searchHistory.take(8).toList();
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kPrefHistory, _searchHistory);
  }

  Future<void> removeSearchHistory(String query) async {
    _searchHistory.removeWhere((e) => e.toLowerCase() == query.toLowerCase());
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kPrefHistory, _searchHistory);
  }

  Future<void> clearSearchHistory() async {
    _searchHistory.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPrefHistory);
  }

  @override
  void dispose() {
    _posSaveTimer?.cancel();
    _playerStateSub?.cancel();
    downloadProgressNotifier.dispose();
    musicVolumeNotifier.dispose();
    errorMessageNotifier.dispose();
    ytm.dispose();
    _downloader.dispose();
    super.dispose();
  }
}
