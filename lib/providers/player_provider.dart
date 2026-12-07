import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lyric_model.dart';
import '../models/song_model.dart';
import '../models/weekly_rapot_model.dart';
import '../services/audio_cache_service.dart';
import '../services/download_service.dart';
import '../services/equalizer_service.dart';
import '../services/lyrics_translation_service.dart';
import '../services/rapot_service.dart';
import '../services/ytmusic_service.dart';
import '../services/zunify_audio_handler.dart';
import 'library_provider.dart';
import 'theme_provider.dart';

/// Where a track in the play queue came from (Spotify-style queue sections).
enum QueueSource {
  /// The playlist / album / list the user started playing from.
  context,

  /// Tracks the user explicitly added ("Tambahkan ke Antrean" / "Putar Berikutnya").
  user,

  /// Smart recommendations appended automatically when the context runs out.
  autoplay,
}

class PlayerProvider extends ChangeNotifier {
  final ZunifyAudioHandler? _audioHandler;
  late final AudioPlayer _deckA;
  late final AudioPlayer _deckB;
  bool _localUseDeckB = false;

  AudioPlayer get _audioPlayer => _audioHandler != null
      ? _audioHandler!.player
      : (_localUseDeckB ? _deckB : _deckA);

  AudioPlayer get _standbyPlayer => _audioHandler != null
      ? _audioHandler!.standbyPlayer
      : (_localUseDeckB ? _deckA : _deckB);

  void _swapActiveDeck() {
    if (_audioHandler != null) {
      _audioHandler!.swapActiveDeck();
    } else {
      _localUseDeckB = !_localUseDeckB;
    }
  }
  final YTMusicService _ytMusicService;
  final LyricsTranslationService _lyricsService;
  final DownloadService _downloadService;
  final EqualizerService _equalizerService;
  final RapotService _rapotService;
  final LibraryProvider _libraryProvider;
  final ThemeProvider _themeProvider;

  /// Optional live listening callback used by Zunify Music Pet to earn EXP & Music Notes (♪).
  void Function(int seconds, String? songTitle)? onListenSecondsRecorded;
  DateTime? _petLastTickAt;

  // ---------------------------------------------------------------------------
  // Spotify-style Queue State
  // Flat queue layout: [history..., current, user queue..., context..., autoplay...]
  // ---------------------------------------------------------------------------
  ZunifySong? _currentSong;
  List<ZunifySong> _queue = [];
  List<QueueSource> _sources = [];
  int _currentIndex = 0;
  String _contextName = '';
  List<ZunifySong> _originalContextOrder = [];
  List<ZunifySong> _originalAutoplayOrder = [];
  bool _isRadioSession = false;

  bool _autoplayEnabled = true;
  bool _isFetchingAutoplay = false;
  int _autoplayToken = 0;

  // Lightweight taste signals for the recommendation algorithm
  final List<String> _recentHistoryIds = [];
  final Map<String, int> _artistSkipPenalty = {};
  final Random _random = Random();

  bool _isLoadingTrack = false;
  bool _offlineModeEnabled = false;
  String _audioQualityTier = 'auto'; // 'auto', 'low', 'standard', 'high', 'lossless'
  bool _highQualityAudio = true;
  bool _autoQualityEnabled = true;
  String _detectedNetworkType = 'wifi';
  String _autoResolvedTier = 'high'; // Dynamic tier chosen by Auto: 'low' | 'standard' | 'high'
  String _networkQualityLabel = 'Wi-Fi';
  int _networkDownstreamKbps = 25000;
  DateTime? _lastNetCheckAt;
  Map<String, dynamic> _dspStatus = const {};

  // Feature #1: True Dual-Deck Overlapping Automix Crossfade (0 = Off, 3 / 4 / 6 / 8s)
  int _crossfadeSeconds = 4;
  bool _crossfadeTriggeredForCurrent = false;
  bool _isCrossfadingHandoff = false;
  bool _inCrossfadeOut = false;
  Timer? _fadeInTimer;

  // Dual-Deck Pre-Cue & Simultaneous DJ Overlap State
  bool _isPreCueingNext = false;
  bool _preCuedReady = false;
  String? _preCuedVideoId;
  ZunifySong? _preCuedSong;
  int? _preCuedQueueIndex;
  String? _preCuedFormatBadge;
  bool _isDualDeckOverlapping = false;
  Timer? _dualDeckOverlapTimer;
  Timer? _dualDeckFailsafeTimer;
  Timer? _volumeWatchdogTimer;
  bool _isAppInForeground = true;

  // Pro Audiophile Controls (Skip Silence, Loudness Norm, Hi-Res 24-bit, USB DAC Bit-Perfect, Stereo Balance)
  bool _skipSilenceEnabled = false;
  bool _loudnessNormEnabled = false;
  int _loudnessGainMb = 350; // 250 = Lembut, 350 = Seimbang, 550 = Kuat
  double _stereoBalance = 0.0; // -1.0 (Left) .. 0.0 (Center) .. +1.0 (Right)
  bool _systemMonoAudio = false;
  bool _hiRes24BitEnabled = true;
  bool _bitPerfectDacEnabled = false;
  Map<String, dynamic> _usbDacStatus = const {
    'supportedApi': false,
    'usbConnected': false,
    'dacName': '',
    'bitPerfectSupported': false,
    'bitPerfectActive': false,
    'maxSampleRate': 48000,
  };

  // Zunify 2.0 Studio Speed & Pitch + Audio Output Format Badge
  double _playbackSpeed = 1.0;
  double _playbackPitch = 1.0;
  String _activeAudioFormatBadge = 'HI-RES AAC • 160 kbps';

  // Zunify v3.0 A-B Loop, Favorite Moment Bookmarks & Dynamic Waveform Seekbar
  Duration? _abLoopStart;
  Duration? _abLoopEnd;
  bool _abLoopSeekGuard = false;
  bool _waveformSeekbarEnabled = true;
  final Map<String, List<int>> _songBookmarks = {};

  static const MethodChannel _nativeChannel =
      MethodChannel('com.fannz.zunify/equalizer');

  // Shuffle & Repeat State (0 = Off, 1 = Repeat Queue, 2 = Repeat One)
  bool _shuffleEnabled = false;
  int _repeatMode = 0;

  // Guards against stale loads when the user skips quickly
  int _playToken = 0;
  bool? _lastNotifiedPlaying;
  ProcessingState? _lastNotifiedProcessing;

  // Synced Lyrics State
  SyncedLyrics? _currentLyrics;
  bool _isLoadingLyrics = false;
  bool _isTranslatingLyrics = false;
  int _activeLyricIndex = -1; // -1 = intro (before the first line)
  bool _showTranslation = false; // Manual translation button (OFF by default)
  bool _showRomanization = false; // Manual Romanization (Romaji/Hangul/Pinyin)
  bool _isRomanizingLyrics = false;
  int _lyricsOffsetMs = 0; // User adjustable offset (-5000 .. +5000)
  Timer? _lyricsTicker;
  bool _isLyricsUiVisible = false;

  /// Lines light up slightly before they are sung (like Spotify / Apple Music)
  /// so the scroll settles right as the first word starts.
  /// Tight 50ms visual lead so active highlight lands cleanly on the vocal onset
  /// without jumping ahead of the singer.
  static const int _lyricsLeadMs = 50;

  // Sleep Timer State
  Timer? _sleepTimer;
  Timer? _sleepFadeTimer;
  DateTime? _sleepTimerEndTime;
  bool _stopAfterCurrentSong = false;
  bool _isSleepFadingOut = false;

  // Hardware Equalizer State (OFF by default, flat "Normal" preset)
  bool _eqEnabled = false;
  String _selectedEqPresetName = 'Normal';
  List<int> _bandLevels = [0, 0, 0, 0, 0];
  int _bassBoostStrength = 0;
  int _virtualizerStrength = 0;

  // Listening Tracker for Weekly Rapot
  DateTime? _trackPlayStartedAt;

  // Spotify-Style Persistent Resume Playback State
  static const String _kPrefResumeState = 'zunify_resume_playback_v3';
  Duration _savedResumePos = Duration.zero;
  bool _needsInitialLoadForResume = false;
  DateTime _lastSavedResumeAt = DateTime.fromMillisecondsSinceEpoch(0);

  PlayerProvider({
    ZunifyAudioHandler? audioHandler,
    required YTMusicService ytMusicService,
    required LyricsTranslationService lyricsService,
    required DownloadService downloadService,
    required EqualizerService equalizerService,
    required RapotService rapotService,
    required LibraryProvider libraryProvider,
    required ThemeProvider themeProvider,
  })  : _audioHandler = audioHandler,
        _ytMusicService = ytMusicService,
        _lyricsService = lyricsService,
        _downloadService = downloadService,
        _equalizerService = equalizerService,
        _rapotService = rapotService,
        _libraryProvider = libraryProvider,
        _themeProvider = themeProvider {
    _deckA = _audioHandler?.deckA ?? AudioPlayer();
    _deckB = _audioHandler?.deckB ?? AudioPlayer();
    _audioHandler?.onPlayCallback = () async {
      if (_needsInitialLoadForResume && _currentSong != null) {
        await togglePlayPause();
      } else {
        await _audioPlayer.play();
      }
    };
    _audioHandler?.onPauseCallback = () async {
      _cancelDualDeckOverlap(clearPreCue: false);
      await _audioPlayer.pause();
      unawaited(_persistResumeState(force: true));
      notifyListeners();
    };
    _audioHandler?.onSkipToNextCallback = playNext;
    _audioHandler?.onSkipToPreviousCallback = playPrevious;
    _initAudioListeners();
  }

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------
  AudioPlayer get audioPlayer => _audioPlayer;
  YTMusicService get ytMusicService => _ytMusicService;
  Duration get position =>
      _needsInitialLoadForResume ? _savedResumePos : _audioPlayer.position;
  Duration get duration =>
      _audioPlayer.duration ??
      Duration(seconds: _currentSong?.durationSeconds ?? 240);
  ZunifySong? get currentSong => _currentSong;
  List<ZunifySong> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  String get contextName => _contextName;
  bool get autoplayEnabled => _autoplayEnabled;
  bool get autoRadioEnabled => _autoplayEnabled;
  bool get isFetchingAutoplay => _isFetchingAutoplay;

  QueueSource sourceAt(int index) =>
      (index >= 0 && index < _sources.length) ? _sources[index] : QueueSource.context;

  int get upcomingCount =>
      (_queue.length - _currentIndex - 1).clamp(0, _queue.length);

  bool get isPlaying => _audioPlayer.playing;
  bool get isLoadingTrack => _isLoadingTrack;
  bool get offlineModeEnabled => _offlineModeEnabled;
  String get audioQualityTier => _audioQualityTier;
  String get effectiveQualityTier =>
      _audioQualityTier == 'auto' ? _autoResolvedTier : _audioQualityTier;
  String get autoResolvedTier => _autoResolvedTier;
  String get networkQualityLabel => _networkQualityLabel;
  int get networkDownstreamKbps => _networkDownstreamKbps;
  Map<String, dynamic> get dspStatus => _dspStatus;
  bool get highQualityAudio => _highQualityAudio;
  bool get autoQualityEnabled => _audioQualityTier == 'auto';
  String get detectedNetworkType => _detectedNetworkType;
  String get autoQualitySummaryLabel =>
      'Auto • $_networkQualityLabel → ${_tierName(_autoResolvedTier)}';

  String _tierName(String tier) {
    switch (tier) {
      case 'low':
        return 'Rendah';
      case 'standard':
        return 'Standar';
      case 'lossless':
        return 'Lossless';
      default:
        return 'Tinggi';
    }
  }
  int get crossfadeSeconds => _crossfadeSeconds;
  bool get isDualDeckAutomixActive => _isDualDeckOverlapping;
  bool get skipSilenceEnabled => _skipSilenceEnabled;
  bool get loudnessNormEnabled => _loudnessNormEnabled;
  int get loudnessGainMb => _loudnessGainMb;
  double get stereoBalance => _stereoBalance;
  bool get systemMonoAudio => _systemMonoAudio;
  bool get hiRes24BitEnabled => _hiRes24BitEnabled;
  bool get bitPerfectDacEnabled => _bitPerfectDacEnabled;
  Map<String, dynamic> get usbDacStatus => _usbDacStatus;
  double get playbackSpeed => _playbackSpeed;
  double get playbackPitch => _playbackPitch;
  String get activeAudioFormatBadge => _activeAudioFormatBadge;
  Duration? get abLoopStart => _abLoopStart;
  Duration? get abLoopEnd => _abLoopEnd;
  bool get hasAbLoopPointA => _abLoopStart != null;
  bool get isAbLoopActive =>
      _abLoopStart != null &&
      _abLoopEnd != null &&
      _abLoopEnd! > _abLoopStart!;
  bool get waveformSeekbarEnabled => _waveformSeekbarEnabled;
  List<int> bookmarksForSong(String videoId) =>
      List.unmodifiable(_songBookmarks[videoId] ?? const []);
  List<int> get currentSongBookmarks =>
      _currentSong == null ? const [] : bookmarksForSong(_currentSong!.videoId);

  bool get hasCustomSpeedOrPitch =>
      (_playbackSpeed - 1.0).abs() > 0.01 ||
      (_playbackPitch - 1.0).abs() > 0.01;

  String get speedPitchModeLabel {
    if ((_playbackSpeed - 0.86).abs() < 0.03 &&
        (_playbackPitch - 0.88).abs() < 0.04) {
      return 'Slowed';
    }
    if ((_playbackSpeed - 0.92).abs() < 0.03 &&
        (_playbackPitch - 0.92).abs() < 0.04) {
      return 'Daycore';
    }
    if ((_playbackSpeed - 1.20).abs() < 0.03 &&
        (_playbackPitch - 1.20).abs() < 0.04) {
      return 'Nightcore';
    }
    if ((_playbackSpeed - 1.12).abs() < 0.03) {
      return 'Sped Up';
    }
    if (!hasCustomSpeedOrPitch) return '1.0x';
    return '${_playbackSpeed.toStringAsFixed(2)}x';
  }

  String get activeQualityLabel {
    switch (_audioQualityTier) {
      case 'auto':
        return 'Auto (${_tierName(_autoResolvedTier)})';
      case 'low':
        return 'Rendah';
      case 'standard':
        return 'Standar';
      case 'lossless':
        return 'Lossless';
      default:
        return 'Tinggi';
    }
  }

  bool get shuffleEnabled => _shuffleEnabled;
  int get repeatMode => _repeatMode;

  SyncedLyrics? get currentLyrics => _currentLyrics;
  bool get isLoadingLyrics => _isLoadingLyrics;
  bool get isTranslatingLyrics => _isTranslatingLyrics;
  int get activeLyricIndex => _activeLyricIndex;
  bool get showTranslation => _showTranslation;
  bool get showRomanization => _showRomanization;
  bool get isRomanizingLyrics => _isRomanizingLyrics;
  int get lyricsOffsetMs => _lyricsOffsetMs;

  bool get hasActiveSleepTimer =>
      _sleepTimerEndTime != null || _stopAfterCurrentSong;
  bool get stopAfterCurrentSong => _stopAfterCurrentSong;
  Duration? get remainingSleepTime {
    if (_sleepTimerEndTime == null) return null;
    final diff = _sleepTimerEndTime!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String get formattedRemainingSleepTime {
    if (_stopAfterCurrentSong) return 'Akhir Lagu';
    final rem = remainingSleepTime;
    if (rem == null) return '';
    final totalSecs = (rem.inMilliseconds / 1000).ceil().clamp(0, 86400);
    final hrs = totalSecs ~/ 3600;
    final mins = (totalSecs % 3600) ~/ 60;
    final secs = totalSecs % 60;
    if (hrs > 0) {
      return '$hrs:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  bool get eqEnabled => _eqEnabled;
  String get selectedEqPresetName => _selectedEqPresetName;
  List<int> get bandLevels => List.unmodifiable(_bandLevels);
  int get bassBoostStrength => _bassBoostStrength;
  int get virtualizerStrength => _virtualizerStrength;

  // ---------------------------------------------------------------------------
  // Init
  // ---------------------------------------------------------------------------
  Future<void> initPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _audioQualityTier = prefs.getString('audio_quality_tier_v2') ?? 'auto';
    _autoQualityEnabled = _audioQualityTier == 'auto';
    _highQualityAudio = _audioQualityTier == 'high' ||
        _audioQualityTier == 'lossless' ||
        _audioQualityTier == 'auto';
    _crossfadeSeconds = prefs.getInt('crossfade_seconds') ?? 4;
    _offlineModeEnabled = prefs.getBool('offline_mode_enabled') ?? false;
    _skipSilenceEnabled = prefs.getBool('skip_silence_enabled_v3') ?? false;
    _loudnessNormEnabled = prefs.getBool('loudness_norm_enabled_v3') ?? false;
    _loudnessGainMb = prefs.getInt('loudness_gain_mb_v3') ?? 350;
    _stereoBalance =
        (prefs.getDouble('stereo_balance_v3') ?? 0.0).clamp(-1.0, 1.0);
    _hiRes24BitEnabled = prefs.getBool('hires_24bit_enabled_v3') ?? true;
    _bitPerfectDacEnabled =
        prefs.getBool('bit_perfect_dac_enabled_v3') ?? false;
    _waveformSeekbarEnabled = prefs.getBool('waveform_seekbar_v3') ?? true;
    final rawBm = prefs.getString('song_bookmarks_v3');
    if (rawBm != null && rawBm.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawBm) as Map<String, dynamic>;
        _songBookmarks.clear();
        decoded.forEach((k, v) {
          if (v is List) {
            final list = v
                .map((e) => (e as num?)?.toInt())
                .whereType<int>()
                .where((ms) => ms >= 0)
                .toList()
              ..sort();
            if (list.isNotEmpty) _songBookmarks[k] = list;
          }
        });
      } catch (_) {}
    }
    unawaited(_refreshNetworkType(force: true));
    unawaited(AudioCacheService.instance.init());

    // Equalizer & DSP persistence (restores both named presets and Custom sliders!)
    _eqEnabled = prefs.getBool('eq_enabled_v2') ?? false;
    _selectedEqPresetName = prefs.getString('eq_preset_name_v2') ?? 'Normal';
    if (_selectedEqPresetName == 'Custom') {
      final savedBands = prefs.getStringList('eq_band_levels_v3');
      if (savedBands != null && savedBands.length == 5) {
        _bandLevels = savedBands
            .map((s) => (int.tryParse(s) ?? 0).clamp(-1500, 1500))
            .toList();
      } else {
        _bandLevels = [0, 0, 0, 0, 0];
      }
      _bassBoostStrength = (prefs.getInt('eq_bass_boost_v3') ?? 0).clamp(0, 1000);
      _virtualizerStrength =
          (prefs.getInt('eq_virtualizer_v3') ?? 0).clamp(0, 1000);
    } else {
      final preset = EqualizerService.findPresetByName(_selectedEqPresetName) ??
          EqualizerService.presets.first;
      _selectedEqPresetName = preset.name;
      _bandLevels = List.from(preset.bandLevelsMilliBels);
      _bassBoostStrength = prefs.getInt('eq_bass_boost_v3') ??
          preset.bassBoostStrength;
      _virtualizerStrength = prefs.getInt('eq_virtualizer_v3') ??
          preset.virtualizerStrength;
    }
    unawaited(_applyProAudioPrefsOnStartup());

    _autoplayEnabled = prefs.getBool('autoplay_enabled') ?? true;
    _showTranslation = false;
    _shuffleEnabled = prefs.getBool('shuffle_enabled') ?? false;
    _repeatMode = prefs.getInt('repeat_mode') ?? 0;
    _recentHistoryIds
      ..clear()
      ..addAll(prefs.getStringList('recent_history_ids') ?? const []);

    // Restore Spotify-style last played song, queue & exact position
    final rawResume = prefs.getString(_kPrefResumeState);
    if (rawResume != null && rawResume.isNotEmpty) {
      try {
        final data = jsonDecode(rawResume) as Map<String, dynamic>;
        final rawQueue = (data['queue'] as List<dynamic>?) ?? const [];
        final restoredQueue = rawQueue
            .whereType<Map>()
            .map((m) => ZunifySong.fromMap(Map<String, dynamic>.from(m)))
            .toList();
        final idx = ((data['index'] as num?)?.toInt() ?? 0);
        final posMs = ((data['posMs'] as num?)?.toInt() ?? 0).clamp(0, 86400000);
        final ctxName = (data['contextName'] ?? '').toString();

        if (restoredQueue.isNotEmpty && idx >= 0 && idx < restoredQueue.length) {
          _queue = restoredQueue;
          _sources = List.filled(restoredQueue.length, QueueSource.context);
          _currentIndex = idx;
          _currentSong = restoredQueue[idx];
          _contextName = ctxName;
          _savedResumePos = Duration(milliseconds: posMs);
          _needsInitialLoadForResume = true;
          if (_currentSong!.highResArtUrl.isNotEmpty) {
            unawaited(
              _themeProvider.updateDynamicColorFromImage(
                CachedNetworkImageProvider(_currentSong!.highResArtUrl),
              ),
            );
          }
          unawaited(_loadLyricsForSong(_currentSong!));
        }
      } catch (_) {}
    }

    notifyListeners();
  }

  Future<void> _persistResumeState({bool force = false}) async {
    if (_currentSong == null || _queue.isEmpty) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastSavedResumeAt).inSeconds < 8) return;
    _lastSavedResumeAt = now;
    try {
      // Keep resume payload lean (window of max 25 songs around currentIndex)
      const maxSave = 25;
      int start = 0;
      int end = _queue.length;
      if (_queue.length > maxSave) {
        start = (_currentIndex - 6).clamp(0, _queue.length - maxSave);
        end = (start + maxSave).clamp(0, _queue.length);
      }
      final sliced = _queue.sublist(start, end);
      final adjIndex = (_currentIndex - start).clamp(0, sliced.length - 1);
      final posMs = _needsInitialLoadForResume
          ? _savedResumePos.inMilliseconds
          : _audioPlayer.position.inMilliseconds;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kPrefResumeState,
        jsonEncode({
          'index': adjIndex,
          'posMs': posMs,
          'contextName': _contextName,
          'queue': sliced.map((s) => s.toMap()).toList(),
        }),
      );
    } catch (_) {}
  }

  int? get _activeSessionId => _audioPlayer.androidAudioSessionId;

  Future<void> _syncAllDspToSession(int? sessionId) async {
    final status = await _equalizerService.applyFullDspState(
      sessionId: (sessionId != null && sessionId > 0) ? sessionId : null,
      enabled: _eqEnabled,
      bandLevelsMilliBels: _bandLevels,
      bassBoostStrength: _bassBoostStrength,
      virtualizerStrength: _virtualizerStrength,
      loudnessEnabled: _loudnessNormEnabled,
      loudnessGainMb: _loudnessGainMb,
      stereoBalance: _stereoBalance,
    );
    if (status.isNotEmpty) {
      _dspStatus = status;
    }
    notifyListeners();
  }

  /// Called by MainShell WidgetsBindingObserver so background/Doze playback
  /// never stalls mid-fade or loses Android AudioFocus!
  void setAppLifecycleForeground(bool inForeground) {
    _isAppInForeground = inForeground;
    if (inForeground &&
        _audioPlayer.playing &&
        !_isDualDeckOverlapping &&
        !_isSleepFadingOut &&
        !_inCrossfadeOut) {
      unawaited(_audioHandler?.ensureAudioSessionActive());
      if (_audioPlayer.volume < 0.99) {
        _audioPlayer.setVolume(1.0);
      }
    }
  }

  /// Safety watchdog ensuring Android Doze / background transitions NEVER leave
  /// a playing track stuck silent at low volume or without AudioFocus.
  void _armAudioOutputWatchdog({int delayMs = 750}) {
    _volumeWatchdogTimer?.cancel();
    _volumeWatchdogTimer = Timer(Duration(milliseconds: delayMs), () {
      if (_audioPlayer.playing &&
          !_isDualDeckOverlapping &&
          !_isSleepFadingOut &&
          !_inCrossfadeOut) {
        unawaited(_audioHandler?.ensureAudioSessionActive());
        if (_audioPlayer.volume < 0.99) {
          _fadeInTimer?.cancel();
          _audioPlayer.setVolume(1.0);
        }
      }
    });
  }

  /// Ensures native Android DSP is freshly bound to the live active player's audioSessionId.
  Future<void> refreshDspBinding() async {
    final sid = _activeSessionId;
    await _syncAllDspToSession(sid);
  }

  Future<void> _applyProAudioPrefsOnStartup() async {
    try {
      await _deckA.setSkipSilenceEnabled(_skipSilenceEnabled);
      await _deckB.setSkipSilenceEnabled(_skipSilenceEnabled);
    } catch (_) {}
    final sid = _activeSessionId;
    if (sid != null && sid > 0) {
      await _syncAllDspToSession(sid);
    } else {
      await _equalizerService.setLoudnessEnhancer(
        enabled: _loudnessNormEnabled,
        gainMb: _loudnessGainMb,
      );
      await _equalizerService.setStereoBalance(_stereoBalance);
    }
    _systemMonoAudio = await _equalizerService.getSystemMonoAudio();
    _usbDacStatus = _bitPerfectDacEnabled
        ? await _equalizerService.setBitPerfectUsbDac(true)
        : await _equalizerService.getUsbDacStatus();
    notifyListeners();
  }

  void _initAudioListeners() {
    _bindDeckListeners(_deckA);
    _bindDeckListeners(_deckB);
  }

  void _bindDeckListeners(AudioPlayer deck) {
    // Bind hardware equalizer, soundstage reverb, balance L/R & loudness when the active deck's session is ready
    deck.androidAudioSessionIdStream.listen((sessionId) async {
      if (!identical(deck, _audioPlayer)) return;
      if (sessionId != null && sessionId > 0) {
        await _syncAllDspToSession(sessionId);
      }
    });

    // Coarse position updates (precise lyric sync runs ONLY when lyrics UI is visible!) + A-B Loop + Dual-Deck Automix + Doze-safe Sleep Timer check
    deck.positionStream.listen((pos) {
      if (!identical(deck, _audioPlayer)) return;
      if (_isLyricsUiVisible) {
        _updateActiveLyricLine(pos);
      }
      _handleAbLoopTick(pos);
      _handleCrossfadeTick(pos);
      _checkSleepTimerDeadline(fromStream: true);
      if (deck.playing) {
        unawaited(_persistResumeState());
        _tickPetListenReward();
      } else {
        _flushPetListenReward();
      }
    });

    deck.playerStateStream.listen((state) {
      if (!identical(deck, _audioPlayer)) return;
      if (state.playing) {
        final sid = deck.androidAudioSessionId;
        if (sid != null &&
            sid > 0 &&
            _dspStatus['sessionId'] != sid) {
          unawaited(_syncAllDspToSession(sid));
        }
      }
      if (state.playing && _isLyricsUiVisible) {
        _startLyricsTicker();
      } else {
        _stopLyricsTicker();
      }

      if (state.processingState == ProcessingState.completed) {
        _flushListenLog();
        if (_stopAfterCurrentSong) {
          cancelSleepTimer();
          unawaited(_audioHandler?.pause() ?? deck.pause());
        } else if (_isLoadingTrack ||
            _isCrossfadingHandoff ||
            _isDualDeckOverlapping) {
          // Crossfade or manual skip load is already in flight — prevent double-skip
        } else if (_repeatMode == 2 && _currentSong != null) {
          deck.seek(Duration.zero);
          deck.play();
        } else {
          playNext(fromCompletion: true);
        }
      }

      if (_lastNotifiedPlaying != state.playing ||
          _lastNotifiedProcessing != state.processingState) {
        _lastNotifiedPlaying = state.playing;
        _lastNotifiedProcessing = state.processingState;
        notifyListeners();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Precise Lyrics Sync (runs ONLY while Lyrics UI is visible — zero idle CPU!)
  // ---------------------------------------------------------------------------
  void setLyricsUiVisible(bool visible) {
    if (_isLyricsUiVisible == visible) return;
    _isLyricsUiVisible = visible;
    if (visible) {
      // Auto-retry once if lyrics failed/blanked on initial track load
      if (_currentSong != null &&
          !_isLoadingLyrics &&
          !_offlineModeEnabled &&
          (_currentLyrics == null || _currentLyrics!.lines.length <= 1)) {
        unawaited(retryLoadLyrics());
      } else {
        _updateActiveLyricLine(_audioPlayer.position);
        if (_audioPlayer.playing) {
          _startLyricsTicker();
        }
      }
    } else {
      _stopLyricsTicker();
    }
  }

  void _startLyricsTicker() {
    if (!_isLyricsUiVisible || _lyricsTicker != null) return;
    _lyricsTicker = Timer.periodic(const Duration(milliseconds: 55), (_) {
      if (!_isLyricsUiVisible) {
        _stopLyricsTicker();
        return;
      }
      final lyr = _currentLyrics;
      if (lyr == null || lyr.lines.isEmpty || !lyr.isSynced) return;
      _updateActiveLyricLine(_audioPlayer.position);
    });
  }

  List<SyncedLyrics> get availableLyricsProviders {
    final vid = _currentSong?.videoId;
    if (vid == null) return const [];
    return _lyricsService.getProviderOptionsForVideo(vid);
  }

  void selectLyricsProvider(SyncedLyrics chosen) {
    _currentLyrics = _sanitizeLyrics(chosen);
    _showTranslation = false;
    _isTranslatingLyrics = false;
    _showRomanization = false;
    _isRomanizingLyrics = false;
    _updateActiveLyricLine(_audioPlayer.position);
    _startLyricsTicker();
    notifyListeners();
  }

  void _stopLyricsTicker() {
    _lyricsTicker?.cancel();
    _lyricsTicker = null;
  }

  ({int index, ZunifySong song})? _peekNextQueueTarget() {
    if (_queue.isEmpty) return null;
    if (_currentIndex + 1 < _queue.length) {
      return (index: _currentIndex + 1, song: _queue[_currentIndex + 1]);
    }
    if (_repeatMode == 1 && _queue.length > 1) {
      return (index: 0, song: _queue[0]);
    }
    return null;
  }

  void _cancelDualDeckOverlap({
    bool clearPreCue = true,
    bool restoreVolume = true,
  }) {
    _dualDeckOverlapTimer?.cancel();
    _dualDeckOverlapTimer = null;
    _dualDeckFailsafeTimer?.cancel();
    _dualDeckFailsafeTimer = null;
    if (_isDualDeckOverlapping) {
      _isDualDeckOverlapping = false;
      try {
        unawaited(_standbyPlayer.stop());
      } catch (_) {}
      if (restoreVolume && !_isSleepFadingOut) {
        _audioPlayer.setVolume(1.0);
      }
    }
    if (clearPreCue) {
      _isPreCueingNext = false;
      _preCuedReady = false;
      _preCuedVideoId = null;
      _preCuedSong = null;
      _preCuedQueueIndex = null;
      _preCuedFormatBadge = null;
      try {
        if (!_standbyPlayer.playing) {
          unawaited(_standbyPlayer.stop());
        }
      } catch (_) {}
    }
  }

  Future<void> _preCueStandbyDeck(int nextIndex, ZunifySong nextSong) async {
    if (_isPreCueingNext || _isDualDeckOverlapping) return;
    _isPreCueingNext = true;
    _preCuedReady = false;
    _preCuedVideoId = nextSong.videoId;
    final standby = _standbyPlayer;

    try {
      final offlineCopy = _libraryProvider.getDownloadedSong(nextSong.videoId);
      String formatBadge = '160 kbps';

      await standby.stop();
      await standby.setVolume(0.0);

      if (offlineCopy != null && offlineCopy.localFilePath != null) {
        final isFlac =
            offlineCopy.localFilePath!.toLowerCase().endsWith('.flac');
        formatBadge = isFlac ? 'Offline • FLAC Lossless' : 'Offline • Tinggi';
        await standby.setFilePath(offlineCopy.localFilePath!);
      } else {
        if (_audioQualityTier == 'auto') {
          await _refreshNetworkType();
        }
        final targetTier = effectiveQualityTier;
        final cachedHit = await AudioCacheService.instance.getCachedTrack(
          nextSong.videoId,
          requestedTier: targetTier,
        );
        if (cachedHit != null) {
          formatBadge = cachedHit.formatBadge;
          await standby.setFilePath(cachedHit.filePath);
        } else {
          if (_offlineModeEnabled) {
            _isPreCueingNext = false;
            return;
          }
          final resolved = await _ytMusicService.resolveAudioStream(
            nextSong.videoId,
            highQuality: targetTier == 'high' || targetTier == 'lossless',
            qualityTier: targetTier,
            song: nextSong,
            preferHiRes: _hiRes24BitEnabled,
          );
          if (resolved == null || _preCuedVideoId != nextSong.videoId) {
            _isPreCueingNext = false;
            return;
          }
          final br = resolved.bitrateKbps > 0 ? resolved.bitrateKbps : 160;
          final baseLabel = resolved.formatLabel ?? '$br kbps';
          formatBadge = _audioQualityTier == 'auto'
              ? 'Auto • $baseLabel'
              : baseLabel;
          await standby.setAudioSource(
            AudioSource.uri(resolved.url, headers: resolved.headers),
          );
          AudioCacheService.instance.cacheInBackground(
            videoId: nextSong.videoId,
            uri: resolved.url,
            formatBadge: baseLabel,
            qualityTier: targetTier,
            headers: resolved.headers,
          );
        }
      }

      if (_preCuedVideoId != nextSong.videoId) {
        _isPreCueingNext = false;
        return;
      }

      try {
        await standby.setSkipSilenceEnabled(_skipSilenceEnabled);
        if (hasCustomSpeedOrPitch) {
          await standby.setSpeed(_playbackSpeed);
          await standby.setPitch(_playbackPitch);
        } else {
          await standby.setSpeed(1.0);
          await standby.setPitch(1.0);
        }
      } catch (_) {}

      _preCuedSong = nextSong;
      _preCuedQueueIndex = nextIndex;
      _preCuedFormatBadge = formatBadge;
      _preCuedReady = true;
    } catch (_) {
      _preCuedReady = false;
      _preCuedVideoId = null;
    } finally {
      _isPreCueingNext = false;
    }
  }

  /// True Dual-Deck Overlapping DJ Automix:
  /// Plays incoming pre-cued deck simultaneously on top of outgoing outro with
  /// Equal-Power Cosine/Sine gain curves, then swaps the active deck at midpoint
  /// with ZERO reload or buffer glitch!
  void _startTrueDualDeckOverlap({
    required int durationMs,
    required int nextIndex,
    required ZunifySong nextSong,
    required String nextBadge,
  }) {
    if (_isDualDeckOverlapping) return;
    _isDualDeckOverlapping = true;
    _crossfadeTriggeredForCurrent = true;
    _inCrossfadeOut = true;
    _fadeInTimer?.cancel();

    final outgoingDeck = _audioPlayer;
    final incomingDeck = _standbyPlayer;
    final startedAt = DateTime.now();
    final safeDurMs = durationMs.clamp(1200, 12000);
    bool promoted = false;

    _preCuedReady = false;
    _preCuedVideoId = null;
    _preCuedSong = null;
    _preCuedQueueIndex = null;
    _preCuedFormatBadge = null;

    // Keep Android AudioFocus rock-solid across dual-deck overlap & background Doze!
    unawaited(_audioHandler?.ensureAudioSessionActive());
    incomingDeck.setVolume(_isAppInForeground ? 0.04 : 0.20);
    unawaited(incomingDeck.play());

    void promoteIncomingIfNeeded() {
      if (promoted) return;
      promoted = true;
      _flushListenLog();
      _swapActiveDeck();
      _currentIndex = nextIndex;
      _currentSong = nextSong;
      _abLoopStart = null;
      _abLoopEnd = null;
      _activeAudioFormatBadge = nextBadge;
      _activeLyricIndex = -1;
      _lyricsOffsetMs = 0;
      _trackPlayStartedAt = DateTime.now();

      final offlineCopy = _libraryProvider.getDownloadedSong(nextSong.videoId);
      _audioHandler?.updateNowPlayingMediaItem(
        MediaItem(
          id: nextSong.videoId,
          album: nextSong.album.isNotEmpty ? nextSong.album : 'Zunify Music',
          title: nextSong.title,
          artist: nextSong.artist,
          duration: nextSong.duration,
          artUri: offlineCopy?.localArtPath != null
              ? Uri.file(offlineCopy!.localArtPath!)
              : Uri.parse(nextSong.highResArtUrl),
        ),
      );
      if (nextSong.highResArtUrl.isNotEmpty) {
        unawaited(
          _themeProvider.updateDynamicColorFromImage(
            CachedNetworkImageProvider(nextSong.highResArtUrl),
          ),
        );
      }
      unawaited(_loadLyricsForSong(nextSong));
      _rememberInHistory(nextSong);
      unawaited(_libraryProvider.addToRecentlyPlayed(nextSong));
      unawaited(_persistResumeState(force: true));

      final nextSessionId = incomingDeck.androidAudioSessionId;
      if (nextSessionId != null && nextSessionId > 0) {
        unawaited(_syncAllDspToSession(nextSessionId));
      }
      notifyListeners();
    }

    void finishOverlapCleanly() {
      _dualDeckOverlapTimer?.cancel();
      _dualDeckOverlapTimer = null;
      _dualDeckFailsafeTimer?.cancel();
      _dualDeckFailsafeTimer = null;
      if (!_isDualDeckOverlapping) return;
      promoteIncomingIfNeeded();
      _isDualDeckOverlapping = false;
      _crossfadeTriggeredForCurrent = false;
      _inCrossfadeOut = false;
      incomingDeck.setVolume(1.0);
      unawaited(outgoingDeck.stop());
      unawaited(_audioHandler?.ensureAudioSessionActive());
      _armAudioOutputWatchdog(delayMs: 500);
      _prefetchNext();
      _maybeFillAutoplay();
      notifyListeners();
    }

    // Doze fail-safe: even if Android throttles periodic ticks while screen is off,
    // guarantee the overlap completes cleanly with incomingDeck at volume 1.0!
    _dualDeckFailsafeTimer?.cancel();
    _dualDeckFailsafeTimer = Timer(
      Duration(milliseconds: safeDurMs + 450),
      finishOverlapCleanly,
    );

    final tickIntervalMs = _isAppInForeground ? 50 : 120;
    _dualDeckOverlapTimer?.cancel();
    _dualDeckOverlapTimer =
        Timer.periodic(Duration(milliseconds: tickIntervalMs), (timer) {
      if (!_isDualDeckOverlapping) {
        timer.cancel();
        return;
      }
      final elapsed = DateTime.now().difference(startedAt).inMilliseconds;
      final t = (elapsed / safeDurMs).clamp(0.0, 1.0);

      // Equal-Power DJ Crossfade curve: cos² + sin² == 1.0 (constant perceived loudness!)
      final outVol = cos(t * pi * 0.5).clamp(0.0, 1.0);
      final inVol = sin(t * pi * 0.5).clamp(0.04, 1.0);
      outgoingDeck.setVolume(outVol);
      incomingDeck.setVolume(inVol);

      if (!promoted && t >= 0.45) {
        promoteIncomingIfNeeded();
      }

      if (t >= 1.0) {
        finishOverlapCleanly();
      }
    });
  }

  void _handleAbLoopTick(Duration pos) {
    if (!isAbLoopActive || _abLoopSeekGuard || !_audioPlayer.playing) return;
    if (pos >= _abLoopEnd!) {
      _abLoopSeekGuard = true;
      unawaited(seekTo(_abLoopStart!));
      Future.delayed(const Duration(milliseconds: 260), () {
        _abLoopSeekGuard = false;
      });
    }
  }

  void _handleCrossfadeTick(Duration pos) {
    if (!_audioPlayer.playing ||
        _isLoadingTrack ||
        _isCrossfadingHandoff ||
        _isDualDeckOverlapping ||
        _isSleepFadingOut ||
        isAbLoopActive ||
        _repeatMode == 2 ||
        _stopAfterCurrentSong) {
      return;
    }
    final total = _audioPlayer.duration ?? _currentSong?.duration ?? Duration.zero;
    if (total.inSeconds < 12) return;

    final remainingMs = total.inMilliseconds - pos.inMilliseconds;
    // Even if user sets crossfade to 0s, keep a gentle 650ms natural tail ramp so tracks never clip abruptly.
    final int rawFadeMs = _crossfadeSeconds > 0 ? _crossfadeSeconds * 1000 : 650;
    final int fadeWindowMs =
        rawFadeMs.clamp(600, (total.inMilliseconds ~/ 3).clamp(600, 12000));

    // 1. Pre-cue next track onto Standby Deck ~18s before the crossfade window opens
    final int preCueLeadMs = _crossfadeSeconds > 0 ? 18000 : 12000;
    if (remainingMs <= fadeWindowMs + preCueLeadMs &&
        remainingMs > fadeWindowMs) {
      final nextTarget = _peekNextQueueTarget();
      if (nextTarget != null &&
          !_isPreCueingNext &&
          _preCuedVideoId != nextTarget.song.videoId) {
        unawaited(_preCueStandbyDeck(nextTarget.index, nextTarget.song));
      }
    }

    if (remainingMs > fadeWindowMs) {
      // User scrubbed backward out of the crossfade window — restore full volume cleanly!
      if (_inCrossfadeOut) {
        _inCrossfadeOut = false;
        _crossfadeTriggeredForCurrent = false;
        _audioPlayer.setVolume(1.0);
      }
      return;
    }

    if (remainingMs > 0 && remainingMs <= fadeWindowMs) {
      // 2. If Standby Deck is pre-cued & ready -> launch TRUE Dual-Deck Overlapping Automix!
      final nextTarget = _peekNextQueueTarget();
      if (_preCuedReady &&
          _preCuedSong != null &&
          _preCuedQueueIndex != null &&
          nextTarget != null &&
          _preCuedSong!.videoId == nextTarget.song.videoId) {
        _startTrueDualDeckOverlap(
          durationMs: remainingMs.clamp(650, 12000),
          nextIndex: nextTarget.index,
          nextSong: nextTarget.song,
          nextBadge: _preCuedFormatBadge ?? '160 kbps',
        );
        return;
      }

      // 3. Fallback single-deck Equal-Power Cosine S-Curve fade-out if next song wasn't pre-cued yet
      _inCrossfadeOut = true;
      final t = (remainingMs / fadeWindowMs).clamp(0.0, 1.0);
      final smoothVol = (0.02 + 0.98 * sin(t * pi * 0.5)).clamp(0.02, 1.0);
      _audioPlayer.setVolume(smoothVol);

      if (remainingMs <= 550 && !_crossfadeTriggeredForCurrent) {
        _crossfadeTriggeredForCurrent = true;
        _isCrossfadingHandoff = true;
        playNext(fromCompletion: true);
      }
    }
  }

  /// Smooth cosine ramp-out on the currently playing deck before switching tracks manually
  /// so audio never cuts abruptly mid-beat. Runs concurrently with URL resolution.
  Future<void> _smoothFadeOutBeforeSwitch({
    required int token,
    int durationMs = 260,
  }) async {
    if (_isSleepFadingOut || _inCrossfadeOut || !_audioPlayer.playing) return;
    _fadeInTimer?.cancel();
    const steps = 10;
    final stepMs = (durationMs ~/ steps).clamp(16, 40);
    final player = _audioPlayer;
    for (int i = 1; i <= steps; i++) {
      if (token != _playToken || !player.playing) return;
      final t = i / steps;
      final vol = cos(t * pi * 0.5).clamp(0.0, 1.0);
      try {
        player.setVolume(vol);
      } catch (_) {}
      await Future.delayed(Duration(milliseconds: stepMs));
    }
    if (token == _playToken) {
      try {
        player.setVolume(0.0);
      } catch (_) {}
    }
  }

  void _startSmoothFadeIn({int? durationMs}) {
    _fadeInTimer?.cancel();
    _inCrossfadeOut = false;
    final int totalFadeInMs = durationMs ??
        (_crossfadeSeconds > 0
            ? (_crossfadeSeconds * 340).clamp(900, 2600)
            : 400);
    if (totalFadeInMs <= 80) {
      _audioPlayer.setVolume(1.0);
      return;
    }
    int step = 0;
    const totalSteps = 18;
    _audioPlayer.setVolume(0.03);
    final stepMs = (totalFadeInMs ~/ totalSteps).clamp(20, 140);
    _fadeInTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
      step++;
      if (step >= totalSteps) {
        _audioPlayer.setVolume(1.0);
        timer.cancel();
      } else {
        final t = step / totalSteps;
        final vol = (0.03 + 0.97 * sin(t * pi * 0.5)).clamp(0.03, 1.0);
        _audioPlayer.setVolume(vol);
      }
    });
  }

  Future<void> _refreshNetworkType({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastNetCheckAt != null &&
        now.difference(_lastNetCheckAt!).inSeconds < 10) {
      return;
    }
    _lastNetCheckAt = now;
    try {
      final raw = await _nativeChannel.invokeMethod<dynamic>('getNetworkQualityInfo');
      if (raw is Map) {
        final transport = (raw['transport'] ?? 'wifi').toString();
        final label = (raw['label'] ?? 'Wi-Fi').toString();
        final kbps = (raw['downstreamKbps'] as num?)?.toInt() ?? 15000;
        final recRaw = (raw['recommendedTier'] ?? 'high').toString();
        final rec = (recRaw == 'low' || recRaw == 'standard' || recRaw == 'high')
            ? recRaw
            : 'high';
        final changed = transport != _detectedNetworkType ||
            rec != _autoResolvedTier ||
            label != _networkQualityLabel;
        _detectedNetworkType = transport;
        _networkQualityLabel = label;
        _networkDownstreamKbps = kbps;
        _autoResolvedTier = rec;
        if (changed) notifyListeners();
        return;
      }
      final net = await _nativeChannel.invokeMethod<String>('getNetworkType');
      if (net != null && net.isNotEmpty) {
        final rec = net == 'wifi' ? 'high' : (net == 'cellular' ? 'standard' : 'low');
        final changed = net != _detectedNetworkType || rec != _autoResolvedTier;
        _detectedNetworkType = net;
        _networkQualityLabel = net == 'wifi' ? 'Wi-Fi' : 'Data Seluler';
        _autoResolvedTier = rec;
        if (changed) notifyListeners();
      }
    } catch (_) {}
  }

  /// Refreshes live network status for Auto audio quality UI display.
  Future<void> refreshNetworkQuality() => _refreshNetworkType(force: true);

  void _updateActiveLyricLine(Duration position) {
    final lyrics = _currentLyrics;
    if (lyrics == null || lyrics.lines.isEmpty || !lyrics.isSynced) {
      if (_activeLyricIndex != -1) {
        _activeLyricIndex = -1;
        notifyListeners();
      }
      return;
    }

    final targetMs = position.inMilliseconds + _lyricsOffsetMs + _lyricsLeadMs;
    final lines = lyrics.lines;

    // Binary search: last line whose timestamp <= targetMs
    int lo = 0, hi = lines.length - 1, found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (lines[mid].timestamp.inMilliseconds <= targetMs) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }

    if (found != _activeLyricIndex) {
      _activeLyricIndex = found;
      notifyListeners();
    }
  }

  /// Triggered when the user taps the "Terjemahkan" button.
  /// Returns `true` when toggled/translated cleanly, `false` if online translation failed.
  Future<bool> toggleTranslationDisplay() async {
    if (_showTranslation) {
      _showTranslation = false;
      notifyListeners();
      return true;
    }

    _showTranslation = true;
    notifyListeners();

    final lyrics = _currentLyrics;
    if (lyrics == null ||
        lyrics.isOriginalIndonesian ||
        lyrics.lines.length <= 1) {
      return true;
    }

    final alreadyTranslated =
        lyrics.lines.any((l) => l.translatedIndoText != null);
    if (!alreadyTranslated && !_isTranslatingLyrics) {
      _isTranslatingLyrics = true;
      notifyListeners();

      final targetVideoId = lyrics.videoId;
      final translated =
          await _lyricsService.translateLyricsToIndonesian(lyrics);
      bool ok = true;
      if (_currentSong?.videoId == targetVideoId) {
        _currentLyrics = translated;
        final hasAnyTranslation =
            translated.lines.any((l) => l.translatedIndoText != null);
        if (!hasAnyTranslation) {
          // If translation failed (e.g. offline/rate-limit) or song confirmed Indo, reset cleanly
          _showTranslation = false;
          ok = translated.isOriginalIndonesian;
        }
      }
      _isTranslatingLyrics = false;
      notifyListeners();
      return ok;
    }
    return true;
  }

  /// Triggered when the user taps "Cara Baca" (Romaji / Hangul / Pinyin)
  Future<void> toggleRomanizationDisplay() async {
    if (_showRomanization) {
      _showRomanization = false;
      notifyListeners();
      return;
    }

    _showRomanization = true;
    notifyListeners();

    final lyrics = _currentLyrics;
    if (lyrics == null ||
        !lyrics.hasNonLatinScript ||
        lyrics.lines.length <= 1) {
      return;
    }

    final alreadyRomanized =
        lyrics.lines.any((l) => (l.romanizedText ?? '').isNotEmpty);
    if (!alreadyRomanized && !_isRomanizingLyrics) {
      _isRomanizingLyrics = true;
      notifyListeners();

      final targetVideoId = lyrics.videoId;
      final romanized = await _lyricsService.romanizeLyrics(lyrics);
      if (_currentSong?.videoId == targetVideoId) {
        _currentLyrics = romanized;
        final hasAny =
            romanized.lines.any((l) => (l.romanizedText ?? '').isNotEmpty);
        if (!hasAny) {
          _showRomanization = false;
        }
      }
      _isRomanizingLyrics = false;
      notifyListeners();
    }
  }

  void adjustLyricsOffset(int deltaMs) {
    _lyricsOffsetMs = (_lyricsOffsetMs + deltaMs).clamp(-5000, 5000);
    _updateActiveLyricLine(_audioPlayer.position);
    notifyListeners();
  }

  void resetLyricsOffset() {
    _lyricsOffsetMs = 0;
    _updateActiveLyricLine(_audioPlayer.position);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Spotify-style Queue API
  // ---------------------------------------------------------------------------

  /// "Tambahkan ke Antrean": goes to the end of the user's "Berikutnya di antrean" section.
  void addToQueue(ZunifySong song) {
    if (_currentSong == null || _queue.isEmpty) {
      playSong(song);
      return;
    }
    int pos = _currentIndex + 1;
    while (pos < _queue.length && _sources[pos] == QueueSource.user) {
      pos++;
    }
    _queue.insert(pos, song);
    _sources.insert(pos, QueueSource.user);
    _prefetchNext();
    notifyListeners();
  }

  /// "Putar Berikutnya": plays right after the current song.
  void playNextInQueue(ZunifySong song) {
    if (_currentSong == null || _queue.isEmpty) {
      playSong(song);
      return;
    }
    final insertIdx = (_currentIndex + 1).clamp(0, _queue.length);
    _queue.insert(insertIdx, song);
    _sources.insert(insertIdx, QueueSource.user);
    _prefetchNext();
    notifyListeners();
  }

  /// Drag & drop reorder. The moved track adopts the section it was dropped into.
  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    newIndex = newIndex.clamp(0, _queue.length - 1);
    if (oldIndex == newIndex) return;

    final currentSongId = _currentSong?.videoId;
    final movedSong = _queue.removeAt(oldIndex);
    _sources.removeAt(oldIndex);
    _queue.insert(newIndex, movedSong);

    // Adopt neighbour's section so sections stay contiguous
    QueueSource adopted = QueueSource.context;
    if (newIndex - 1 >= 0 && newIndex - 1 < _sources.length) {
      adopted = _sources[newIndex - 1];
      if (_queue[newIndex - 1].videoId == currentSongId &&
          newIndex < _sources.length) {
        adopted = _sources[newIndex];
      }
    } else if (newIndex < _sources.length) {
      adopted = _sources[newIndex];
    }
    _sources.insert(newIndex, adopted);

    if (currentSongId != null) {
      final updatedIdx = _queue.indexWhere((s) => s.videoId == currentSongId);
      if (updatedIdx >= 0) _currentIndex = updatedIdx;
    }
    _prefetchNext();
    notifyListeners();
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    if (index == _currentIndex) return; // never remove the playing track
    _queue.removeAt(index);
    _sources.removeAt(index);
    if (index < _currentIndex) _currentIndex--;
    _prefetchNext();
    notifyListeners();
  }

  /// Clears only the user-added "Berikutnya di antrean" section (like Spotify).
  void clearUserQueue() {
    for (int i = _queue.length - 1; i > _currentIndex; i--) {
      if (_sources[i] == QueueSource.user) {
        _queue.removeAt(i);
        _sources.removeAt(i);
      }
    }
    notifyListeners();
  }

  /// Clears everything after the current track.
  void clearUpcomingQueue() {
    if (_queue.length <= _currentIndex + 1) return;
    _queue.removeRange(_currentIndex + 1, _queue.length);
    _sources.removeRange(_currentIndex + 1, _sources.length);
    notifyListeners();
  }

  /// Tapping an upcoming track jumps to it; skipped user-queued tracks are consumed.
  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= _queue.length || index == _currentIndex) return;
    if (index > _currentIndex) {
      for (int i = index - 1; i > _currentIndex; i--) {
        if (_sources[i] == QueueSource.user) {
          _queue.removeAt(i);
          _sources.removeAt(i);
          index--;
        }
      }
    }
    await _playAt(index);
  }

  Future<void> setAutoplayEnabled(bool enabled) async {
    _autoplayEnabled = enabled;
    if (!enabled) {
      for (int i = _queue.length - 1; i > _currentIndex; i--) {
        if (_sources[i] == QueueSource.autoplay) {
          _queue.removeAt(i);
          _sources.removeAt(i);
        }
      }
    } else {
      _maybeFillAutoplay();
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('autoplay_enabled', enabled);
  }

  /// Spotify Smart Shuffle: reshuffles both playlist context AND autoplay radio tracks
  /// with artist spacing (user-queued tracks always stay first).
  void toggleShuffle() async {
    _shuffleEnabled = !_shuffleEnabled;
    if (_queue.isNotEmpty) {
      if (_shuffleEnabled) {
        _shuffleUpcomingContext();
      } else {
        _restoreContextOrder();
      }
    }
    _prefetchNext();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('shuffle_enabled', _shuffleEnabled);
  }

  List<ZunifySong> _smartShuffleWithArtistSpacing(
    List<ZunifySong> items, {
    String? avoidFirstVideoId,
    String? previousArtistKey,
  }) {
    if (items.length <= 1) return List<ZunifySong>.from(items);
    final pool = List<ZunifySong>.from(items)..shuffle(_random);
    final out = <ZunifySong>[];
    String lastArt = previousArtistKey ?? '';

    while (pool.isNotEmpty) {
      int pickIdx = pool.indexWhere((s) {
        final ak = _artistKey(s.artist);
        if (out.isEmpty &&
            avoidFirstVideoId != null &&
            pool.length > 1 &&
            s.videoId == avoidFirstVideoId) {
          return false;
        }
        return ak != lastArt;
      });
      if (pickIdx < 0 && out.isEmpty && avoidFirstVideoId != null) {
        pickIdx = pool.indexWhere((s) => s.videoId != avoidFirstVideoId);
      }
      if (pickIdx < 0) pickIdx = 0;

      final chosen = pool.removeAt(pickIdx);
      out.add(chosen);
      lastArt = _artistKey(chosen.artist);
    }
    return out;
  }

  void _shuffleUpcomingContext() {
    final start = _currentIndex + 1;
    if (start >= _queue.length) return;
    final userItems = <ZunifySong>[];
    final contextItems = <ZunifySong>[];
    final autoplayItems = <ZunifySong>[];
    for (int i = start; i < _queue.length; i++) {
      switch (_sources[i]) {
        case QueueSource.user:
          userItems.add(_queue[i]);
          break;
        case QueueSource.context:
          contextItems.add(_queue[i]);
          break;
        case QueueSource.autoplay:
          autoplayItems.add(_queue[i]);
          break;
      }
    }

    final anchorArtist = userItems.isNotEmpty
        ? _artistKey(userItems.last.artist)
        : (_currentSong != null ? _artistKey(_currentSong!.artist) : '');

    final shuffledContext = _smartShuffleWithArtistSpacing(
      contextItems,
      avoidFirstVideoId:
          contextItems.length > 1 ? contextItems.first.videoId : null,
      previousArtistKey: anchorArtist,
    );

    final afterContextArtist = shuffledContext.isNotEmpty
        ? _artistKey(shuffledContext.last.artist)
        : anchorArtist;

    final shuffledAutoplay = _smartShuffleWithArtistSpacing(
      autoplayItems,
      avoidFirstVideoId:
          autoplayItems.length > 1 ? autoplayItems.first.videoId : null,
      previousArtistKey: afterContextArtist,
    );

    _rebuildUpcoming(userItems, shuffledContext, shuffledAutoplay);
  }

  void _restoreContextOrder() {
    if (_currentSong == null) return;
    final start = _currentIndex + 1;
    if (start >= _queue.length) return;
    final userItems = <ZunifySong>[];
    final autoplayItems = <ZunifySong>[];
    final upcomingContextIds = <String>{};
    final upcomingAutoplayIds = <String>{};
    for (int i = start; i < _queue.length; i++) {
      if (_sources[i] == QueueSource.user) {
        userItems.add(_queue[i]);
      } else if (_sources[i] == QueueSource.autoplay) {
        autoplayItems.add(_queue[i]);
        upcomingAutoplayIds.add(_queue[i].videoId);
      } else {
        upcomingContextIds.add(_queue[i].videoId);
      }
    }

    final orderedContext = <ZunifySong>[];
    if (_originalContextOrder.length > 1 && upcomingContextIds.isNotEmpty) {
      final originalPos = _originalContextOrder
          .indexWhere((s) => s.videoId == _currentSong!.videoId);
      if (originalPos >= 0) {
        orderedContext.addAll(
          _originalContextOrder
              .sublist(originalPos + 1)
              .where((s) => upcomingContextIds.contains(s.videoId)),
        );
      }
      for (final s in _originalContextOrder) {
        if (upcomingContextIds.contains(s.videoId) &&
            !orderedContext.any((e) => e.videoId == s.videoId)) {
          orderedContext.add(s);
        }
      }
    }

    List<ZunifySong> orderedAutoplay = autoplayItems;
    if (_originalAutoplayOrder.isNotEmpty && upcomingAutoplayIds.isNotEmpty) {
      final restored = _originalAutoplayOrder
          .where((s) => upcomingAutoplayIds.contains(s.videoId))
          .toList();
      for (final s in autoplayItems) {
        if (!restored.any((e) => e.videoId == s.videoId)) {
          restored.add(s);
        }
      }
      orderedAutoplay = restored;
    }

    _rebuildUpcoming(userItems, orderedContext, orderedAutoplay);
  }

  void _rebuildUpcoming(
    List<ZunifySong> userItems,
    List<ZunifySong> contextItems,
    List<ZunifySong> autoplayItems,
  ) {
    final start = _currentIndex + 1;
    _queue = [
      ..._queue.sublist(0, start),
      ...userItems,
      ...contextItems,
      ...autoplayItems,
    ];
    _sources = [
      ..._sources.sublist(0, start),
      ...List.filled(userItems.length, QueueSource.user),
      ...List.filled(contextItems.length, QueueSource.context),
      ...List.filled(autoplayItems.length, QueueSource.autoplay),
    ];
  }

  void cycleRepeatMode() async {
    _repeatMode = (_repeatMode + 1) % 3;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('repeat_mode', _repeatMode);
  }

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------

  /// Starts playing [song]. If [customQueue] has multiple tracks it becomes the new context
  /// (e.g. a playlist or mood mix) named [contextName]. If [customQueue] is empty or a single
  /// track (e.g. tapped from Search or Quick Picks), it starts a Spotify-style Genre Radio
  /// around [song] while preserving any user-queued tracks.
  Future<void> playSong(
    ZunifySong song, {
    List<ZunifySong>? customQueue,
    String? contextName,
  }) async {
    // Preserve any manually queued user tracks ("Tambahkan ke Antrean" / "Putar Berikutnya")
    final userTracks = <ZunifySong>[];
    for (int i = _currentIndex + 1; i < _queue.length && i < _sources.length; i++) {
      if (_sources[i] == QueueSource.user && _queue[i].videoId != song.videoId) {
        userTracks.add(_queue[i]);
      }
    }

    if (customQueue != null && customQueue.length > 1) {
      final ctx = <ZunifySong>[];
      final seen = <String>{};
      for (final s in customQueue) {
        if (seen.add(s.videoId)) ctx.add(s);
      }
      if (!seen.contains(song.videoId)) ctx.insert(0, song);

      _originalContextOrder = List.from(ctx);
      _originalAutoplayOrder = [];
      _isRadioSession = false;
      _contextName = contextName ?? 'Daftar putar';

      if (_shuffleEnabled) {
        final restRaw = ctx
            .where((s) =>
                s.videoId != song.videoId &&
                !userTracks.any((u) => u.videoId == s.videoId))
            .toList();
        final rest = _smartShuffleWithArtistSpacing(
          restRaw,
          previousArtistKey: _artistKey(song.artist),
        );
        _queue = [song, ...userTracks, ...rest];
        _sources = [
          QueueSource.context,
          ...List.filled(userTracks.length, QueueSource.user),
          ...List.filled(rest.length, QueueSource.context),
        ];
        _currentIndex = 0;
      } else {
        final songIdx = ctx.indexWhere((s) => s.videoId == song.videoId);
        final before = ctx.sublist(0, songIdx + 1);
        final after = ctx
            .sublist(songIdx + 1)
            .where((s) => !userTracks.any((u) => u.videoId == s.videoId))
            .toList();
        _queue = [...before, ...userTracks, ...after];
        _sources = [
          ...List.filled(before.length, QueueSource.context),
          ...List.filled(userTracks.length, QueueSource.user),
          ...List.filled(after.length, QueueSource.context),
        ];
        _currentIndex = before.length - 1;
      }
    } else {
      // Single-song playback (e.g. from Search or Quick Picks):
      // Start fresh Spotify-style Genre & Mood Radio around `song`
      _queue = [song, ...userTracks];
      _sources = [
        QueueSource.context,
        ...List.filled(userTracks.length, QueueSource.user),
      ];
      _currentIndex = 0;
      _originalContextOrder = [song];
      _originalAutoplayOrder = [];
      _isRadioSession = true;
      _contextName = contextName ?? 'Radio ${song.title}';
      _isFetchingAutoplay = false;
      _autoplayToken++;
    }
    await _playAt(_currentIndex);
  }

  Future<void> _playAt(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _currentIndex = index;
    await _startPlayback(_queue[index]);
  }

  Future<void> _startPlayback(
    ZunifySong song, {
    Duration? initialPosition,
  }) async {
    _flushListenLog();
    final bool wasPlayingBeforeSwitch =
        _audioPlayer.playing && !_isDualDeckOverlapping;
    _cancelDualDeckOverlap(clearPreCue: true, restoreVolume: false);
    _needsInitialLoadForResume = false;
    _savedResumePos = Duration.zero;
    final token = ++_playToken;

    // Start silky cosine fade-out on outgoing track ONLY when app is in foreground
    // (when user is outside the app, Android Doze can stall multi-step volume timers!)
    final Future<void> outgoingFadeFuture =
        (wasPlayingBeforeSwitch && _isAppInForeground)
            ? _smoothFadeOutBeforeSwitch(token: token, durationMs: 240)
            : Future<void>.value();

    _isLoadingTrack = true;
    _currentSong = song;
    _abLoopStart = null;
    _abLoopEnd = null;
    _activeLyricIndex = -1;
    _lyricsOffsetMs = 0;
    notifyListeners();

    if (song.highResArtUrl.isNotEmpty) {
      unawaited(
        _themeProvider.updateDynamicColorFromImage(
          CachedNetworkImageProvider(song.highResArtUrl),
        ),
      );
    }

    unawaited(_loadLyricsForSong(song));
    _rememberInHistory(song);
    _maybeFillAutoplay();

    try {
      final offlineCopy = _libraryProvider.getDownloadedSong(song.videoId);
      final mediaItemTag = MediaItem(
        id: song.videoId,
        album: song.album.isNotEmpty ? song.album : 'Zunify Music',
        title: song.title,
        artist: song.artist,
        duration: song.duration,
        artUri: offlineCopy?.localArtPath != null
            ? Uri.file(offlineCopy!.localArtPath!)
            : Uri.parse(song.highResArtUrl),
      );
      _audioHandler?.updateNowPlayingMediaItem(mediaItemTag);

      if (_audioQualityTier == 'auto' &&
          (offlineCopy == null || offlineCopy.localFilePath == null)) {
        await _refreshNetworkType();
      }
      final targetTier = effectiveQualityTier;

      final cachedHit = (offlineCopy != null && offlineCopy.localFilePath != null)
          ? null
          : await AudioCacheService.instance.getCachedTrack(
              song.videoId,
              requestedTier: targetTier,
            );
      if (token != _playToken) return;

      if (offlineCopy != null && offlineCopy.localFilePath != null) {
        final isOfflineFlac =
            offlineCopy.localFilePath!.toLowerCase().endsWith('.flac');
        _activeAudioFormatBadge =
            isOfflineFlac ? 'Offline • FLAC Lossless' : 'Offline • Tinggi';
        await outgoingFadeFuture;
        if (token != _playToken) return;
        try {
          if (_audioPlayer.playing) await _audioPlayer.stop();
        } catch (_) {}
        await _audioPlayer.setFilePath(offlineCopy.localFilePath!);
      } else if (cachedHit != null) {
        _activeAudioFormatBadge = _audioQualityTier == 'auto'
            ? 'Auto • ${cachedHit.formatBadge}'
            : cachedHit.formatBadge;
        await outgoingFadeFuture;
        if (token != _playToken) return;
        try {
          if (_audioPlayer.playing) await _audioPlayer.stop();
        } catch (_) {}
        await _audioPlayer.setFilePath(cachedHit.filePath);
      } else {
        if (_offlineModeEnabled) {
          await outgoingFadeFuture;
          _isLoadingTrack = false;
          notifyListeners();
          return;
        }
        var resolvedStream = await _ytMusicService.resolveAudioStream(
          song.videoId,
          highQuality: targetTier == 'high' || targetTier == 'lossless',
          qualityTier: targetTier,
          song: song,
          preferHiRes: _hiRes24BitEnabled,
        );
        if (token != _playToken) return; // user already skipped elsewhere
        if (resolvedStream == null) {
          await outgoingFadeFuture;
          _isLoadingTrack = false;
          notifyListeners();
          return;
        }

        final br = resolvedStream.bitrateKbps > 0
            ? resolvedStream.bitrateKbps
            : (targetTier == 'high' || targetTier == 'lossless'
                ? 160
                : (targetTier == 'standard' ? 128 : 64));
        final baseLabel = resolvedStream.formatLabel ?? '$br kbps';
        _activeAudioFormatBadge = _audioQualityTier == 'auto'
            ? 'Auto • $baseLabel'
            : baseLabel;

        await outgoingFadeFuture;
        if (token != _playToken) return;
        try {
          if (_audioPlayer.playing) await _audioPlayer.stop();
        } catch (_) {}

        try {
          await _audioPlayer.setAudioSource(
            AudioSource.uri(
              resolvedStream.url,
              headers: resolvedStream.headers,
            ),
          );
          AudioCacheService.instance.cacheInBackground(
            videoId: song.videoId,
            uri: resolvedStream.url,
            formatBadge: baseLabel,
            qualityTier: targetTier,
            headers: resolvedStream.headers,
          );
        } catch (_) {
          // If Hi-Res 24-bit DASH fails to open, try 16-bit BTS FLAC first, then YT Music High!
          if (resolvedStream.isLossless) {
            ResolvedAudioStream? fallback;
            if (resolvedStream.isDashManifest) {
              fallback = await _ytMusicService.resolveAudioStream(
                song.videoId,
                highQuality: true,
                qualityTier: 'lossless',
                song: song,
                preferHiRes: false,
              );
            }
            fallback ??= await _ytMusicService.resolveAudioStream(
              song.videoId,
              highQuality: true,
              qualityTier: 'high',
            );
            if (token != _playToken) return;
            if (fallback != null) {
              resolvedStream = fallback;
              final fbr = fallback.bitrateKbps > 0 ? fallback.bitrateKbps : 160;
              _activeAudioFormatBadge = fallback.formatLabel ?? '$fbr kbps';
              await _audioPlayer.setAudioSource(
                AudioSource.uri(
                  fallback.url,
                  headers: fallback.headers,
                ),
              );
            } else {
              rethrow;
            }
          } else if (resolvedStream.hlsUrl != null) {
            try {
              await _audioPlayer.setAudioSource(
                HlsAudioSource(
                  resolvedStream.hlsUrl!,
                  headers: resolvedStream.headers,
                ),
              );
            } catch (_) {
              await _audioPlayer.setUrl(resolvedStream.url.toString());
            }
          } else {
            await _audioPlayer.setUrl(resolvedStream.url.toString());
          }
        }
      }

      if (token != _playToken) return;

      // Guarantee all native DSP effects (EQ, Bass, Reverb, Balance, Loudness) bind to the live session!
      final liveSessionId = _audioPlayer.androidAudioSessionId;
      if (liveSessionId != null && liveSessionId > 0) {
        unawaited(_syncAllDspToSession(liveSessionId));
      }

      _isLoadingTrack = false;
      _trackPlayStartedAt = DateTime.now();
      final wasCrossfaded = _crossfadeTriggeredForCurrent || _isCrossfadingHandoff;
      _crossfadeTriggeredForCurrent = false;
      _isCrossfadingHandoff = false;
      // Always re-confirm Android AudioFocus before starting playback (prevents background silence!)
      await _audioHandler?.ensureAudioSessionActive();
      if (!_isSleepFadingOut) {
        if (!_isAppInForeground) {
          // Background/Doze-safe: set full volume immediately so Doze can never freeze a fade timer at 0.0!
          _fadeInTimer?.cancel();
          _inCrossfadeOut = false;
          await _audioPlayer.setVolume(1.0);
        } else if (wasCrossfaded && _crossfadeSeconds > 0) {
          _startSmoothFadeIn();
        } else {
          // Gentle fade-in in foreground so new songs enter smoothly instead of jumping abruptly
          _startSmoothFadeIn(durationMs: wasPlayingBeforeSwitch ? 400 : 300);
        }
      }
      if (hasCustomSpeedOrPitch) {
        unawaited(_audioPlayer.setSpeed(_playbackSpeed));
        unawaited(_audioPlayer.setPitch(_playbackPitch));
      }
      unawaited(
        _audioPlayer
            .setSkipSilenceEnabled(_skipSilenceEnabled)
            .catchError((_) {}),
      );
      if (initialPosition != null && initialPosition > Duration.zero) {
        try {
          await _audioPlayer.seek(initialPosition);
        } catch (_) {}
      }
      notifyListeners();
      unawaited(_audioPlayer.play());
      _armAudioOutputWatchdog(delayMs: _isAppInForeground ? 850 : 450);
      unawaited(_libraryProvider.addToRecentlyPlayed(song));
      unawaited(_persistResumeState(force: true));

      _prefetchNext();
      _maybeFillAutoplay();
    } catch (_) {
      if (token == _playToken) {
        _isLoadingTrack = false;
        _crossfadeTriggeredForCurrent = false;
        _isCrossfadingHandoff = false;
        if (!_isSleepFadingOut) {
          _audioPlayer.setVolume(1.0);
        }
        notifyListeners();
      }
    }
  }

  void _prefetchNext() {
    if (_offlineModeEnabled) return;
    final targetTier = effectiveQualityTier;
    // Prefetch up to 2 upcoming tracks so consecutive skips & crossfades have 0ms stream wait
    for (int offset = 1; offset <= 2; offset++) {
      if (_currentIndex + offset < _queue.length) {
        final upcoming = _queue[_currentIndex + offset];
        if (!_libraryProvider.isDownloaded(upcoming.videoId)) {
          _ytMusicService.prefetchNextSongStream(
            upcoming.videoId,
            highQuality: targetTier == 'high' || targetTier == 'lossless',
            qualityTier: targetTier,
            song: upcoming,
            preferHiRes: _hiRes24BitEnabled,
          );
        }
      }
    }
  }

  /// Loads synced lyrics (offline cache first). Translation only on button tap.
  Future<void> _loadLyricsForSong(
    ZunifySong song, {
    bool forceRefresh = false,
  }) async {
    _isLoadingLyrics = true;
    _isTranslatingLyrics = false;
    _showTranslation = false;
    _isRomanizingLyrics = false;
    _showRomanization = false;
    _currentLyrics = null;
    notifyListeners();

    if (!forceRefresh) {
      final cached = await _downloadService.getOfflineCachedLyrics(song.videoId);
      if (cached != null && cached.lines.length > 1) {
        if (_currentSong?.videoId != song.videoId) return;
        _currentLyrics = _sanitizeLyrics(cached);
        _isLoadingLyrics = false;
        _updateActiveLyricLine(_audioPlayer.position);
        _startLyricsTicker();
        notifyListeners();
        return;
      }
    }

    if (_offlineModeEnabled) {
      _isLoadingLyrics = false;
      notifyListeners();
      return;
    }

    // Use real player duration when song metadata duration is missing/0
    final effectiveDurSec = song.durationSeconds > 15
        ? song.durationSeconds
        : (_audioPlayer.duration?.inSeconds ?? 0);
    final querySong = effectiveDurSec != song.durationSeconds && effectiveDurSec > 15
        ? song.copyWith(durationSeconds: effectiveDurSec)
        : song;

    final rawLyrics = await _lyricsService.fetchRawLyricsInstant(
      querySong,
      forceRefresh: forceRefresh,
    );
    if (_currentSong?.videoId != song.videoId) return;

    _currentLyrics = _sanitizeLyrics(rawLyrics);
    _isLoadingLyrics = false;
    _updateActiveLyricLine(_audioPlayer.position);
    _startLyricsTicker();
    notifyListeners();
  }

  /// Manual or automatic retry when lyrics failed/returned empty on initial load.
  Future<void> retryLoadLyrics() async {
    final song = _currentSong;
    if (song == null || _isLoadingLyrics) return;
    await _loadLyricsForSong(song, forceRefresh: true);
  }

  /// Sorts lines by time, trims whitespace and collapses repeated empty gaps,
  /// so the lyric list is always tidy and the binary search stays correct.
  SyncedLyrics _sanitizeLyrics(SyncedLyrics lyrics) {
    final sorted = List<LyricLine>.from(lyrics.lines);
    if (lyrics.isSynced) {
      sorted.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
    final cleaned = <LyricLine>[];
    for (final line in sorted) {
      final text = line.originalText.trim();
      final isGap = text.isEmpty;
      if (isGap) {
        if (cleaned.isEmpty || cleaned.last.originalText.isEmpty) continue;
      }
      cleaned.add(line.copyWith(originalText: text));
    }
    while (cleaned.isNotEmpty && cleaned.last.originalText.isEmpty) {
      cleaned.removeLast();
    }
    // Ensure offline cached lyrics with >= 3.5s intro also have the 3-dot intro row
    if (lyrics.isSynced &&
        cleaned.isNotEmpty &&
        cleaned.first.timestamp.inMilliseconds >= 3500 &&
        !cleaned.first.originalText.contains('•')) {
      cleaned.insert(
        0,
        LyricLine(
          timestamp: Duration.zero,
          endTimeMs: cleaned.first.timestamp.inMilliseconds,
          originalText: '♪ • • • ♪',
        ),
      );
    }
    return lyrics.copyWith(lines: cleaned);
  }

  Future<void> togglePlayPause() async {
    if (_needsInitialLoadForResume && _currentSong != null) {
      final resumeAt = _savedResumePos;
      await _startPlayback(_currentSong!, initialPosition: resumeAt);
      return;
    }
    if (_audioPlayer.playing) {
      _cancelDualDeckOverlap(clearPreCue: false);
      await _audioPlayer.pause();
      unawaited(_persistResumeState(force: true));
    } else {
      await _audioHandler?.ensureAudioSessionActive();
      if (!_isSleepFadingOut && !_inCrossfadeOut) {
        await _audioPlayer.setVolume(1.0);
      }
      await _audioPlayer.play();
      _armAudioOutputWatchdog(delayMs: 500);
    }
    notifyListeners();
  }

  /// Next track. [fromCompletion] is true when the song ended naturally;
  /// otherwise it is a user skip, which feeds the taste algorithm.
  Future<void> playNext({bool fromCompletion = false}) async {
    if (_queue.isEmpty) return;

    if (!fromCompletion) {
      _crossfadeTriggeredForCurrent = false;
      _isCrossfadingHandoff = false;
      _registerSkipSignal();
    }

    if (_currentIndex + 1 < _queue.length) {
      // If the next track is already pre-cued on the standby deck & we're playing,
      // glide straight into it with a silky 850ms Dual-Deck Equal-Power Crossfade!
      final nextIdx = _currentIndex + 1;
      final nextSong = _queue[nextIdx];
      if (!fromCompletion &&
          _audioPlayer.playing &&
          !_isDualDeckOverlapping &&
          !_isSleepFadingOut &&
          _preCuedReady &&
          _preCuedSong?.videoId == nextSong.videoId) {
        _startTrueDualDeckOverlap(
          durationMs: 850,
          nextIndex: nextIdx,
          nextSong: nextSong,
          nextBadge: _preCuedFormatBadge ?? '160 kbps',
        );
        return;
      }
      await _playAt(nextIdx);
      return;
    }

    if (_repeatMode == 1 && _queue.isNotEmpty) {
      await _playAt(0);
      return;
    }

    if (_autoplayEnabled && _currentSong != null && !_offlineModeEnabled) {
      await _appendAutoplayRecommendations();
      if (_currentIndex + 1 < _queue.length) {
        await _playAt(_currentIndex + 1);
        return;
      }
    }

    // End of everything: stop at the beginning of the last track
    await _audioPlayer.pause();
    await _audioPlayer.seek(Duration.zero);
    notifyListeners();
  }

  Future<void> playPrevious() async {
    if (_needsInitialLoadForResume) {
      if (_currentIndex > 0) {
        await _playAt(_currentIndex - 1);
      } else if (_currentSong != null) {
        await _startPlayback(_currentSong!, initialPosition: Duration.zero);
      }
      return;
    }
    if (_audioPlayer.position.inSeconds > 3) {
      await _audioPlayer.seek(Duration.zero);
      return;
    }
    if (_currentIndex > 0) {
      await _playAt(_currentIndex - 1);
    } else if (_repeatMode == 1 && _queue.isNotEmpty) {
      await _playAt(_queue.length - 1);
    } else {
      await _audioPlayer.seek(Duration.zero);
    }
  }

  Future<void> seekTo(Duration position) async {
    if (_needsInitialLoadForResume) {
      _savedResumePos = position;
      notifyListeners();
      unawaited(_persistResumeState(force: true));
      return;
    }
    _crossfadeTriggeredForCurrent = false;
    _isCrossfadingHandoff = false;
    _cancelDualDeckOverlap(clearPreCue: false);
    if (!_isSleepFadingOut) {
      _fadeInTimer?.cancel();
      _audioPlayer.setVolume(1.0);
    }
    await _audioPlayer.seek(position);
    _updateActiveLyricLine(position);
  }

  // ---------------------------------------------------------------------------
  // Spotify-Authentic Genre, Region & Listener Mood Queue Engine
  // ---------------------------------------------------------------------------
  static const Set<String> _indoCoreArtists = {
    'hindia',
    'bernadya',
    'mahalini',
    'tulus',
    'nadin amizah',
    'juicy luicy',
    'sal priadi',
    'pamungkas',
    'feast',
    '.feast',
    'lomba sihir',
    'perunggu',
    'reality club',
    'gangga',
    'ardhito pramono',
    'tiara andini',
    'lyodra',
    'ziva magnolya',
    'rizky febian',
    'keisya levronka',
    'fiersa besari',
    'fourtwnty',
    'payung teduh',
    'float',
    'soegi bornean',
    'daun jatuh',
    'idgitaf',
    'dere',
    'kunto aji',
    'yura yunita',
    'raisa',
    'isyana sarasvati',
    'afgan',
    'rossa',
    'glenn fredly',
    'chrisye',
    'sheila on 7',
    'dewa 19',
    'peterpan',
    'noah',
    'ungu',
    'kerispatih',
    'samsons',
    'ada band',
    'padi',
    'kahitna',
    'maliq',
    'hivi!',
    'hivi',
    'vierratale',
    'vierra',
    'last child',
    'virgoun',
    'armada',
    'd\'masiv',
    'dmasiv',
    'geisha',
    'kotak',
    'nidji',
    'letto',
    'andra and the backbone',
    'slank',
    'iwan fals',
    'for revenge',
    'stand here alone',
    'pee wee gaskins',
    'barasuara',
    'efek rumah kaca',
    'danilla',
    'diskoria',
    'dipha barus',
    'weird genius',
    'ghea indrawari',
    'fabio asher',
    'anggis devaki',
    'nyoman paul',
    'rony parulian',
    'salma salsabil',
    'budi doremi',
    'raim laode',
    'batas senja',
    'meiska',
    'dudy oris',
    'cakra khan',
    'judika',
    'andmesh',
    'bilal indrajaya',
    'teddy adhitya',
    'petra sihombing',
    'rendy pandugo',
    'oslo ibrahim',
    'coldiac',
    'the overtunes',
    'ran',
    'naff',
    'repvblik',
    'utopia',
    'cokelat',
    'gigi',
    'ari lasso',
    'once mekel',
    'bunga citra lestari',
    'maudy ayunda',
    'marion jola',
    'rizwan fadilah',
    'adrian khalif',
    'jkt48',
  };

  static const Set<String> _jpopCoreArtists = {
    'yoasobi',
    'ado',
    'kenshi yonezu',
    'fujii kaze',
    'imase',
    'radwimps',
    'aimyon',
    'official hige dandism',
    'mrs. green apple',
    'vaundy',
    'yorushika',
    'zutomayo',
    'eve',
    'king gnu',
    'creepy nuts',
    'tatsuya kitani',
    'yuuri',
    'back number',
    'one ok rock',
    'kana-boon',
    'bump of chicken',
    'ikimonogakari',
    'utada hikaru',
    'milet',
    'aimer',
    'babymetal',
    'kessoku band',
  };

  static const Set<String> _kpopCoreArtists = {
    'bts',
    'blackpink',
    'newjeans',
    'aespa',
    'ive',
    'le sserafim',
    'twice',
    'stray kids',
    'enhypen',
    'txt',
    'tomorrow x together',
    'exo',
    'nct',
    'red velvet',
    'itzy',
    '(g)i-dle',
    'babymonster',
    'illit',
    'kiss of life',
    'day6',
    'wave to earth',
    'iu',
    'taeyeon',
    'jungkook',
    'jimin',
    'jennie',
    'rosé',
    'jisoo',
    'treasure',
    'ateez',
    'bol4',
    'akmu',
    '10cm',
    'heize',
    'crush',
    'bigbang',
    '2ne1',
    'stayc',
    'nmixx',
  };

  static final RegExp _indoWordsRegex = RegExp(
    r'\b(aku|kamu|kau|kita|yang|dan|dari|untuk|dengan|dalam|tak|tidak|bukan|jangan|sudah|telah|masih|hanya|karena|jika|bila|kalau|saat|ketika|sampai|hingga|cinta|hati|rasa|rindu|luka|pergi|pulang|kembali|hilang|tinggal|kenangan|malam|pagi|senja|hujan|langit|bumi|dunia|hidup|mati|bahagia|sedih|kecewa|maaf|terima kasih|selamat|jalan|rumah|kota|sendiri|bersama|selamanya|tentang|sebuah|kisah|cerita|jiwa|ragu|percaya|harapan|mimpi|bayang|peluk|genggam|langkah|waktu|mengapa|kenapa|bagaimana|tanpa|bersamamu|untukmu|padamu|cintaku|hatiku|diriku|dirimu)\b',
  );

  static final RegExp _cjkRegex = RegExp(r'[\u3040-\u30ff\u4e00-\u9fff]');
  static final RegExp _hangulRegex = RegExp(r'[\uac00-\ud7af]');

  static final RegExp _djRemixRegex = RegExp(
    r'(\bdj\b|jedag\s*jedug|\bjj\b|funkot|full\s*bass|mengpane|slowed|sped\s*up|nightcore|bootleg|thailand\s*style|viral\s*tiktok|remix)',
  );

  static final RegExp _koploRegex = RegExp(
    r'(denny caknan|happy asmara|guyon waton|ndarboy|aftershine|gilga sahid|masdddho|\bndx\b|koplo|campursari|dangdut|ambyar)',
  );

  _VibeProfile _inferVibeProfile(ZunifySong s) {
    final titleLower = s.title.toLowerCase();
    final artistLower = s.artist.toLowerCase();
    final aKey = _artistKey(s.artist);
    final combined = '$titleLower $artistLower ${s.album.toLowerCase()}';

    // 1. Detect specialized pockets first (DJ/Remix & Koplo/Dangdut)
    if (_djRemixRegex.hasMatch(combined)) {
      return const _VibeProfile(
        _MusicRegion.electronicDj,
        _MusicMood.electronicParty,
      );
    }
    if (_koploRegex.hasMatch(combined)) {
      return const _VibeProfile(
        _MusicRegion.koploDangdut,
        _MusicMood.upbeatPop,
      );
    }

    // 2. Detect Region / Language Pocket
    _MusicRegion region = _MusicRegion.western;
    if (_hangulRegex.hasMatch(combined) ||
        _kpopCoreArtists.contains(aKey) ||
        _kpopCoreArtists.any((k) => k.length >= 4 && artistLower.contains(k))) {
      region = _MusicRegion.kpop;
    } else if (_cjkRegex.hasMatch(combined) ||
        _jpopCoreArtists.contains(aKey) ||
        _jpopCoreArtists.any((j) => j.length >= 4 && artistLower.contains(j))) {
      region = _MusicRegion.jpop;
    } else if (_indoCoreArtists.contains(aKey) ||
        _indoCoreArtists.any((id) => id.length >= 5 && artistLower.contains(id)) ||
        _indoWordsRegex.hasMatch(titleLower)) {
      region = _MusicRegion.indo;
    }

    // 3. Detect Mood / Genre Pocket
    _MusicMood mood = _MusicMood.upbeatPop;
    final isGalauLex = RegExp(
      r'\b(galau|luka|pergi|hilang|usai|pisah|kecewa|air mata|menangis|sendiri|hampa|trauma|sial|runtuh|evaluasi|membasuh|untungnya|satu bulan|lama-lama|tak segampang|pesan terakhir|sisa rasa|bohongi hati|mati-matian|heartbreak|sad|lonely|tears|broken|cry|goodbye|miss you|without you|glimpse of us|someone like you|all too well|drivers license|traitor|happier|acoustic|akustik|piano|ballad)\b',
    ).hasMatch(combined);
    final isGalauArtist = const {
      'bernadya',
      'nadin amizah',
      'mahalini',
      'fiersa besari',
      'daun jatuh',
      'soegi bornean',
      'virgoun',
      'last child',
      'kerispatih',
      'rossa',
      'glenn fredly',
      'adele',
      'olivia rodrigo',
      'lewis capaldi',
      'sam smith',
      'conan gray',
      'gracie abrams',
      'phoebe bridgers',
      'cigarettes after sex',
      'joji',
      'fabio asher',
      'anggis devaki',
      'meiska',
      'raisa',
    }.contains(aKey);

    final isIndieChillArtist = const {
      'hindia',
      'pamungkas',
      'sal priadi',
      'kunto aji',
      'payung teduh',
      'fourtwnty',
      'perunggu',
      'lomba sihir',
      'reality club',
      'ardhito pramono',
      'bilal indrajaya',
      'danilla',
      'float',
      'gangga',
      'juicy luicy',
      'wave to earth',
      'daniel caesar',
      'keshi',
      'rex orange county',
      'clairo',
      'beabadoobee',
      'men i trust',
      'mac demarco',
      'arctic monkeys',
      'the 1975',
      'lany',
      'niki',
      'frank ocean',
      'laufey',
    }.contains(aKey);

    final isRockBandArtist = const {
      'sheila on 7',
      'dewa 19',
      'noah',
      'peterpan',
      'padi',
      'gigi',
      'cokelat',
      'kotak',
      'nidji',
      'd\'masiv',
      'dmasiv',
      'armada',
      'ungu',
      'samsons',
      '.feast',
      'feast',
      'barasuara',
      'pee wee gaskins',
      'for revenge',
      'linkin park',
      'green day',
      'my chemical romance',
      'paramore',
      'bring me the horizon',
      'nirvana',
      'queen',
      'oasis',
      'coldplay',
      'imagine dragons',
      'maroon 5',
      'one ok rock',
      'radwimps',
      'day6',
    }.contains(aKey);

    final isRnbGrooveArtist = const {
      'tulus',
      'maliq',
      'ran',
      'hivi!',
      'hivi',
      'diskoria',
      'adrian khalif',
      'rizky febian',
      'marion jola',
      'the weeknd',
      'bruno mars',
      'silk sonic',
      'chris brown',
      'drake',
      'kendrick lamar',
      'travis scott',
      'post malone',
      'sza',
      'ariana grande',
      'justin bieber',
      'khalid',
      'giveon',
      'brent faiyaz',
    }.contains(aKey);

    if (isGalauLex || isGalauArtist) {
      mood = _MusicMood.galauBallad;
    } else if (isIndieChillArtist ||
        RegExp(r'\b(chill|lofi|senja|indie|coffee|malam)\b')
            .hasMatch(combined)) {
      mood = _MusicMood.indieChill;
    } else if (isRockBandArtist ||
        RegExp(r'\b(rock|metal|punk|band|anthem)\b').hasMatch(combined)) {
      mood = _MusicMood.rockBand;
    } else if (isRnbGrooveArtist ||
        RegExp(r'\b(r&b|rnb|soul|groove|hip hop|rap)\b').hasMatch(combined)) {
      mood = _MusicMood.rnbGroove;
    }

    return _VibeProfile(region, mood);
  }

  bool _areMoodsCompatible(_MusicMood a, _MusicMood b) {
    if (a == b) return true;
    if ((a == _MusicMood.galauBallad && b == _MusicMood.indieChill) ||
        (b == _MusicMood.galauBallad && a == _MusicMood.indieChill)) {
      return true;
    }
    if ((a == _MusicMood.indieChill && b == _MusicMood.rnbGroove) ||
        (b == _MusicMood.indieChill && a == _MusicMood.rnbGroove)) {
      return true;
    }
    if ((a == _MusicMood.upbeatPop && b == _MusicMood.rnbGroove) ||
        (b == _MusicMood.upbeatPop && a == _MusicMood.rnbGroove)) {
      return true;
    }
    if ((a == _MusicMood.indieChill && b == _MusicMood.rockBand) ||
        (b == _MusicMood.indieChill && a == _MusicMood.rockBand)) {
      return true;
    }
    return false;
  }

  void _maybeFillAutoplay() {
    if (_offlineModeEnabled || _repeatMode == 1) return;
    if (!_autoplayEnabled && !(_isRadioSession && upcomingCount == 0)) return;
    if (upcomingCount < 6) {
      unawaited(_appendAutoplayRecommendations());
    }
  }

  void _rememberInHistory(ZunifySong song) {
    _recentHistoryIds.remove(song.videoId);
    _recentHistoryIds.insert(0, song.videoId);
    if (_recentHistoryIds.length > 80) {
      _recentHistoryIds.removeRange(80, _recentHistoryIds.length);
    }
    SharedPreferences.getInstance().then(
      (p) => p.setStringList('recent_history_ids', _recentHistoryIds),
    );
  }

  /// Skipping a track within its first 30s lowers that artist's weight a bit.
  void _registerSkipSignal() {
    final song = _currentSong;
    if (song == null) return;
    final listenedSec = _audioPlayer.position.inSeconds;
    if (listenedSec < 30) {
      final key = _artistKey(song.artist);
      _artistSkipPenalty[key] = (_artistSkipPenalty[key] ?? 0) + 1;
    }
  }

  String _artistKey(String artist) => artist
      .toLowerCase()
      .split(RegExp(r',|&| x | feat\.?| ft\.?'))
      .first
      .trim();

  String _titleKey(String title) {
    String s = title.toLowerCase();
    // Strip parentheticals & brackets
    s = s.replaceAll(RegExp(r'[\(\[\{].*?[\)\]\}]'), ' ');
    // If title contains "Artist - Song Title", keep the part after '-' when reasonable
    if (s.contains(' - ')) {
      final parts = s.split(' - ');
      if (parts.length >= 2 && parts[1].trim().length >= 3) {
        s = parts[1];
      }
    }
    s = s
        .replaceAll(
          RegExp(
            r'\b(feat|ft|official|music|video|audio|lyric|lyrics|lirik|live|acoustic|akustik|cover|remix|version|versi|karaoke|instrumental|slowed|reverb|sped|up|hd|hq|mv|visualizer)\b.*',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return s;
  }

  bool _isDuplicateOrCoverTitle(String candidateKey, Set<String> existingKeys) {
    if (candidateKey.isEmpty) return true;
    for (final ex in existingKeys) {
      if (ex.isEmpty) continue;
      if (candidateKey == ex) return true;
      if (candidateKey.length >= 5 &&
          ex.length >= 5 &&
          (candidateKey.contains(ex) || ex.contains(candidateKey))) {
        return true;
      }
    }
    return false;
  }

  bool _looksLikeNonSong(ZunifySong s) {
    final t = s.title.toLowerCase();
    if (s.durationSeconds > 0 &&
        (s.durationSeconds < 60 || s.durationSeconds > 10 * 60)) {
      return true;
    }
    return t.contains('full album') ||
        t.contains('1 hour') ||
        t.contains('1 jam') ||
        t.contains('playlist') ||
        t.contains('compilation') ||
        t.contains('kompilasi') ||
        t.contains('nonstop') ||
        t.contains('mashup') ||
        t.contains('karaoke') ||
        t.contains('instrumental');
  }

  ZunifySong? _pickMatchingListenerTasteSeed(
    ZunifySong seed,
    _VibeProfile seedVibe,
    Set<String> excludeIds,
  ) {
    final seedArtist = _artistKey(seed.artist);
    final pool = <ZunifySong>[
      ..._libraryProvider.tasteSeedSongs,
      ..._libraryProvider.favorites,
      ..._libraryProvider.recentlyPlayed.take(18),
    ];
    final matching = <ZunifySong>[];
    for (final item in pool) {
      if (item.videoId == seed.videoId || excludeIds.contains(item.videoId)) {
        continue;
      }
      final ak = _artistKey(item.artist);
      if (ak == seedArtist) continue;
      if ((_artistSkipPenalty[ak] ?? 0) > 0) continue;
      final v = _inferVibeProfile(item);
      if (v.region == seedVibe.region &&
          _areMoodsCompatible(v.mood, seedVibe.mood)) {
        matching.add(item);
      }
    }
    if (matching.isEmpty) return null;
    final topSlice = matching.take(6).toList();
    return topSlice[_random.nextInt(topSlice.length)];
  }

  Future<void> _appendAutoplayRecommendations() async {
    final seed = _currentSong;
    if (seed == null || _isFetchingAutoplay) return;
    _isFetchingAutoplay = true;
    final myAutoToken = ++_autoplayToken;
    notifyListeners();

    try {
      final excludeIds = <String>{
        ..._queue.map((s) => s.videoId),
        ..._recentHistoryIds.take(40),
      };

      final seedVibe = _inferVibeProfile(seed);
      final tasteSeed =
          _pickMatchingListenerTasteSeed(seed, seedVibe, excludeIds);

      // Fetch pure RDAMVM Song Radio + Personalized Listener Taste Radio in parallel
      final radioBatches = await Future.wait<List<ZunifySong>>([
        _ytMusicService.getRadioRecommendations(
          seed,
          excludeVideoIds: excludeIds,
          tunerMode: 'AUTOMIX_SETTING_NORMAL',
        ),
        if (tasteSeed != null)
          _ytMusicService.getRadioRecommendations(
            tasteSeed,
            excludeVideoIds: excludeIds,
            tunerMode: 'AUTOMIX_SETTING_FAMILIAR',
          ),
      ]);

      if (myAutoToken != _autoplayToken) return;
      if (_currentSong?.videoId != seed.videoId && upcomingCount >= 6) {
        return;
      }

      final primaryRaw = radioBatches[0];
      final tasteRaw =
          radioBatches.length > 1 ? radioBatches[1] : const <ZunifySong>[];

      // Session mood & region profile from the listener's recent 5 tracks
      final recentSession = _libraryProvider.recentlyPlayed.take(5).toList();
      final sessionRegions = <_MusicRegion>{};
      final moodCounts = <_MusicMood, int>{};
      for (final rs in recentSession) {
        final rv = _inferVibeProfile(rs);
        sessionRegions.add(rv.region);
        moodCounts[rv.mood] = (moodCounts[rv.mood] ?? 0) + 1;
      }
      _MusicMood? dominantSessionMood;
      int bestMoodCount = 0;
      moodCounts.forEach((m, cnt) {
        if (cnt > bestMoodCount) {
          bestMoodCount = cnt;
          dominantSessionMood = m;
        }
      });

      final favVideoIds = {
        ..._libraryProvider.favorites.map((s) => s.videoId),
        ..._libraryProvider.tasteSeedSongs.map((s) => s.videoId),
      };
      final tasteSeedArtistKeys = _libraryProvider.tasteSeedArtists
          .map((a) => _artistKey(a.name))
          .toSet();
      final favArtists = {
        ..._libraryProvider.favorites.map((s) => _artistKey(s.artist)),
        ...tasteSeedArtistKeys,
      };
      final recentArtists = _libraryProvider.recentlyPlayed
          .take(25)
          .map((s) => _artistKey(s.artist))
          .toSet();

      final knownTitleKeys = <String>{
        _titleKey(seed.title),
        ..._queue.map((s) => _titleKey(s.title)),
      };
      final seenCandidateIds = <String>{...excludeIds};
      final candidates = <_ScoredSong>[];

      void scoreBatch(List<ZunifySong> batch, {required bool isPrimary}) {
        for (int i = 0; i < batch.length; i++) {
          final s = batch[i];
          if (!seenCandidateIds.add(s.videoId)) continue;
          if (_looksLikeNonSong(s)) continue;

          final candVibe = _inferVibeProfile(s);

          // Strictly block DJ/Jedag-Jedug/Slowed/Remix & Koplo from regular music queues
          if (candVibe.region == _MusicRegion.electronicDj &&
              seedVibe.region != _MusicRegion.electronicDj) {
            continue;
          }
          if (candVibe.region == _MusicRegion.koploDangdut &&
              seedVibe.region != _MusicRegion.koploDangdut) {
            continue;
          }

          final tKey = _titleKey(s.title);
          if (_isDuplicateOrCoverTitle(tKey, knownTitleKeys)) {
            continue;
          }
          knownTitleKeys.add(tKey);

          final aKey = _artistKey(s.artist);

          // 1. Base RDAMVM acoustic/genre graph similarity rank
          double score = isPrimary
              ? (batch.length - i) * 1.15
              : (batch.length - i) * 0.85;

          // 2. Spotify Region & Genre Continuity
          if (candVibe.region == seedVibe.region) {
            score += 10.0;
          } else if (sessionRegions.contains(candVibe.region)) {
            score -= 2.5;
          } else {
            score -= 9.0;
          }

          // 3. Listener Mood Continuity
          if (candVibe.mood == seedVibe.mood) {
            score += 6.5;
          } else if (_areMoodsCompatible(candVibe.mood, seedVibe.mood)) {
            score += 3.0;
          } else {
            score -= 3.5;
          }

          if (dominantSessionMood != null &&
              candVibe.mood == dominantSessionMood &&
              _areMoodsCompatible(candVibe.mood, seedVibe.mood)) {
            score += 2.5;
          }

          // 4. Personal Library Affinity & Skip Feedback
          if (favVideoIds.contains(s.videoId) &&
              !_recentHistoryIds.take(15).contains(s.videoId)) {
            score += 4.5;
          }
          if (favArtists.contains(aKey)) score += 5.0;
          if (tasteSeedArtistKeys.contains(aKey)) score += 3.5;
          if (recentArtists.contains(aKey)) score += 2.5;
          score -= (_artistSkipPenalty[aKey] ?? 0) * 6.5;

          // Natural organic radio freshness
          score += _random.nextDouble() * 1.8;

          candidates.add(_ScoredSong(s, score, aKey));
        }
      }

      scoreBatch(primaryRaw, isPrimary: true);
      scoreBatch(tasteRaw, isPrimary: false);

      candidates.sort((a, b) => b.score.compareTo(a.score));

      // Spotify 3-Slot Artist Spacing & Diversity Pass:
      // - Never repeat an artist within the last 2 slots when alternatives exist
      // - Cap any single artist to max 2 tracks per batch (max 1 extra for seed artist early on)
      final picked = <ZunifySong>[];
      final artistCounts = <String, int>{};
      final seedArtistKey = _artistKey(seed.artist);
      artistCounts[seedArtistKey] = 1;

      final recentWindow = <String>[];
      if (_queue.isNotEmpty) {
        recentWindow.add(_artistKey(_queue.last.artist));
        if (_queue.length >= 2) {
          recentWindow.insert(0, _artistKey(_queue[_queue.length - 2].artist));
        }
      } else {
        recentWindow.add(seedArtistKey);
      }

      while (candidates.isNotEmpty && picked.length < 16) {
        // Strict pass: not in recent 2-slot window & < 2 tracks in batch
        int idx = candidates.indexWhere(
          (c) =>
              !recentWindow.contains(c.artistKey) &&
              (artistCounts[c.artistKey] ?? 0) < 2 &&
              !(picked.length < 4 && c.artistKey == seedArtistKey),
        );
        // Relaxed pass 1: not immediate previous artist & < 2 tracks
        if (idx < 0) {
          final immediateLast =
              recentWindow.isNotEmpty ? recentWindow.last : '';
          idx = candidates.indexWhere(
            (c) =>
                c.artistKey != immediateLast &&
                (artistCounts[c.artistKey] ?? 0) < 2,
          );
        }
        // Relaxed pass 2: not immediate previous artist
        if (idx < 0) {
          final immediateLast =
              recentWindow.isNotEmpty ? recentWindow.last : '';
          idx = candidates.indexWhere((c) => c.artistKey != immediateLast);
        }
        if (idx < 0) idx = 0;

        final chosen = candidates.removeAt(idx);
        picked.add(chosen.song);
        artistCounts[chosen.artistKey] =
            (artistCounts[chosen.artistKey] ?? 0) + 1;
        recentWindow.add(chosen.artistKey);
        if (recentWindow.length > 2) {
          recentWindow.removeAt(0);
        }
      }

      if (picked.isNotEmpty && myAutoToken == _autoplayToken) {
        _originalAutoplayOrder.addAll(picked);
        final toAppend = _shuffleEnabled
            ? _smartShuffleWithArtistSpacing(
                picked,
                previousArtistKey: _queue.isNotEmpty
                    ? _artistKey(_queue.last.artist)
                    : seedArtistKey,
              )
            : picked;
        _queue.addAll(toAppend);
        _sources.addAll(List.filled(toAppend.length, QueueSource.autoplay));
        _prefetchNext();
      }
    } catch (_) {
    } finally {
      if (myAutoToken == _autoplayToken) {
        _isFetchingAutoplay = false;
      }
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Offline Mode & Audio Quality
  // ---------------------------------------------------------------------------
  Future<void> setOfflineMode(bool enabled) async {
    _offlineModeEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('offline_mode_enabled', enabled);

    if (enabled &&
        _libraryProvider.downloadedSongs.isNotEmpty &&
        _currentSong == null) {
      await playSong(
        _libraryProvider.downloadedSongs.first,
        customQueue: _libraryProvider.downloadedSongs,
        contextName: 'Tersimpan Offline',
      );
    }
  }

  Future<void> setAudioQualityTier(String tier) async {
    final normalized = (tier == 'auto' ||
            tier == 'low' ||
            tier == 'standard' ||
            tier == 'high' ||
            tier == 'lossless')
        ? tier
        : 'auto';
    if (normalized == 'auto') {
      await _refreshNetworkType(force: true);
    }
    if (_audioQualityTier == normalized && normalized != 'auto') return;
    _audioQualityTier = normalized;
    _autoQualityEnabled = normalized == 'auto';
    final effective = effectiveQualityTier;
    _highQualityAudio = effective == 'high' || effective == 'lossless';
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('audio_quality_tier_v2', normalized);
    await prefs.setBool('auto_quality_enabled', _autoQualityEnabled);
    await prefs.setBool('high_quality_audio', _highQualityAudio);

    // Immediately switch stream bitrate/FLAC if currently streaming a song online
    final song = _currentSong;
    if (song != null &&
        !_offlineModeEnabled &&
        !_libraryProvider.isDownloaded(song.videoId)) {
      final savedPos = _audioPlayer.position;
      final wasPlaying = _audioPlayer.playing;
      try {
        final resolvedStream = await _ytMusicService.resolveAudioStream(
          song.videoId,
          highQuality: effective == 'high' || effective == 'lossless',
          qualityTier: effective,
          song: song,
          preferHiRes: _hiRes24BitEnabled,
        );
        if (resolvedStream != null && _currentSong?.videoId == song.videoId) {
          final br = resolvedStream.bitrateKbps > 0
              ? resolvedStream.bitrateKbps
              : (effective == 'high' || effective == 'lossless'
                  ? 160
                  : (effective == 'standard' ? 128 : 64));
          final baseLabel = resolvedStream.formatLabel ?? '$br kbps';
          _activeAudioFormatBadge = normalized == 'auto'
              ? 'Auto • $baseLabel'
              : baseLabel;
          await _audioPlayer.setAudioSource(
            AudioSource.uri(
              resolvedStream.url,
              headers: resolvedStream.headers,
            ),
            initialPosition: savedPos,
          );
          final sid = _activeSessionId;
          if (sid != null && sid > 0) {
            unawaited(_syncAllDspToSession(sid));
          }
          if (hasCustomSpeedOrPitch) {
            unawaited(_audioPlayer.setSpeed(_playbackSpeed));
            unawaited(_audioPlayer.setPitch(_playbackPitch));
          }
          if (wasPlaying) {
            unawaited(_audioPlayer.play());
          }
          notifyListeners();
        }
      } catch (_) {}
    }
    _prefetchNext();
  }

  Future<void> setHighQualityAudio(bool highQuality) async {
    await setAudioQualityTier(highQuality ? 'high' : 'low');
  }

  Future<void> setAutoQualityEnabled(bool enabled) async {
    await setAudioQualityTier(enabled ? 'auto' : 'high');
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    _crossfadeSeconds = seconds.clamp(0, 12);
    if (_crossfadeSeconds == 0) {
      _cancelDualDeckOverlap(clearPreCue: true);
      _fadeInTimer?.cancel();
      _inCrossfadeOut = false;
      _audioPlayer.setVolume(1.0);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('crossfade_seconds', _crossfadeSeconds);
  }

  Future<void> setSkipSilenceEnabled(bool enabled) async {
    _skipSilenceEnabled = enabled;
    try {
      await _deckA.setSkipSilenceEnabled(enabled);
      await _deckB.setSkipSilenceEnabled(enabled);
    } catch (_) {}
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('skip_silence_enabled_v3', enabled);
  }

  Future<void> setLoudnessNormEnabled(bool enabled) async {
    _loudnessNormEnabled = enabled;
    await _equalizerService.setLoudnessEnhancer(
      enabled: _loudnessNormEnabled,
      gainMb: _loudnessGainMb,
      sessionId: _activeSessionId,
    );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('loudness_norm_enabled_v3', enabled);
  }

  Future<void> setLoudnessGainMb(int gainMb) async {
    _loudnessGainMb = gainMb.clamp(0, 750);
    if (_loudnessNormEnabled) {
      await _equalizerService.setLoudnessEnhancer(
        enabled: true,
        gainMb: _loudnessGainMb,
        sessionId: _activeSessionId,
      );
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('loudness_gain_mb_v3', _loudnessGainMb);
  }

  Future<void> setStereoBalance(double balance) async {
    _stereoBalance = balance.clamp(-1.0, 1.0);
    // Snap cleanly to exact center when within 4% deadzone
    if (_stereoBalance.abs() < 0.04) _stereoBalance = 0.0;
    await _equalizerService.setStereoBalance(
      _stereoBalance,
      sessionId: _activeSessionId,
    );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('stereo_balance_v3', _stereoBalance);
  }

  Future<void> refreshDspStatus() async {
    final sid = _activeSessionId;
    if (sid != null && sid > 0 && _dspStatus['sessionBound'] != true) {
      await _syncAllDspToSession(sid);
    } else {
      _dspStatus = await _equalizerService.getDspStatus();
      notifyListeners();
    }
  }

  Future<void> refreshSystemMonoAudio() async {
    _systemMonoAudio = await _equalizerService.getSystemMonoAudio();
    notifyListeners();
  }

  Future<void> openSystemMonoAudioSettings() async {
    await _equalizerService.openMonoAudioSettings();
    Future.delayed(const Duration(milliseconds: 1200), () {
      unawaited(refreshSystemMonoAudio());
    });
  }

  Future<void> setHiRes24BitEnabled(bool enabled) async {
    _hiRes24BitEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hires_24bit_enabled_v3', enabled);
  }

  Future<void> refreshUsbDacStatus() async {
    _usbDacStatus = await _equalizerService.getUsbDacStatus();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // A-B Loop, Favorite Moment Bookmarks & Dynamic Waveform Seekbar
  // ---------------------------------------------------------------------------
  void setAbLoopPointA([Duration? at]) {
    final pos = at ?? _audioPlayer.position;
    _abLoopStart = pos;
    if (_abLoopEnd != null &&
        _abLoopEnd!.inMilliseconds <= _abLoopStart!.inMilliseconds + 800) {
      _abLoopEnd = null;
    }
    notifyListeners();
  }

  void setAbLoopPointB([Duration? at]) {
    final pos = at ?? _audioPlayer.position;
    if (_abLoopStart == null) {
      _abLoopStart = Duration.zero;
    }
    if (pos.inMilliseconds < _abLoopStart!.inMilliseconds) {
      final prevA = _abLoopStart!;
      _abLoopStart = pos;
      _abLoopEnd = prevA;
    } else {
      _abLoopEnd = pos;
    }
    if ((_abLoopEnd!.inMilliseconds - _abLoopStart!.inMilliseconds) < 1000) {
      _abLoopEnd = _abLoopStart! + const Duration(seconds: 2);
    }
    if (_audioPlayer.position >= _abLoopEnd!) {
      unawaited(seekTo(_abLoopStart!));
    }
    notifyListeners();
  }

  void clearAbLoop() {
    if (_abLoopStart == null && _abLoopEnd == null) return;
    _abLoopStart = null;
    _abLoopEnd = null;
    notifyListeners();
  }

  Future<void> setWaveformSeekbarEnabled(bool enabled) async {
    _waveformSeekbarEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('waveform_seekbar_v3', enabled);
  }

  Future<bool> addBookmarkForCurrentSong([Duration? at]) async {
    final vid = _currentSong?.videoId;
    if (vid == null || vid.isEmpty) return false;
    final posMs = ((at ?? _audioPlayer.position).inMilliseconds / 1000).round() *
        1000;
    final list = List<int>.from(_songBookmarks[vid] ?? const []);
    if (list.any((m) => (m - posMs).abs() < 1500)) {
      return false;
    }
    if (list.length >= 8) {
      list.removeAt(0);
    }
    list.add(posMs);
    list.sort();
    _songBookmarks[vid] = list;
    notifyListeners();
    await _persistBookmarks();
    return true;
  }

  Future<void> removeBookmark(String videoId, int ms) async {
    final list = List<int>.from(_songBookmarks[videoId] ?? const []);
    if (!list.remove(ms)) return;
    if (list.isEmpty) {
      _songBookmarks.remove(videoId);
    } else {
      _songBookmarks[videoId] = list;
    }
    notifyListeners();
    await _persistBookmarks();
  }

  Future<void> _persistBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('song_bookmarks_v3', jsonEncode(_songBookmarks));
    } catch (_) {}
  }

  Future<void> setBitPerfectDacEnabled(bool enabled) async {
    _bitPerfectDacEnabled = enabled;
    _usbDacStatus = await _equalizerService.setBitPerfectUsbDac(enabled);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bit_perfect_dac_enabled_v3', enabled);
  }

  /// Prepares a local M4A audio file for the Story Video+Music Exporter (`ShareCardModal`).
  /// Uses offline vault copy if already downloaded; otherwise downloads lightweight stream to temp cache.
  Future<String?> prepareAudioFileForStory(ZunifySong song) async {
    final offline = _libraryProvider.getDownloadedSong(song.videoId);
    if (offline?.localFilePath != null &&
        File(offline!.localFilePath!).existsSync()) {
      return offline.localFilePath!;
    }

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/zunify_story_audio_${song.videoId}.m4a');
    if (tempFile.existsSync() && tempFile.lengthSync() > 32 * 1024) {
      return tempFile.path;
    }

    final resolved = await _ytMusicService.resolveAudioStream(
      song.videoId,
      highQuality: false, // 96kbps M4A is ~2MB so it downloads in ~1 second
    );
    if (resolved == null) return null;

    final res = await http
        .get(resolved.url, headers: resolved.headers)
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 200 || res.statusCode == 206) {
      await tempFile.writeAsBytes(res.bodyBytes, flush: true);
      return tempFile.path;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Sleep Timer (Real-Time 1s Countdown + Doze-Safe Stream Check + Smooth Fade-Out)
  // ---------------------------------------------------------------------------
  void setSleepTimerDuration(Duration duration) {
    _sleepTimer?.cancel();
    _sleepFadeTimer?.cancel();
    if (_isSleepFadingOut) {
      _isSleepFadingOut = false;
      _audioPlayer.setVolume(1.0);
    }
    _stopAfterCurrentSong = false;
    _sleepTimerEndTime = DateTime.now().add(duration);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _checkSleepTimerDeadline(fromStream: false);
    });
    notifyListeners();
  }

  void addSleepTimerMinutes(int minutes) {
    if (_sleepTimerEndTime != null) {
      _sleepTimerEndTime = _sleepTimerEndTime!.add(Duration(minutes: minutes));
      notifyListeners();
    } else {
      setSleepTimerDuration(Duration(minutes: minutes));
    }
  }

  void _checkSleepTimerDeadline({required bool fromStream}) {
    final target = _sleepTimerEndTime;
    if (target == null || _isSleepFadingOut) return;
    final remaining = target.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _triggerSleepTimerStop();
    } else if (!fromStream) {
      notifyListeners();
    }
  }

  void _triggerSleepTimerStop() {
    if (_isSleepFadingOut) return;
    _isSleepFadingOut = true;
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerEndTime = null;
    _stopAfterCurrentSong = false;
    _fadeInTimer?.cancel();
    notifyListeners();

    if (!_audioPlayer.playing) {
      _isSleepFadingOut = false;
      _audioPlayer.setVolume(1.0);
      return;
    }

    int step = 0;
    const totalSteps = 8;
    _sleepFadeTimer?.cancel();
    _sleepFadeTimer = Timer.periodic(const Duration(milliseconds: 140), (t) async {
      step++;
      final vol = (1.0 - (step / totalSteps)).clamp(0.0, 1.0);
      _audioPlayer.setVolume(vol);
      if (step >= totalSteps) {
        t.cancel();
        _sleepFadeTimer = null;
        try {
          await (_audioHandler?.pause() ?? _audioPlayer.pause());
        } catch (_) {
          try {
            await _audioPlayer.pause();
          } catch (_) {}
        }
        _audioPlayer.setVolume(1.0);
        _isSleepFadingOut = false;
        notifyListeners();
      }
    });
  }

  void setSleepTimerEndOfTrack() {
    cancelSleepTimer();
    _stopAfterCurrentSong = true;
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepFadeTimer?.cancel();
    _sleepFadeTimer = null;
    if (_isSleepFadingOut) {
      _isSleepFadingOut = false;
      _audioPlayer.setVolume(1.0);
    }
    _sleepTimerEndTime = null;
    _stopAfterCurrentSong = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Hardware Equalizer (Session-Bound + Persistent Custom Sliders)
  // ---------------------------------------------------------------------------
  Future<void> _persistCustomEqValues() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('eq_preset_name_v2', _selectedEqPresetName);
      await prefs.setStringList(
        'eq_band_levels_v3',
        _bandLevels.map((v) => v.toString()).toList(),
      );
      await prefs.setInt('eq_bass_boost_v3', _bassBoostStrength);
      await prefs.setInt('eq_virtualizer_v3', _virtualizerStrength);
    } catch (_) {}
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    _eqEnabled = enabled;
    notifyListeners();
    await _syncAllDspToSession(_activeSessionId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('eq_enabled_v2', enabled);
    } catch (_) {}
  }

  Future<void> selectEqPreset(
    EqPreset preset, {
    bool autoEnable = false,
  }) async {
    final bool newlyEnabled = autoEnable && !_eqEnabled;
    if (newlyEnabled) {
      _eqEnabled = true;
    }
    _selectedEqPresetName = preset.name;
    _bandLevels = List.from(preset.bandLevelsMilliBels);
    _bassBoostStrength = preset.bassBoostStrength;
    _virtualizerStrength = preset.virtualizerStrength;
    notifyListeners();
    // Atomic single-call native sync (zero 20ms timer race overwriting preset back to 0!)
    await _syncAllDspToSession(_activeSessionId);
    if (newlyEnabled) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('eq_enabled_v2', true);
      } catch (_) {}
    }
    await _persistCustomEqValues();
  }

  Future<void> updateCustomBandLevel(int bandIndex, int levelMilliBels) async {
    final bool autoEnabledNow = !_eqEnabled;
    if (autoEnabledNow) {
      _eqEnabled = true;
    }
    _selectedEqPresetName = 'Custom';
    _bandLevels[bandIndex] = levelMilliBels.clamp(-1500, 1500);
    notifyListeners();
    if (autoEnabledNow) {
      await _syncAllDspToSession(_activeSessionId);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('eq_enabled_v2', true);
      } catch (_) {}
    } else {
      await _equalizerService.setBandLevel(
        bandIndex,
        _bandLevels[bandIndex],
        sessionId: _activeSessionId,
      );
    }
    unawaited(_persistCustomEqValues());
  }

  Future<void> updateBassBoost(int strength) async {
    final bool autoEnabledNow = !_eqEnabled;
    if (autoEnabledNow) {
      _eqEnabled = true;
    }
    _bassBoostStrength = strength.clamp(0, 1000);
    notifyListeners();
    if (autoEnabledNow) {
      await _syncAllDspToSession(_activeSessionId);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('eq_enabled_v2', true);
      } catch (_) {}
    } else {
      await _equalizerService.setBassBoost(
        _bassBoostStrength,
        sessionId: _activeSessionId,
      );
    }
    unawaited(_persistCustomEqValues());
  }

  Future<void> updateVirtualizer(int strength) async {
    final bool autoEnabledNow = !_eqEnabled;
    if (autoEnabledNow) {
      _eqEnabled = true;
    }
    _virtualizerStrength = strength.clamp(0, 1000);
    notifyListeners();
    if (autoEnabledNow) {
      await _syncAllDspToSession(_activeSessionId);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('eq_enabled_v2', true);
      } catch (_) {}
    } else {
      await _equalizerService.setVirtualizer(
        _virtualizerStrength,
        sessionId: _activeSessionId,
      );
    }
    unawaited(_persistCustomEqValues());
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed.clamp(0.65, 1.50);
    try {
      await _audioPlayer.setSpeed(_playbackSpeed);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setPlaybackPitch(double pitch) async {
    _playbackPitch = pitch.clamp(0.65, 1.50);
    try {
      await _audioPlayer.setPitch(_playbackPitch);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setSpeedPitchPreset(double speed, double pitch) async {
    _playbackSpeed = speed.clamp(0.65, 1.50);
    _playbackPitch = pitch.clamp(0.65, 1.50);
    try {
      await _audioPlayer.setSpeed(_playbackSpeed);
      await _audioPlayer.setPitch(_playbackPitch);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> resetSpeedPitch() async {
    await setSpeedPitchPreset(1.0, 1.0);
  }

  // ---------------------------------------------------------------------------
  // Weekly Rapot
  // ---------------------------------------------------------------------------
  void _tickPetListenReward() {
    final cb = onListenSecondsRecorded;
    if (cb == null || _currentSong == null) return;
    final now = DateTime.now();
    final prev = _petLastTickAt;
    if (prev == null) {
      _petLastTickAt = now;
      return;
    }
    final delta = now.difference(prev).inSeconds;
    if (delta >= 30) {
      _petLastTickAt = now;
      // Guard against wall-clock jumps after sleep/Doze
      cb(delta.clamp(1, 120), _currentSong?.title);
    }
  }

  void _flushPetListenReward() {
    final prev = _petLastTickAt;
    _petLastTickAt = null;
    if (prev == null || _currentSong == null) return;
    final delta = DateTime.now().difference(prev).inSeconds;
    if (delta >= 5) {
      onListenSecondsRecorded?.call(delta.clamp(1, 120), _currentSong?.title);
    }
  }

  void _flushListenLog() {
    _flushPetListenReward();
    if (_currentSong != null && _trackPlayStartedAt != null) {
      final elapsedSec =
          DateTime.now().difference(_trackPlayStartedAt!).inSeconds;
      if (elapsedSec >= 15) {
        _rapotService.recordSongListen(
          _currentSong!,
          elapsedSec.clamp(15, max(15, _currentSong!.durationSeconds)),
        );
      }
    }
    _trackPlayStartedAt = null;
  }

  Future<WeeklyRapot> getWeeklyRapot() =>
      _rapotService.generateCurrentWeeklyRapot();

  @override
  void dispose() {
    _flushListenLog();
    _cancelDualDeckOverlap(clearPreCue: true);
    _sleepTimer?.cancel();
    _sleepFadeTimer?.cancel();
    _fadeInTimer?.cancel();
    _volumeWatchdogTimer?.cancel();
    _stopLyricsTicker();
    _deckA.dispose();
    _deckB.dispose();
    super.dispose();
  }
}

enum _MusicRegion {
  indo,
  western,
  jpop,
  kpop,
  koploDangdut,
  electronicDj,
}

enum _MusicMood {
  galauBallad,
  indieChill,
  upbeatPop,
  rnbGroove,
  rockBand,
  electronicParty,
}

class _VibeProfile {
  final _MusicRegion region;
  final _MusicMood mood;

  const _VibeProfile(this.region, this.mood);
}

class _ScoredSong {
  final ZunifySong song;
  final double score;
  final String artistKey;

  _ScoredSong(this.song, this.score, this.artistKey);
}
