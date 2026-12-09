import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/song_model.dart';
import '../providers/library_provider.dart';
import '../providers/theme_provider.dart';
import '../services/ytmusic_service.dart';
import '../widgets/liquid_background_widget.dart';

/// Zunify v3.0 2-Step Music Taste Onboarding Screen:
/// Step 0: Pick at least 3 Favorite Artists (fast parallel photo hydration + disk URL cache + Skip)
/// Step 1: Pick at least 3 Favorite Songs (instant progressive suggestions + fast thumbnails + Skip)
/// Works for brand-new users, 1x prompt for existing users, and editing anytime from Settings.
class TasteOnboardingScreen extends StatefulWidget {
  final YTMusicService ytMusicService;
  final bool isEditingFromSettings;

  const TasteOnboardingScreen({
    super.key,
    required this.ytMusicService,
    this.isEditingFromSettings = false,
  });

  @override
  State<TasteOnboardingScreen> createState() => _TasteOnboardingScreenState();
}

class _TasteOnboardingScreenState extends State<TasteOnboardingScreen> {
  static const int _minRequired = 3;
  static const String _kArtistThumbDiskCacheKey =
      'zunify_starter_artist_thumbs_v2';

  static const List<Map<String, dynamic>> _starterArtists = [
    {'name': 'Tulus', 'color': 0xFFE57373},
    {'name': 'Bernadya', 'color': 0xFF9575CD},
    {'name': 'Hindia', 'color': 0xFF4DB6AC},
    {'name': 'Nadin Amizah', 'color': 0xFFF06292},
    {'name': 'Juicy Luicy', 'color': 0xFF64B5F6},
    {'name': 'Mahalini', 'color': 0xFFFFB74D},
    {'name': 'Sheila On 7', 'color': 0xFF81C784},
    {'name': 'Pamungkas', 'color': 0xFFA1887F},
    {'name': 'Dewa 19', 'color': 0xFFE53935},
    {'name': 'Sal Priadi', 'color': 0xFF7986CB},
    {'name': 'Lomba Sihir', 'color': 0xFF26A69A},
    {'name': 'Feby Putri', 'color': 0xFFBA68C8},
    {'name': 'The Weeknd', 'color': 0xFFD81B60},
    {'name': 'Taylor Swift', 'color': 0xFF8E24AA},
    {'name': 'Billie Eilish', 'color': 0xFF43A047},
    {'name': 'Bruno Mars', 'color': 0xFFFB8C00},
    {'name': 'Arctic Monkeys', 'color': 0xFF546E7A},
    {'name': 'Coldplay', 'color': 0xFF1E88E5},
    {'name': 'SZA', 'color': 0xFF00897B},
    {'name': 'Lana Del Rey', 'color': 0xFFAB47BC},
    {'name': 'NewJeans', 'color': 0xFF42A5F5},
    {'name': 'BTS', 'color': 0xFF7E57C2},
    {'name': 'YOASOBI', 'color': 0xFFEC407A},
    {'name': 'Fujii Kaze', 'color': 0xFFFFA726},
  ];

  int _step = 0; // 0 = Artists, 1 = Songs
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  // Selected items
  final List<TasteArtistSeed> _selectedArtists = [];
  final List<ZunifySong> _selectedSongs = [];

  // Artist catalog & search state
  final Map<String, String> _artistThumbCache = {};
  final Map<String, String?> _artistBrowseIdCache = {};
  List<TasteArtistSeed> _artistSearchResults = [];
  bool _isSearchingArtists = false;

  // Song catalog & search state
  List<ZunifySong> _cachedTrendingSongs = [];
  List<ZunifySong> _suggestedSongs = [];
  List<ZunifySong> _songSearchResults = [];
  bool _isLoadingSuggestedSongs = false;
  bool _isSearchingSongs = false;
  bool _isSaving = false;

  /// Converts oversized 1200px album/artist URLs to crisp lightweight ~226px thumbnails
  /// (~10-15 KB instead of ~400 KB) so avatars & song covers load almost instantaneously!
  String _fastThumbUrl(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return '';
    if (url.contains('googleusercontent.com') || url.contains('ggpht.com')) {
      final replaced = url.replaceFirst(
        RegExp(r'=w\d+-h\d+[^\s]*|=s\d+[^\s]*'),
        '=w226-h226-l90-rj',
      );
      if (replaced != url) return replaced;
      if (!url.contains('=')) return '$url=w226-h226-l90-rj';
      return url;
    }
    if (url.contains('i.ytimg.com')) {
      return url
          .replaceAll('maxresdefault.jpg', 'mqdefault.jpg')
          .replaceAll('sddefault.jpg', 'mqdefault.jpg');
    }
    return url;
  }

  @override
  void initState() {
    super.initState();
    final lib = context.read<LibraryProvider>();
    _selectedArtists.addAll(lib.tasteSeedArtists);
    _selectedSongs.addAll(lib.tasteSeedSongs);
    for (final a in _selectedArtists) {
      if (a.thumbnailUrl.isNotEmpty) {
        _artistThumbCache[a.name.toLowerCase()] = _fastThumbUrl(a.thumbnailUrl);
      }
      if (a.browseId != null) {
        _artistBrowseIdCache[a.name.toLowerCase()] = a.browseId;
      }
    }
    unawaited(_initFastHydration());
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// 1. Restore cached artist photo URLs from disk in 0ms
  /// 2. Fetch trending charts (reused immediately in Step 2!) & ALL missing starter artists in fast parallel batches
  Future<void> _initFastHydration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRaw = prefs.getString(_kArtistThumbDiskCacheKey);
      if (savedRaw != null && savedRaw.isNotEmpty) {
        final decoded = jsonDecode(savedRaw);
        if (decoded is Map) {
          bool restored = false;
          decoded.forEach((k, v) {
            final key = k.toString().toLowerCase();
            final val = v?.toString() ?? '';
            if (key.isNotEmpty &&
                val.isNotEmpty &&
                !_artistThumbCache.containsKey(key)) {
              _artistThumbCache[key] = _fastThumbUrl(val);
              restored = true;
            }
          });
          if (restored && mounted) setState(() {});
        }
      }
    } catch (_) {}

    // Fire chart warm-up (for instant Step 2 + instant artist hits) AND parallel artist photo fetch together
    unawaited(_warmTrendingCharts());
    unawaited(_hydrateAllStarterArtistsParallel());
  }

  Future<void> _warmTrendingCharts() async {
    try {
      final charts = await Future.wait([
        widget.ytMusicService
            .getTrendingIndonesia()
            .catchError((_) => <ZunifySong>[]),
        widget.ytMusicService
            .getTrendingGlobal()
            .catchError((_) => <ZunifySong>[]),
      ]);
      final merged = <ZunifySong>[];
      final seen = <String>{};
      for (final s in [...charts[0], ...charts[1]]) {
        if (seen.add(s.videoId)) merged.add(s);
      }
      _cachedTrendingSongs = merged;

      bool changed = false;
      for (final s in merged) {
        final primary = s.artist
            .split(RegExp(r',|&| x | feat\.?| ft\.?', caseSensitive: false))
            .first
            .trim()
            .toLowerCase();
        if (primary.isNotEmpty &&
            s.thumbnailUrl.isNotEmpty &&
            !_artistThumbCache.containsKey(primary)) {
          _artistThumbCache[primary] = _fastThumbUrl(s.thumbnailUrl);
          changed = true;
        }
      }
      if (changed && mounted) {
        setState(() {});
        unawaited(_persistArtistThumbCache());
      }
    } catch (_) {}
  }

  Future<void> _hydrateAllStarterArtistsParallel() async {
    final missing = _starterArtists
        .map((e) => e['name'] as String)
        .where((n) => !_artistThumbCache.containsKey(n.toLowerCase()))
        .toList();
    if (missing.isEmpty) return;

    // Fetch ALL 24 starter artists in fast 6-wide parallel waves, updating UI progressively
    const batchSize = 6;
    for (int start = 0; start < missing.length; start += batchSize) {
      if (!mounted) return;
      final batch = missing.sublist(
        start,
        (start + batchSize).clamp(0, missing.length),
      );
      final results = await Future.wait(
        batch.map(
          (name) => widget.ytMusicService
              .searchTopArtistMatch(name)
              .catchError((_) => null),
        ),
      );
      bool updated = false;
      for (int i = 0; i < results.length; i++) {
        final info = results[i];
        if (info != null && info.avatarUrl.isNotEmpty) {
          final key = batch[i].toLowerCase();
          _artistThumbCache[key] = _fastThumbUrl(info.avatarUrl);
          _artistBrowseIdCache[key] = info.browseId;
          updated = true;
        }
      }
      if (updated && mounted) {
        setState(() {});
      }
    }
    unawaited(_persistArtistThumbCache());
  }

  Future<void> _persistArtistThumbCache() async {
    try {
      if (_artistThumbCache.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kArtistThumbDiskCacheKey,
        jsonEncode(_artistThumbCache),
      );
    } catch (_) {}
  }

  Future<void> _loadSuggestedSongsForStep2() async {
    // Show cached trending songs immediately (0ms!) while personalized artist songs load in parallel
    final initial = List<ZunifySong>.from(_cachedTrendingSongs);
    setState(() {
      _isLoadingSuggestedSongs = true;
      _suggestedSongs = initial.take(20).toList();
    });

    try {
      final queries = <Future<List<ZunifySong>>>[];
      if (_selectedArtists.isNotEmpty) {
        for (final a in _selectedArtists.take(5)) {
          queries.add(
            widget.ytMusicService
                .searchSongs('${a.name} lagu populer', limit: 6)
                .catchError((_) => <ZunifySong>[]),
          );
        }
      }
      if (_cachedTrendingSongs.isEmpty) {
        queries.add(
          widget.ytMusicService
              .getTrendingIndonesia()
              .catchError((_) => <ZunifySong>[]),
        );
        if (_selectedArtists.length < 3) {
          queries.add(
            widget.ytMusicService
                .getTrendingGlobal()
                .catchError((_) => <ZunifySong>[]),
          );
        }
      }

      final batches = await Future.wait(queries);
      final allBatches = <List<ZunifySong>>[
        ...batches,
        if (_cachedTrendingSongs.isNotEmpty) _cachedTrendingSongs,
      ];

      final seen = <String>{};
      final merged = <ZunifySong>[];

      int maxLen = 0;
      for (final b in allBatches) {
        if (b.length > maxLen) maxLen = b.length;
      }
      for (int idx = 0; idx < maxLen; idx++) {
        for (final b in allBatches) {
          if (idx < b.length) {
            final s = b[idx];
            if (seen.add(s.videoId)) {
              merged.add(s);
            }
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _suggestedSongs = merged.take(36).toList();
        _isLoadingSuggestedSongs = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingSuggestedSongs = false);
    }
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final q = raw.trim();
    if (q.isEmpty) {
      setState(() {
        _artistSearchResults = [];
        _songSearchResults = [];
        _isSearchingArtists = false;
        _isSearchingSongs = false;
      });
      return;
    }

    // Trigger rebuild immediately so the clear (X) button appears on the first typed character
    setState(() {});

    _searchDebounce = Timer(const Duration(milliseconds: 320), () {
      if (_step == 0) {
        _searchArtists(q);
      } else {
        _searchSongs(q);
      }
    });
  }

  Future<void> _searchArtists(String q) async {
    setState(() => _isSearchingArtists = true);
    try {
      final results = await Future.wait([
        widget.ytMusicService
            .searchTopArtistMatch(q)
            .catchError((_) => null),
        widget.ytMusicService
            .searchSongs(q, limit: 12)
            .catchError((_) => <ZunifySong>[]),
      ]);

      final topMatch = results[0] as ZunifyArtistSummary?;
      final songs = results[1] as List<ZunifySong>;
      final seen = <String>{};
      final list = <TasteArtistSeed>[];

      if (topMatch != null && topMatch.name.trim().isNotEmpty) {
        final key = topMatch.name.trim().toLowerCase();
        seen.add(key);
        final fastAv = _fastThumbUrl(topMatch.avatarUrl);
        if (fastAv.isNotEmpty) {
          _artistThumbCache[key] = fastAv;
        }
        _artistBrowseIdCache[key] = topMatch.browseId;
        list.add(
          TasteArtistSeed(
            name: topMatch.name.trim(),
            thumbnailUrl: fastAv,
            browseId: topMatch.browseId,
          ),
        );
      }

      for (final s in songs) {
        final primary = s.artist
            .split(RegExp(r',|&| x | feat\.?| ft\.?', caseSensitive: false))
            .first
            .trim();
        if (primary.isEmpty || primary.toLowerCase() == 'unknown') continue;
        final key = primary.toLowerCase();
        if (seen.add(key)) {
          final fastThumb = _fastThumbUrl(s.thumbnailUrl);
          if (fastThumb.isNotEmpty && !_artistThumbCache.containsKey(key)) {
            _artistThumbCache[key] = fastThumb;
          }
          list.add(
            TasteArtistSeed(
              name: primary,
              thumbnailUrl: _artistThumbCache[key] ?? fastThumb,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _artistSearchResults = list.take(12).toList();
        _isSearchingArtists = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isSearchingArtists = false);
    }
  }

  Future<void> _searchSongs(String q) async {
    setState(() => _isSearchingSongs = true);
    try {
      final found = await widget.ytMusicService.searchSongs(q, limit: 18);
      if (!mounted) return;
      setState(() {
        _songSearchResults = found;
        _isSearchingSongs = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isSearchingSongs = false);
    }
  }

  bool _isArtistSelected(String name) {
    final k = name.trim().toLowerCase();
    return _selectedArtists.any((a) => a.name.trim().toLowerCase() == k);
  }

  void _toggleArtist(TasteArtistSeed artist) {
    HapticFeedback.selectionClick();
    final k = artist.name.trim().toLowerCase();
    setState(() {
      final idx =
          _selectedArtists.indexWhere((a) => a.name.trim().toLowerCase() == k);
      if (idx >= 0) {
        _selectedArtists.removeAt(idx);
      } else {
        final thumb = artist.thumbnailUrl.isNotEmpty
            ? _fastThumbUrl(artist.thumbnailUrl)
            : (_artistThumbCache[k] ?? '');
        _selectedArtists.add(
          TasteArtistSeed(
            name: artist.name.trim(),
            thumbnailUrl: thumb,
            browseId: artist.browseId ?? _artistBrowseIdCache[k],
          ),
        );
      }
    });
  }

  bool _isSongSelected(String videoId) =>
      _selectedSongs.any((s) => s.videoId == videoId);

  void _toggleSong(ZunifySong song) {
    HapticFeedback.selectionClick();
    setState(() {
      final idx = _selectedSongs.indexWhere((s) => s.videoId == song.videoId);
      if (idx >= 0) {
        _selectedSongs.removeAt(idx);
      } else {
        _selectedSongs.add(song);
      }
    });
  }

  void _goToStep2() {
    HapticFeedback.lightImpact();
    _searchCtrl.clear();
    setState(() {
      _step = 1;
      _artistSearchResults = [];
      _songSearchResults = [];
    });
    unawaited(_loadSuggestedSongsForStep2());
  }

  Future<void> _handleSkip() async {
    HapticFeedback.selectionClick();
    final lib = context.read<LibraryProvider>();
    if (_selectedArtists.isNotEmpty || _selectedSongs.isNotEmpty) {
      await lib.saveTastePreferences(
        artists: _selectedArtists,
        songs: _selectedSongs,
      );
    } else {
      await lib.markTasteSetupSkipped();
    }
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _finishAndSave() async {
    if (_isSaving) return;
    HapticFeedback.mediumImpact();
    setState(() => _isSaving = true);
    try {
      await context.read<LibraryProvider>().saveTastePreferences(
            artists: _selectedArtists,
            songs: _selectedSongs,
          );
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Color _artistColor(String name) {
    for (final item in _starterArtists) {
      if ((item['name'] as String).toLowerCase() == name.toLowerCase()) {
        return Color(item['color'] as int);
      }
    }
    const palette = [
      Color(0xFF38BDF8),
      Color(0xFFF48FB1),
      Color(0xFFB39DDB),
      Color(0xFF66BB6A),
      Color(0xFFFFB74D),
      Color(0xFF4DB6AC),
    ];
    return palette[name.hashCode.abs() % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final accent = theme.isClassicIpod
        ? const Color(0xFF2563EB)
        : theme.accentColor;
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final onAccent =
        accent.computeLuminance() > 0.45 ? const Color(0xFF111111) : Colors.white;

    final int count =
        _step == 0 ? _selectedArtists.length : _selectedSongs.length;
    final bool meetsMin = count >= _minRequired;
    final int remaining = (_minRequired - count).clamp(0, _minRequired);

    return Scaffold(
      backgroundColor: theme.scaffoldBgColor,
      body: LiquidBackgroundWidget(
        primaryColor: accent,
        secondaryColor: theme.secondaryAccentColor,
        baseColor: theme.scaffoldBgColor,
        intensity: isIpod ? 0.14 : 0.40,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Navigation & Step Progress + Skip Button
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                child: Row(
                  children: [
                    if (_step == 1 || widget.isEditingFromSettings) ...[
                      IosGlassIconButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        size: 36,
                        iconSize: 16,
                        onTap: () {
                          if (_step == 1) {
                            _searchCtrl.clear();
                            setState(() {
                              _step = 0;
                              _songSearchResults = [];
                            });
                          } else if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                        },
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _step == 0 ? 'TAHAP 1 DARI 2' : 'TAHAP 2 DARI 2',
                            style: TextStyle(
                              color: isIpod ? accent : theme.accentText,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 4.5,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 240),
                                  height: 4.5,
                                  decoration: BoxDecoration(
                                    color: _step == 1
                                        ? accent
                                        : theme.dividerColor,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    IosSpringButton(
                      borderRadius: 99,
                      onTap: _handleSkip,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: theme.subtleFill,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: isBrutal
                                ? theme.brutalBorderColor
                                : theme.dividerColor,
                            width: isBrutal ? 1.5 : 0.9,
                          ),
                        ),
                        child: Text(
                          _step == 1 && _selectedArtists.isNotEmpty
                              ? 'Lewati & Selesai'
                              : 'Lewati',
                          style: TextStyle(
                            color: theme.textSecondary,
                            fontSize: 11.6,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Editorial Title & Concise Subtitle
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _step == 0
                          ? 'Pilih Artis Favoritmu'
                          : 'Pilih Lagu Favoritmu',
                      style: GoogleFonts.plusJakartaSans(
                        color: theme.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.65,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _step == 0
                          ? 'Pilih minimal 3 artis agar beranda & rekomendasi langsung pas dengan seleramu.'
                          : 'Pilih minimal 3 lagu favorit — diracik otomatis dari artis pilihanmu.',
                      style: TextStyle(
                        color: theme.textSecondary,
                        fontSize: 12.4,
                        fontWeight: FontWeight.w500,
                        height: 1.32,
                      ),
                    ),
                  ],
                ),
              ),

              // Crisp Search Input Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: isBrutal
                        ? theme.cardBgColor
                        : (isIpod
                            ? (theme.isLightCanvas
                                ? const Color(0xFFF3F6FA)
                                : theme.cardBgColor)
                            : Colors.white.withOpacity(0.085)),
                    borderRadius: BorderRadius.circular(
                      isBrutal ? 12 : (isIpod ? 13 : 16),
                    ),
                    border: Border.all(
                      color: isBrutal
                          ? theme.brutalBorderColor
                          : (isIpod
                              ? theme.ipodWheelBorder
                              : Colors.white.withOpacity(0.16)),
                      width: isBrutal ? 1.8 : 1.0,
                    ),
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onSearchChanged,
                    textAlignVertical: TextAlignVertical.center,
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 13.8,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: _step == 0
                          ? 'Cari artis favorit lain...'
                          : 'Cari judul lagu favoritmu...',
                      hintStyle: TextStyle(
                        color: theme.textMuted,
                        fontSize: 13.2,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: theme.textMuted,
                        size: 20,
                      ),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(
                                Icons.close_rounded,
                                color: theme.textMuted,
                                size: 18,
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                _onSearchChanged('');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),

              // Selected Chips Strip with Mini Thumbnails
              if ((_step == 0 && _selectedArtists.isNotEmpty) ||
                  (_step == 1 && _selectedSongs.isNotEmpty)) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    itemCount: _step == 0
                        ? _selectedArtists.length
                        : _selectedSongs.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 7),
                    itemBuilder: (_, idx) {
                      final label = _step == 0
                          ? _selectedArtists[idx].name
                          : _selectedSongs[idx].title;
                      final chipThumb = _step == 0
                          ? (_selectedArtists[idx].thumbnailUrl.isNotEmpty
                              ? _fastThumbUrl(_selectedArtists[idx].thumbnailUrl)
                              : (_artistThumbCache[
                                      _selectedArtists[idx].name.toLowerCase()] ??
                                  ''))
                          : _fastThumbUrl(_selectedSongs[idx].thumbnailUrl);
                      return GestureDetector(
                        onTap: () {
                          if (_step == 0) {
                            _toggleArtist(_selectedArtists[idx]);
                          } else {
                            _toggleSong(_selectedSongs[idx]);
                          }
                        },
                        child: Container(
                          padding: EdgeInsets.fromLTRB(
                            chipThumb.isNotEmpty ? 4 : 10,
                            3,
                            9,
                            3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(isBrutal ? 1.0 : 0.16),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: isBrutal
                                  ? theme.brutalBorderColor
                                  : accent.withOpacity(0.55),
                              width: isBrutal ? 1.5 : 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (chipThumb.isNotEmpty) ...[
                                ClipOval(
                                  child: CachedNetworkImage(
                                    imageUrl: chipThumb,
                                    width: 22,
                                    height: 22,
                                    memCacheWidth: 64,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 125),
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isBrutal ? onAccent : accent,
                                    fontSize: 11.4,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: isBrutal ? onAccent : accent,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 12),

              // Main Content Area (Step 0: Neat 3-Column Artist Grid | Step 1: Polished Song List)
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _step == 0
                      ? _buildArtistStep(theme, accent, onAccent)
                      : _buildSongStep(theme, accent, onAccent),
                ),
              ),

              // Sticky Bottom CTA Bar
              Container(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                decoration: BoxDecoration(
                  color: theme.scaffoldBgColor.withOpacity(
                    isBrutal || isIpod ? 0.96 : 0.86,
                  ),
                  border: Border(
                    top: BorderSide(
                      color: isBrutal
                          ? theme.brutalBorderColor
                          : theme.dividerColor,
                      width: isBrutal ? 1.6 : 0.8,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _step == 0
                              ? '$count / $_minRequired Artis'
                              : '$count / $_minRequired Lagu',
                          style: GoogleFonts.plusJakartaSans(
                            color: meetsMin ? accent : theme.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          meetsMin
                              ? 'Siap lanjut!'
                              : 'Pilih $remaining lagi atau lewati',
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 10.8,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: IosSpringButton(
                        borderRadius: isBrutal ? 12 : 18,
                        onTap: meetsMin
                            ? (_step == 0 ? _goToStep2 : _finishAndSave)
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: meetsMin ? accent : theme.subtleFill,
                            borderRadius: BorderRadius.circular(
                              isBrutal ? 12 : 18,
                            ),
                            border: isBrutal
                                ? Border.all(
                                    color: theme.brutalBorderColor,
                                    width: meetsMin ? 2.0 : 1.4,
                                  )
                                : null,
                            boxShadow: meetsMin && isBrutal
                                ? [
                                    BoxShadow(
                                      color: theme.brutalShadowColor,
                                      blurRadius: 0,
                                      offset: const Offset(3.0, 3.0),
                                    ),
                                  ]
                                : null,
                          ),
                          child: _isSaving
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: onAccent,
                                  ),
                                )
                              : Text(
                                  _step == 0
                                      ? 'Lanjut Pilih Lagu'
                                      : 'Simpan & Racik Beranda',
                                  style: TextStyle(
                                    color: meetsMin ? onAccent : theme.textMuted,
                                    fontSize: 13.6,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArtistStep(ThemeProvider theme, Color accent, Color onAccent) {
    final isSearching = _searchCtrl.text.trim().isNotEmpty;
    if (_isSearchingArtists) {
      return Center(
        key: const ValueKey('artist_loading'),
        child: CircularProgressIndicator(color: accent),
      );
    }

    final List<TasteArtistSeed> items = isSearching
        ? _artistSearchResults
        : _starterArtists.map((e) {
            final name = e['name'] as String;
            final key = name.toLowerCase();
            return TasteArtistSeed(
              name: name,
              thumbnailUrl: _artistThumbCache[key] ?? '',
              browseId: _artistBrowseIdCache[key],
            );
          }).toList();

    if (items.isEmpty) {
      return Center(
        key: const ValueKey('artist_empty'),
        child: Text(
          'Artis tidak ditemukan. Coba kata kunci lain.',
          style: TextStyle(color: theme.textMuted, fontSize: 13),
        ),
      );
    }

    return GridView.builder(
      key: ValueKey('artist_grid_${isSearching ? "s" : "d"}'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
      physics: const BouncingScrollPhysics(),
      cacheExtent: 600,
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 14,
        crossAxisSpacing: 12,
        childAspectRatio: 0.74,
      ),
      itemBuilder: (_, idx) {
        final artist = items[idx];
        final selected = _isArtistSelected(artist.name);
        final fallbackColor = _artistColor(artist.name);
        final initials = artist.name
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
            .join();
        final thumb = _fastThumbUrl(artist.thumbnailUrl);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _toggleArtist(artist),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 170),
                      padding: EdgeInsets.all(selected ? 3.2 : 0),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? accent
                              : (theme.isNeoBrutalism
                                  ? theme.brutalBorderColor
                                  : theme.dividerColor.withOpacity(0.8)),
                          width: selected
                              ? 2.6
                              : (theme.isNeoBrutalism ? 1.8 : 1.0),
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: accent.withOpacity(0.32),
                                  blurRadius: 12,
                                ),
                              ]
                            : null,
                      ),
                      child: ClipOval(
                        child: thumb.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: thumb,
                                width: double.infinity,
                                height: double.infinity,
                                memCacheWidth: 180,
                                fadeInDuration:
                                    const Duration(milliseconds: 140),
                                fit: BoxFit.cover,
                                placeholder: (_, __) =>
                                    _artistMonogram(initials, fallbackColor),
                                errorWidget: (_, __, ___) =>
                                    _artistMonogram(initials, fallbackColor),
                              )
                            : _artistMonogram(initials, fallbackColor),
                      ),
                    ),
                    if (selected)
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.scaffoldBgColor,
                              width: 2.0,
                            ),
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: onAccent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              Expanded(
                child: Text(
                  artist.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    color: selected ? accent : theme.textPrimary,
                    fontSize: 11.8,
                    height: 1.18,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _artistMonogram(String initials, Color color) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.35)!],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '♪' : initials,
        style: GoogleFonts.plusJakartaSans(
          color: Colors.white,
          fontSize: 21,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
    );
  }

  Widget _buildSongStep(ThemeProvider theme, Color accent, Color onAccent) {
    final isSearching = _searchCtrl.text.trim().isNotEmpty;
    final list = isSearching ? _songSearchResults : _suggestedSongs;

    if (_isSearchingSongs ||
        (!isSearching && _isLoadingSuggestedSongs && list.isEmpty)) {
      return Center(
        key: const ValueKey('songs_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: accent),
            const SizedBox(height: 12),
            Text(
              'Meracik saran lagu dari artis pilihanmu...',
              style: TextStyle(
                color: theme.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (list.isEmpty) {
      return Center(
        key: const ValueKey('songs_empty'),
        child: Text(
          'Lagu tidak ditemukan. Coba ketik judul lagu favoritmu di atas.',
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.textMuted, fontSize: 13),
        ),
      );
    }

    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;

    return Column(
      key: ValueKey('song_list_${isSearching ? "s" : "d"}'),
      children: [
        if (!isSearching && _isLoadingSuggestedSongs)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                minHeight: 2.5,
                color: accent,
                backgroundColor: theme.dividerColor.withOpacity(0.4),
              ),
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 22),
            physics: const BouncingScrollPhysics(),
            cacheExtent: 600,
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, idx) {
              final song = list[idx];
              final selected = _isSongSelected(song.videoId);
              final thumb = _fastThumbUrl(song.thumbnailUrl);

              return GestureDetector(
                onTap: () => _toggleSong(song),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withOpacity(isBrutal ? 0.22 : 0.15)
                        : (isBrutal
                            ? theme.cardBgColor
                            : (isIpod
                                ? (theme.isLightCanvas
                                    ? const Color(0xFFF5F8FB)
                                    : theme.cardBgColor)
                                : Colors.white.withOpacity(0.055))),
                    borderRadius: BorderRadius.circular(isBrutal ? 12 : 14),
                    border: Border.all(
                      color: selected
                          ? (isBrutal ? theme.brutalBorderColor : accent)
                          : (isBrutal
                              ? theme.brutalBorderColor
                              : theme.dividerColor),
                      width: selected
                          ? (isBrutal ? 2.0 : 1.4)
                          : (isBrutal ? 1.5 : 0.8),
                    ),
                    boxShadow: selected && isBrutal
                        ? [
                            BoxShadow(
                              color: theme.brutalShadowColor,
                              blurRadius: 0,
                              offset: const Offset(2.5, 2.5),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: thumb.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: thumb,
                                width: 50,
                                height: 50,
                                memCacheWidth: 150,
                                fadeInDuration:
                                    const Duration(milliseconds: 140),
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(
                                  width: 50,
                                  height: 50,
                                  color: theme.subtleFill,
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    color: theme.textMuted.withOpacity(0.6),
                                    size: 20,
                                  ),
                                ),
                                errorWidget: (_, __, ___) => Container(
                                  width: 50,
                                  height: 50,
                                  color: theme.subtleFill,
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    color: theme.textMuted,
                                    size: 20,
                                  ),
                                ),
                              )
                            : Container(
                                width: 50,
                                height: 50,
                                color: theme.subtleFill,
                                child: Icon(
                                  Icons.music_note_rounded,
                                  color: theme.textMuted,
                                  size: 20,
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                color: theme.textPrimary,
                                fontSize: 13.6,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2.5),
                            Text(
                              song.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.textSecondary,
                                fontSize: 11.6,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: selected ? accent : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? accent
                                : theme.textMuted.withOpacity(0.55),
                            width: 1.8,
                          ),
                        ),
                        child: selected
                            ? Icon(Icons.check_rounded, size: 15, color: onAccent)
                            : null,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
