import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import '../models/song_model.dart';
import 'lossless_audio_service.dart';

class ResolvedAudioStream {
  final Uri url;
  final Uri? hlsUrl;
  final Map<String, String> headers;
  final int bitrateKbps;
  final String mimeType;
  final int contentLength;
  final bool isLossless;
  final bool isDashManifest;
  final String? formatLabel;
  final String fileExtension;

  const ResolvedAudioStream({
    required this.url,
    this.hlsUrl,
    required this.headers,
    required this.bitrateKbps,
    required this.mimeType,
    this.contentLength = 0,
    this.isLossless = false,
    this.isDashManifest = false,
    this.formatLabel,
    this.fileExtension = 'm4a',
  });
}

class _CachedStreamEntry {
  final ResolvedAudioStream stream;
  final DateTime expiresAt;
  const _CachedStreamEntry(this.stream, this.expiresAt);
  bool get isValid => DateTime.now().isBefore(expiresAt);
}

class _ParsedCol1 {
  final String artist;
  final String album;
  final int durationSec;
  final String rawJoined;
  final bool hasVerifiedArtistLink;
  final bool hasVerifiedAlbumLink;

  const _ParsedCol1({
    this.artist = 'Unknown Artist',
    this.album = 'YouTube Music',
    this.durationSec = 205,
    this.rawJoined = '',
    this.hasVerifiedArtistLink = false,
    this.hasVerifiedAlbumLink = false,
  });
}

class _SearchCandidate {
  final ZunifySong song;
  final bool isOfficialAtv;
  final bool isOfficialMusicVideo;
  final bool isHybridVideo;
  final bool hasVerifiedArtistLink;
  final bool hasVerifiedAlbumLink;
  final int viewCount;
  final int origIdx;

  const _SearchCandidate({
    required this.song,
    required this.isOfficialAtv,
    this.isOfficialMusicVideo = false,
    required this.isHybridVideo,
    required this.hasVerifiedArtistLink,
    required this.hasVerifiedAlbumLink,
    required this.viewCount,
    required this.origIdx,
  });
}

/// Zunify v1.2 Direct YouTube Music (`WEB_REMIX`) + `VISIONOS` (`AusDMusic` NewPipe/SmartTube)
/// InnerTube Audio Stream Engine.
/// Verified HTTP 200/206 ExoPlayer playback without PoToken/403 blocks or login.
class YTMusicService {
  static const String _ytmSearchUrl =
      'https://music.youtube.com/youtubei/v1/search?prettyPrint=false';
  static const String _ytmNextUrl =
      'https://music.youtube.com/youtubei/v1/next?prettyPrint=false';
  static const String _ytmBrowseUrl =
      'https://music.youtube.com/youtubei/v1/browse?prettyPrint=false';
  static const String _ytVisionOsPlayerBaseUrl =
      'https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false';
  static const String _swJsDataUrl = 'https://www.youtube.com/sw.js_data';
  static const String _webRemixVersion = '1.20250501.03.00';
  static const Map<String, String> _webRemixHeaders = {
    'Content-Type': 'application/json',
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
    'Origin': 'https://music.youtube.com',
    'Referer': 'https://music.youtube.com/',
  };
  static final RegExp _durationTokenRegex = RegExp(r'^\d{1,2}:\d{2}(?::\d{2})?$');

  static const String _alphaNumChars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
  final Random _random = Random();
  final http.Client _http = http.Client();
  late final LosslessAudioService _losslessService =
      LosslessAudioService(client: _http);

  String? _cachedVisitorData;
  DateTime? _visitorDataFetchedAt;

  final Map<String, _CachedStreamEntry> _streamCache = {};
  final Map<String, List<ZunifySong>> _searchCache = {};
  final Map<String, List<String>> _suggestionCache = {};
  static const int _maxStreamCacheEntries = 48;
  static const int _maxSearchCacheEntries = 36;
  static const int _maxSuggestionCacheEntries = 48;

  void _putStreamCache(String key, _CachedStreamEntry entry) {
    _streamCache.remove(key);
    _streamCache[key] = entry;
    while (_streamCache.length > _maxStreamCacheEntries) {
      _streamCache.remove(_streamCache.keys.first);
    }
  }

  void _trimSearchCacheIfNeeded() {
    while (_searchCache.length > _maxSearchCacheEntries) {
      _searchCache.remove(_searchCache.keys.first);
    }
  }

  void _putSuggestionCache(String key, List<String> items) {
    _suggestionCache.remove(key);
    _suggestionCache[key] = items;
    while (_suggestionCache.length > _maxSuggestionCacheEntries) {
      _suggestionCache.remove(_suggestionCache.keys.first);
    }
  }

  bool _isOpusFormat(Map<String, dynamic> f) {
    final itag = (f['itag'] as num?)?.toInt() ?? 0;
    if (itag == 249 || itag == 250 || itag == 251 || itag == 774) return true;
    final mime = (f['mimeType']?.toString() ?? '').toLowerCase();
    return mime.contains('opus') || mime.contains('webm');
  }

  Map<String, dynamic> _pickOptimalAudioFormat(
    List<Map<String, dynamic>> sorted,
    String effectiveTier,
  ) {
    if (effectiveTier == 'low') {
      // Opus itag 249 (~57kbps) is perceptually much crisper than HE-AAC 139 (~50kbps)
      for (final f in sorted) {
        if (((f['itag'] as num?)?.toInt() ?? 0) == 249) return f;
      }
      for (final f in sorted) {
        if (_isOpusFormat(f) && ((f['bitrate'] as num?)?.toInt() ?? 0) <= 85000) {
          return f;
        }
      }
      return sorted.first;
    }
    if (effectiveTier == 'standard') {
      // Sweet spot: Opus 250 (~75-90k) / 251 (~140k) or AAC 140 (~130k)
      for (final f in sorted) {
        final br = ((f['bitrate'] as num?)?.toInt() ?? 0) ~/ 1000;
        if (_isOpusFormat(f) && br >= 70 && br <= 145) return f;
      }
      return sorted.firstWhere(
        (f) {
          final br = ((f['bitrate'] as num?)?.toInt() ?? 0) ~/ 1000;
          return br >= 68 && br <= 145;
        },
        orElse: () => sorted[sorted.length ~/ 2],
      );
    }
    // HIGH: Prefer 256kbps studio (itag 774 Opus / 141 AAC), else Opus 251 (~142-165k) over AAC 140
    final top = sorted.last;
    final topKbps = ((top['bitrate'] as num?)?.toInt() ?? 0) ~/ 1000;
    for (final f in sorted) {
      if (((f['itag'] as num?)?.toInt() ?? 0) == 774) return f;
    }
    for (final f in sorted) {
      if (((f['itag'] as num?)?.toInt() ?? 0) == 141) return f;
    }
    for (int i = sorted.length - 1; i >= 0; i--) {
      final f = sorted[i];
      final br = ((f['bitrate'] as num?)?.toInt() ?? 0) ~/ 1000;
      if (_isOpusFormat(f) && br >= topKbps - 25) return f;
    }
    return top;
  }

  YTMusicService() {
    // Pre-warm InnerTube visitorData asynchronously so first stream starts faster
    unawaited(_getVisitorData());
  }

  String _generateRandomToken(int length) {
    final sb = StringBuffer();
    for (int i = 0; i < length; i++) {
      sb.write(_alphaNumChars[_random.nextInt(_alphaNumChars.length)]);
    }
    return sb.toString();
  }

  void _captureVisitorDataFromResponse(Map<String, dynamic> data) {
    final token = data['responseContext']?['visitorData']?.toString();
    if (token != null && token.isNotEmpty) {
      _cachedVisitorData = token;
      _visitorDataFetchedAt = DateTime.now();
    }
  }

  /// Fetches fresh `visitorData` token from YouTube `sw.js_data` or cached responseContext
  Future<String?> _getVisitorData({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _cachedVisitorData != null &&
        _visitorDataFetchedAt != null &&
        DateTime.now().difference(_visitorDataFetchedAt!).inMinutes < 45) {
      return _cachedVisitorData;
    }
    try {
      final res = await _http.get(
        Uri.parse(_swJsDataUrl),
        headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        String raw = utf8.decode(res.bodyBytes);
        if (raw.startsWith(")]}'")) {
          raw = raw.substring(4);
        }
        final decoded = jsonDecode(raw) as List<dynamic>;
        final token = decoded[0][2][0][0][13]?.toString();
        if (token != null && token.isNotEmpty) {
          _cachedVisitorData = token;
          _visitorDataFetchedAt = DateTime.now();
          return token;
        }
      }
    } catch (_) {}
    return _cachedVisitorData;
  }

  /// Searches genuine official YouTube Music Songs via `WEB_REMIX` (`ytmusicapi` protocol).
  /// - Always prioritizes original YouTube Music ATV tracks (full multi-artist & album parsing).
  /// - Runs canonical catalog lookup (Deezer) in parallel for specific track queries to
  ///   boost the authentic original artist to #1 and demote DistroKid covers/reuploads.
  /// - Automatically rescues tracks hidden/locked on YT Music anonymous Songs search
  ///   (e.g. Music-Premium-gated hits like "One Dance" by Drake) via canonical ATV re-query
  ///   + unfiltered YT Music Top Result / sub-items / Video shelves (preferring studio duration).
  Future<List<ZunifySong>> searchSongs(String query, {int limit = 20}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final cacheKey = '${trimmed.toLowerCase()}_$limit';
    if (_searchCache.containsKey(cacheKey)) {
      return _searchCache[cacheKey]!;
    }

    try {
      final isVidQuery = _isInternalVideoIdQuery(trimmed);
      final qTokens = _tokenizeNormalized(trimmed);
      final meaningfulTokens = qTokens
          .where((w) => w.length >= 2 && !_genericSearchWords.contains(w))
          .toList();
      final shouldFetchCanonical = !isVidQuery &&
          meaningfulTokens.isNotEmpty &&
          meaningfulTokens.length <= 7 &&
          !trimmed.contains('http');

      final clientMap = <String, dynamic>{
        'clientName': 'WEB_REMIX',
        'clientVersion': _webRemixVersion,
        'hl': 'id',
        'gl': 'ID',
        if (_cachedVisitorData != null && _cachedVisitorData!.isNotEmpty)
          'visitorData': _cachedVisitorData,
      };

      final futures = await Future.wait<dynamic>([
        _http
            .post(
              Uri.parse(_ytmSearchUrl),
              headers: _webRemixHeaders,
              body: jsonEncode({
                'query': trimmed,
                // Official YouTube Music Strict "Songs Only" filter param
                'params': 'EgWKAQIIAWoKEAkQChAFEAMQBA==',
                'context': {'client': clientMap},
              }),
            )
            .timeout(const Duration(seconds: 9))
            .catchError((_) => http.Response('', 500)),
        if (shouldFetchCanonical)
          _fetchCanonicalTopTrack(trimmed)
        else
          Future<Map<String, dynamic>?>.value(null),
      ]);

      final res = futures[0] as http.Response;
      final canonical = futures[1] as Map<String, dynamic>?;

      var candidates = <_SearchCandidate>[];
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        final data =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        _captureVisitorDataFromResponse(data);
        candidates = _parseWebRemixSearchCandidates(
          data,
          limit: limit + 10,
          rawQuery: trimmed,
        );
      }

      // Check whether the user's query matches the canonical top original track
      final hasStrongCanonical =
          canonical != null && _canonicalMatchesQuery(canonical, trimmed);
      final alreadyHasCanonicalAtv = hasStrongCanonical &&
          candidates.any(
            (c) =>
                !_isCoverOrDerivative(c.song, trimmed) &&
                _songMatchesCanonical(c.song, canonical),
          );

      // If canonical original artist isn't present in initial ID Songs-only results
      // (either user typed title-only like "one dance" / "attention" where a cover appeared,
      // OR the official track is hidden as Music-Premium-only like Drake - One Dance),
      // try in parallel:
      //  (a) YT Music official Songs-only using "$canonicalArtist $canonicalTitle" (gets real ATV!)
      //  (b) YT Music unfiltered search using "$canonicalArtist $canonicalTitle" (rescues Premium-gated tracks!)
      final needsHybridFallback = !isVidQuery &&
          ((hasStrongCanonical && !alreadyHasCanonicalAtv) ||
              candidates.length < 4 ||
              !_hasCleanExactCandidateMatch(candidates, trimmed));

      if (needsHybridFallback) {
        final existingIds = candidates.map((c) => c.song.videoId).toSet();
        final canonArtist = canonical?['artist']?.toString().trim() ?? '';
        final canonTitle = canonical?['title']?.toString().trim() ?? '';
        final canonQuery = (hasStrongCanonical &&
                canonArtist.isNotEmpty &&
                canonTitle.isNotEmpty)
            ? '$canonArtist $canonTitle'
            : trimmed;
        final tryCanonSongsFirst = hasStrongCanonical &&
            canonQuery.toLowerCase() != trimmed.toLowerCase();

        final rescueFutures = await Future.wait<List<_SearchCandidate>>([
          if (tryCanonSongsFirst)
            _fetchStrictSongsCandidates(
              canonQuery,
              limit: 8,
              existingIds: existingIds,
              rawQuery: trimmed,
            )
          else
            Future<List<_SearchCandidate>>.value(const []),
          _searchHybridVideoCandidates(
            canonQuery,
            rawUserQuery: trimmed,
            existingIds: existingIds,
            canonicalHint: hasStrongCanonical ? canonical : null,
          ),
        ]);

        final canonAtvHits = rescueFutures[0];
        final hybridHits = rescueFutures[1];

        // ALWAYS prefer genuine YT Music official ATV over UGC video when canonical ATV was found!
        final foundRealAtv = hasStrongCanonical &&
            canonAtvHits.any(
              (c) =>
                  !_isCoverOrDerivative(c.song, trimmed) &&
                  _songMatchesCanonical(c.song, canonical),
            );

        final mergedSeen = <String>{...existingIds};
        final extras = <_SearchCandidate>[];
        for (final c in canonAtvHits) {
          if (mergedSeen.add(c.song.videoId)) extras.add(c);
        }
        if (!foundRealAtv || candidates.length + extras.length < 4) {
          for (final c in hybridHits) {
            if (mergedSeen.add(c.song.videoId)) extras.add(c);
          }
        }
        if (extras.isNotEmpty) {
          candidates = [...extras, ...candidates];
        }
      }

      final ranked = _rankAndDedupeCandidates(
        candidates,
        rawQuery: trimmed,
        canonical: hasStrongCanonical ? canonical : null,
      ).take(limit).toList();

      if (ranked.isNotEmpty) {
        _searchCache[cacheKey] = ranked;
        _trimSearchCacheIfNeeded();
      }
      return ranked;
    } catch (_) {
      return [];
    }
  }

  Future<List<_SearchCandidate>> _fetchStrictSongsCandidates(
    String query, {
    required int limit,
    required Set<String> existingIds,
    required String rawQuery,
  }) async {
    try {
      final res = await _http
          .post(
            Uri.parse(_ytmSearchUrl),
            headers: _webRemixHeaders,
            body: jsonEncode({
              'query': query,
              'params': 'EgWKAQIIAWoKEAkQChAFEAMQBA==',
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': _webRemixVersion,
                  'hl': 'id',
                  'gl': 'ID',
                  if (_cachedVisitorData != null &&
                      _cachedVisitorData!.isNotEmpty)
                    'visitorData': _cachedVisitorData,
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return const [];
      final data =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      _captureVisitorDataFromResponse(data);
      return _parseWebRemixSearchCandidates(
        data,
        limit: limit,
        rawQuery: rawQuery,
      ).where((c) => !existingIds.contains(c.song.videoId)).toList();
    } catch (_) {
      return const [];
    }
  }

  bool _isInternalVideoIdQuery(String q) =>
      RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(q.trim());

  static final RegExp _coverNoiseRegex = RegExp(
    r'\b(cover|covers|karaoke|lullaby|rendition|renditions|originally performed|in the style of|made famous by|rework|slowed|sped\s*up|speed\s*up|nightcore|8d\s*audio|tribute|instrumental|piano\s*(version|cover)|guitar\s*(version|cover)|acoustic\s*(version|cover)|salsa\s*version|jazz\s*version|lo-?fi\s*version|orchestral\s*version|music\s*box|ringtone|remix|mashup|bootleg|jedag\s*jedug|koplo|parody|chipmunk|bass\s*boosted|reverbed?|8-?bit|midi|backing\s*track|minus\s*one|synthesia|tutorial)\b',
    caseSensitive: false,
  );

  static final RegExp _liveVariantRegex = RegExp(
    r'\b(live\s+(on|at|from|in)\b|snl|concert|fancam|tiny\s*desk|unplugged|mtv\s*unplugged)\b',
    caseSensitive: false,
  );

  static const List<String> _coverFarmArtists = [
    'rockabye baby',
    'the karaoke studio',
    'karaoke',
    'sing king',
    'karafun',
    'pop tracks',
    'romantic latin project',
    'kidz bop',
    'vitamin string quartet',
    'piano tribute',
    'midnite string',
    'twinkle twinkle little rock star',
    'lullaby babies',
    'music box mania',
    'hit crew',
    'ameritz',
    'coverlandia',
    'acoustic hits',
    'tribute band',
    'relaxing piano',
  ];

  bool _isCoverFarmArtist(String artist, String rawQuery) {
    final aLower = artist.toLowerCase();
    final qLower = rawQuery.toLowerCase();
    for (final farm in _coverFarmArtists) {
      if (aLower.contains(farm) && !qLower.contains(farm)) return true;
    }
    return false;
  }

  bool _isLiveVariant(ZunifySong song, String rawQuery) {
    final qLower = rawQuery.toLowerCase();
    if (qLower.contains('live') ||
        qLower.contains('snl') ||
        qLower.contains('concert') ||
        qLower.contains('unplugged')) {
      return false;
    }
    final combined = '${song.title} ${song.album}';
    return _liveVariantRegex.hasMatch(combined);
  }

  bool _isCoverOrDerivative(ZunifySong song, String rawQuery) {
    if (_isCoverFarmArtist(song.artist, rawQuery)) return true;
    final qLower = rawQuery.toLowerCase();
    final combined = '${song.title} ${song.artist} ${song.album}'.toLowerCase();
    for (final m in _coverNoiseRegex.allMatches(combined)) {
      final matched = m.group(0)!.toLowerCase();
      if (!qLower.contains(matched)) return true;
    }
    return false;
  }

  String _stripTitleDecorations(String title) {
    return title
        .replaceAll(
          RegExp(
            r'\s*[\(\[]\s*(feat\.?|ft\.?|with|official|lyrics?|audio|video|remaster(ed)?|explicit|radio\s*edit|single\s*version|album\s*version|deluxe|bonus\s*track)[^\)\]]*[\)\]]',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(r'\s+(feat\.?|ft\.?)\s+.*$', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  String _primaryArtistName(String artist) {
    final parts = artist.split(
      RegExp(r'\s*(?:,|&| x | feat\.?| ft\.?|\u2022)\s*', caseSensitive: false),
    );
    return parts.isNotEmpty ? parts.first.trim() : artist.trim();
  }

  bool _canonicalMatchesQuery(Map<String, dynamic> canon, String rawQuery) {
    final qToks = _tokenizeNormalized(rawQuery)
        .where((w) => w.length >= 2 && !_genericSearchWords.contains(w))
        .toList();
    if (qToks.isEmpty) return false;
    final cTitle = canon['title']?.toString() ?? '';
    final cArtist = canon['artist']?.toString() ?? '';
    if (cTitle.isEmpty || cArtist.isEmpty) return false;

    final cToks = _tokenizeNormalized('$cTitle $cArtist').toSet();
    final hits = qToks.where(cToks.contains).length;
    if (qToks.length <= 2) return hits == qToks.length;
    return hits >= (qToks.length * 0.75).ceil();
  }

  bool _songMatchesCanonical(ZunifySong song, Map<String, dynamic> canon) {
    final cTitleToks =
        _tokenizeNormalized(_stripTitleDecorations(canon['title']?.toString() ?? ''));
    final cArtToks =
        _tokenizeNormalized(_primaryArtistName(canon['artist']?.toString() ?? ''));
    if (cTitleToks.isEmpty || cArtToks.isEmpty) return false;

    final sTitleToks =
        _tokenizeNormalized(_stripTitleDecorations(song.title)).toSet();
    final sArtToks = _tokenizeNormalized('${song.artist} ${song.title}').toSet();

    final titleHits = cTitleToks.where(sTitleToks.contains).length;
    final artMatch = cArtToks.every(sArtToks.contains);
    final titleMatch = cTitleToks.length == 1
        ? titleHits == 1 && sTitleToks.length <= 3
        : titleHits >= (cTitleToks.length * 0.8).ceil();
    return artMatch && titleMatch;
  }

  bool _songSharesCanonicalTitleOnly(
    ZunifySong song,
    Map<String, dynamic> canon,
  ) {
    final cTitleClean =
        _tokenizeNormalized(_stripTitleDecorations(canon['title']?.toString() ?? ''))
            .join(' ');
    final sTitleClean =
        _tokenizeNormalized(_stripTitleDecorations(song.title)).join(' ');
    if (cTitleClean.isEmpty || sTitleClean.isEmpty) return false;
    if (sTitleClean != cTitleClean) return false;
    final cArtToks =
        _tokenizeNormalized(_primaryArtistName(canon['artist']?.toString() ?? ''));
    final sArtToks = _tokenizeNormalized(song.artist).toSet();
    return cArtToks.isNotEmpty && !cArtToks.every(sArtToks.contains);
  }

  bool _hasCleanExactCandidateMatch(
    List<_SearchCandidate> items,
    String rawQuery,
  ) {
    final qTokens = _tokenizeNormalized(rawQuery)
        .where((w) => w.length >= 2 && !_genericSearchWords.contains(w))
        .toList();
    if (qTokens.isEmpty) return true;

    for (final c in items.take(qTokens.length == 1 ? 5 : 8)) {
      if (_isCoverOrDerivative(c.song, rawQuery)) continue;
      if (_isLiveVariant(c.song, rawQuery)) continue;
      final haystack =
          _tokenizeNormalized('${c.song.title} ${c.song.artist}').toSet();
      final matched = qTokens.where(haystack.contains).length;
      if (matched == qTokens.length) return true;
    }
    return false;
  }

  List<ZunifySong> _rankAndDedupeCandidates(
    List<_SearchCandidate> items, {
    required String rawQuery,
    Map<String, dynamic>? canonical,
  }) {
    if (items.isEmpty) return const [];
    final qClean = _tokenizeNormalized(rawQuery).join(' ');
    final qTokens = _tokenizeNormalized(rawQuery)
        .where((w) => w.length >= 2 && !_genericSearchWords.contains(w))
        .toList();
    final cDur = (canonical?['duration'] as int?) ?? 0;
    final cAlbumToks = canonical != null
        ? _tokenizeNormalized(canonical['album']?.toString() ?? '').toSet()
        : const <String>{};
    final cRank = (canonical?['rank'] as int?) ?? 0;
    final isPopularCanonical = canonical != null && cRank >= 200000;

    int scoreOf(_SearchCandidate c) {
      final s = c.song;
      final isNoise = _isCoverOrDerivative(s, rawQuery);
      final isFarm = _isCoverFarmArtist(s.artist, rawQuery);
      final isLive = _isLiveVariant(s, rawQuery);
      final cleanTitle = _stripTitleDecorations(s.title);
      final cleanTitleNorm = _tokenizeNormalized(cleanTitle).join(' ');
      final titleToks = _tokenizeNormalized(s.title).toSet();
      final artToks = _tokenizeNormalized(s.artist).toSet();
      final allToks = {...titleToks, ...artToks};

      int sc = 0;

      // 1. Source authenticity: Official YT Music ATV strictly beats OMV / UGC video
      if (c.isOfficialAtv) {
        sc += 95;
      } else if (c.isOfficialMusicVideo) {
        sc += 45;
      } else if (c.isHybridVideo) {
        sc += 18;
      }
      if (c.hasVerifiedArtistLink) sc += 16;
      if (c.hasVerifiedAlbumLink) sc += 10;

      // 2. Query relevance
      if (qTokens.isNotEmpty) {
        final hitCount = qTokens.where(allToks.contains).length;
        sc += hitCount * 24;
        if (hitCount == qTokens.length) sc += 75;
        if (cleanTitleNorm == qClean) sc += 48;
        final artHits = qTokens.where(artToks.contains).length;
        if (artHits > 0 && titleToks.any(qTokens.contains)) sc += 32;
      }

      // 3. Canonical original artist & track verification
      if (canonical != null && !isNoise) {
        if (_songMatchesCanonical(s, canonical)) {
          sc += c.isOfficialAtv ? 320 : 250;
          if (cDur > 0) {
            final diff = (s.durationSeconds - cDur).abs();
            if (diff <= 5) {
              sc += 45;
            } else if (diff <= 14) {
              sc += 25;
            } else if (diff > 35) {
              sc -= 35;
            }
          }
          if (cAlbumToks.isNotEmpty) {
            final sAlb = _tokenizeNormalized(s.album).toSet();
            if (cAlbumToks.any(sAlb.contains)) sc += 28;
          }
        } else if (isPopularCanonical &&
            _songSharesCanonicalTitleOnly(s, canonical)) {
          // Exact same title as a huge official hit, but DIFFERENT artist -> almost always a knockoff/cover!
          sc -= 155;
        }
      }

      // 4. Hybrid view-count authority bonus (picks 449M studio audio over random 5k reupload)
      if (c.isHybridVideo && c.viewCount > 0) {
        if (c.viewCount >= 50000000) {
          sc += 45;
        } else if (c.viewCount >= 5000000) {
          sc += 30;
        } else if (c.viewCount >= 500000) {
          sc += 16;
        }
      }

      // 5. Cover / Karaoke / Lullaby / Live penalties (only when user didn't query them)
      if (isLive) sc -= 85;
      if (isNoise) sc -= 180;
      if (isFarm) sc -= 140;

      // Preserve YT Music native ranking order mildly on close ties
      sc -= c.origIdx * 2;
      return sc;
    }

    final scored = items.map((c) => (c, scoreOf(c))).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));

    // Deduplicate normalized (cleanTitle | primaryArtist), keeping highest-scoring entry
    final cleanList = <ZunifySong>[];
    final noiseList = <ZunifySong>[];
    final seenKeys = <String>{};
    final seenVids = <String>{};

    for (final pair in scored) {
      final s = pair.$1.song;
      if (!seenVids.add(s.videoId)) continue;
      final tKey = _tokenizeNormalized(_stripTitleDecorations(s.title)).join(' ');
      final aKey = _tokenizeNormalized(_primaryArtistName(s.artist)).join(' ');
      final key = '$tKey|$aKey';
      if (tKey.isNotEmpty && aKey.isNotEmpty && !seenKeys.add(key)) continue;

      if (_isCoverFarmArtist(s.artist, rawQuery)) {
        noiseList.add(s);
      } else {
        cleanList.add(s);
      }
    }

    // Hide obvious karaoke/lullaby farm spam when we already have enough real tracks
    if (cleanList.length >= 5) return cleanList;
    return [...cleanList, ...noiseList];
  }

  int _parseCompactViewCount(String text) {
    final cleaned = text.replaceAll('\u00A0', ' ').toLowerCase();
    final m = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(jt|juta|m|rb|ribu|k|b|miliar)?\s*(?:x\s*ditonton|ditonton|tayangan|views)',
    ).firstMatch(cleaned);
    if (m == null) return 0;
    final numVal =
        double.tryParse((m.group(1) ?? '0').replaceAll(',', '.')) ?? 0.0;
    final unit = m.group(2) ?? '';
    return switch (unit) {
      'b' || 'miliar' => (numVal * 1000000000).round(),
      'jt' || 'juta' || 'm' => (numVal * 1000000).round(),
      'rb' || 'ribu' || 'k' => (numVal * 1000).round(),
      _ => numVal.round(),
    };
  }

  /// Queries YT Music unfiltered search (`NO_PARAMS` -> Top Result `musicCardShelfRenderer`
  /// + `card['contents']` sub-items + `Lagu`/`Video` shelves) to rescue official hits
  /// restricted/hidden from YT Music's anonymous `Songs` shelf (e.g. Drake - "One Dance").
  Future<List<_SearchCandidate>> _searchHybridVideoCandidates(
    String searchQuery, {
    required String rawUserQuery,
    required Set<String> existingIds,
    Map<String, dynamic>? canonicalHint,
  }) async {
    try {
      final res = await _http
          .post(
            Uri.parse(_ytmSearchUrl),
            headers: _webRemixHeaders,
            body: jsonEncode({
              'query': searchQuery,
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': _webRemixVersion,
                  'hl': 'id',
                  'gl': 'ID',
                  if (_cachedVisitorData != null &&
                      _cachedVisitorData!.isNotEmpty)
                    'visitorData': _cachedVisitorData,
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 6));

      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return const [];
      final data =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      _captureVisitorDataFromResponse(data);

      final tabs = data['contents']?['tabbedSearchResultsRenderer']?['tabs']
          as List<dynamic>?;
      if (tabs == null || tabs.isEmpty) return const [];
      final firstTab = tabs[0] as Map<String, dynamic>?;
      final sections = firstTab?['tabRenderer']?['content']
          ?['sectionListRenderer']?['contents'] as List<dynamic>?;
      if (sections == null) return const [];

      final candidates = <_SearchCandidate>[];
      final seen = <String>{...existingIds};
      final qTokens = _tokenizeNormalized(searchQuery)
          .where((w) => w.length >= 2 && !_genericSearchWords.contains(w))
          .toList();
      final lowerUserQ = rawUserQuery.toLowerCase();
      int seq = 0;

      void considerCandidate({
        required String videoId,
        required String rawTitle,
        required String rawChannel,
        required String rawSubtitle,
        required int durationSec,
        required String thumbUrl,
        required String? mvType,
      }) {
        if (videoId.isEmpty || !seen.add(videoId)) return;
        if (durationSec < 55 || durationSec > 560) return;

        final lowerT = rawTitle.toLowerCase();
        const hardVideoJunk = [
          'full album',
          'kompilasi',
          'compilation',
          '1 jam',
          '1 hour',
          '2 jam',
          'nonstop',
          'reaction',
          'podcast',
          'karaoke',
          'choreography',
          'fitness',
          'dance tutorial',
          'zumba',
          'slowed',
          'sped up',
          'speed up',
          'nightcore',
          '8d audio',
          'reverb',
          'shorts',
          'tiktok',
          'ronaldo',
          'messi',
          'football',
          'edit',
          'parody',
          'chipmunk',
          'instrumental',
          'bass boosted',
          'lullaby',
          'guitar lesson',
          'piano tutorial',
        ];
        for (final j in hardVideoJunk) {
          if (lowerT.contains(j) && !lowerUserQ.contains(j)) return;
        }
        if (_isCoverFarmArtist(rawChannel, rawUserQuery)) return;
        if (RegExp(r'\b(cover|remix|mashup|koplo)\b', caseSensitive: false)
                .hasMatch(lowerT) &&
            !RegExp(r'\b(cover|remix|mashup|koplo)\b', caseSensitive: false)
                .hasMatch(lowerUserQ)) {
          return;
        }

        // Must match the query tokens meaningfully
        final allToks = _tokenizeNormalized('$rawTitle $rawChannel').toSet();
        if (qTokens.length >= 2) {
          final hits = qTokens.where(allToks.contains).length;
          final minHits = qTokens.length <= 3
              ? qTokens.length
              : (qTokens.length * 0.75).ceil();
          if (hits < minHits) return;
        }

        // Clean title & extract real artist if video title uses "Artist - Title (Lyrics)"
        var cleanedTitle = rawTitle
            .replaceAll(
              RegExp(
                r'\s*[\(\[]\s*(official\s*(music\s*)?(video|audio|lyric\s*video)|lyrics?|audio|hq|hd|visualizer|4k|explicit|color\s*coded)[^\)\]]*[\)\]]',
                caseSensitive: false,
              ),
              '',
            )
            .replaceAll(RegExp(r'\s{2,}'), ' ')
            .trim();
        var cleanedArtist = rawChannel.replaceAll(
          RegExp(r'\s*-\s*Topic$', caseSensitive: false),
          '',
        );
        var cleanedAlbum = 'Single';
        var artUrl = _upgradeThumbnailToSquareHD(thumbUrl);

        if (cleanedTitle.contains(' - ') || cleanedTitle.contains('-')) {
          final split = cleanedTitle.contains(' - ')
              ? cleanedTitle.split(' - ')
              : cleanedTitle.split('-');
          if (split.length == 2 &&
              split[0].trim().isNotEmpty &&
              split[1].trim().isNotEmpty) {
            final left = split[0].trim();
            final right = split[1].trim();
            final cArtLower =
                (canonicalHint?['artist']?.toString() ?? '').toLowerCase();
            if (cArtLower.isNotEmpty &&
                right.toLowerCase().contains(cArtLower)) {
              cleanedTitle = left;
              cleanedArtist = right;
            } else {
              cleanedArtist = left;
              cleanedTitle = right;
            }
          }
        }

        final isLive = _liveVariantRegex.hasMatch(rawTitle) &&
            !lowerUserQ.contains('live');

        // Enrich with verified canonical studio metadata ONLY when NOT live & duration aligns!
        if (canonicalHint != null && !isLive) {
          final dzTitle = canonicalHint['title']?.toString() ?? '';
          final dzArtist = canonicalHint['artist']?.toString() ?? '';
          final dzAlbum = canonicalHint['album']?.toString() ?? '';
          final dzCover = canonicalHint['cover']?.toString() ?? '';
          final dzDur = (canonicalHint['duration'] as int?) ?? 0;

          final dzArtToks = _tokenizeNormalized(_primaryArtistName(dzArtist));
          final dzTitleToks = _tokenizeNormalized(_stripTitleDecorations(dzTitle));
          final durClose = dzDur <= 0 || (durationSec - dzDur).abs() <= 18;
          final rawHasArtist = dzArtToks.every(allToks.contains);
          final rawHasTitle = dzTitleToks.isNotEmpty &&
              dzTitleToks.where(allToks.contains).length >=
                  (dzTitleToks.length * 0.8).ceil();

          if (dzTitle.isNotEmpty &&
              dzArtist.isNotEmpty &&
              durClose &&
              rawHasArtist &&
              rawHasTitle) {
            cleanedTitle = dzTitle;
            cleanedArtist = dzArtist;
            if (dzAlbum.isNotEmpty) cleanedAlbum = dzAlbum;
            if (dzCover.isNotEmpty) artUrl = dzCover;
          }
        }

        final finalTitle = cleanedTitle.isNotEmpty ? cleanedTitle : rawTitle;
        final finalArtist = cleanedArtist.isNotEmpty ? cleanedArtist : rawChannel;
        final viewCount = _parseCompactViewCount(rawSubtitle);
        final isAtv = mvType == 'MUSIC_VIDEO_TYPE_ATV' ||
            mvType == 'MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC';
        final isOmv = mvType == 'MUSIC_VIDEO_TYPE_OMV';

        candidates.add(
          _SearchCandidate(
            song: ZunifySong(
              videoId: videoId,
              title: finalTitle,
              artist: finalArtist,
              album: cleanedAlbum,
              durationSeconds: durationSec,
              thumbnailUrl: artUrl,
              highResArtUrl: artUrl,
              addedAt: DateTime.now(),
            ),
            isOfficialAtv: isAtv,
            isOfficialMusicVideo: isOmv,
            isHybridVideo: !isAtv,
            hasVerifiedArtistLink: isAtv || isOmv,
            hasVerifiedAlbumLink: isAtv && cleanedAlbum != 'Single',
            viewCount: viewCount,
            origIdx: seq++,
          ),
        );
      }

      void parseResponsiveItem(Map<String, dynamic> item) {
        final vid = item['playlistItemData']?['videoId']?.toString();
        if (vid == null || vid.isEmpty) return;
        final flex = item['flexColumns'] as List<dynamic>? ?? const [];
        if (flex.isEmpty) return;

        final col0Runs = flex[0]['musicResponsiveListItemFlexColumnRenderer']
            ?['text']?['runs'] as List<dynamic>?;
        final title = col0Runs != null
            ? col0Runs
                .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                .join()
                .trim()
            : '';
        if (title.isEmpty) return;

        final firstRun = (col0Runs != null && col0Runs.isNotEmpty)
            ? col0Runs.first as Map<String, dynamic>?
            : null;
        final mvType = firstRun?['navigationEndpoint']?['watchEndpoint']
                ?['watchEndpointMusicSupportedConfigs']
                ?['watchEndpointMusicConfig']?['musicVideoType']
            ?.toString();

        final parsedSub = flex.length > 1
            ? _parseCol1Subtitle(
                flex[1]['musicResponsiveListItemFlexColumnRenderer']?['text']
                    ?['runs'] as List<dynamic>?,
              )
            : const _ParsedCol1();

        final thumbs = item['thumbnail']?['musicThumbnailRenderer']
            ?['thumbnail']?['thumbnails'] as List<dynamic>?;
        String thumb = 'https://i.ytimg.com/vi/$vid/hqdefault.jpg';
        if (thumbs != null && thumbs.isNotEmpty) {
          thumb =
              (thumbs.last as Map<String, dynamic>)['url']?.toString() ?? thumb;
        }
        considerCandidate(
          videoId: vid,
          rawTitle: title,
          rawChannel: parsedSub.artist,
          rawSubtitle: parsedSub.rawJoined,
          durationSec: parsedSub.durationSec,
          thumbUrl: thumb,
          mvType: mvType,
        );
      }

      for (final sec in sections) {
        final secMap = sec as Map<String, dynamic>;

        // 1. Top Result Card (`musicCardShelfRenderer`) + its sub-items (`contents`)!
        final card = secMap['musicCardShelfRenderer'] as Map<String, dynamic>?;
        if (card != null) {
          final tRuns = card['title']?['runs'] as List<dynamic>? ?? const [];
          final cardTitle = tRuns
              .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
              .join()
              .trim();
          String? cardVid;
          String? cardMvType;
          if (tRuns.isNotEmpty) {
            final firstRunMap = tRuns.first as Map<String, dynamic>?;
            final we = firstRunMap?['navigationEndpoint']?['watchEndpoint']
                as Map<String, dynamic>?;
            cardVid = we?['videoId']?.toString();
            cardMvType = we?['watchEndpointMusicSupportedConfigs']
                    ?['watchEndpointMusicConfig']?['musicVideoType']
                ?.toString();
          }
          final parsedSub = _parseCol1Subtitle(
            card['subtitle']?['runs'] as List<dynamic>?,
          );
          final thumbs = card['thumbnail']?['musicThumbnailRenderer']
              ?['thumbnail']?['thumbnails'] as List<dynamic>?;
          String thumb = cardVid != null
              ? 'https://i.ytimg.com/vi/$cardVid/hqdefault.jpg'
              : '';
          if (thumbs != null && thumbs.isNotEmpty) {
            thumb = (thumbs.last as Map<String, dynamic>)['url']?.toString() ??
                thumb;
          }
          if (cardVid != null && cardVid.isNotEmpty && cardTitle.isNotEmpty) {
            considerCandidate(
              videoId: cardVid,
              rawTitle: cardTitle,
              rawChannel: parsedSub.artist,
              rawSubtitle: parsedSub.rawJoined,
              durationSec: parsedSub.durationSec,
              thumbUrl: thumb,
              mvType: cardMvType,
            );
          }

          // Parse nested sub-items directly inside Top Result card!
          final subContents = card['contents'] as List<dynamic>? ?? const [];
          for (final rawSub in subContents.take(5)) {
            final ri = (rawSub as Map<String, dynamic>)
                ['musicResponsiveListItemRenderer'] as Map<String, dynamic>?;
            if (ri != null) parseResponsiveItem(ri);
          }
        }

        // 2. Lagu & Video Shelves (`musicShelfRenderer`)
        final shelf = secMap['musicShelfRenderer'] as Map<String, dynamic>?;
        if (shelf != null) {
          final contents = shelf['contents'] as List<dynamic>? ?? const [];
          for (final rawItem in contents.take(8)) {
            final item = (rawItem as Map<String, dynamic>)
                ['musicResponsiveListItemRenderer'] as Map<String, dynamic>?;
            if (item != null) parseResponsiveItem(item);
            if (candidates.length >= 10) break;
          }
        }
        if (candidates.length >= 10) break;
      }

      return candidates;
    } catch (_) {
      return const [];
    }
  }

  /// Queries Deezer public catalog (`limit=6`, fast 2.4s timeout) to identify the
  /// canonical original artist, album, studio duration, and popularity rank for a query.
  /// Picks the highest-ranked non-cover matching track (never returns slowed/karaoke as canonical!).
  Future<Map<String, dynamic>?> _fetchCanonicalTopTrack(String query) async {
    try {
      final uri = Uri.parse('https://api.deezer.com/search').replace(
        queryParameters: {'q': query, 'limit': '6'},
      );
      final res = await _http
          .get(uri, headers: const {'User-Agent': 'Mozilla/5.0'})
          .timeout(const Duration(milliseconds: 2400));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      final data = decoded is Map ? decoded['data'] as List<dynamic>? : null;
      if (data == null || data.isEmpty) return null;

      final qLower = query.toLowerCase();
      Map<String, dynamic>? best;
      int bestRank = -1;

      for (final raw in data) {
        if (raw is! Map<String, dynamic>) continue;
        final title = raw['title']?.toString() ?? '';
        final artistObj = raw['artist'] as Map<String, dynamic>? ?? const {};
        final artist = artistObj['name']?.toString() ?? '';
        final albumObj = raw['album'] as Map<String, dynamic>? ?? const {};
        final album = albumObj['title']?.toString() ?? '';
        if (title.isEmpty || artist.isEmpty) continue;

        // Skip cover/karaoke/slowed tracks unless explicitly queried
        final combined = '$title $artist $album'.toLowerCase();
        bool derivative = _isCoverFarmArtist(artist, query);
        if (!derivative) {
          for (final m in _coverNoiseRegex.allMatches(combined)) {
            if (!qLower.contains(m.group(0)!.toLowerCase())) {
              derivative = true;
              break;
            }
          }
        }
        if (derivative) continue;

        final rank = (raw['rank'] as num?)?.toInt() ?? 0;
        final cand = <String, dynamic>{
          'title': title,
          'artist': artist,
          'album': album,
          'cover': (albumObj['cover_big'] ??
                  albumObj['cover_xl'] ??
                  albumObj['cover_medium'] ??
                  '')
              .toString(),
          'duration': (raw['duration'] as num?)?.toInt() ?? 0,
          'rank': rank,
        };
        if (_canonicalMatchesQuery(cand, query) && rank > bestRank) {
          bestRank = rank;
          best = cand;
        }
      }
      return best;
    } catch (_) {
      return null;
    }
  }

  /// Accurately parses YouTube Music's `flexColumns[1]` subtitle runs:
  /// handles multi-artist runs (`Lady Gaga` + ` & ` + `Bruno Mars`), extracts the real
  /// album name using `MUSIC_PAGE_TYPE_ALBUM` (or bullet `•` segmentation), and never
  /// drops featured artists or stores `' & '` as the album name!
  _ParsedCol1 _parseCol1Subtitle(List<dynamic>? runs) {
    if (runs == null || runs.isEmpty) return const _ParsedCol1();

    final rawJoined = runs
        .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
        .join();

    final artistNames = <String>[];
    String? typedAlbum;
    final segments = <String>[];
    final segBuf = StringBuffer();

    for (final raw in runs) {
      if (raw is! Map<String, dynamic>) continue;
      final txt = raw['text']?.toString() ?? '';
      final pageType = raw['navigationEndpoint']?['browseEndpoint']
              ?['browseEndpointContextSupportedConfigs']
              ?['browseEndpointContextMusicConfig']?['pageType']
          ?.toString();

      if (pageType == 'MUSIC_PAGE_TYPE_ARTIST' && txt.trim().isNotEmpty) {
        artistNames.add(txt.trim());
      } else if (pageType == 'MUSIC_PAGE_TYPE_ALBUM' && txt.trim().isNotEmpty) {
        typedAlbum = txt.trim();
      }

      if (txt.contains('•')) {
        for (final piece in txt.split('•')) {
          segBuf.write(piece);
          final finished = segBuf.toString().trim();
          if (finished.isNotEmpty) segments.add(finished);
          segBuf.clear();
        }
      } else {
        segBuf.write(txt);
      }
    }
    final tail = segBuf.toString().trim();
    if (tail.isNotEmpty) segments.add(tail);

    // Strip leading type tags ("Lagu", "Song", "Video", "EP", "Single")
    final cleanSegs = segments.where((s) {
      final low = s.toLowerCase();
      return low != 'lagu' && low != 'song' && low != 'video';
    }).toList();

    int durationSec = 205;
    final nonDurSegs = <String>[];
    for (final s in cleanSegs) {
      final cand = s.trim().replaceAll('.', ':');
      if (_durationTokenRegex.hasMatch(cand)) {
        durationSec = _parseDurationText(cand);
      } else {
        nonDurSegs.add(s);
      }
    }

    String artist = 'Unknown Artist';
    if (artistNames.isNotEmpty) {
      artist = artistNames.length == 1
          ? artistNames.first
          : (artistNames.length == 2
              ? '${artistNames[0]} & ${artistNames[1]}'
              : '${artistNames.sublist(0, artistNames.length - 1).join(', ')} & ${artistNames.last}');
    } else if (nonDurSegs.isNotEmpty) {
      artist = nonDurSegs.first;
    }

    String album = typedAlbum ?? 'YouTube Music';
    if (typedAlbum == null && nonDurSegs.length >= 2) {
      final candAlb = nonDurSegs[1];
      final low = candAlb.toLowerCase();
      if (!low.contains('ditonton') &&
          !low.contains('tayangan') &&
          !low.contains('views') &&
          !low.contains('jt x') &&
          !low.contains('rb x') &&
          !RegExp(r'^\d{4}$').hasMatch(candAlb)) {
        album = candAlb;
      }
    }

    return _ParsedCol1(
      artist: artist,
      album: album,
      durationSec: durationSec,
      rawJoined: rawJoined,
      hasVerifiedArtistLink: artistNames.isNotEmpty,
      hasVerifiedAlbumLink: typedAlbum != null,
    );
  }

  bool _isNonSongYouTubeJunk({
    required String title,
    required String subtitle,
    required String? musicVideoType,
    required int durationSec,
    String rawQuery = '',
  }) {
    // 1. Strict InnerTube MusicVideoType check:
    // Only allow official Album Track Videos (ATV) or Official Source Music.
    // Reject User-Generated Content (UGC), Official Music Videos (OMV), and Podcasts.
    if (musicVideoType != null &&
        musicVideoType.isNotEmpty &&
        musicVideoType != 'MUSIC_VIDEO_TYPE_ATV' &&
        musicVideoType != 'MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC') {
      return true;
    }

    // 2. Reject YouTube video view-count subtitles ("12 jt x ditonton", "views", etc.)
    final subLower = subtitle.toLowerCase();
    if (subLower.contains('ditonton') ||
        subLower.contains('tayangan') ||
        subLower.contains('views') ||
        subLower.contains('jt x') ||
        subLower.contains('rb x') ||
        subLower.contains('subscribers') ||
        subLower.contains('podcast') ||
        subLower.contains('episode')) {
      return true;
    }

    // 3. Reject non-song durations (< 45s skits/shorts or > 9.5 min compilations/full albums)
    if (durationSec < 45 || durationSec > 570) {
      return true;
    }

    // 4. Reject YouTube compilation / reaction / karaoke / full-album titles unless explicitly queried
    final tLower = title.toLowerCase();
    final qLower = rawQuery.toLowerCase();
    const junkMarkers = [
      'full album',
      'kompilasi',
      'compilation',
      '1 jam',
      '1 hour',
      '2 jam',
      'nonstop',
      'reaction',
      'podcast',
      'karaoke version',
      'lirik video',
      'lyric video',
      'official music video',
      'official video',
    ];
    for (final m in junkMarkers) {
      if (tLower.contains(m) && !qLower.contains(m)) {
        return true;
      }
    }
    return false;
  }

  List<_SearchCandidate> _parseWebRemixSearchCandidates(
    Map<String, dynamic> data, {
    required int limit,
    String rawQuery = '',
  }) {
    final songs = <_SearchCandidate>[];
    final fallbackSongs = <_SearchCandidate>[];
    int seq = 0;
    try {
      final tabs = data['contents']?['tabbedSearchResultsRenderer']?['tabs']
          as List<dynamic>?;
      if (tabs == null || tabs.isEmpty) return [];

      final sections = tabs[0]['tabRenderer']?['content']?['sectionListRenderer']
          ?['contents'] as List<dynamic>?;
      if (sections == null) return [];

      for (final sec in sections) {
        final shelf = (sec as Map<String, dynamic>)['musicShelfRenderer']
            as Map<String, dynamic>?;
        if (shelf == null) continue;

        final contents = shelf['contents'] as List<dynamic>? ?? [];
        for (final rawItem in contents) {
          final item = (rawItem as Map<String, dynamic>)['musicResponsiveListItemRenderer']
              as Map<String, dynamic>?;
          if (item == null) continue;

          final videoId = item['playlistItemData']?['videoId']?.toString();
          if (videoId == null || videoId.isEmpty) continue;

          final flexCols = item['flexColumns'] as List<dynamic>? ?? [];
          if (flexCols.isEmpty) continue;

          // Column 0: Full Song Title (join all runs) + MusicVideoType
          final col0Runs = flexCols[0]['musicResponsiveListItemFlexColumnRenderer']
              ?['text']?['runs'] as List<dynamic>?;
          final firstRun = (col0Runs != null && col0Runs.isNotEmpty)
              ? col0Runs[0] as Map<String, dynamic>?
              : null;
          final title = col0Runs != null && col0Runs.isNotEmpty
              ? col0Runs
                  .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                  .join()
                  .trim()
              : 'Unknown';
          final String? mvType = firstRun?['navigationEndpoint']
                  ?['watchEndpoint']?['watchEndpointMusicSupportedConfigs']
                  ?['watchEndpointMusicConfig']?['musicVideoType']
                  ?.toString() ??
              item['overlay']?['musicItemThumbnailOverlayRenderer']?['content']
                      ?['musicPlayButtonRenderer']?['playNavigationEndpoint']
                      ?['watchEndpoint']?['watchEndpointMusicSupportedConfigs']
                      ?['watchEndpointMusicConfig']?['musicVideoType']
                  ?.toString();

          // Column 1: Multi-artist & Real Album parsing via pageType + bullet split!
          final parsedSub = flexCols.length > 1
              ? _parseCol1Subtitle(
                  flexCols[1]['musicResponsiveListItemFlexColumnRenderer']
                      ?['text']?['runs'] as List<dynamic>?,
                )
              : const _ParsedCol1();

          // Thumbnails (Upgrade to 544x544 HD square cover art)
          final thumbs = item['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
              ?['thumbnails'] as List<dynamic>?;
          String thumbUrl = 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';
          String highResUrl = thumbUrl;
          if (thumbs != null && thumbs.isNotEmpty) {
            thumbUrl = (thumbs.last as Map<String, dynamic>)['url']?.toString() ?? thumbUrl;
            highResUrl = _upgradeThumbnailToSquareHD(thumbUrl);
          }

          final isAtv = mvType == null ||
              mvType.isEmpty ||
              mvType == 'MUSIC_VIDEO_TYPE_ATV' ||
              mvType == 'MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC';

          final candidate = _SearchCandidate(
            song: ZunifySong(
              videoId: videoId,
              title: title,
              artist: parsedSub.artist,
              album: parsedSub.album,
              durationSeconds: parsedSub.durationSec,
              thumbnailUrl: thumbUrl,
              highResArtUrl: highResUrl,
              addedAt: DateTime.now(),
            ),
            isOfficialAtv: isAtv,
            isOfficialMusicVideo: mvType == 'MUSIC_VIDEO_TYPE_OMV',
            isHybridVideo: false,
            hasVerifiedArtistLink: parsedSub.hasVerifiedArtistLink,
            hasVerifiedAlbumLink: parsedSub.hasVerifiedAlbumLink,
            viewCount: 0,
            origIdx: seq++,
          );

          if (_isNonSongYouTubeJunk(
            title: title,
            subtitle: parsedSub.rawJoined,
            musicVideoType: mvType,
            durationSec: parsedSub.durationSec,
            rawQuery: rawQuery,
          )) {
            if (parsedSub.durationSec >= 45 && parsedSub.durationSec <= 570) {
              fallbackSongs.add(candidate);
            }
            continue;
          }

          songs.add(candidate);
          if (songs.length >= limit) return songs;
        }
      }
    } catch (_) {}
    if (songs.isEmpty && fallbackSongs.isNotEmpty) {
      return fallbackSongs.take(limit).toList();
    }
    return songs;
  }

  void _extractPlaylistPanelVideos(
    dynamic node,
    List<Map<String, dynamic>> out,
  ) {
    if (node is Map<String, dynamic>) {
      final wrapper = node['playlistPanelVideoWrapperRenderer'];
      if (wrapper is Map<String, dynamic>) {
        final primary = wrapper['primaryRenderer'];
        if (primary != null) {
          _extractPlaylistPanelVideos(primary, out);
        }
        return;
      }
      final videoRenderer = node['playlistPanelVideoRenderer'];
      if (videoRenderer is Map<String, dynamic>) {
        out.add(videoRenderer);
        return;
      }
      for (final value in node.values) {
        if (value is Map || value is List) {
          _extractPlaylistPanelVideos(value, out);
        }
      }
    } else if (node is List) {
      for (final item in node) {
        if (item is Map || item is List) {
          _extractPlaylistPanelVideos(item, out);
        }
      }
    }
  }

  Future<void> _fetchNextRadioBatch({
    required String videoId,
    required String? playlistId,
    required String tunerMode,
    required String fallbackArtist,
    required Set<String> seen,
    required List<ZunifySong> results,
    int maxResults = 40,
  }) async {
    if (results.length >= maxResults) return;
    try {
      final clientMap = <String, dynamic>{
        'clientName': 'WEB_REMIX',
        'clientVersion': _webRemixVersion,
        'hl': 'id',
        'gl': 'ID',
      };
      if (_cachedVisitorData != null && _cachedVisitorData!.isNotEmpty) {
        clientMap['visitorData'] = _cachedVisitorData;
      }

      final payload = <String, dynamic>{
        'videoId': videoId,
        if (playlistId != null && playlistId.isNotEmpty)
          'playlistId': playlistId,
        'params': 'wAEB',
        'isAudioOnly': true,
        'enablePersistentPlaylistPanel': true,
        'tunerSettingValue': tunerMode,
        'context': {'client': clientMap},
      };

      final res = await _http
          .post(
            Uri.parse(_ytmNextUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
              'Origin': 'https://music.youtube.com',
              'Referer': 'https://music.youtube.com/',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode != 200) return;

      final data =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      _captureVisitorDataFromResponse(data);

      final rawRenderers = <Map<String, dynamic>>[];
      final watchNextRoot =
          data['contents']?['singleColumnMusicWatchNextResultsRenderer'] ??
              data['continuationContents'] ??
              data['contents'];
      _extractPlaylistPanelVideos(watchNextRoot, rawRenderers);

      for (final r in rawRenderers) {
        final vid = r['videoId']?.toString();
        if (vid == null || vid.isEmpty || seen.contains(vid)) continue;
        seen.add(vid);

        final titleRuns = r['title']?['runs'] as List<dynamic>?;
        final title = titleRuns != null && titleRuns.isNotEmpty
            ? titleRuns
                .map((e) => (e as Map<String, dynamic>)['text']?.toString() ?? '')
                .join()
                .trim()
            : '';
        if (title.isEmpty) continue;

        final mvType = r['navigationEndpoint']?['watchEndpoint']
                ?['watchEndpointMusicSupportedConfigs']
                ?['watchEndpointMusicConfig']?['musicVideoType']
            ?.toString();

        final bylineRuns =
            (r['longBylineText']?['runs'] ?? r['shortBylineText']?['runs'])
                as List<dynamic>?;
        final segments = <String>[];
        final currentSeg = StringBuffer();
        String bylineJoined = '';
        if (bylineRuns != null) {
          final allText = <String>[];
          for (final run in bylineRuns) {
            final txt =
                (run as Map<String, dynamic>)['text']?.toString() ?? '';
            allText.add(txt);
            if (txt.contains('•')) {
              final s = currentSeg.toString().trim();
              if (s.isNotEmpty) segments.add(s);
              currentSeg.clear();
            } else {
              currentSeg.write(txt);
            }
          }
          final tail = currentSeg.toString().trim();
          if (tail.isNotEmpty) segments.add(tail);
          bylineJoined = allText.join(' ');
        }

        final artist = segments.isNotEmpty && segments.first.isNotEmpty
            ? segments.first
            : fallbackArtist;
        String album = 'Zunify Radio';
        if (segments.length >= 2) {
          final candidateAlbum = segments[1];
          final lowerAlb = candidateAlbum.toLowerCase();
          if (!RegExp(r'^\d{4}$').hasMatch(candidateAlbum) &&
              !lowerAlb.contains('ditonton') &&
              !lowerAlb.contains('views') &&
              !lowerAlb.contains('rb ') &&
              !lowerAlb.contains('jt ')) {
            album = candidateAlbum;
          }
        }

        final durText =
            r['lengthText']?['runs']?[0]?['text']?.toString() ?? '3:30';
        final parsedDurSec = _parseDurationText(durText);

        if (_isNonSongYouTubeJunk(
          title: title,
          subtitle: bylineJoined,
          musicVideoType: mvType,
          durationSec: parsedDurSec,
        )) {
          continue;
        }

        final thumbs = r['thumbnail']?['thumbnails'] as List<dynamic>? ?? [];
        String thumb = 'https://i.ytimg.com/vi/$vid/hqdefault.jpg';
        if (thumbs.isNotEmpty) {
          thumb =
              (thumbs.last as Map<String, dynamic>)['url']?.toString() ?? thumb;
        }

        results.add(
          ZunifySong(
            videoId: vid,
            title: title,
            artist: artist,
            album: album,
            durationSeconds: parsedDurSec,
            thumbnailUrl: thumb,
            highResArtUrl: _upgradeThumbnailToSquareHD(thumb),
            addedAt: DateTime.now(),
          ),
        );
        if (results.length >= maxResults) break;
      }
    } catch (_) {}
  }

  /// Pure Spotify-style Genre / Mood Radio Engine via YouTube Music `RDAMVM` AutoMix Graph.
  /// Strictly uses `youtubei/v1/next` radio graph and NEVER falls back to search results.
  Future<List<ZunifySong>> getRadioRecommendations(
    ZunifySong seedSong, {
    Set<String> excludeVideoIds = const {},
    String tunerMode = 'AUTOMIX_SETTING_NORMAL',
  }) async {
    final seen = <String>{seedSong.videoId, ...excludeVideoIds};
    final results = <ZunifySong>[];

    // 1. Primary AutoMix Song Radio (`RDAMVM`)
    await _fetchNextRadioBatch(
      videoId: seedSong.videoId,
      playlistId: 'RDAMVM${seedSong.videoId}',
      tunerMode: tunerMode,
      fallbackArtist: seedSong.artist,
      seen: seen,
      results: results,
      maxResults: 42,
    );

    // 2. Secondary Watch Radio (`RD`) if primary AutoMix yielded very few tracks
    if (results.length < 8) {
      await _fetchNextRadioBatch(
        videoId: seedSong.videoId,
        playlistId: 'RD${seedSong.videoId}',
        tunerMode: 'AUTOMIX_SETTING_NORMAL',
        fallbackArtist: seedSong.artist,
        seen: seen,
        results: results,
        maxResults: 42,
      );
    }

    return results;
  }

  /// Resolves direct playable Audio Stream (`HTTP 200/206`) using `AusDMusic`'s
  /// `VISIONOS` (`1.04` / `1.02`) InnerTube Client + `visitorData` + `cpn` + `range=0-contentLength`.
  /// Bypasses PoToken/SABR HTTP 403 on `googlevideo.com` with ExoPlayer (`just_audio`).
  Future<ResolvedAudioStream?> resolveAudioStream(
    String videoId, {
    bool highQuality = true,
    String? qualityTier,
    ZunifySong? song,
    bool preferHiRes = true,
    bool allowAlternateFallback = true,
  }) async {
    final effectiveTier =
        qualityTier ?? (highQuality ? 'high' : 'low');
    final cacheKey = effectiveTier == 'lossless'
        ? '${videoId}_lossless_${preferHiRes ? 'hr' : 'cd'}'
        : '${videoId}_$effectiveTier';
    final cached = _streamCache[cacheKey];
    if (cached != null && cached.isValid) {
      return cached.stream;
    }

    // When Lossless mode is active and track metadata is available, try Hi-Res 24-bit / CD FLAC first;
    // falls back seamlessly to YouTube Music High Quality if unavailable or non-studio upload.
    if (effectiveTier == 'lossless' && song != null) {
      final flacStream = await _losslessService.resolveLosslessStream(
        song,
        preferHiRes: preferHiRes,
      );
      if (flacStream != null) {
        _putStreamCache(
          cacheKey,
          _CachedStreamEntry(
            flacStream,
            DateTime.now().add(const Duration(minutes: 45)),
          ),
        );
        return flacStream;
      }
    }

    _trimSearchCacheIfNeeded();
    String? visitorData = await _getVisitorData();

    // Multi-tier InnerTube fallback chain for multi-year longevity:
    // VISIONOS 1.04 -> IOS 20.10.4 -> IOS_MUSIC 8.12 -> VISIONOS 1.02 -> TVHTML5_SIMPLY_EMBEDDED_PLAYER
    final playerClients = <Map<String, dynamic>>[
      {
        'clientName': 'VISIONOS',
        'clientVersion': '1.04',
        'deviceMake': 'Apple',
        'deviceModel': 'RealityDevice17,1',
        'osName': 'visionOS',
        'osVersion': '26.6.0.23O770',
        'platform': 'MOBILE',
        'userAgent':
            'com.google.visionos.youtube/1.04(RealityDevice17,1; U; CPU visionOS 26_6_0 like Mac OS X; US)',
      },
      {
        'clientName': 'IOS',
        'clientVersion': '20.10.4',
        'deviceMake': 'Apple',
        'deviceModel': 'iPhone16,2',
        'osName': 'iOS',
        'osVersion': '18.3.2.22D82',
        'platform': 'MOBILE',
        'userAgent':
            'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
      },
      {
        'clientName': 'IOS_MUSIC',
        'clientVersion': '8.12',
        'deviceMake': 'Apple',
        'deviceModel': 'iPhone16,2',
        'osName': 'iOS',
        'osVersion': '18.3.2.22D82',
        'platform': 'MOBILE',
        'userAgent':
            'com.google.ios.youtubemusic/8.12 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
      },
      {
        'clientName': 'VISIONOS',
        'clientVersion': '1.02',
        'deviceMake': 'Apple',
        'deviceModel': 'RealityDevice14,1',
        'osName': 'visionOS',
        'osVersion': '25.6.0.23O471',
        'platform': 'MOBILE',
        'userAgent':
            'com.google.visionos.youtube/1.02(RealityDevice14,1; U; CPU visionOS 25_6_0 like Mac OS X; US)',
      },
      {
        'clientName': 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
        'clientVersion': '2.0',
        'platform': 'TV',
        'isEmbed': true,
        'userAgent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/126.0 Safari/537.36',
      },
    ];

    int premiumRejectCount = 0;
    for (int ci = 0; ci < playerClients.length; ci++) {
      final client = playerClients[ci];
      try {
        // Refresh visitorData once mid-chain if primary clients were rejected
        if (ci == 2) {
          visitorData = await _getVisitorData(forceRefresh: true);
        }
        final ua = client['userAgent'] as String;
        final tParam = _generateRandomToken(12);
        final cpn = _generateRandomToken(16);
        final isEmbed = client['isEmbed'] == true;

        final clientContext = <String, dynamic>{
          'clientName': client['clientName'],
          'clientVersion': client['clientVersion'],
          'clientScreen': isEmbed ? 'EMBED' : 'WATCH',
          'platform': client['platform'],
          if (client['deviceMake'] != null) 'deviceMake': client['deviceMake'],
          if (client['deviceModel'] != null) 'deviceModel': client['deviceModel'],
          if (client['osName'] != null) 'osName': client['osName'],
          if (client['osVersion'] != null) 'osVersion': client['osVersion'],
          'hl': 'en-GB',
          'gl': 'US',
          'utcOffsetMinutes': 0,
        };
        if (visitorData != null && visitorData.isNotEmpty) {
          clientContext['visitorData'] = visitorData;
        }

        final contextMap = <String, dynamic>{'client': clientContext};
        if (isEmbed) {
          contextMap['thirdParty'] = {'embedUrl': 'https://www.youtube.com/'};
        }

        final payload = {
          'context': contextMap,
          'videoId': videoId,
          'cpn': cpn,
          'contentCheckOk': true,
          'racyCheckOk': true,
        };

        final headers = <String, String>{
          'Content-Type': 'application/json',
          'User-Agent': ua,
          'X-Goog-Api-Format-Version': '2',
        };
        if (visitorData != null && visitorData.isNotEmpty) {
          headers['X-Goog-Visitor-Id'] = visitorData;
        }

        final playerUri = Uri.parse(
          '$_ytVisionOsPlayerBaseUrl&t=$tParam&id=$videoId',
        );

        final res = await _http
            .post(
              playerUri,
              headers: headers,
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 9));

        if (res.statusCode != 200) continue;

        final decodedRaw = jsonDecode(utf8.decode(res.bodyBytes));
        if (decodedRaw is! Map<String, dynamic>) continue;
        final data = decodedRaw;
        _captureVisitorDataFromResponse(data);

        final playStatusMap =
            data['playabilityStatus'] as Map<String, dynamic>?;
        final playStatus = playStatusMap?['status']?.toString() ?? 'OK';
        if (playStatus != 'OK' && playStatus != 'CONTENT_CHECK_REQUIRED') {
          final reason = (playStatusMap?['reason']?.toString() ?? '').toLowerCase();
          if (reason.contains('music premium') || reason.contains('members only')) {
            premiumRejectCount++;
            if (premiumRejectCount >= 2) break;
          }
          continue;
        }

        final streamingData =
            data['streamingData'] as Map<String, dynamic>? ?? {};
        final hlsManifestUrl = streamingData['hlsManifestUrl']?.toString();
        final adaptive =
            streamingData['adaptiveFormats'] as List<dynamic>? ?? [];
        final formats = streamingData['formats'] as List<dynamic>? ?? [];

        final allAudioFormats = <Map<String, dynamic>>[];

        for (final f in [...adaptive, ...formats]) {
          if (f is! Map<String, dynamic>) continue;
          final mime = f['mimeType']?.toString() ?? '';
          final url = f['url']?.toString();
          if (mime.startsWith('audio/') && url != null && url.isNotEmpty) {
            allAudioFormats.add(f);
          }
        }

        if (allAudioFormats.isEmpty &&
            (hlsManifestUrl == null || hlsManifestUrl.isEmpty)) {
          continue;
        }

        // Fire non-blocking YouTube playback telemetry ping (same as AusDMusic initPlayback)
        unawaited(_initPlaybackTelemetry(data, cpn: cpn, visitorData: visitorData));

        if (allAudioFormats.isNotEmpty) {
          allAudioFormats.sort((a, b) {
            final aBr = (a['bitrate'] as num?)?.toInt() ?? 0;
            final bBr = (b['bitrate'] as num?)?.toInt() ?? 0;
            return aBr.compareTo(bBr);
          });

          final chosen = _pickOptimalAudioFormat(allAudioFormats, effectiveTier);
          final isOpus = _isOpusFormat(chosen);

          String streamUrl = chosen['url'].toString();
          final contentLen =
              int.tryParse(chosen['contentLength']?.toString() ?? '') ?? 0;

          if (!streamUrl.contains('&cpn=')) {
            streamUrl = '$streamUrl&cpn=$cpn';
          }
          if (contentLen > 0 && !streamUrl.contains('&range=')) {
            streamUrl = '$streamUrl&range=0-$contentLen';
          }

          final kbps = (((chosen['bitrate'] as num?)?.toInt() ?? 128000) / 1000)
              .round()
              .clamp(32, 512);
          final rawMime = chosen['mimeType']?.toString() ??
              (isOpus ? 'audio/webm' : 'audio/mp4');

          final resolved = ResolvedAudioStream(
            url: Uri.parse(streamUrl),
            hlsUrl: hlsManifestUrl != null && hlsManifestUrl.isNotEmpty
                ? Uri.parse(hlsManifestUrl)
                : null,
            headers: {'User-Agent': ua},
            bitrateKbps: kbps,
            mimeType: rawMime,
            contentLength: contentLen,
            formatLabel: isOpus ? 'OPUS • ${kbps}k' : 'AAC • ${kbps}k',
            fileExtension: isOpus ? 'webm' : 'm4a',
          );

          _putStreamCache(
            cacheKey,
            _CachedStreamEntry(
              resolved,
              DateTime.now().add(const Duration(hours: 2)),
            ),
          );
          return resolved;
        } else if (hlsManifestUrl != null && hlsManifestUrl.isNotEmpty) {
          final hlsUri = Uri.parse(hlsManifestUrl);
          final resolved = ResolvedAudioStream(
            url: hlsUri,
            hlsUrl: hlsUri,
            headers: {'User-Agent': ua},
            bitrateKbps: 128,
            mimeType: 'application/x-mpegURL',
            formatLabel: 'HLS AAC',
          );
          _putStreamCache(
            cacheKey,
            _CachedStreamEntry(
              resolved,
              DateTime.now().add(const Duration(hours: 1)),
            ),
          );
          return resolved;
        }
      } catch (_) {}
    }
    // Rescue Music-Premium-only or region-locked official album ATV tracks (e.g.
    // Drake - "One Dance" 5LFB3qdmZBM opened directly from Artist/Album view!):
    // 1) Try genuine studio FLAC via LosslessAudioService (if not already tried).
    // 2) Otherwise resolve the highest-ranked clean original studio audio upload on YT Music.
    if (allowAlternateFallback && song != null && song.title.trim().isNotEmpty) {
      if (effectiveTier != 'lossless' && premiumRejectCount > 0) {
        try {
          final flacRescue = await _losslessService.resolveLosslessStream(
            song,
            preferHiRes: false,
          );
          if (flacRescue != null) {
            _putStreamCache(
              cacheKey,
              _CachedStreamEntry(
                flacRescue,
                DateTime.now().add(const Duration(minutes: 45)),
              ),
            );
            return flacRescue;
          }
        } catch (_) {}
      }

      try {
        final rescueQuery = '${_primaryArtistName(song.artist)} ${_stripTitleDecorations(song.title)}'.trim();
        final altCandidates = await _searchHybridVideoCandidates(
          rescueQuery,
          rawUserQuery: rescueQuery,
          existingIds: {videoId},
          canonicalHint: {
            'title': song.title,
            'artist': song.artist,
            'album': song.album,
            'duration': song.durationSeconds,
            'rank': 500000,
          },
        );
        final rankedAlts = _rankAndDedupeCandidates(
          altCandidates,
          rawQuery: rescueQuery,
          canonical: {
            'title': song.title,
            'artist': song.artist,
            'album': song.album,
            'duration': song.durationSeconds,
            'rank': 500000,
          },
        );
        for (final alt in rankedAlts.take(2)) {
          if (alt.videoId == videoId) continue;
          final resolvedAlt = await resolveAudioStream(
            alt.videoId,
            highQuality: highQuality,
            qualityTier: effectiveTier == 'lossless' ? 'high' : effectiveTier,
            song: null,
            preferHiRes: false,
            allowAlternateFallback: false,
          );
          if (resolvedAlt != null) {
            _putStreamCache(
              cacheKey,
              _CachedStreamEntry(
                resolvedAlt,
                DateTime.now().add(const Duration(hours: 2)),
              ),
            );
            return resolvedAlt;
          }
        }
      } catch (_) {}
    }
    return null;
  }

  /// Non-blocking playback tracking ping matching `AusDMusic` (`StreamRepositoryImpl.initPlayback`)
  Future<void> _initPlaybackTelemetry(
    Map<String, dynamic> playerData, {
    required String cpn,
    String? visitorData,
  }) async {
    try {
      final tracking =
          playerData['playbackTracking'] as Map<String, dynamic>? ?? {};
      final playbackUrl = tracking['videostatsPlaybackUrl']?['baseUrl']
          ?.toString()
          .replaceFirst('https://s.youtube.com', 'https://music.youtube.com');
      final atrUrl = tracking['atrUrl']?['baseUrl']
          ?.toString()
          .replaceFirst('https://s.youtube.com', 'https://music.youtube.com');

      final headers = <String, String>{
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
        if (visitorData != null && visitorData.isNotEmpty)
          'X-Goog-Visitor-Id': visitorData,
      };

      if (playbackUrl != null && playbackUrl.isNotEmpty) {
        final sep = playbackUrl.contains('?') ? '&' : '?';
        await _http
            .get(Uri.parse('$playbackUrl${sep}ver=2&c=WEB_REMIX&cpn=$cpn'),
                headers: headers)
            .timeout(const Duration(seconds: 5));
      }
      if (atrUrl != null && atrUrl.isNotEmpty) {
        final sep = atrUrl.contains('?') ? '&' : '?';
        await _http
            .post(Uri.parse('$atrUrl${sep}ver=2&c=WEB_REMIX&cpn=$cpn'),
                headers: headers)
            .timeout(const Duration(seconds: 5));
      }
    } catch (_) {}
  }

  /// Backward-compatible helper returning direct URI
  Future<Uri?> getAudioStreamUri(
    String videoId, {
    required bool highQuality,
  }) async {
    final s = await resolveAudioStream(videoId, highQuality: highQuality);
    return s?.url;
  }

  Future<void> prefetchNextSongStream(
    String videoId, {
    bool highQuality = true,
    String? qualityTier,
    ZunifySong? song,
    bool preferHiRes = true,
  }) async {
    try {
      await resolveAudioStream(
        videoId,
        highQuality: highQuality,
        qualityTier: qualityTier,
        song: song,
        preferHiRes: preferHiRes,
      );
    } catch (_) {}
  }

  static final RegExp _nonIndoGlobalArtistRegex = RegExp(
    r'\b(one direction|taylor swift|bruno mars|the weeknd|ed sheeran|coldplay|justin bieber|ariana grande|billie eilish|sabrina carpenter|olivia rodrigo|harry styles|zayn|niall horan|liam payne|louis tomlinson|maroon 5|shawn mendes|charlie puth|dua lipa|adele|sam smith|katy perry|lady gaga|rihanna|beyonce|eminem|post malone|drake|sza|kendrick lamar|travis scott|radiohead|oasis|arctic monkeys|linkin park|green day|queen|the beatles|alan walker|the chainsmokers|avicii|calvin harris|david guetta|martin garrix|imagine dragons|onedirection|laufey|cigarettes after sex|cas|the 1975|keshi|joji|niki|rich brian|wave to earth|lany|lauv|conan gray|hozier|benson boone|gracie abrams|chappell roan|d4vd|jvke|stephen sanchez|ruth b|lewis capaldi|james arthur|calum scott|passenger|kodaline|the script|westlife|backstreet boys|blue|mltr|michael learns to rock|mcr|my chemical romance|paramore|blink-182|nirvana|guns n|metallica|bon jovi|aerosmith|scorpions|avenged sevenfold|bring me the horizon|bmth|bts|blackpink|newjeans|aespa|twice|exo|nct|seventeen|stray kids|itzy|ive|le sserafim|babymonster|illit|treasure|enhypen|txt|day6|jung kook|jimin|lisa|rose|jennie|jisoo|iu|bigbang|2ne1|red velvet|yoasobi|kenshi yonezu|fujii kaze|ado|lisa|aimer|radwimps|official hige dandism|king gnu|mrs\. green apple|creepy nuts|eve|vaundy|imase|yuuri)\b',
    caseSensitive: false,
  );

  bool _isAllowedForIndoCategory(ZunifySong song) {
    if (_nonIndoGlobalArtistRegex.hasMatch(song.artist)) return false;
    if (_nonIndoGlobalArtistRegex.hasMatch(song.title)) return false;
    return true;
  }

  Future<List<ZunifySong>> _mergeMultiQueryResults(
    List<String> queries, {
    int perQueryLimit = 8,
    int totalLimit = 16,
    bool filterIndoOnly = false,
  }) async {
    final batches = await Future.wait(
      queries.map((q) => searchSongs(q, limit: perQueryLimit)),
    );
    final seen = <String>{};
    final merged = <ZunifySong>[];
    for (final list in batches) {
      for (final s in list) {
        if (filterIndoOnly && !_isAllowedForIndoCategory(s)) continue;
        if (seen.add(s.videoId)) {
          merged.add(s);
          if (merged.length >= totalLimit) return merged;
        }
      }
    }
    return merged;
  }

  Future<List<ZunifySong>> getTrendingIndonesia() async {
    return _mergeMultiQueryResults(
      const [
        'Lagu Pop Indonesia Hits Terbaru',
        'Bernadya Sal Priadi Mahalini Lagu',
        'Tulus Juicy Luicy Hindia Lagu',
      ],
      perQueryLimit: 8,
      totalLimit: 15,
      filterIndoOnly: true,
    );
  }

  Future<List<ZunifySong>> getTrendingGlobal() async {
    return _mergeMultiQueryResults(
      const [
        'Bruno Mars The Weeknd Billie Eilish Hits',
        'One Direction Taylor Swift Sabrina Carpenter Hits',
      ],
      perQueryLimit: 9,
      totalLimit: 15,
    );
  }

  Future<List<ZunifySong>> getSongsByMood(String mood) async {
    switch (mood) {
      case 'Pop Indo':
      case 'Semua':
        return _mergeMultiQueryResults(
          const [
            'Tulus Mahalini Bernadya Lagu Pop Indonesia',
            'Juicy Luicy Tiara Andini Lyodra Rizky Febian',
            'Sheila On 7 Dewa 19 Noah Hindia Perunggu',
          ],
          perQueryLimit: 8,
          totalLimit: 16,
          filterIndoOnly: true,
        );
      case 'Pop Barat':
        return _mergeMultiQueryResults(
          const [
            'One Direction Bruno Mars The Weeknd Pop Hits',
            'Taylor Swift Sabrina Carpenter Billie Eilish Coldplay',
          ],
          perQueryLimit: 9,
          totalLimit: 16,
        );
      case 'Galau':
        return _mergeMultiQueryResults(
          const [
            'Bernadya Mahalini Juicy Luicy Lagu Galau Indonesia',
            'Fabio Asher Lyodra Nadhif Basalamah Sal Priadi',
          ],
          perQueryLimit: 9,
          totalLimit: 16,
          filterIndoOnly: true,
        );
      case 'Chill':
        return _mergeMultiQueryResults(
          const [
            'Hindia Pamungkas Nadin Amizah Payung Teduh',
            'Kunto Aji Barasuara Dere Reality Club',
          ],
          perQueryLimit: 9,
          totalLimit: 16,
        );
      case 'K-Pop':
        return _mergeMultiQueryResults(
          const [
            'NewJeans aespa DAY6 IVE LE SSERAFIM',
            'BLACKPINK Jung Kook SEVENTEEN BABYMONSTER',
          ],
          perQueryLimit: 9,
          totalLimit: 16,
        );
      case 'Anime':
        return _mergeMultiQueryResults(
          const [
            'YOASOBI Kenshi Yonezu Fujii Kaze Official HIGE DANdism',
            'Mrs GREEN APPLE Creepy Nuts RADWIMPS LiSA Anime',
          ],
          perQueryLimit: 9,
          totalLimit: 16,
        );
      case 'Workout':
        return searchSongs('Workout Gym Energetic Upbeat Pop EDM Hits', limit: 15);
      case 'Fokus':
        return searchSongs('Focus Study Chill Acoustic Lofi Instrumental', limit: 15);
      default:
        return searchSongs(mood, limit: 15);
    }
  }

  /// Fetches tracks from a public YouTube / YouTube Music playlist ID (Unlimited pagination)
  Future<List<ZunifySong>> fetchYouTubePlaylistTracks(String playlistId) async {
    try {
      final browseId = playlistId.startsWith('VL') ? playlistId : 'VL$playlistId';
      final payload = {
        'browseId': browseId,
        'context': {
          'client': {
            'clientName': 'WEB_REMIX',
            'clientVersion': '1.20250101.01.00',
            'hl': 'id',
            'gl': 'ID',
          },
        },
      };
      final res = await _http
          .post(
            Uri.parse(_ytmBrowseUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
              'Origin': 'https://music.youtube.com',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];

      final raw = utf8.decode(res.bodyBytes);
      final vidMatches = RegExp(r'"videoId":"([a-zA-Z0-9_-]{11})"').allMatches(raw);
      final uniqueIds = <String>{};
      for (final m in vidMatches) {
        uniqueIds.add(m.group(1)!);
      }

      final songs = <ZunifySong>[];
      final idList = uniqueIds.toList();
      const int batchSize = 8;
      for (int s = 0; s < idList.length; s += batchSize) {
        final end = (s + batchSize < idList.length) ? s + batchSize : idList.length;
        final batch = await Future.wait(
          idList.sublist(s, end).map((id) => searchSongs(id, limit: 1)),
        );
        for (final found in batch) {
          if (found.isNotEmpty) songs.add(found.first);
        }
      }
      return songs;
    } catch (_) {
      return [];
    }
  }

  /// Real-time Autocomplete Search Suggestions (`get_search_suggestions`) with LRU cache
  Future<List<String>> getSearchSuggestions(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final key = trimmed.toLowerCase();
    final cached = _suggestionCache[key];
    if (cached != null) return cached;
    try {
      final payload = {
        'input': trimmed,
        'context': {
          'client': {
            'clientName': 'WEB_REMIX',
            'clientVersion': _webRemixVersion,
            'hl': 'id',
            'gl': 'ID',
            if (_cachedVisitorData != null && _cachedVisitorData!.isNotEmpty)
              'visitorData': _cachedVisitorData,
          },
        },
      };
      final res = await _http
          .post(
            Uri.parse(
              'https://music.youtube.com/youtubei/v1/music/get_search_suggestions?prettyPrint=false',
            ),
            headers: _webRemixHeaders,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final contents = data['contents'] as List<dynamic>? ?? const [];
        final suggestions = <String>[];
        final seen = <String>{};

        for (final sec in contents) {
          final secItems = (sec as Map<String, dynamic>)
                  ['searchSuggestionsSectionRenderer']?['contents']
              as List<dynamic>?;
          if (secItems == null) continue;
          for (final item in secItems) {
            final itemMap = item as Map<String, dynamic>;
            final runs = itemMap['searchSuggestionRenderer']?['suggestion']
                ?['runs'] as List<dynamic>?;
            if (runs != null && runs.isNotEmpty) {
              final text = runs
                  .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                  .join()
                  .trim();
              if (text.isNotEmpty && seen.add(text.toLowerCase())) {
                suggestions.add(text);
              }
            }
          }
        }
        if (suggestions.isNotEmpty) {
          final trimmedList = suggestions.take(8).toList();
          _putSuggestionCache(key, trimmedList);
          return trimmedList;
        }
      }
    } catch (_) {}
    return const [];
  }

  static const Set<String> _genericSearchWords = {
    'lagu',
    'musik',
    'music',
    'song',
    'songs',
    'audio',
    'lirik',
    'lyrics',
    'sad',
    'galau',
    'sedih',
    'baper',
    'cinta',
    'patah',
    'hati',
    'broken',
    'pop',
    'hits',
    'viral',
    'tiktok',
    'trending',
    'chill',
    'santai',
    'indie',
    'senja',
    'pagi',
    'siang',
    'malam',
    'hujan',
    'tidur',
    'sleep',
    'study',
    'belajar',
    'fokus',
    'kerja',
    'workout',
    'gym',
    'gaming',
    'lofi',
    'remix',
    'dj',
    'koplo',
    'dangdut',
    'acoustic',
    'akustik',
    'slowed',
    'reverb',
    'sped',
    'nightcore',
    'karaoke',
    'instrumental',
    'cover',
    'indonesia',
    'indo',
    'barat',
    'global',
    'korea',
    'kpop',
    'jpop',
    'anime',
    'ost',
    'soundtrack',
    'terbaru',
    'terpopuler',
    'terbaik',
    'top',
    'best',
    'playlist',
    'full',
    'album',
    'enak',
    'nyaman',
    'happy',
    'semangat',
    'party',
    'rock',
    'jazz',
    'rnb',
    'hiphop',
    'rap',
    'klasik',
    'nostalgia',
    'various',
    'artists',
    'official',
    'channel',
    'topic',
  };

  List<String> _tokenizeNormalized(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  /// Resolves an Artist Profile card ONLY when the user explicitly searched
  /// for an artist name or `song + artist` (never on generic mood/genre queries
  /// like "lagu sad", "lagu galau", "pop indo", etc.).
  Future<ZunifyArtistSummary?> resolveArtistForSearchQuery(
    String rawQuery,
    List<ZunifySong> songResults,
  ) async {
    final queryTokens = _tokenizeNormalized(rawQuery);
    if (queryTokens.isEmpty) return null;

    // 1. Reject if the query consists only of generic mood/genre/category words
    final meaningfulQueryTokens =
        queryTokens.where((w) => !_genericSearchWords.contains(w)).toList();
    if (meaningfulQueryTokens.isEmpty) return null;

    // 2. Find an artist from the top song results whose name is explicitly
    //    present in the user's search query.
    String? matchedArtistName;
    final queryTokenSet = queryTokens.toSet();

    for (final song in songResults.take(8)) {
      final rawArtists = song.artist.split(
        RegExp(r',|&| x | feat\.?| ft\.?', caseSensitive: false),
      );
      for (final rawArt in rawArtists) {
        final candidate = rawArt.trim();
        if (candidate.length < 2) continue;
        final artTokens = _tokenizeNormalized(candidate);
        if (artTokens.isEmpty) continue;

        // Ignore fake/generic channel names like "Lagu Sad", "Various Artists"
        final nonGenericArtTokens =
            artTokens.where((w) => !_genericSearchWords.contains(w)).toList();
        if (nonGenericArtTokens.isEmpty) continue;

        // Every token of the artist's name must appear in the user's query
        final allTokensInQuery =
            artTokens.every((t) => queryTokenSet.contains(t));
        if (allTokensInQuery) {
          matchedArtistName = candidate;
          break;
        }
      }
      if (matchedArtistName != null) break;
    }

    if (matchedArtistName == null) return null;

    final summary = await searchTopArtistMatch(matchedArtistName);
    if (summary == null) return null;

    // 3. Final sanity check: returned artist name must overlap with matchedArtistName
    final summaryTokens = _tokenizeNormalized(summary.name);
    final targetTokens = _tokenizeNormalized(matchedArtistName);
    if (summaryTokens.isEmpty || targetTokens.isEmpty) return null;
    final hasOverlap =
        targetTokens.every((t) => summaryTokens.contains(t)) ||
        summaryTokens.every((t) => targetTokens.contains(t));
    if (!hasOverlap) return null;

    return summary;
  }

  /// Resolves an artist's YouTube Music Channel `browseId` (`UC...`) by name
  Future<ZunifyArtistSummary?> searchTopArtistMatch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;
    try {
      final payload = {
        'query': trimmed,
        'params': 'EgWKAQIgAWoKEAkQChADEAUQBA==', // Artists filter (raw base64)
        'context': {
          'client': {
            'clientName': 'WEB_REMIX',
            'clientVersion': _webRemixVersion,
            'hl': 'id',
            'gl': 'ID',
          },
        },
      };
      final res = await _http
          .post(
            Uri.parse(_ytmSearchUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
              'Origin': 'https://music.youtube.com',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 7));
      if (res.statusCode != 200) return null;

      final data =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final tabs = data['contents']?['tabbedSearchResultsRenderer']?['tabs']
          as List<dynamic>?;
      final sections = tabs?[0]?['tabRenderer']?['content']
          ?['sectionListRenderer']?['contents'] as List<dynamic>?;
      if (sections == null) return null;

      for (final sec in sections) {
        final items = (sec as Map<String, dynamic>)['musicShelfRenderer']
            ?['contents'] as List<dynamic>?;
        if (items == null || items.isEmpty) continue;
        final r = (items.first
                as Map<String, dynamic>)['musicResponsiveListItemRenderer']
            as Map<String, dynamic>?;
        if (r == null) continue;

        final browseId = r['navigationEndpoint']?['browseEndpoint']?['browseId']
            ?.toString();
        if (browseId == null || !browseId.startsWith('UC')) continue;

        final flex = r['flexColumns'] as List<dynamic>? ?? const [];
        String name = trimmed;
        String subtitle = 'Artis';
        if (flex.isNotEmpty) {
          final runs0 = (flex[0] as Map<String, dynamic>)
                  ['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs']
              as List<dynamic>?;
          if (runs0 != null && runs0.isNotEmpty) {
            name = runs0[0]['text']?.toString() ?? trimmed;
          }
        }
        if (flex.length >= 2) {
          final runs1 = (flex[1] as Map<String, dynamic>)
                  ['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs']
              as List<dynamic>?;
          if (runs1 != null && runs1.isNotEmpty) {
            subtitle = runs1
                .map((e) => (e as Map<String, dynamic>)['text']?.toString() ?? '')
                .join();
          }
        }

        final thumbs = r['thumbnail']?['musicThumbnailRenderer']?['thumbnail']
                ?['thumbnails'] as List<dynamic>? ??
            const [];
        String avatar = '';
        if (thumbs.isNotEmpty) {
          avatar = _upgradeThumbnailToSquareHD(
            (thumbs.last as Map<String, dynamic>)['url']?.toString() ?? '',
          );
        }

        return ZunifyArtistSummary(
          browseId: browseId,
          name: name,
          subtitle: subtitle,
          avatarUrl: avatar,
        );
      }
    } catch (_) {}
    // Rescue Music-Premium-only or region-locked official album ATV tracks (e.g.
    // Drake - "One Dance" 5LFB3qdmZBM opened directly from Artist/Album view!):
    // 1) Try genuine studio FLAC via LosslessAudioService (if not already tried).
    // 2) Otherwise resolve the highest-ranked clean original studio audio upload on YT Music.
    if (allowAlternateFallback && song != null && song.title.trim().isNotEmpty) {
      if (effectiveTier != 'lossless' && premiumRejectCount > 0) {
        try {
          final flacRescue = await _losslessService.resolveLosslessStream(
            song,
            preferHiRes: false,
          );
          if (flacRescue != null) {
            _putStreamCache(
              cacheKey,
              _CachedStreamEntry(
                flacRescue,
                DateTime.now().add(const Duration(minutes: 45)),
              ),
            );
            return flacRescue;
          }
        } catch (_) {}
      }

      try {
        final rescueQuery = '${_primaryArtistName(song.artist)} ${_stripTitleDecorations(song.title)}'.trim();
        final altCandidates = await _searchHybridVideoCandidates(
          rescueQuery,
          rawUserQuery: rescueQuery,
          existingIds: {videoId},
          canonicalHint: {
            'title': song.title,
            'artist': song.artist,
            'album': song.album,
            'duration': song.durationSeconds,
            'rank': 500000,
          },
        );
        final rankedAlts = _rankAndDedupeCandidates(
          altCandidates,
          rawQuery: rescueQuery,
          canonical: {
            'title': song.title,
            'artist': song.artist,
            'album': song.album,
            'duration': song.durationSeconds,
            'rank': 500000,
          },
        );
        for (final alt in rankedAlts.take(2)) {
          if (alt.videoId == videoId) continue;
          final resolvedAlt = await resolveAudioStream(
            alt.videoId,
            highQuality: highQuality,
            qualityTier: effectiveTier == 'lossless' ? 'high' : effectiveTier,
            song: null,
            preferHiRes: false,
            allowAlternateFallback: false,
          );
          if (resolvedAlt != null) {
            _putStreamCache(
              cacheKey,
              _CachedStreamEntry(
                resolvedAlt,
                DateTime.now().add(const Duration(hours: 2)),
              ),
            );
            return resolvedAlt;
          }
        }
      } catch (_) {}
    }
    return null;
  }

  /// Fetches full Artist Profile (`UC...` channel page + top songs + albums/singles + similar artists)
  Future<ZunifyArtistProfile> fetchArtistProfile(
    String artistName, {
    String? browseId,
  }) async {
    final cleanName = artistName
        .split(RegExp(r',|&| x | feat\.?| ft\.?', caseSensitive: false))
        .first
        .trim();
    final targetName = cleanName.isNotEmpty ? cleanName : artistName.trim();

    String? resolvedBrowseId = browseId;
    String fallbackAvatar = '';
    if (resolvedBrowseId == null || !resolvedBrowseId.startsWith('UC')) {
      final matched = await searchTopArtistMatch(targetName);
      resolvedBrowseId = matched?.browseId;
      fallbackAvatar = matched?.avatarUrl ?? '';
    }

    String resolvedTitle = targetName;
    String bannerUrl = fallbackAvatar;
    String description = '';
    final topSongs = <ZunifySong>[];
    final albums = <ZunifyAlbumSummary>[];
    final similarArtists = <ZunifyArtistSummary>[];
    final seenVideoIds = <String>{};

    // Fetch Artist Channel Browse Page and Popular Songs in parallel
    final futures = await Future.wait([
      if (resolvedBrowseId != null && resolvedBrowseId.isNotEmpty)
        _http
            .post(
              Uri.parse(_ytmBrowseUrl),
              headers: {
                'Content-Type': 'application/json',
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
                'Origin': 'https://music.youtube.com',
              },
              body: jsonEncode({
                'browseId': resolvedBrowseId,
                'context': {
                  'client': {
                    'clientName': 'WEB_REMIX',
                    'clientVersion': '1.20250101.01.00',
                    'hl': 'id',
                    'gl': 'ID',
                  },
                },
              }),
            )
            .timeout(const Duration(seconds: 9))
      else
        Future<http.Response?>.value(null),
      searchSongs('$targetName populer', limit: 15),
    ]);

    final browseRes = futures[0] as http.Response?;
    final searchedSongs = futures[1] as List<ZunifySong>;

    if (browseRes != null && browseRes.statusCode == 200) {
      try {
        final data =
            jsonDecode(utf8.decode(browseRes.bodyBytes)) as Map<String, dynamic>;
        final header = (data['header']?['musicImmersiveHeaderRenderer'] ??
                data['header']?['musicVisualHeaderRenderer'])
            as Map<String, dynamic>?;
        if (header != null) {
          resolvedTitle =
              header['title']?['runs']?[0]?['text']?.toString() ?? resolvedTitle;
          description =
              header['description']?['runs']?[0]?['text']?.toString() ?? '';
          final thumbs = (header['thumbnail']?['musicThumbnailRenderer'] ??
                  header['foregroundThumbnail']?['musicThumbnailRenderer'])
              ?['thumbnail']?['thumbnails'] as List<dynamic>?;
          if (thumbs != null && thumbs.isNotEmpty) {
            final rawUrl =
                (thumbs.last as Map<String, dynamic>)['url']?.toString() ?? '';
            if (rawUrl.isNotEmpty) {
              bannerUrl = rawUrl.replaceAll(
                RegExp(r'=w\d+-h\d+.*'),
                '=w1200-h800-p-l90-rj',
              );
            }
          }
        }

        final sections = data['contents']?['singleColumnBrowseResultsRenderer']
                ?['tabs']?[0]?['tabRenderer']?['content']
            ?['sectionListRenderer']?['contents'] as List<dynamic>?;

        if (sections != null) {
          for (final sec in sections) {
            final secMap = sec as Map<String, dynamic>;

            // 1. Top Songs Shelf ("Lagu teratas")
            final shelf = secMap['musicShelfRenderer'] as Map<String, dynamic>?;
            if (shelf != null) {
              final items = shelf['contents'] as List<dynamic>? ?? const [];
              for (final item in items) {
                final r = (item as Map<String, dynamic>)
                    ['musicResponsiveListItemRenderer'] as Map<String, dynamic>?;
                if (r == null) continue;
                final vid = r['playlistItemData']?['videoId']?.toString();
                if (vid == null || !seenVideoIds.add(vid)) continue;

                final flex = r['flexColumns'] as List<dynamic>? ?? const [];
                String sTitle = 'Unknown';
                String sAlbum = resolvedTitle;
                if (flex.isNotEmpty) {
                  final runs = (flex[0] as Map<String, dynamic>)
                          ['musicResponsiveListItemFlexColumnRenderer']?['text']
                      ?['runs'] as List<dynamic>?;
                  if (runs != null && runs.isNotEmpty) {
                    sTitle = runs[0]['text']?.toString() ?? sTitle;
                  }
                }
                if (flex.length >= 3) {
                  final runs = (flex[2] as Map<String, dynamic>)
                          ['musicResponsiveListItemFlexColumnRenderer']?['text']
                      ?['runs'] as List<dynamic>?;
                  if (runs != null && runs.isNotEmpty) {
                    sAlbum = runs[0]['text']?.toString() ?? sAlbum;
                  }
                }
                final thumbs = r['thumbnail']?['musicThumbnailRenderer']
                        ?['thumbnail']?['thumbnails'] as List<dynamic>? ??
                    const [];
                String thumb = 'https://i.ytimg.com/vi/$vid/hqdefault.jpg';
                if (thumbs.isNotEmpty) {
                  thumb = (thumbs.last as Map<String, dynamic>)['url']
                          ?.toString() ??
                      thumb;
                }
                topSongs.add(
                  ZunifySong(
                    videoId: vid,
                    title: sTitle,
                    artist: resolvedTitle,
                    album: sAlbum,
                    durationSeconds: 215,
                    thumbnailUrl: thumb,
                    highResArtUrl: _upgradeThumbnailToSquareHD(thumb),
                    addedAt: DateTime.now(),
                  ),
                );
              }
            }

            // 2. Carousels: Albums, Singles & EP, Similar Artists
            final carousel =
                secMap['musicCarouselShelfRenderer'] as Map<String, dynamic>?;
            if (carousel != null) {
              final cTitle = (carousel['header']
                              ?['musicCarouselShelfBasicHeaderRenderer']
                          ?['title']?['runs']?[0]?['text'] ??
                      '')
                  .toString()
                  .toLowerCase();
              final cItems = carousel['contents'] as List<dynamic>? ?? const [];

              for (final ci in cItems) {
                final twoRow = (ci as Map<String, dynamic>)
                    ['musicTwoRowItemRenderer'] as Map<String, dynamic>?;
                if (twoRow == null) continue;

                final itemTitle =
                    twoRow['title']?['runs']?[0]?['text']?.toString() ?? '';
                final subRuns =
                    twoRow['subtitle']?['runs'] as List<dynamic>? ?? const [];
                final itemSub = subRuns
                    .map((e) => (e as Map<String, dynamic>)['text']?.toString() ?? '')
                    .join()
                    .trim();
                final itemBrowseId = twoRow['navigationEndpoint']
                        ?['browseEndpoint']?['browseId']
                    ?.toString();
                final thumbs = twoRow['thumbnailRenderer']
                        ?['musicThumbnailRenderer']?['thumbnail']?['thumbnails']
                    as List<dynamic>?;
                String thumbUrl = '';
                if (thumbs != null && thumbs.isNotEmpty) {
                  thumbUrl = _upgradeThumbnailToSquareHD(
                    (thumbs.last as Map<String, dynamic>)['url']?.toString() ??
                        '',
                  );
                }

                if (itemBrowseId != null &&
                    itemBrowseId.startsWith('MPREb') &&
                    itemTitle.isNotEmpty) {
                  albums.add(
                    ZunifyAlbumSummary(
                      browseId: itemBrowseId,
                      title: itemTitle,
                      artist: resolvedTitle,
                      yearOrSubtitle: itemSub,
                      coverUrl: thumbUrl,
                    ),
                  );
                } else if (itemBrowseId != null &&
                    itemBrowseId.startsWith('UC') &&
                    itemTitle.isNotEmpty &&
                    (cTitle.contains('penggemar') ||
                        cTitle.contains('fans') ||
                        cTitle.contains('mirip') ||
                        cTitle.contains('similar'))) {
                  similarArtists.add(
                    ZunifyArtistSummary(
                      browseId: itemBrowseId,
                      name: itemTitle,
                      subtitle: itemSub,
                      avatarUrl: thumbUrl,
                    ),
                  );
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    for (final s in searchedSongs) {
      if (seenVideoIds.add(s.videoId)) {
        topSongs.add(s);
        if (topSongs.length >= 15) break;
      }
    }

    if (bannerUrl.isEmpty && topSongs.isNotEmpty) {
      bannerUrl = topSongs.first.highResArtUrl;
    }

    return ZunifyArtistProfile(
      browseId: resolvedBrowseId ?? '',
      name: resolvedTitle,
      bannerUrl: bannerUrl,
      description: description,
      topSongs: topSongs,
      albums: albums,
      similarArtists: similarArtists,
    );
  }

  /// Fetches all tracks inside a YouTube Music Album / EP (`MPREb_...`)
  Future<ZunifyAlbumDetail> fetchAlbumDetail(ZunifyAlbumSummary album) async {
    final songs = <ZunifySong>[];
    try {
      final res = await _http
          .post(
            Uri.parse(_ytmBrowseUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
              'Origin': 'https://music.youtube.com',
            },
            body: jsonEncode({
              'browseId': album.browseId,
              'context': {
                'client': {
                  'clientName': 'WEB_REMIX',
                  'clientVersion': '1.20250101.01.00',
                  'hl': 'id',
                  'gl': 'ID',
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 9));

      if (res.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final shelfContents = (data['contents']?['twoColumnBrowseResultsRenderer']
                    ?['secondaryContents']?['sectionListRenderer']?['contents']
                ?[0]?['musicShelfRenderer']?['contents'] ??
            data['contents']?['singleColumnBrowseResultsRenderer']?['tabs']?[0]
                    ?['tabRenderer']?['content']?['sectionListRenderer']
                ?['contents']?[0]?['musicShelfRenderer']?['contents'])
            as List<dynamic>?;

        if (shelfContents != null) {
          for (final item in shelfContents) {
            final r = (item as Map<String, dynamic>)
                ['musicResponsiveListItemRenderer'] as Map<String, dynamic>?;
            if (r == null) continue;
            final vid = r['playlistItemData']?['videoId']?.toString();
            if (vid == null || vid.isEmpty) continue;

            final flex = r['flexColumns'] as List<dynamic>? ?? const [];
            String title = 'Track';
            if (flex.isNotEmpty) {
              final runs = (flex[0] as Map<String, dynamic>)
                      ['musicResponsiveListItemFlexColumnRenderer']?['text']
                  ?['runs'] as List<dynamic>?;
              if (runs != null && runs.isNotEmpty) {
                title = runs[0]['text']?.toString() ?? title;
              }
            }

            final fixed = r['fixedColumns'] as List<dynamic>? ?? const [];
            String durText = '3:30';
            if (fixed.isNotEmpty) {
              final runs = (fixed[0] as Map<String, dynamic>)
                      ['musicResponsiveListItemFixedColumnRenderer']?['text']
                  ?['runs'] as List<dynamic>?;
              if (runs != null && runs.isNotEmpty) {
                durText = runs[0]['text']?.toString() ?? durText;
              }
            }

            songs.add(
              ZunifySong(
                videoId: vid,
                title: title,
                artist: album.artist,
                album: album.title,
                durationSeconds: _parseDurationText(durText),
                thumbnailUrl: album.coverUrl.isNotEmpty
                    ? album.coverUrl
                    : 'https://i.ytimg.com/vi/$vid/hqdefault.jpg',
                highResArtUrl: album.coverUrl.isNotEmpty
                    ? album.coverUrl
                    : 'https://i.ytimg.com/vi/$vid/maxresdefault.jpg',
                addedAt: DateTime.now(),
              ),
            );
          }
        }
      }
    } catch (_) {}

    if (songs.isEmpty) {
      final fallback =
          await searchSongs('${album.artist} ${album.title}', limit: 12);
      songs.addAll(fallback);
    }

    return ZunifyAlbumDetail(summary: album, tracks: songs);
  }

  String _upgradeThumbnailToSquareHD(String url) {
    if (url.contains('googleusercontent.com') || url.contains('ggpht.com')) {
      return url.replaceAll(RegExp(r'=w\d+-h\d+.*'), '=w544-h544-l90-rj');
    }
    return url;
  }

  /// High-Accuracy Lyric-to-Song Search:
  /// Combines YouTube Music's Google-indexed unfiltered Top Result (`NO_PARAMS`) +
  /// raw semantic Songs shelf (WITHOUT title-word demotion or "lirik" suffix pollution) +
  /// LRCLIB lyric-body verification & Deezer studio metadata enrichment.
  Future<List<LyricSearchResult>> searchSongsByLyrics(
    String lyricSnippet,
  ) async {
    final clean = lyricSnippet.trim();
    if (clean.isEmpty) return const [];

    final tokens = clean
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u3040-\u9FFF\uAC00-\uD7AF\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2)
        .toList();

    // 1A. YouTube Music NO_PARAMS (Google's full-lyrics semantic index -> exact #1 song!)
    Future<List<({ZunifySong song, bool isTopCard, bool isStudioSong})>>
        queryYtmUnfiltered() async {
      try {
        final body = jsonEncode({
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': _webRemixVersion,
              'hl': 'id',
              'gl': 'ID',
              if (_cachedVisitorData != null) 'visitorData': _cachedVisitorData,
            },
          },
          'query': clean,
        });
        final res = await _http
            .post(
              Uri.parse(_ytmSearchUrl),
              headers: _webRemixHeaders,
              body: body,
            )
            .timeout(const Duration(seconds: 6));
        if (res.statusCode != 200 || res.bodyBytes.isEmpty) return const [];

        final data =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        _captureVisitorDataFromResponse(data);

        final tabs = data['contents']?['tabbedSearchResultsRenderer']?['tabs']
            as List<dynamic>?;
        if (tabs == null || tabs.isEmpty) return const [];
        final firstTab = tabs[0] as Map<String, dynamic>?;
        final sections = firstTab?['tabRenderer']?['content']
            ?['sectionListRenderer']?['contents'] as List<dynamic>?;
        if (sections == null) return const [];

        final hits =
            <({ZunifySong song, bool isTopCard, bool isStudioSong})>[];
        final seenIds = <String>{};

        void addParsed({
          required String videoId,
          required String rawTitle,
          required String rawChannel,
          required int durationSec,
          required String thumbUrl,
          required bool isTopCard,
          required bool isStudioSong,
        }) {
          if (videoId.isEmpty || !seenIds.add(videoId)) return;
          if (durationSec < 45 || durationSec > 600) return;

          String title = rawTitle
              .replaceAll(
                RegExp(
                  r'\s*[\(\[][^)\]]*(official|lyrics?|lirik|audio|video|mv|hd|4k|visualizer|hq)[^)\]]*[\)\]]',
                  caseSensitive: false,
                ),
                '',
              )
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          String artist = rawChannel
              .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
              .replaceAll(RegExp(r'\s*VEVO$', caseSensitive: false), '')
              .trim();
          if (title.contains(' - ')) {
            final parts = title.split(' - ');
            if (parts.length >= 2) {
              final left = parts.first.trim();
              final right = parts.sublist(1).join(' - ').trim();
              if (left.isNotEmpty && right.isNotEmpty) {
                artist = left;
                title = right;
              }
            }
          }
          if (title.isEmpty) title = rawTitle;
          if (artist.isEmpty) artist = rawChannel;

          final artUrl = thumbUrl.isNotEmpty
              ? _upgradeThumbnailToSquareHD(thumbUrl)
              : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

          hits.add((
            song: ZunifySong(
              videoId: videoId,
              title: title,
              artist: artist,
              album: 'YouTube Music',
              durationSeconds: durationSec,
              thumbnailUrl: artUrl,
              highResArtUrl: artUrl,
              addedAt: DateTime.now(),
            ),
            isTopCard: isTopCard,
            isStudioSong: isStudioSong,
          ));
        }

        for (final sec in sections) {
          final secMap = sec as Map<String, dynamic>;

          // Top Result Card (`musicCardShelfRenderer`)
          final card = secMap['musicCardShelfRenderer'] as Map<String, dynamic>?;
          if (card != null) {
            final tRuns = card['title']?['runs'] as List<dynamic>? ?? const [];
            final cardTitle = tRuns
                .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                .join()
                .trim();
            String? cardVid;
            if (tRuns.isNotEmpty) {
              final firstRunMap = tRuns.first as Map<String, dynamic>?;
              cardVid = firstRunMap?['navigationEndpoint']?['watchEndpoint']
                      ?['videoId']
                  ?.toString();
            }
            final subRuns =
                card['subtitle']?['runs'] as List<dynamic>? ?? const [];
            final subTextJoined = subRuns
                .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                .join(' ')
                .toLowerCase();
            final isSongCard =
                subTextJoined.contains('lagu') || subTextJoined.contains('song');
            final subParts = subRuns
                .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                .where((t) =>
                    t.trim().isNotEmpty &&
                    t.trim() != '•' &&
                    t.trim().toLowerCase() != 'video' &&
                    t.trim().toLowerCase() != 'lagu' &&
                    t.trim().toLowerCase() != 'song')
                .toList();
            final ch = subParts.isNotEmpty ? subParts.first : 'Unknown Artist';
            int dur = 200;
            for (int i = subParts.length - 1; i >= 0; i--) {
              final cand = subParts[i].trim().replaceAll('.', ':');
              if (_durationTokenRegex.hasMatch(cand)) {
                dur = _parseDurationText(cand);
                break;
              }
            }
            final thumbs = card['thumbnail']?['musicThumbnailRenderer']
                ?['thumbnail']?['thumbnails'] as List<dynamic>?;
            String thumb = '';
            if (thumbs != null && thumbs.isNotEmpty) {
              thumb =
                  (thumbs.last as Map<String, dynamic>)['url']?.toString() ?? '';
            }
            if (cardVid != null && cardVid.isNotEmpty && cardTitle.isNotEmpty) {
              addParsed(
                videoId: cardVid,
                rawTitle: cardTitle,
                rawChannel: ch,
                durationSec: dur,
                thumbUrl: thumb,
                isTopCard: true,
                isStudioSong: isSongCard,
              );
            }
          }

          // Songs & Videos shelves
          final shelf = secMap['musicShelfRenderer'] as Map<String, dynamic>?;
          if (shelf != null) {
            final shTitleRuns =
                shelf['title']?['runs'] as List<dynamic>? ?? const [];
            final shTitle = shTitleRuns
                .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                .join()
                .toLowerCase();
            final isSongShelf =
                shTitle.contains('lagu') || shTitle.contains('song');
            final isVideoShelf = shTitle.contains('video');
            if (!isSongShelf && !isVideoShelf && shTitle.isNotEmpty) continue;

            final contents = shelf['contents'] as List<dynamic>? ?? const [];
            for (final rawItem in contents.take(6)) {
              final item = (rawItem as Map<String, dynamic>)
                  ['musicResponsiveListItemRenderer'] as Map<String, dynamic>?;
              if (item == null) continue;
              final vid = item['playlistItemData']?['videoId']?.toString();
              if (vid == null || vid.isEmpty) continue;
              final flex = item['flexColumns'] as List<dynamic>? ?? const [];
              if (flex.isEmpty) continue;
              final col0Runs = flex[0]
                  ['musicResponsiveListItemFlexColumnRenderer']?['text']
                  ?['runs'] as List<dynamic>?;
              final title = col0Runs != null
                  ? col0Runs
                      .map((r) =>
                          (r as Map<String, dynamic>)['text']?.toString() ?? '')
                      .join()
                      .trim()
                  : '';
              if (title.isEmpty) continue;

              String ch = 'Unknown Artist';
              int dur = 200;
              if (flex.length > 1) {
                final col1Runs = flex[1]
                    ['musicResponsiveListItemFlexColumnRenderer']?['text']
                    ?['runs'] as List<dynamic>?;
                if (col1Runs != null) {
                  final parts = col1Runs
                      .map((r) =>
                          (r as Map<String, dynamic>)['text']?.toString() ?? '')
                      .where((t) =>
                          t.trim().isNotEmpty &&
                          t.trim() != '•' &&
                          t.trim().toLowerCase() != 'video' &&
                          t.trim().toLowerCase() != 'lagu' &&
                          t.trim().toLowerCase() != 'song')
                      .toList();
                  if (parts.isNotEmpty) ch = parts.first;
                  for (int i = parts.length - 1; i >= 0; i--) {
                    final cand = parts[i].trim().replaceAll('.', ':');
                    if (_durationTokenRegex.hasMatch(cand)) {
                      dur = _parseDurationText(cand);
                      break;
                    }
                  }
                }
              }
              final thumbs = item['thumbnail']?['musicThumbnailRenderer']
                  ?['thumbnail']?['thumbnails'] as List<dynamic>?;
              String thumb = '';
              if (thumbs != null && thumbs.isNotEmpty) {
                thumb =
                    (thumbs.last as Map<String, dynamic>)['url']?.toString() ??
                        '';
              }
              addParsed(
                videoId: vid,
                rawTitle: title,
                rawChannel: ch,
                durationSec: dur,
                thumbUrl: thumb,
                isTopCard: false,
                isStudioSong: isSongShelf,
              );
            }
          }
        }
        return hits;
      } catch (_) {
        return const [];
      }
    }

    // 1B. Raw YT Music Songs-only query WITHOUT title-token rerank or "lirik" noise
    Future<List<ZunifySong>> queryYtmRawSongs() async {
      try {
        final body = jsonEncode({
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': _webRemixVersion,
              'hl': 'id',
              'gl': 'ID',
              if (_cachedVisitorData != null) 'visitorData': _cachedVisitorData,
            },
          },
          'query': clean,
          'params': 'EgWKAQIIAWoKEAkQChAFEAMQBA==',
        });
        final res = await _http
            .post(
              Uri.parse(_ytmSearchUrl),
              headers: _webRemixHeaders,
              body: body,
            )
            .timeout(const Duration(seconds: 6));
        if (res.statusCode != 200 || res.bodyBytes.isEmpty) return const [];
        final data =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        return _parseWebRemixSearchCandidates(
          data,
          limit: 12,
          rawQuery: clean,
        ).map((c) => c.song).toList();
      } catch (_) {
        return const [];
      }
    }

    // 1C. LRCLIB search for verified lyric excerpts
    Future<List<({String title, String artist, String snippet})>>
        queryLrclib() async {
      try {
        final uri = Uri.parse('https://lrclib.net/api/search')
            .replace(queryParameters: {'q': clean});
        final res = await _http
            .get(uri, headers: const {'User-Agent': 'Zunify/3.0'})
            .timeout(const Duration(seconds: 3));
        if (res.statusCode != 200) return const [];
        final raw = jsonDecode(utf8.decode(res.bodyBytes));
        if (raw is! List) return const [];

        final hits = <({String title, String artist, String snippet})>[];
        final seenKey = <String>{};
        for (final item in raw.take(12)) {
          if (item is! Map) continue;
          final t = (item['trackName'] ?? '').toString().trim();
          final a = (item['artistName'] ?? '').toString().trim();
          if (t.isEmpty || a.isEmpty) continue;
          final key = '${a.toLowerCase()}|${t.toLowerCase()}';
          if (!seenKey.add(key)) continue;

          final plain = (item['plainLyrics'] ?? '').toString();
          final synced = (item['syncedLyrics'] ?? '')
              .toString()
              .replaceAll(RegExp(r'\[\d+:\d+(?:\.\d+)?\]'), '');
          final body = plain.isNotEmpty ? plain : synced;
          final excerpt = _extractBestLyricExcerpt(body, clean, tokens);
          if (excerpt != null) {
            hits.add((title: t, artist: a, snippet: excerpt));
          }
          if (hits.length >= 4) break;
        }
        return hits;
      } catch (_) {
        return const [];
      }
    }

    final parallel = await Future.wait([
      queryYtmUnfiltered(),
      queryYtmRawSongs(),
      queryLrclib(),
    ]);

    final unfilteredHits = parallel[0]
        as List<({ZunifySong song, bool isTopCard, bool isStudioSong})>;
    final rawSongs = parallel[1] as List<ZunifySong>;
    final lrcHits =
        parallel[2] as List<({String title, String artist, String snippet})>;

    final orderedSongs = <ZunifySong>[];
    final seenIds = <String>{};
    final seenTitleArtist = <String>{};
    final snippetByVideoId = <String, String>{};

    bool addUniqueSong(ZunifySong s, {String? snippet}) {
      if (!seenIds.add(s.videoId)) return false;
      final taKey =
          '${_tokenizeNormalized(s.title).join(' ')}|${_tokenizeNormalized(s.artist).join(' ')}';
      if (taKey.length > 3 && !seenTitleArtist.add(taKey)) return false;
      orderedSongs.add(s);
      if (snippet != null && snippet.isNotEmpty) {
        snippetByVideoId[s.videoId] = snippet;
      }
      return true;
    }

    // Step 2: Handle Google Lyrics Index Top Card first!
    // If Top Card is a Video (e.g. "Night Changes | Video • One Direction"),
    // prefer the matching studio ATV song from `rawSongs` if available;
    // otherwise enrich with Deezer official studio cover/album (e.g. "Drake - One Dance")!
    final topEntries = unfilteredHits.where((h) => h.isTopCard).toList();
    for (final top in topEntries) {
      final topToks =
          _tokenizeNormalized('${top.song.title} ${top.song.artist}').toSet();
      ZunifySong? studioUpgrade;
      if (!top.isStudioSong && topToks.isNotEmpty) {
        for (final rs in rawSongs.take(6)) {
          if (_isCoverOrDerivative(rs, clean)) continue;
          final rsTitleToks = _tokenizeNormalized(rs.title).toSet();
          final overlap = rsTitleToks.where(topToks.contains).length;
          if (rsTitleToks.isNotEmpty &&
              overlap >= (rsTitleToks.length * 0.7).ceil()) {
            studioUpgrade = rs;
            break;
          }
        }
      }

      if (studioUpgrade != null) {
        addUniqueSong(studioUpgrade);
      } else {
        ZunifySong enriched = top.song;
        if (!top.isStudioSong) {
          final dz = await _fetchCanonicalTopTrack(
            '${top.song.title} ${top.song.artist}',
          );
          if (dz != null) {
            final dzT = dz['title']?.toString() ?? '';
            final dzA = dz['artist']?.toString() ?? '';
            final dzAlb = dz['album']?.toString() ?? '';
            final dzCov = dz['cover']?.toString() ?? '';
            if (dzT.isNotEmpty && dzA.isNotEmpty) {
              enriched = enriched.copyWith(
                title: dzT,
                artist: dzA,
                album: dzAlb.isNotEmpty ? dzAlb : enriched.album,
                thumbnailUrl: dzCov.isNotEmpty ? dzCov : enriched.thumbnailUrl,
                highResArtUrl: dzCov.isNotEmpty ? dzCov : enriched.highResArtUrl,
              );
            }
          }
        }
        addUniqueSong(enriched);
      }
    }

    // Step 3: Add LRCLIB lyric-verified tracks (if any matched directly)
    if (lrcHits.isNotEmpty) {
      final resolvedBatches = await Future.wait(
        lrcHits.map(
          (h) => searchSongs('${h.artist} ${h.title}', limit: 2)
              .catchError((_) => <ZunifySong>[]),
        ),
      );
      for (int i = 0; i < lrcHits.length; i++) {
        final batch = resolvedBatches[i];
        if (batch.isNotEmpty) {
          addUniqueSong(batch.first, snippet: lrcHits[i].snippet);
        }
      }
    }

    // Step 4: Add remaining semantic Songs-only hits & unfiltered shelf hits
    for (final s in rawSongs) {
      if (_isCoverOrDerivative(s, clean)) continue;
      addUniqueSong(s);
      if (orderedSongs.length >= 16) break;
    }
    for (final h in unfilteredHits) {
      if (h.isTopCard) continue;
      if (_isCoverOrDerivative(h.song, clean)) continue;
      addUniqueSong(h.song);
      if (orderedSongs.length >= 18) break;
    }

    // Step 5: Verify lyric excerpt via LRCLIB for top 3 songs that don't have a snippet yet
    final toVerify = orderedSongs
        .take(3)
        .where((s) => !snippetByVideoId.containsKey(s.videoId))
        .toList();
    if (toVerify.isNotEmpty) {
      final excerpts = await Future.wait(
        toVerify.map((s) async {
          try {
            final uri = Uri.parse('https://lrclib.net/api/search').replace(
              queryParameters: {
                'track_name': s.title,
                'artist_name': s.artist.split(RegExp(r',|&|feat\.?', caseSensitive: false)).first.trim(),
              },
            );
            final res = await _http
                .get(uri, headers: const {'User-Agent': 'Zunify/3.0'})
                .timeout(const Duration(milliseconds: 2200));
            if (res.statusCode != 200) return null;
            final arr = jsonDecode(utf8.decode(res.bodyBytes));
            if (arr is! List) return null;
            for (final item in arr.take(3)) {
              if (item is! Map) continue;
              final plain = (item['plainLyrics'] ?? '').toString();
              final synced = (item['syncedLyrics'] ?? '')
                  .toString()
                  .replaceAll(RegExp(r'\[\d+:\d+(?:\.\d+)?\]'), '');
              final ex = _extractBestLyricExcerpt(
                plain.isNotEmpty ? plain : synced,
                clean,
                tokens,
              );
              if (ex != null) return ex;
            }
          } catch (_) {}
          return null;
        }),
      );
      for (int i = 0; i < toVerify.length; i++) {
        final ex = excerpts[i];
        if (ex != null && ex.isNotEmpty) {
          snippetByVideoId[toVerify[i].videoId] = ex;
        }
      }
    }

    // Promote lyric-verified matches cleanly to the top while preserving Google rank
    final verified = <LyricSearchResult>[];
    final unverified = <LyricSearchResult>[];
    for (final s in orderedSongs) {
      final snip = snippetByVideoId[s.videoId];
      if (snip != null && snip.isNotEmpty) {
        verified.add(LyricSearchResult(song: s, matchedSnippet: snip));
      } else {
        unverified.add(LyricSearchResult(song: s));
      }
    }
    return [...verified, ...unverified];
  }

  String? _extractBestLyricExcerpt(
    String lyricsBody,
    String query,
    List<String> tokens,
  ) {
    if (lyricsBody.trim().isEmpty) return null;
    final lines = lyricsBody
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.length >= 4)
        .toList();
    if (lines.isEmpty) return null;

    final lowerQ = query.toLowerCase();
    int bestIdx = -1;
    int bestScore = 0;

    for (int i = 0; i < lines.length; i++) {
      final lower = lines[i].toLowerCase();
      if (lower.contains(lowerQ)) {
        bestIdx = i;
        bestScore = 999;
        break;
      }
      int score = 0;
      for (final tok in tokens) {
        if (lower.contains(tok)) score++;
      }
      if (score > bestScore) {
        bestScore = score;
        bestIdx = i;
      }
    }

    if (bestIdx < 0 || (tokens.length >= 2 && bestScore < 2)) {
      return null;
    }
    final line1 = lines[bestIdx];
    if (bestIdx + 1 < lines.length && line1.length < 36) {
      return '$line1 / ${lines[bestIdx + 1]}';
    }
    return line1;
  }

  int _parseDurationText(String text) {
    final cleaned = text.trim().replaceAll('.', ':');
    final parts = cleaned.split(':');
    if (parts.length == 2) {
      final m = int.tryParse(parts[0]) ?? 3;
      final s = int.tryParse(parts[1]) ?? 30;
      return m * 60 + s;
    } else if (parts.length == 3) {
      final h = int.tryParse(parts[0]) ?? 0;
      final m = int.tryParse(parts[1]) ?? 3;
      final s = int.tryParse(parts[2]) ?? 0;
      return h * 3600 + m * 60 + s;
    }
    return 210;
  }
}

class ZunifyAlbumSummary {
  final String browseId;
  final String title;
  final String artist;
  final String yearOrSubtitle;
  final String coverUrl;

  const ZunifyAlbumSummary({
    required this.browseId,
    required this.title,
    required this.artist,
    required this.yearOrSubtitle,
    required this.coverUrl,
  });
}

class ZunifyArtistSummary {
  final String browseId;
  final String name;
  final String subtitle;
  final String avatarUrl;

  const ZunifyArtistSummary({
    required this.browseId,
    required this.name,
    required this.subtitle,
    required this.avatarUrl,
  });
}

class ZunifyArtistProfile {
  final String browseId;
  final String name;
  final String bannerUrl;
  final String description;
  final List<ZunifySong> topSongs;
  final List<ZunifyAlbumSummary> albums;
  final List<ZunifyArtistSummary> similarArtists;

  const ZunifyArtistProfile({
    required this.browseId,
    required this.name,
    required this.bannerUrl,
    required this.description,
    required this.topSongs,
    required this.albums,
    required this.similarArtists,
  });
}

class ZunifyAlbumDetail {
  final ZunifyAlbumSummary summary;
  final List<ZunifySong> tracks;

  const ZunifyAlbumDetail({
    required this.summary,
    required this.tracks,
  });
}

class LyricSearchResult {
  final ZunifySong song;
  final String? matchedSnippet;

  const LyricSearchResult({
    required this.song,
    this.matchedSnippet,
  });
}
