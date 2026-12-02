import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/lyric_model.dart';
import '../models/song_model.dart';

class _ScoredLyricsCandidate {
  final SyncedLyrics lyrics;
  final double score;
  final int declaredDurationSec;

  const _ScoredLyricsCandidate({
    required this.lyrics,
    required this.score,
    required this.declaredDurationSec,
  });
}

/// Zunify v1.7 Smart Duration-Fit & Spoken-Intro Aware Lyrics Engine
/// Queries SimpMusic, LRCLIB, and BetterLyrics in parallel and scores every candidate
/// by duration accuracy, timestamp span coverage (start-to-end), spoken intro completeness,
/// and line richness — preventing mismatched studio vs MV/monologue lyrics.
class LyricsTranslationService {
  static const String _simpMusicBase = 'https://api-lyrics.simpmusic.org/v1';
  static const String _simpMusicUa = 'SimpMusicLyrics/1.0.0';
  static const String _betterLyricsUrl = 'https://lyrics-api.boidu.dev/getLyrics';
  static const String _lyricsPlusUrl = 'https://lyricsplus.binimum.org/v2/lyrics/get';
  static const String _lrclibBase = 'https://lrclib.net/api';
  static const String _ytmNextUrl =
      'https://music.youtube.com/youtubei/v1/next?prettyPrint=false';
  static const String _ytmBrowseUrl =
      'https://music.youtube.com/youtubei/v1/browse?prettyPrint=false';

  final Map<String, SyncedLyrics> _memoryLyricsCache = {};
  final Map<String, List<SyncedLyrics>> _providerOptionsCache = {};
  final Map<String, DateTime> _translateCooldownUntil = {};
  final http.Client _http = http.Client();

  List<SyncedLyrics> getProviderOptionsForVideo(String videoId) =>
      _providerOptionsCache[videoId] ?? const [];

  void _cacheLyrics(String videoId, SyncedLyrics lyrics) {
    if (_memoryLyricsCache.length > 50) {
      _memoryLyricsCache.remove(_memoryLyricsCache.keys.first);
    }
    _memoryLyricsCache[videoId] = lyrics;
  }

  // Unmistakable Bahasa Indonesia words (no short ambiguous tokens like ku/mu/nya that collide with JP/KR)
  static const Set<String> _indonesianMarkers = {
    'yang', 'dan', 'aku', 'kamu', 'kau', 'kita', 'tidak', 'tak', 'bisa',
    'dengan', 'untuk', 'dalam', 'karena', 'jika', 'bila', 'saat', 'hati',
    'cinta', 'rindu', 'malam', 'hari', 'ini', 'itu', 'ada', 'lagi',
    'pernah', 'selalu', 'hanya', 'ingin', 'mengapa', 'kenapa', 'jangan',
    'masih', 'telah', 'sudah', 'akan', 'sampai', 'bahagia', 'luka',
    'sendiri', 'bersama', 'dirimu', 'diriku', 'semua', 'bukan', 'seperti',
    'menjadi', 'tetap', 'waktu', 'semoga', 'mungkin', 'mengerti', 'tanpa',
    'kembali', 'pergi', 'tinggal', 'bertahan', 'terluka', 'merasa', 'kepada',
    'antara', 'sedang', 'sangat', 'begitu', 'sekarang', 'terima', 'kasih',
    'cukup', 'biarkan', 'dunia', 'hidupku', 'jiwaku', 'hatiku', 'cintaku',
    'namamu', 'senyummu', 'dirinya', 'tentang', 'harus', 'tapi', 'namun',
  };

  String _normalizeForMatch(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r"[’'`´]"), '')
        .replaceAll(
          RegExp(r'[^a-z0-9\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF\u0400-\u04FF\s]'),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _titlesLooselyMatch(String target, String candidate) {
    final a = _normalizeForMatch(target);
    final b = _normalizeForMatch(candidate);
    if (a.isEmpty || b.isEmpty) return true;
    if (a == b || a.contains(b) || b.contains(a)) return true;
    final aTokens = a.split(' ').where((w) => w.length >= 2).toSet();
    final bTokens = b.split(' ').where((w) => w.length >= 2).toSet();
    if (aTokens.isEmpty || bTokens.isEmpty) return true;
    final overlap = aTokens.intersection(bTokens).length;
    final denom = aTokens.length < bTokens.length ? aTokens.length : bTokens.length;
    return denom > 0 && (overlap / denom) >= 0.55;
  }

  String _cleanSongTitle(String raw, {String? artist}) {
    String working = raw.trim();
    // Handle YouTube-style "Artist - Song Title" without deleting the song title!
    if (working.contains(' - ')) {
      final parts = working.split(' - ');
      if (parts.length >= 2) {
        final leftNorm = _normalizeForMatch(parts.first);
        final artistNorm = _normalizeForMatch(artist ?? '');
        if (artistNorm.isNotEmpty &&
            leftNorm.isNotEmpty &&
            (leftNorm.contains(artistNorm) || artistNorm.contains(leftNorm))) {
          working = parts.sublist(1).join(' - ').trim();
        } else {
          final tail = parts.sublist(1).join(' - ').toLowerCase();
          if (RegExp(
            r'\b(official|video|lyric|lirik|audio|mv|remaster|live|acoustic|akustik|version|versi|ost|from|single|edit|mix|remix|feat|ft|sped|slowed)\b',
          ).hasMatch(tail)) {
            working = parts.first.trim();
          }
        }
      }
    }

    return working
        .replaceAll(
          RegExp(
            r'\s*[\(\[][^)\]]*(official|video|lyric|lirik|audio|mv|visualizer|remaster|live|hd|4k|karaoke|feat\.?|ft\.?|with\s|from\s|ost\b|sped\s*up|slowed)[^)\]]*[\)\]]',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(r'\s+(?:feat\.?|ft\.?)\s+.*$', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _cleanArtistName(String raw) {
    return raw
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*VEVO$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*(feat\.|ft\.|&|,|\bx\b).*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Scores a parsed lyrics candidate against the playing track's actual duration.
  /// Catching cases where a shorter studio LRC is attached to a longer spoken-intro track.
  double _scoreLyricsCandidate({
    required List<LyricLine> lines,
    required bool isSynced,
    required int declaredDurationSec,
    required int targetDurationSec,
    required double providerBonus,
  }) {
    if (lines.isEmpty) return -9999;
    // Unsynced plain lyrics must NEVER outscore real synced LRC/TTML candidates!
    if (!isSynced) return -500.0 + lines.length.clamp(0, 40) * 0.4;

    double score = 300.0 + providerBonus;
    final vocalLines = lines
        .where((l) =>
            l.originalText.trim().isNotEmpty &&
            !l.originalText.contains('•'))
        .toList();
    if (vocalLines.isEmpty) return -9999;

    final firstSec = vocalLines.first.timestamp.inMilliseconds / 1000.0;
    final lastSec = vocalLines.last.timestamp.inMilliseconds / 1000.0;
    if (lastSec - firstSec < 12.0 && vocalLines.length > 4) return -600.0;

    // 1. Declared duration accuracy
    if (targetDurationSec > 30 && declaredDurationSec > 30) {
      final durDiff = (declaredDurationSec - targetDurationSec).abs();
      if (durDiff <= 3) {
        score += 48.0;
      } else if (durDiff <= 7) {
        score += 32.0;
      } else if (durDiff <= 14) {
        score += 10.0;
      } else {
        score -= (durDiff * 1.8).clamp(15.0, 75.0);
      }
    }

    // 2. Actual timestamp span coverage ( catches mislabeled SimpMusic uploads! )
    if (targetDurationSec > 60) {
      final tailGap = targetDurationSec - lastSec;
      if (tailGap >= 3 && tailGap <= 33) {
        // Last vocal ends naturally before the song's outro
        score += 42.0;
      } else if (tailGap > 36) {
        // Ends way too early -> likely a studio cut LRC on an extended/spoken-intro MV!
        score -= ((tailGap - 30) * 2.1).clamp(20.0, 85.0);
      } else if (tailGap < -6) {
        // Timestamps exceed the audio duration!
        score -= (tailGap.abs() * 3.0).clamp(25.0, 95.0);
      }

      // 3. Spoken intro / early vocal coverage bonus:
      // If the LRC starts early (<= 14s) AND still reaches the end of the song,
      // it includes the spoken monologue / intro verse!
      if (firstSec <= 14.0 && tailGap >= 2 && tailGap <= 34) {
        score += 34.0;
      }
    }

    // 4. Completeness / line count bonus
    score += (vocalLines.length.clamp(0, 65) * 1.15);

    // 5. True Word-by-Word / Syllable Synced Bonus (Apple Music TTML / RichSync)
    final wordSyncedCount = vocalLines.where((l) => l.hasExactWordTiming && l.words.length > 1).length;
    if (wordSyncedCount >= (vocalLines.length * 0.4)) {
      score += 18.0;
    }

    // 6. Duet / Multi-Singer Agent Bonus (v1 & v2 left-right split like Spotify / Apple Music)
    final hasV1 = vocalLines.any((l) => l.vocalAgent == 'v1');
    final hasV2 = vocalLines.any((l) => l.vocalAgent == 'v2');
    if (hasV1 && hasV2) {
      score += 22.0;
    }

    return score;
  }

  /// Fetches the most accurate synced lyrics by racing all 7 providers (including
  /// SimpMusic, LRCLIB, LyricsPlus, LrcRed, BetterLyrics, NetEase, and YT Music MPLYt)
  /// in parallel and picking the candidate that best fits the song's duration & intro structure.
  Future<SyncedLyrics> fetchRawLyricsInstant(
    ZunifySong song, {
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      _memoryLyricsCache.remove(song.videoId);
      _providerOptionsCache.remove(song.videoId);
    } else {
      final cached = _memoryLyricsCache[song.videoId];
      if (cached != null && cached.lines.length > 1) {
        return cached;
      }
    }

    final cleanArtist = _cleanArtistName(song.artist);
    final cleanTitle = _cleanSongTitle(song.title, artist: cleanArtist);
    final effectiveTitle = cleanTitle.isNotEmpty ? cleanTitle : song.title;
    final effectiveArtist = cleanArtist.isNotEmpty ? cleanArtist : song.artist;

    // Query ALL 7 providers in parallel (6 synced + YT Music built-in fallback)
    final results = await Future.wait<dynamic>([
      _fetchCandidatesFromSimpMusic(song.videoId, song.durationSeconds),
      _fetchCandidatesFromLrclib(
        song,
        cleanTitle: effectiveTitle,
        cleanArtist: effectiveArtist,
      ),
      _fetchCandidateFromLyricsPlus(
        song.videoId,
        effectiveTitle,
        effectiveArtist,
        song.durationSeconds,
      ),
      _fetchCandidateFromLrcRed(
        song.videoId,
        effectiveTitle,
        effectiveArtist,
        song.durationSeconds,
      ),
      _fetchCandidateFromBetterLyrics(
        song.videoId,
        effectiveTitle,
        effectiveArtist,
        song.durationSeconds,
      ),
      _fetchCandidatesFromNetEase(
        song.videoId,
        effectiveTitle,
        effectiveArtist,
        song.durationSeconds,
      ),
      _fetchFromYouTubeMusicMplyt(song),
    ]);

    final allCandidates = <_ScoredLyricsCandidate>[
      ...(results[0] as List<_ScoredLyricsCandidate>),
      ...(results[1] as List<_ScoredLyricsCandidate>),
      ...(results[2] as List<_ScoredLyricsCandidate>),
      ...(results[3] as List<_ScoredLyricsCandidate>),
      ...(results[4] as List<_ScoredLyricsCandidate>),
      ...(results[5] as List<_ScoredLyricsCandidate>),
    ];

    final ytmResult = results[6] as SyncedLyrics?;
    if (ytmResult != null && ytmResult.lines.length > 1) {
      allCandidates.add(
        _ScoredLyricsCandidate(
          lyrics: ytmResult,
          score: _scoreLyricsCandidate(
            lines: ytmResult.lines,
            isSynced: ytmResult.isSynced,
            declaredDurationSec: song.durationSeconds,
            targetDurationSec: song.durationSeconds,
            providerBonus: 1.0,
          ),
          declaredDurationSec: song.durationSeconds,
        ),
      );
    }

    if (allCandidates.isNotEmpty) {
      allCandidates.sort((a, b) => b.score.compareTo(a.score));

      // Store top candidate per unique provider for "Pilih Penyedia Lirik" switcher
      final seenProviders = <String>{};
      final providerList = <SyncedLyrics>[];
      for (final c in allCandidates) {
        final alignedCandidate = _alignExtendedIntroIfNeeded(
          c.lyrics.isSynced
              ? c.lyrics
              : SyncedLyrics(
                  videoId: c.lyrics.videoId,
                  isSynced: true,
                  isOriginalIndonesian: c.lyrics.isOriginalIndonesian,
                  lines: c.lyrics.lines,
                  sourceName: c.lyrics.sourceName.contains('YouTube Music')
                      ? c.lyrics.sourceName
                      : '${c.lyrics.sourceName} (Auto)',
                ),
          declaredDurationSec: c.declaredDurationSec,
          targetDurationSec: song.durationSeconds,
        );
        if (seenProviders.add(alignedCandidate.sourceName)) {
          providerList.add(alignedCandidate);
        }
      }
      if (_providerOptionsCache.length > 30) {
        _providerOptionsCache.remove(_providerOptionsCache.keys.first);
      }
      _providerOptionsCache[song.videoId] = providerList;

      final aligned = providerList.first;
      _cacheLyrics(song.videoId, aligned);
      return aligned;
    }

    return _emptyFallback(song.videoId);
  }

  /// If a song's audio is an MV with a long spoken/cinematic intro (e.g. 310s)
  /// and the only available LRC in the world is for the shorter studio cut (e.g. 265s),
  /// automatically shifts the timestamps by the intro offset so vocals still sync!
  SyncedLyrics _alignExtendedIntroIfNeeded(
    SyncedLyrics lyrics, {
    required int declaredDurationSec,
    required int targetDurationSec,
  }) {
    if (!lyrics.isSynced || lyrics.lines.length < 4 || targetDurationSec < 120) {
      return lyrics;
    }

    final vocalLines = lyrics.lines
        .where((l) =>
            l.originalText.trim().isNotEmpty &&
            !l.originalText.contains('•'))
        .toList();
    if (vocalLines.isEmpty) return lyrics;

    final firstSec = vocalLines.first.timestamp.inSeconds;
    final lastSec = vocalLines.last.timestamp.inSeconds;
    final tailGap = targetDurationSec - lastSec;

    // Only auto-shift if the LRC clearly starts after >15s AND ends >38s too early
    // AND its declared duration is shorter than the audio track by 22..75s
    if (firstSec >= 15 && tailGap >= 38 && declaredDurationSec > 60) {
      final deltaSec = targetDurationSec - declaredDurationSec;
      if (deltaSec >= 22 && deltaSec <= 75) {
        final offset = Duration(seconds: deltaSec);
        final offsetMs = offset.inMilliseconds;
        final shifted = <LyricLine>[
          const LyricLine(
            timestamp: Duration.zero,
            originalText: '♪ • • • ♪',
          ),
          ...lyrics.lines
              .where((l) => !l.originalText.contains('•'))
              .map(
                (l) => l.copyWith(
                  timestamp: l.timestamp + offset,
                  endTimeMs:
                      l.endTimeMs != null ? l.endTimeMs! + offsetMs : null,
                  words: l.words
                      .map(
                        (w) => LyricWord(
                          text: w.text,
                          startMs: w.startMs + offsetMs,
                          endMs: w.endMs + offsetMs,
                        ),
                      )
                      .toList(),
                  backgroundWords: l.backgroundWords
                      .map(
                        (w) => LyricWord(
                          text: w.text,
                          startMs: w.startMs + offsetMs,
                          endMs: w.endMs + offsetMs,
                        ),
                      )
                      .toList(),
                ),
              ),
        ];
        return lyrics.copyWith(lines: shifted);
      }
    }
    return lyrics;
  }

  /// Stage 2: Translates non-Indonesian lyrics into Bahasa Indonesia cleanly.
  /// Never poison-caches failed network/rate-limit attempts as Indonesian!
  Future<SyncedLyrics> translateLyricsToIndonesian(SyncedLyrics rawLyrics) async {
    if (rawLyrics.isOriginalIndonesian || rawLyrics.lines.length <= 1) {
      return rawLyrics;
    }

    final alreadyTranslated =
        rawLyrics.lines.any((l) => l.translatedIndoText != null);
    if (alreadyTranslated) {
      return rawLyrics;
    }

    // If all providers cooled down from a transient blip, give a fresh attempt on user tap!
    if (_isTranslateProviderCoolingDown('google_gtx') &&
        _isTranslateProviderCoolingDown('google_c5') &&
        _isTranslateProviderCoolingDown('mymemory') &&
        _isTranslateProviderCoolingDown('lingva')) {
      _translateCooldownUntil.clear();
    }

    final simpTrans = await _trySimpMusicTranslation(rawLyrics);
    if (simpTrans != null) {
      _cacheLyrics(rawLyrics.videoId, simpTrans);
      return simpTrans;
    }

    final result = await _translateLinesResilient(rawLyrics.lines);
    if (result.confirmedIndonesian) {
      final indo = rawLyrics.copyWith(isOriginalIndonesian: true);
      _cacheLyrics(rawLyrics.videoId, indo);
      return indo;
    }

    if (result.translatedAny) {
      final updated = rawLyrics.copyWith(lines: result.lines);
      _cacheLyrics(rawLyrics.videoId, updated);
      return updated;
    }

    // All translation providers temporarily failed (e.g. offline) — do NOT poison cache!
    return rawLyrics;
  }

  /// Full 2-stage helper (used by Offline Vault Downloader & direct callers)
  Future<SyncedLyrics> fetchSyncedBilingualLyrics(ZunifySong song) async {
    final cached = _memoryLyricsCache[song.videoId];
    if (cached != null &&
        cached.lines.length > 1 &&
        (cached.isOriginalIndonesian ||
            cached.lines.any((l) => l.translatedIndoText != null))) {
      return cached;
    }
    final raw = await fetchRawLyricsInstant(song);
    if (raw.lines.length <= 1 || raw.isOriginalIndonesian) {
      return raw;
    }
    return translateLyricsToIndonesian(raw);
  }

  // ---------------------------------------------------------------------------
  // PROVIDER 0: LrcRed Enhanced Word-Synced LRC (`https://lrc.red` from BitChord)
  // ---------------------------------------------------------------------------
  Future<List<_ScoredLyricsCandidate>> _fetchCandidateFromLrcRed(
    String videoId,
    String title,
    String artist,
    int totalDurationSec,
  ) async {
    try {
      final q = Uri.encodeComponent('$artist $title'.trim());
      final searchRes = await _http
          .get(
            Uri.parse('https://lrc.red/search.json?q=$q'),
            headers: const {'User-Agent': 'Zunify/1.7'},
          )
          .timeout(const Duration(seconds: 5));
      if (searchRes.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(searchRes.bodyBytes));
      final hits = decoded['hits'] as List<dynamic>? ?? const [];
      if (hits.isEmpty) return const [];

      Map<String, dynamic>? bestHit;
      int bestDiff = 999999;
      for (final h in hits.take(6)) {
        if (h is! Map<String, dynamic>) continue;
        final isrc = h['isrc']?.toString() ?? '';
        if (isrc.isEmpty) continue;
        final hTitle = h['title']?.toString() ?? '';
        if (!_titlesLooselyMatch(title, hTitle)) continue;
        final dur = ((h['duration'] as num?)?.toDouble() ?? 0).round();
        final diff =
            totalDurationSec > 0 && dur > 0 ? (dur - totalDurationSec).abs() : 0;
        if (diff < bestDiff) {
          bestDiff = diff;
          bestHit = h;
        }
      }
      bestHit ??= hits.first as Map<String, dynamic>?;
      final isrc = bestHit?['isrc']?.toString() ?? '';
      if (isrc.isEmpty) return const [];
      final hitDur = ((bestHit?['duration'] as num?)?.toDouble() ?? 0).round();

      final lrcRes = await _http
          .get(
            Uri.parse('https://lrc.red/s/$isrc.lrc'),
            headers: const {'User-Agent': 'Zunify/1.7'},
          )
          .timeout(const Duration(seconds: 5));
      if (lrcRes.statusCode != 200) return const [];
      final lrcText = utf8.decode(lrcRes.bodyBytes);
      if (lrcText.trim().isEmpty) return const [];

      final lines = _parseLrcFormat(lrcText);
      if (lines.length < 3) return const [];
      final hasWordSync = lines.any((l) => l.words.isNotEmpty);
      final sample = lines.map((e) => e.originalText).join(' ');

      return [
        _ScoredLyricsCandidate(
          lyrics: SyncedLyrics(
            videoId: videoId,
            isSynced: true,
            isOriginalIndonesian: detectIsIndonesian(sample),
            lines: lines,
            sourceName: hasWordSync ? 'LrcRed Word-Sync' : 'LrcRed Synced',
          ),
          score: _scoreLyricsCandidate(
            lines: lines,
            isSynced: true,
            declaredDurationSec: hitDur,
            targetDurationSec: totalDurationSec,
            providerBonus: hasWordSync ? 20.0 : 8.5,
          ),
          declaredDurationSec: hitDur,
        ),
      ];
    } catch (_) {
      return const [];
    }
  }

  // ---------------------------------------------------------------------------
  // PROVIDER 1: SimpMusic Lyrics API (`https://api-lyrics.simpmusic.org/v1`)
  // ---------------------------------------------------------------------------
  Future<List<_ScoredLyricsCandidate>> _fetchCandidatesFromSimpMusic(
    String videoId,
    int totalDurationSec,
  ) async {
    final candidates = <_ScoredLyricsCandidate>[];
    try {
      final res = await _http
          .get(
            Uri.parse('$_simpMusicBase/$videoId'),
            headers: {'User-Agent': _simpMusicUa},
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode != 200) return candidates;

      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final dataList = decoded['data'] as List<dynamic>? ?? [];
      if (dataList.isEmpty) return candidates;

      for (final raw in dataList) {
        final item = raw as Map<String, dynamic>;
        final rawRich = item['richSyncLyrics']?.toString();
        final rawStd = item['syncedLyrics']?.toString();
        final rawPlain = item['plainLyric']?.toString();
        final itemDur =
            (item['durationSeconds'] as num?)?.toInt() ?? totalDurationSec;

        for (final rawSynced in [rawRich, rawStd]) {
          if (rawSynced == null || rawSynced.trim().isEmpty) continue;
          // Reject raw JSON blobs that aren't LRC format
          if (rawSynced.trimLeft().startsWith('[{')) continue;
          final lines = _parseLrcFormat(rawSynced);
          if (lines.length < 3) continue;

          final sample = lines.map((e) => e.originalText).join(' ');
          final lyr = SyncedLyrics(
            videoId: videoId,
            isSynced: true,
            isOriginalIndonesian: detectIsIndonesian(sample),
            lines: lines,
            sourceName: 'SimpMusic Synced',
          );

          final score = _scoreLyricsCandidate(
            lines: lines,
            isSynced: true,
            declaredDurationSec: itemDur,
            targetDurationSec: totalDurationSec,
            providerBonus: 6.0,
          );

          candidates.add(
            _ScoredLyricsCandidate(
              lyrics: lyr,
              score: score,
              declaredDurationSec: itemDur,
            ),
          );
        }

        if (candidates.isEmpty && rawPlain != null && rawPlain.trim().isNotEmpty) {
          final lines = _parsePlainLines(rawPlain, totalDurationSec);
          if (lines.isNotEmpty) {
            final sample = lines.map((e) => e.originalText).join(' ');
            final lyr = SyncedLyrics(
              videoId: videoId,
              isSynced: false,
              isOriginalIndonesian: detectIsIndonesian(sample),
              lines: lines,
              sourceName: 'SimpMusic Lyrics',
            );
            candidates.add(
              _ScoredLyricsCandidate(
                lyrics: lyr,
                score: _scoreLyricsCandidate(
                  lines: lines,
                  isSynced: false,
                  declaredDurationSec: itemDur,
                  targetDurationSec: totalDurationSec,
                  providerBonus: 2.0,
                ),
                declaredDurationSec: itemDur,
              ),
            );
          }
        }
      }
    } catch (_) {}
    return candidates;
  }

  Future<SyncedLyrics?> _trySimpMusicTranslation(SyncedLyrics rawLyrics) async {
    try {
      final res = await _http
          .get(
            Uri.parse('$_simpMusicBase/translated/${rawLyrics.videoId}/id'),
            headers: {'User-Agent': _simpMusicUa},
          )
          .timeout(const Duration(seconds: 4));

      if (res.statusCode != 200) return null;
      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final data = decoded['data'] as Map<String, dynamic>?;
      final transLrc = data?['translatedLyric']?.toString();
      if (transLrc == null || transLrc.trim().isEmpty) return null;

      final transLines = _parseLrcFormat(transLrc);
      if (transLines.isEmpty) return null;

      final merged = <LyricLine>[];
      for (int i = 0; i < rawLyrics.lines.length; i++) {
        final orig = rawLyrics.lines[i];
        if (orig.originalText.contains('•')) {
          merged.add(orig);
          continue;
        }
        String? matchText;
        for (final tl in transLines) {
          if ((tl.timestamp.inMilliseconds - orig.timestamp.inMilliseconds)
                  .abs() <=
              1200) {
            matchText = tl.originalText;
            break;
          }
        }
        if (matchText == null && i < transLines.length) {
          matchText = transLines[i].originalText;
        }
        merged.add(orig.copyWith(translatedIndoText: matchText));
      }

      return rawLyrics.copyWith(lines: merged);
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // PROVIDER 2A: LyricsPlus / Binimum Apple Music Word-Synced API (`lyricsplus.binimum.org`)
  // ---------------------------------------------------------------------------
  Future<List<_ScoredLyricsCandidate>> _fetchCandidateFromLyricsPlus(
    String videoId,
    String title,
    String artist,
    int totalDurationSec,
  ) async {
    try {
      final queryParams = <String, String>{
        'title': title,
        'artist': artist,
        if (totalDurationSec > 30) 'duration': '$totalDurationSec',
      };
      final uri = Uri.parse(_lyricsPlusUrl).replace(queryParameters: queryParams);
      final res = await _http.get(uri).timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return const [];

      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final rawLyricsList = decoded['lyrics'] as List<dynamic>?;
      if (rawLyricsList == null || rawLyricsList.isEmpty) return const [];

      final parsedLines = <LyricLine>[];
      final rawSingers = <String?>[];
      final partIndices = <int?>[];
      final bool isMultiSinger = _isKnownMultiSingerTrack(artist, title);

      for (final item in rawLyricsList) {
        final m = item as Map<String, dynamic>;
        final elem = m['element'] as Map<String, dynamic>?;
        final rawSinger = elem?['singer']?.toString().trim().toLowerCase() ?? '';

        // Skip non-main / background vocalists (pengisi suara tambahan, e.g. v2000 / isBackground)
        if (m['isBackground'] == true ||
            elem?['isBackground'] == true ||
            rawSinger == 'other' ||
            RegExp(r'^v[2-9]000$').hasMatch(rawSinger)) {
          continue;
        }

        final timeMs = (m['time'] as num?)?.toInt() ?? 0;
        final durMs = (m['duration'] as num?)?.toInt() ?? 3000;
        final rawText = (m['text'] ?? '').toString();

        final syllabus = m['syllabus'] as List<dynamic>? ?? const [];
        final mergedWords = <LyricWord>[];
        String accWord = '';
        int accStart = 0;
        int accEnd = 0;

        for (final syl in syllabus) {
          final sm = syl as Map<String, dynamic>;
          // Exclude background vocal syllables so only main singer vocals appear
          if (sm['isBackground'] == true) continue;
          final sText = (sm['text'] ?? '').toString();
          if (sText.isEmpty) continue;
          final sStart = (sm['time'] as num?)?.toInt() ?? timeMs;
          final sDur = (sm['duration'] as num?)?.toInt() ?? 240;
          final sEnd = sStart + (sDur > 40 ? sDur : 200);
          final hasPartFlag = sm.containsKey('isPartOfWord');
          final isPartOfWord = sm['isPartOfWord'] == true;

          if (sText.startsWith(' ') && accWord.isNotEmpty) {
            final cleanW = _cleanAndSanitizeLyricText(accWord);
            if (cleanW.isNotEmpty) {
              mergedWords.add(
                LyricWord(text: cleanW, startMs: accStart, endMs: accEnd),
              );
            }
            accWord = '';
          }

          if (accWord.isEmpty) {
            accStart = sStart;
          }
          accWord += sText;
          accEnd = sEnd;

          final shouldFlush = hasPartFlag
              ? (!isPartOfWord || sText.endsWith(' '))
              : sText.endsWith(' ');
          if (shouldFlush) {
            final cleanW = _cleanAndSanitizeLyricText(accWord);
            if (cleanW.isNotEmpty) {
              mergedWords.add(
                LyricWord(text: cleanW, startMs: accStart, endMs: accEnd),
              );
            }
            accWord = '';
          }
        }
        if (accWord.trim().isNotEmpty) {
          final cleanW = _cleanAndSanitizeLyricText(accWord);
          if (cleanW.isNotEmpty) {
            mergedWords.add(
              LyricWord(text: cleanW, startMs: accStart, endMs: accEnd),
            );
          }
        }

        // Prefer main-only joined syllabus text when available (strips trailing "(backing vocal)"!)
        final leadTextSource = mergedWords.isNotEmpty
            ? mergedWords.map((w) => w.text).join(' ')
            : _stripTrailingParentheticalBacking(rawText);
        final cleanedText = _cleanAndSanitizeLyricText(leadTextSource);
        if (cleanedText.isEmpty) continue;

        rawSingers.add(rawSinger.isNotEmpty ? rawSinger : null);
        partIndices.add((elem?['songPartIndex'] as num?)?.toInt());

        parsedLines.add(
          LyricLine(
            timestamp: Duration(milliseconds: timeMs),
            endTimeMs: timeMs + (durMs > 300 ? durMs : 2800),
            originalText: cleanedText,
            words: mergedWords,
            vocalAgent: null,
            hasExactWordTiming: mergedWords.length > 1,
          ),
        );
      }

      final assignedLines = _assignAlternatingVocalSides(
        parsedLines,
        rawAgents: rawSingers,
        sectionIndices: partIndices,
        isKnownMultiSinger: isMultiSinger,
      );

      final finalized = _finalizeWordTimingsAndInterludes(assignedLines);
      if (finalized.isEmpty) return const [];

      final estimatedDur = finalized.last.timestamp.inSeconds + 15;
      final sample = finalized.map((e) => e.originalText).join(' ');
      final lyr = SyncedLyrics(
        videoId: videoId,
        isSynced: true,
        isOriginalIndonesian: detectIsIndonesian(sample),
        lines: finalized,
        sourceName: 'Apple Music Synced',
      );

      final score = _scoreLyricsCandidate(
        lines: finalized,
        isSynced: true,
        declaredDurationSec: estimatedDur,
        targetDurationSec: totalDurationSec,
        providerBonus: 9.0,
      );

      return [
        _ScoredLyricsCandidate(
          lyrics: lyr,
          score: score,
          declaredDurationSec: estimatedDur,
        ),
      ];
    } catch (_) {
      return const [];
    }
  }

  // ---------------------------------------------------------------------------
  // PROVIDER 2B: BetterLyrics / Apple Music TTML (`lyrics-api.boidu.dev`)
  // ---------------------------------------------------------------------------
  Future<List<_ScoredLyricsCandidate>> _fetchCandidateFromBetterLyrics(
    String videoId,
    String title,
    String artist,
    int totalDurationSec,
  ) async {
    try {
      final uri = Uri.parse(_betterLyricsUrl).replace(
        queryParameters: {'s': title, 'a': artist},
      );
      final res = await _http.get(uri).timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return const [];

      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final ttml = decoded['ttml']?.toString() ?? '';
      if (ttml.isEmpty) return const [];

      final lines = _parseTtmlFormat(
        ttml,
        artistName: artist,
        songTitle: title,
      );
      if (lines.isEmpty) return const [];

      final estimatedDur = lines.last.timestamp.inSeconds + 16;
      final sample = lines.map((e) => e.originalText).join(' ');
      final lyr = SyncedLyrics(
        videoId: videoId,
        isSynced: true,
        isOriginalIndonesian: detectIsIndonesian(sample),
        lines: lines,
        sourceName: 'Apple Music Synced',
      );

      final score = _scoreLyricsCandidate(
        lines: lines,
        isSynced: true,
        declaredDurationSec: estimatedDur,
        targetDurationSec: totalDurationSec,
        providerBonus: 14.0,
      );

      return [
        _ScoredLyricsCandidate(
          lyrics: lyr,
          score: score,
          declaredDurationSec: estimatedDur,
        ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static final RegExp _knownMultiVocalGroupRegex = RegExp(
    r'\b(one direction|bts|blackpink|twice|newjeans|seventeen|exo|stray kids|enhypen|txt|tomorrow x together|aespa|ive|le sserafim|itzy|red velvet|nct|bigbang|2ne1|babymonster|illit|treasure|katseye|westlife|backstreet boys|little mix|fifth harmony|pentatonix|nsync|boyz ii men|linkin park|jkt48|gac|ran|hivi|project pop|maliq|tbi|the script|rascal flatts|clean bandit|the chainsmokers|silk sonic|daft punk)\b',
    caseSensitive: false,
  );

  bool _isKnownMultiSingerTrack(String artist, String title) {
    final combined = '$artist $title';
    if (_knownMultiVocalGroupRegex.hasMatch(combined)) return true;
    if (RegExp(r'\b(feat\.?|ft\.?|with|duet|vs\.?)\b', caseSensitive: false)
        .hasMatch(combined)) {
      return true;
    }
    if (artist.contains(',') ||
        artist.contains('&') ||
        RegExp(r'\s+x\s+', caseSensitive: false).hasMatch(artist)) {
      return true;
    }
    return false;
  }

  String _stripTrailingParentheticalBacking(String text) {
    // Strip trailing "(backing echo)" when main text precedes it cleanly
    final stripped = text
        .replaceAll(RegExp(r'\s*\([^)]{2,60}\)\s*$'), '')
        .trim();
    return stripped.length >= 3 ? stripped : text.trim();
  }

  /// Balanced HTML/XML stripper for Apple Music `<span ttm:role="x-bg">...</span>`
  /// that properly handles nested syllable `<span>` children without leaking text!
  String _stripNestedXBgSpans(String html) {
    final openBgRe = RegExp(
      r'<span\b[^>]*ttm:role="x-bg"[^>]*>',
      caseSensitive: false,
    );
    final anySpanRe = RegExp(r'<span\b[^>]*>|</span>', caseSensitive: false);

    String current = html;
    while (true) {
      final startMatch = openBgRe.firstMatch(current);
      if (startMatch == null) break;

      int depth = 1;
      int cutEnd = current.length;
      for (final m in anySpanRe.allMatches(current, startMatch.end)) {
        final token = m.group(0)!.toLowerCase();
        if (token.startsWith('</span')) {
          depth--;
          if (depth == 0) {
            cutEnd = m.end;
            break;
          }
        } else {
          depth++;
        }
      }
      current = '${current.substring(0, startMatch.start)} ${current.substring(cutEnd)}';
    }
    return current;
  }

  /// Dynamically maps ANY number of singers (`v1`, `v2`, `v3`, `v4`, `v5`...) so
  /// EVERY singer handoff alternates cleanly left (`v1`) <-> right (`v2`), while
  /// group choruses (`group`) stay centered.
  /// Also handles multi-singer group/duet tracks (e.g. One Direction - "18") whose
  /// TTML/LyricsPlus lacks explicit `ttm:agent` tags by alternating on section/div
  /// handoffs and overlapping vocal lines!
  List<LyricLine> _assignAlternatingVocalSides(
    List<LyricLine> lines, {
    required List<String?> rawAgents,
    required List<int?> sectionIndices,
    required bool isKnownMultiSinger,
    Set<String> groupAgentIds = const {},
  }) {
    if (lines.isEmpty) return lines;

    bool isGroupAgent(String? raw) {
      if (raw == null || raw.isEmpty) return false;
      final lower = raw.toLowerCase();
      return groupAgentIds.contains(raw) ||
          lower == 'v1000' ||
          lower.contains('group') ||
          lower.contains('all');
    }

    final distinctPersons = <String>{};
    for (final a in rawAgents) {
      if (a != null && a.isNotEmpty && !isGroupAgent(a)) {
        distinctPersons.add(a);
      }
    }

    // Case A: Explicit multi-singer tags (2, 3, 4, 5+ singers like Night Changes!)
    if (distinctPersons.length >= 2) {
      String? lastPerson;
      String currentSide = 'v1';
      final out = <LyricLine>[];
      for (int i = 0; i < lines.length; i++) {
        final raw = i < rawAgents.length ? rawAgents[i] : null;
        String? mapped;
        if (isGroupAgent(raw)) {
          mapped = 'group';
        } else if (raw != null && raw.isNotEmpty) {
          if (lastPerson == null) {
            currentSide = 'v1';
            lastPerson = raw;
          } else if (raw != lastPerson) {
            currentSide = currentSide == 'v1' ? 'v2' : 'v1';
            lastPerson = raw;
          }
          mapped = currentSide;
        }
        out.add(lines[i].copyWith(vocalAgent: mapped));
      }
      return out;
    }

    // Case B: Known multi-singer group or duet (e.g. One Direction - "18")
    // whose provider omitted `ttm:agent` -> alternate sides across song sections
    // (`<div>` / `songPartIndex`) and overlapping call-and-response vocal lines!
    if (isKnownMultiSinger && distinctPersons.isEmpty) {
      final distinctSections = sectionIndices.whereType<int>().toSet();
      if (distinctSections.length >= 2) {
        int? lastSection;
        String currentSide = 'v1';
        int prevEndMs = -1;
        final out = <LyricLine>[];

        for (int i = 0; i < lines.length; i++) {
          final line = lines[i];
          final sec = i < sectionIndices.length ? sectionIndices[i] : null;
          final startMs = line.timestamp.inMilliseconds;
          final overlapsPrev = prevEndMs > 0 && startMs < (prevEndMs - 250);

          if (lastSection == null) {
            currentSide = 'v1';
            lastSection = sec;
          } else if ((sec != null && sec != lastSection) || overlapsPrev) {
            currentSide = currentSide == 'v1' ? 'v2' : 'v1';
            if (sec != null) lastSection = sec;
          }
          prevEndMs = line.endTimeMs ?? (startMs + 2500);
          out.add(line.copyWith(vocalAgent: currentSide));
        }
        return out;
      }
    }

    // Single main singer: keep clean without fake duet splitting
    return lines;
  }

  List<LyricLine> _parseTtmlFormat(
    String ttml, {
    String artistName = '',
    String songTitle = '',
  }) {
    final lines = <LyricLine>[];
    final rawAgents = <String?>[];
    final sectionIndices = <int?>[];

    // 1. Parse <ttm:agent type="person|group|other" xml:id="..."/> declarations
    //    - type="person" -> Main singers (v1, v2, v3, v4, v5...)
    //    - type="group"  -> Group chorus (v1000)
    //    - type="other"  -> Non-main voice / choir / voiceover (v2000...) -> EXCLUDED!
    final groupAgentIds = <String>{};
    final otherAgentIds = <String>{};
    final personAgentOrder = <String>[];
    final agentRegExp = RegExp(r'<ttm:agent([^>]*)/?>', caseSensitive: false);
    final typeAttr = RegExp(r'type="([^"]+)"', caseSensitive: false);
    final idAttr = RegExp(r'xml:id="([^"]+)"', caseSensitive: false);
    for (final am in agentRegExp.allMatches(ttml)) {
      final attrs = am.group(1) ?? '';
      final id = idAttr.firstMatch(attrs)?.group(1)?.trim();
      final type = typeAttr.firstMatch(attrs)?.group(1)?.trim().toLowerCase();
      if (id == null || id.isEmpty) continue;
      if (type == 'other' || RegExp(r'^v[2-9]000$').hasMatch(id.toLowerCase())) {
        otherAgentIds.add(id);
      } else if (type == 'group' || id.toLowerCase() == 'v1000') {
        groupAgentIds.add(id);
      } else if (!personAgentOrder.contains(id)) {
        personAgentOrder.add(id);
      }
    }

    final pRegExp = RegExp(r'<p([^>]*)>(.*?)</p>', dotAll: true);
    final divOpenRegExp = RegExp(r'<div\b[^>]*>', caseSensitive: false);
    final spanRegExp = RegExp(r'<span([^>]*)>(.*?)</span>', dotAll: true);
    final beginAttr = RegExp(r'begin="([^"]+)"');
    final endAttr = RegExp(r'end="([^"]+)"');
    final pAgentAttr = RegExp(r'ttm:agent="([^"]+)"', caseSensitive: false);

    // Pre-compute byte offsets of <div> section boundaries for section-aware multi-singer fallback
    final divStarts = divOpenRegExp.allMatches(ttml).map((m) => m.start).toList();
    int sectionForOffset(int offset) {
      int sec = 0;
      for (int i = 0; i < divStarts.length; i++) {
        if (divStarts[i] <= offset) {
          sec = i;
        } else {
          break;
        }
      }
      return sec;
    }

    final cjkRegExp = RegExp(r'[\u3040-\u30FF\u4E00-\u9FFF]');

    List<LyricWord> extractSpanWords(String htmlChunk) {
      final words = <LyricWord>[];
      String accText = '';
      int accStart = 0;
      int accEnd = 0;
      String pendingPrefix = '';
      int prevEnd = -1;

      void flushAcc() {
        final cleaned = accText.trim();
        if (cleaned.isNotEmpty) {
          words.add(
            LyricWord(
              text: cleaned,
              startMs: accStart,
              endMs: accEnd > accStart ? accEnd : accStart + 180,
            ),
          );
        }
        accText = '';
      }

      for (final sm in spanRegExp.allMatches(htmlChunk)) {
        final sAttrs = sm.group(1) ?? '';
        final rawWordHtml = sm.group(2) ?? '';
        final sb = beginAttr.firstMatch(sAttrs);
        final se = endAttr.firstMatch(sAttrs);

        if (prevEnd >= 0) {
          final betweenRaw = htmlChunk.substring(prevEnd, sm.start);
          final betweenText = _decodeXmlEntities(
            betweenRaw.replaceAll(RegExp(r'<[^>]+>'), ''),
          );
          if (betweenText.isNotEmpty) {
            final startsWs = RegExp(r'^\s').hasMatch(betweenText);
            final endsWs = RegExp(r'\s$').hasMatch(betweenText);
            final mid = betweenText.trim();
            if (mid.isEmpty) {
              flushAcc();
            } else if (!startsWs && endsWs) {
              if (accText.isNotEmpty) {
                accText += mid;
                flushAcc();
              } else {
                pendingPrefix += mid;
              }
            } else if (startsWs && !endsWs) {
              flushAcc();
              pendingPrefix += mid;
            } else if (startsWs && endsWs) {
              flushAcc();
              pendingPrefix = '$mid ';
            } else {
              if (accText.isNotEmpty) {
                accText += mid;
              } else {
                pendingPrefix += mid;
              }
            }
          }
        }

        final decodedSpan = _decodeXmlEntities(
          rawWordHtml.replaceAll(RegExp(r'<[^>]+>'), ''),
        );
        final leadingWs = RegExp(r'^\s').hasMatch(decodedSpan);
        final trailingWs = RegExp(r'\s$').hasMatch(decodedSpan);
        final trimmed = decodedSpan.trim();

        if (trimmed.isEmpty) {
          if (decodedSpan.isNotEmpty) flushAcc();
          prevEnd = sm.end;
          continue;
        }

        if (sb != null) {
          final ws = _parseTtmlTimestampMs(sb.group(1)!.trim());
          final we = se != null
              ? _parseTtmlTimestampMs(se.group(1)!.trim())
              : (ws + 260);
          final safeEnd = we > ws ? we : ws + 180;

          if (leadingWs && accText.isNotEmpty) {
            flushAcc();
          }

          if (accText.isEmpty) {
            accStart = ws;
            accText = pendingPrefix + trimmed;
            pendingPrefix = '';
          } else {
            accText += trimmed;
          }
          accEnd = safeEnd;

          final isCjkToken = cjkRegExp.hasMatch(trimmed);
          if (trailingWs || (isCjkToken && accText.length >= 2)) {
            flushAcc();
          }
        } else {
          if (leadingWs) flushAcc();
          if (accText.isNotEmpty) {
            accText += trimmed;
          } else {
            pendingPrefix += trimmed;
          }
          if (trailingWs) flushAcc();
        }

        prevEnd = sm.end;
      }

      if (prevEnd >= 0 && prevEnd < htmlChunk.length) {
        final tailText = _decodeXmlEntities(
          htmlChunk.substring(prevEnd).replaceAll(RegExp(r'<[^>]+>'), ''),
        );
        final tailTrim = tailText.trim();
        if (tailTrim.isNotEmpty && !RegExp(r'^\s').hasMatch(tailText)) {
          if (accText.isNotEmpty) {
            accText += tailTrim;
          } else if (words.isNotEmpty) {
            final last = words.removeLast();
            words.add(
              LyricWord(
                text: '${last.text}$tailTrim',
                startMs: last.startMs,
                endMs: last.endMs,
              ),
            );
          }
        }
      }

      flushAcc();
      return words;
    }

    for (final m in pRegExp.allMatches(ttml)) {
      final pAttrs = m.group(1) ?? '';
      final rawInnerHtml = m.group(2) ?? '';
      final beginMatch = beginAttr.firstMatch(pAttrs);
      if (beginMatch == null) continue;

      final rawAgent = pAgentAttr.firstMatch(pAttrs)?.group(1)?.trim();

      // Skip non-main voices / outro choirs / voiceovers (type="other", e.g. v2000
      // in "Sedia Aku Sebelum Hujan") whenever main singer lines exist!
      if (personAgentOrder.isNotEmpty &&
          rawAgent != null &&
          (otherAgentIds.contains(rawAgent) ||
              RegExp(r'^v[2-9]000$').hasMatch(rawAgent.toLowerCase()))) {
        continue;
      }

      final pStartMs = _parseTtmlTimestampMs(beginMatch.group(1)!.trim());
      final endMatch = endAttr.firstMatch(pAttrs);
      final pEndMs = endMatch != null
          ? _parseTtmlTimestampMs(endMatch.group(1)!.trim())
          : null;

      // Completely strip nested <span ttm:role="x-bg">...</span> background vocals
      // so ONLY the main singer's vocals are shown cleanly without leaked fragments!
      final leadHtml = _stripNestedXBgSpans(rawInnerHtml);

      final parsedWords = extractSpanWords(leadHtml);
      final rawLeadText = parsedWords.isNotEmpty
          ? parsedWords.map((w) => w.text).join(' ')
          : _decodeXmlEntities(
              leadHtml.replaceAll(RegExp(r'<[^>]+>'), ' '),
            ).replaceAll(RegExp(r'\s+'), ' ').trim();

      final cleanText = _cleanAndSanitizeLyricText(
        rawLeadText,
        timestampMs: pStartMs,
      );
      if (cleanText.isEmpty) continue;

      final leadEndMs = parsedWords.isNotEmpty
          ? parsedWords.last.endMs
          : pEndMs;

      rawAgents.add(rawAgent);
      sectionIndices.add(divStarts.isNotEmpty ? sectionForOffset(m.start) : null);

      lines.add(
        LyricLine(
          timestamp: Duration(milliseconds: pStartMs),
          endTimeMs: leadEndMs,
          originalText: cleanText,
          words: parsedWords,
          vocalAgent: null,
          backgroundText: null,
          backgroundWords: const [],
          hasExactWordTiming: parsedWords.length > 1 || pEndMs != null,
        ),
      );
    }

    final assigned = _assignAlternatingVocalSides(
      lines,
      rawAgents: rawAgents,
      sectionIndices: sectionIndices,
      isKnownMultiSinger: _isKnownMultiSingerTrack(artistName, songTitle),
      groupAgentIds: groupAgentIds,
    );
    return _finalizeWordTimingsAndInterludes(assigned);
  }

  int _parseTtmlTimestampMs(String raw) {
    final s = raw.replaceAll('s', '').trim();
    if (s.contains(':')) {
      final parts = s.split(':');
      if (parts.length == 2) {
        final mins = int.tryParse(parts[0]) ?? 0;
        final secs = double.tryParse(parts[1]) ?? 0.0;
        return ((mins * 60 + secs) * 1000).round();
      } else if (parts.length == 3) {
        final hrs = int.tryParse(parts[0]) ?? 0;
        final mins = int.tryParse(parts[1]) ?? 0;
        final secs = double.tryParse(parts[2]) ?? 0.0;
        return (((hrs * 3600) + (mins * 60) + secs) * 1000).round();
      }
    }
    final secs = double.tryParse(s) ?? 0.0;
    return (secs * 1000).round();
  }

  String _decodeXmlEntities(String input) {
    // 1. Decode named HTML/XML entities
    String out = input
        .replaceAll('&apos;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&rsquo;', "'")
        .replaceAll('&lsquo;', "'")
        .replaceAll('&ldquo;', '"')
        .replaceAll('&rdquo;', '"')
        .replaceAll('&mdash;', '—')
        .replaceAll('&ndash;', '–')
        .replaceAll('&hellip;', '...');

    // 2. Decode ALL hex numeric entities like &#x27; (fixes Darkside "We&#x27;re", "Don&#x27;t")
    out = out.replaceAllMapped(
      RegExp(r'&#x([0-9a-fA-F]+);', caseSensitive: false),
      (m) {
        final code = int.tryParse(m.group(1)!, radix: 16);
        if (code == null || code <= 0 || code > 0x10FFFF) return '';
        return String.fromCharCode(code);
      },
    );

    // 3. Decode ALL decimal numeric entities like &#39;, &#8217;
    out = out.replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (m) {
        final code = int.tryParse(m.group(1)!);
        if (code == null || code <= 0 || code > 0x10FFFF) return '';
        return String.fromCharCode(code);
      },
    );

    return out;
  }

  // ---------------------------------------------------------------------------
  // PROVIDER 3: LRCLIB (`https://lrclib.net/api/search`)
  // Evaluates ALL matching tracks in LRCLIB so spoken-intro versions (e.g. 308s)
  // and studio versions (e.g. 272s) each get their exact matching LRC!
  // ---------------------------------------------------------------------------
  Future<List<_ScoredLyricsCandidate>> _fetchCandidatesFromLrclib(
    ZunifySong song, {
    required String cleanTitle,
    required String cleanArtist,
  }) async {
    final candidates = <_ScoredLyricsCandidate>[];
    try {
      final queries = <Map<String, String>>[
        {
          'track_name': cleanTitle.isNotEmpty ? cleanTitle : song.title,
          'artist_name': cleanArtist.isNotEmpty ? cleanArtist : song.artist,
        },
        {'q': '$cleanArtist $cleanTitle'.trim()},
        if (cleanTitle.length >= 3)
          {'q': cleanTitle},
      ];

      // Fire all LRCLIB query variants in parallel (cuts worst-case latency from 15s -> 4.5s!)
      final batches = await Future.wait(
        queries.map((q) async {
          try {
            final uri =
                Uri.parse('$_lrclibBase/search').replace(queryParameters: q);
            final res = await _http
                .get(uri, headers: const {'User-Agent': 'Zunify/3.0.0'})
                .timeout(const Duration(seconds: 5));
            if (res.statusCode == 200) {
              final decoded = jsonDecode(utf8.decode(res.bodyBytes));
              if (decoded is List) return decoded;
            }
          } catch (_) {}
          return const <dynamic>[];
        }),
      );

      final items = <Map<String, dynamic>>[];
      final seenLrcIds = <String>{};
      for (final batch in batches) {
        for (final raw in batch) {
          if (raw is! Map<String, dynamic>) continue;
          final idKey = (raw['id'] ?? '${raw['trackName']}|${raw['artistName']}|${raw['duration']}').toString();
          if (seenLrcIds.add(idKey)) {
            items.add(raw);
          }
        }
      }

      if (items.isEmpty) return candidates;

      final targetTitle = cleanTitle.isNotEmpty ? cleanTitle : song.title;

      for (final map in items.take(20)) {
        final trackName = map['trackName']?.toString() ?? '';
        // Smart normalized title match (handles punctuation, apostrophes, accents)
        if (!_titlesLooselyMatch(targetTitle, trackName)) {
          continue;
        }

        final rawSynced = map['syncedLyrics'] as String?;
        final rawPlain = map['plainLyrics'] as String?;
        final itemDur =
            (map['duration'] as num?)?.round() ?? song.durationSeconds;

        List<LyricLine> parsedLines = [];
        bool isSynced = false;

        if (rawSynced != null && rawSynced.trim().isNotEmpty) {
          parsedLines = _parseLrcFormat(rawSynced);
          isSynced = parsedLines.isNotEmpty;
        }
        if (parsedLines.isEmpty &&
            rawPlain != null &&
            rawPlain.trim().isNotEmpty) {
          parsedLines = _parsePlainLines(rawPlain, song.durationSeconds);
          isSynced = false;
        }
        if (parsedLines.isEmpty) continue;

        // Verify that timestamps are actually progressing (rejects broken LRCs where all lines have the same timestamp)
        if (isSynced && parsedLines.length >= 5) {
          final spanSec = parsedLines.last.timestamp.inSeconds -
              parsedLines.first.timestamp.inSeconds;
          if (spanSec < 25) continue;
        }

        final sample = parsedLines.map((e) => e.originalText).join(' ');
        final lyr = SyncedLyrics(
          videoId: song.videoId,
          isSynced: isSynced,
          isOriginalIndonesian: detectIsIndonesian(sample),
          lines: parsedLines,
          sourceName: isSynced ? 'LRCLIB Synced' : 'LRCLIB Plain',
        );

        final score = _scoreLyricsCandidate(
          lines: parsedLines,
          isSynced: isSynced,
          declaredDurationSec: itemDur,
          targetDurationSec: song.durationSeconds,
          providerBonus: 5.0,
        );

        candidates.add(
          _ScoredLyricsCandidate(
            lyrics: lyr,
            score: score,
            declaredDurationSec: itemDur,
          ),
        );
      }
    } catch (_) {}
    return candidates;
  }

  // ---------------------------------------------------------------------------
  // PROVIDER 4: YouTube Music Built-In Lyrics (`MPLYt_...` via `/next` & `/browse`)
  // ---------------------------------------------------------------------------
  Future<SyncedLyrics?> _fetchFromYouTubeMusicMplyt(ZunifySong song) async {
    try {
      final contextPayload = {
        'client': {
          'clientName': 'WEB_REMIX',
          'clientVersion': '1.20250901.01.00',
          'hl': 'id',
          'gl': 'ID',
        },
      };

      final nextRes = await _http
          .post(
            Uri.parse(_ytmNextUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
              'Origin': 'https://music.youtube.com',
            },
            body: jsonEncode({
              'videoId': song.videoId,
              'context': contextPayload,
            }),
          )
          .timeout(const Duration(seconds: 6));

      if (nextRes.statusCode != 200) return null;
      final nextData =
          jsonDecode(utf8.decode(nextRes.bodyBytes)) as Map<String, dynamic>;
      final tabs = nextData['contents']
              ?['singleColumnMusicWatchNextResultsRenderer']?['tabbedRenderer']
              ?['watchNextTabbedResultsRenderer']?['tabs']
          as List<dynamic>?;
      if (tabs == null) return null;

      String? lyricsBrowseId;
      for (final t in tabs) {
        final bid = (t as Map<String, dynamic>)['tabRenderer']?['endpoint']
                ?['browseEndpoint']?['browseId']
            ?.toString();
        if (bid != null && bid.startsWith('MPLYt')) {
          lyricsBrowseId = bid;
          break;
        }
      }
      if (lyricsBrowseId == null) return null;

      final browseRes = await _http
          .post(
            Uri.parse(_ytmBrowseUrl),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
              'Origin': 'https://music.youtube.com',
            },
            body: jsonEncode({
              'browseId': lyricsBrowseId,
              'context': contextPayload,
            }),
          )
          .timeout(const Duration(seconds: 6));

      if (browseRes.statusCode != 200) return null;
      final browseData =
          jsonDecode(utf8.decode(browseRes.bodyBytes)) as Map<String, dynamic>;
      String plainText = '';
      final contents = browseData['contents']?['sectionListRenderer']
          ?['contents'] as List<dynamic>?;
      if (contents != null && contents.isNotEmpty) {
        for (final item in contents) {
          if (item is! Map<String, dynamic>) continue;
          final runs = item['musicDescriptionShelfRenderer']?['description']
              ?['runs'] as List<dynamic>?;
          if (runs != null && runs.isNotEmpty) {
            plainText = runs
                .map((r) => (r as Map<String, dynamic>)['text']?.toString() ?? '')
                .join();
            if (plainText.trim().isNotEmpty) break;
          }
        }
      }
      if (plainText.trim().isEmpty) return null;

      final lines = _parsePlainLines(plainText, song.durationSeconds);
      if (lines.isEmpty) return null;

      final sample = lines.map((e) => e.originalText).join(' ');
      return SyncedLyrics(
        videoId: song.videoId,
        isSynced: false,
        isOriginalIndonesian: detectIsIndonesian(sample),
        lines: lines,
        sourceName: 'YouTube Music',
      );
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // PROVIDER 5: NetEase Cloud Music Synced LRC (from Mochy Music, great for Asia/Global)
  // ---------------------------------------------------------------------------
  Future<List<_ScoredLyricsCandidate>> _fetchCandidatesFromNetEase(
    String videoId,
    String title,
    String artist,
    int totalDurationSec,
  ) async {
    try {
      final query = '$artist $title'.trim();
      if (query.isEmpty) return const [];
      final searchUri = Uri.parse('https://music.163.com/api/search/get')
          .replace(
        queryParameters: {'s': query, 'type': '1', 'limit': '4'},
      );
      final searchRes = await _http
          .get(
            searchUri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/126.0',
              'Referer': 'https://music.163.com/',
            },
          )
          .timeout(const Duration(seconds: 4));
      if (searchRes.statusCode != 200) return const [];

      final searchJson = jsonDecode(utf8.decode(searchRes.bodyBytes));
      final songs =
          searchJson['result']?['songs'] as List<dynamic>? ?? const [];
      if (songs.isEmpty) return const [];

      Map<String, dynamic>? picked;
      int bestDurDiff = 999999;

      for (final raw in songs) {
        if (raw is! Map<String, dynamic>) continue;
        final name = raw['name']?.toString() ?? '';
        if (!_titlesLooselyMatch(title, name)) {
          continue;
        }
        final durSec = (((raw['duration'] as num?)?.toInt() ?? 0) / 1000).round();
        final diff = totalDurationSec > 25 && durSec > 25
            ? (durSec - totalDurationSec).abs()
            : 0;
        if (totalDurationSec > 25 && durSec > 25 && diff > 14) continue;
        if (diff < bestDurDiff) {
          bestDurDiff = diff;
          picked = raw;
        }
      }
      if (picked == null) return const [];

      final songId = picked['id']?.toString() ?? '';
      if (songId.isEmpty) return const [];
      final durSec =
          (((picked['duration'] as num?)?.toInt() ?? 0) / 1000).round();

      final lrcUri = Uri.parse(
        'https://music.163.com/api/song/lyric?id=$songId&lv=1&kv=1&tv=-1',
      );
      final lrcRes = await _http
          .get(
            lrcUri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/126.0',
              'Referer': 'https://music.163.com/',
            },
          )
          .timeout(const Duration(seconds: 4));
      if (lrcRes.statusCode != 200) return const [];

      final lrcJson = jsonDecode(utf8.decode(lrcRes.bodyBytes));
      final rawLrc = lrcJson['lrc']?['lyric']?.toString() ?? '';
      if (rawLrc.trim().isEmpty) return const [];

      final parsed = _parseLrcFormat(rawLrc);
      if (parsed.length < 3) return const [];

      final sample = parsed.map((e) => e.originalText).join(' ');
      final lyr = SyncedLyrics(
        videoId: videoId,
        isSynced: true,
        isOriginalIndonesian: detectIsIndonesian(sample),
        lines: parsed,
        sourceName: 'NetEase Synced',
      );

      final score = _scoreLyricsCandidate(
        lines: parsed,
        isSynced: true,
        declaredDurationSec: durSec > 0 ? durSec : totalDurationSec,
        targetDurationSec: totalDurationSec,
        providerBonus: 4.0,
      );

      return [
        _ScoredLyricsCandidate(
          lyrics: lyr,
          score: score,
          declaredDurationSec: durSec > 0 ? durSec : totalDurationSec,
        ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Smart Bahasa Indonesia Detector (immune to JP/KR/CN & English false positives)
  bool detectIsIndonesian(String text) {
    // Non-Latin scripts (Japanese, Korean, Chinese, Cyrillic, Arabic, Thai) are never Indonesian
    final nonLatinCount = RegExp(
      r'[\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF\u0400-\u04FF\u0600-\u06FF\u0E00-\u0E7F]',
    ).allMatches(text).length;
    if (nonLatinCount >= 6) return false;

    final words = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 2)
        .toList();

    if (words.length < 6) return false;

    int indoHits = 0;
    for (final w in words) {
      if (_indonesianMarkers.contains(w) ||
          (w.length >= 7 && (w.endsWith('kan') || w.endsWith('nya')))) {
        indoHits++;
      }
    }

    if (indoHits < 3) return false;
    final ratio = indoHits / words.length;
    return ratio >= 0.16;
  }

  int _parseLrcTimeTokenMs(String minsStr, String secsStr, String? fracStr) {
    final mins = int.tryParse(minsStr) ?? 0;
    final secs = int.tryParse(secsStr) ?? 0;
    final msRaw = fracStr ?? '0';
    int millis = int.tryParse(msRaw) ?? 0;
    if (msRaw.length == 1) {
      millis *= 100;
    } else if (msRaw.length == 2) {
      millis *= 10;
    }
    return (mins * 60 + secs) * 1000 + millis;
  }

  /// Strips random/garbage text from lyrics: hex/dec HTML entities (`&#x27;`),
  /// NetEase/QQMusic production credits (`MER Publishing / Sony / ATV`, `Executive Producer：`),
  /// closed-caption noise (`[Music]`, `[Applause]`), uploader credits/URLs, and singer labels.
  /// Returns empty string if the line is pure metadata/noise.
  String _cleanAndSanitizeLyricText(String input, {int? timestampMs}) {
    String s = _decodeXmlEntities(input)
        .replaceAll('\uFFFD', '')
        .replaceAll(RegExp(r'<\d{1,2}:\d{2}(?:[\.:]\d{1,3})?>'), ' ')
        .replaceAll(RegExp(r'\[\d{1,2}:\d{2}(?:[\.:]\d{1,3})?\]'), ' ')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(
          RegExp(
            r'^(?:v\d+|male|female|boy|girl|all|duet|both|penyanyi\s*\d*)\s*:\s*',
            caseSensitive: false,
          ),
          '',
        );

    // Strip bracketed/parenthesized closed-caption & stage directions
    s = s.replaceAll(
      RegExp(
        r'[\[\(\{]\s*(?:music|musik|applause|tepuk\s*tangan|laughter|tertawa|cheering|sorak|instrumental|instrumen|intro|outro|interlude|solo|guitar\s*solo|piano\s*solo|rapping|singing|speaking|chorus|reff|verse\s*\d*|bridge|hook|pre-?chorus|post-?chorus|beat\s*drop|fade\s*out|bgm|sfx|\?+)\s*[\]\)\}]',
        caseSensitive: false,
      ),
      ' ',
    );

    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (s.isEmpty) return '';

    final lower = s.toLowerCase();

    // 1. Drop LRC uploader credits, URLs, & watermarks
    if (RegExp(
      r'(?:^lrc\s*by|synced\s*by|created\s*by|transcribed\s*by|subtitles?\s*by|lirik\s*oleh|disinkronkan\s*oleh|editor\s*:|www\.|https?://|\.com\b|\.net\b|\.org\b|megalobiz|rentanadviser|kazelyrics|musixmatch|lrclib|@\w{3,})',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return '';
    }

    // 2. Drop NetEase / QQMusic / SimpMusic studio & publisher credit lines
    //    (e.g. "Background Vocals by：Tommy LaVerdi", "MER Publishing / Sony / ATV",
    //     "Executive Producer：", "Mastering Engineer：", "Repertoire Owner：", "词：", "曲：")
    if (RegExp(
      r'(?:(?:executive\s+)?producer|mastering(?:\s+engineer)?|mixing(?:\s+engineer)?|mixed\s+by|recorded\s+(?:at|by)|vocals?\s+(?:produced|by)|background\s+vocals?\s+by|written\s+by|composed\s+by|arranged\s+by|lyrics?\s+by|repertoire\s+owner|copyright\s+control|music\s+publishing|sony\s*/\s*atv|warner\s+chappell|stellar\s+songs|chrysalis|bmg\s+|cosmos\s+mastering|basecamp\s+studios|mer\s+studio|mer\s+recordings|all\s+rights\s+reserved)\b',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return '';
    }
    if (RegExp(r'^(?:作?词|作?曲|编曲|制作人?|混音|母带|录音|出品|监制|发行|和声|演唱|企划|统筹)\s*[:：]').hasMatch(s)) {
      return '';
    }
    if (s.contains('：') &&
        RegExp(
          r'(?:by|producer|engineer|owner|studio|vocal|mix|master|write|compos|arrang|guitar|bass|drum|piano|synth)',
          caseSensitive: false,
        ).hasMatch(lower)) {
      return '';
    }

    // 3. Drop early intro (first 16s) credit dumps listing multiple songwriters/artists with slashes
    //    or "SongTitle - Artist" header lines (like Darkside [00:00.00] Darkside - Alan Walker / Au / Ra)
    if (timestampMs != null && timestampMs < 16000) {
      final slashCount = '/'.allMatches(s).length;
      if (slashCount >= 2) return '';
      if (timestampMs <= 1500 &&
          RegExp(r'\s[-–—]\s').hasMatch(s) &&
          s.length < 95) {
        return '';
      }
      if (RegExp(r'\bin\s+(?:stockholm|oslo|london|los\s+angeles|new\s+york|tokyo|seoul|jakarta)\b', caseSensitive: false)
          .hasMatch(lower)) {
        return '';
      }
    }

    // 4. Drop lines that consist only of punctuation/symbols/musical notes or stray digits
    final alpha = s.replaceAll(
      RegExp(r'[^a-zA-Z\u00C0-\u024F\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF]'),
      '',
    );
    if (alpha.isEmpty) return '';

    return s;
  }

  /// Extracts speaker side ('v1' | 'v2' | 'group') from LRC prefix tags before stripping.
  String? _extractLrcVocalAgent(String rawBody) {
    final trimmed = rawBody.trimLeft();
    final m = RegExp(
      r'^(v\d+|male|female|boy|girl|all|duet|both|penyanyi\s*\d*)\s*:\s*',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (m == null) return null;
    final tag = m.group(1)!.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    if (tag == 'v1' || tag == 'male' || tag == 'boy' || tag == 'penyanyi1') {
      return 'v1';
    }
    if (tag == 'v2' || tag == 'female' || tag == 'girl' || tag == 'penyanyi2') {
      return 'v2';
    }
    if (tag == 'all' || tag == 'duet' || tag == 'both' || tag == 'v3' || tag == 'v4') {
      return 'group';
    }
    return null;
  }

  List<LyricLine> _parseLrcFormat(String lrcContent) {
    final rawParsed = <LyricLine>[];
    final regExp = RegExp(r'^\[(\d{1,2}):(\d{2})(?:[\.:](\d{1,3}))?\](.*)');
    final wordTagRegExp = RegExp(
      r'[<\[](\d{1,2}):(\d{2})(?:[\.:](\d{1,3}))?[>\]]([^<\[]*)',
    );
    final trailingParenBg = RegExp(r'^(.*\S)\s+\(([^()]{2,42})\)\s*$');

    for (final rawLine in lrcContent.split('\n')) {
      final match = regExp.firstMatch(rawLine.trim());
      if (match != null) {
        final lineStartMs = _parseLrcTimeTokenMs(
          match.group(1)!,
          match.group(2)!,
          match.group(3),
        );
        final rawBodyOriginal = match.group(4)!;
        final vocalAgent = _extractLrcVocalAgent(rawBodyOriginal);
        final rawBody = rawBodyOriginal.replaceFirst(
          RegExp(
            r'^\s*(?:v\d+|male|female|boy|girl|all|duet|both|penyanyi\s*\d*)\s*:\s*',
            caseSensitive: false,
          ),
          '',
        );

        // Extract inline RichSync word/syllable timestamps like <00:12.34>word
        // and merge consecutive syllables without whitespace into whole words!
        final parsedWords = <LyricWord>[];
        final wordMatches = wordTagRegExp.allMatches(rawBody).toList();
        int? trailingEndTagMs;
        if (wordMatches.isNotEmpty) {
          // If the last match is a trailing closing timestamp with empty text (like LrcRed `<00:15.48>`),
          // capture it as the exact end time of the previous word/line!
          final lastM = wordMatches.last;
          if ((lastM.group(4) ?? '').trim().isEmpty) {
            trailingEndTagMs = _parseLrcTimeTokenMs(
              lastM.group(1)!,
              lastM.group(2)!,
              lastM.group(3),
            );
          }

          String accText = '';
          int accStart = 0;
          int accEnd = 0;

          for (int i = 0; i < wordMatches.length; i++) {
            final wm = wordMatches[i];
            final wStart = _parseLrcTimeTokenMs(
              wm.group(1)!,
              wm.group(2)!,
              wm.group(3),
            );
            final rawSeg = wm.group(4) ?? '';
            if (rawSeg.isEmpty) continue;

            int wEnd = wStart + 260;
            if (i + 1 < wordMatches.length) {
              final nextStart = _parseLrcTimeTokenMs(
                wordMatches[i + 1].group(1)!,
                wordMatches[i + 1].group(2)!,
                wordMatches[i + 1].group(3),
              );
              if (nextStart > wStart) wEnd = nextStart;
            }

            if (rawSeg.startsWith(' ') && accText.isNotEmpty) {
              final cleanW = _decodeXmlEntities(accText).trim();
              if (cleanW.isNotEmpty) {
                parsedWords.add(
                  LyricWord(text: cleanW, startMs: accStart, endMs: accEnd),
                );
              }
              accText = '';
            }

            if (accText.isEmpty) {
              accStart = wStart;
            }
            accText += rawSeg;
            accEnd = wEnd;

            if (rawSeg.endsWith(' ')) {
              final cleanW = _decodeXmlEntities(accText).trim();
              if (cleanW.isNotEmpty) {
                parsedWords.add(
                  LyricWord(text: cleanW, startMs: accStart, endMs: accEnd),
                );
              }
              accText = '';
            }
          }
          if (accText.trim().isNotEmpty) {
            final cleanW = _decodeXmlEntities(accText).trim();
            if (cleanW.isNotEmpty) {
              parsedWords.add(
                LyricWord(text: cleanW, startMs: accStart, endMs: accEnd),
              );
            }
          }
        }

        final strippedBody = rawBody
            .replaceAll(RegExp(r'<\d{1,2}:\d{2}(?:[\.:]\d{1,3})?>'), '')
            .replaceAll(RegExp(r'\[\d{1,2}:\d{2}(?:[\.:]\d{1,3})?\]'), '');
        final cleanedFull = _cleanAndSanitizeLyricText(
          strippedBody,
          timestampMs: lineStartMs,
        );

        // If the raw line had non-empty junk that was stripped (e.g. NetEase credits),
        // skip it completely rather than treating it as an instrumental pause marker!
        if (cleanedFull.isEmpty) {
          if (strippedBody.trim().isEmpty) {
            rawParsed.add(
              LyricLine(
                timestamp: Duration(milliseconds: lineStartMs),
                originalText: '',
              ),
            );
          }
          continue;
        }

        // Strip trailing parenthesized background/backing vocal echoes so only
        // the primary singer's lead line is displayed.
        String leadText = cleanedFull;
        List<LyricWord> leadWords = parsedWords;

        final bgMatch = trailingParenBg.firstMatch(cleanedFull);
        if (bgMatch != null) {
          final mainCandidate = bgMatch.group(1)!.trim();
          final adlibCandidate = bgMatch.group(2)!.trim();
          if (mainCandidate.length >= 4 && adlibCandidate.length >= 2) {
            leadText = mainCandidate;
            if (parsedWords.isNotEmpty) {
              final parenIdx = parsedWords.indexWhere(
                (w) => w.text.startsWith('('),
              );
              if (parenIdx > 0) {
                leadWords = parsedWords.sublist(0, parenIdx);
              } else {
                leadWords = const [];
              }
            }
          }
        }

        final exactEnd = leadWords.isNotEmpty
            ? leadWords.last.endMs
            : trailingEndTagMs;

        rawParsed.add(
          LyricLine(
            timestamp: Duration(milliseconds: lineStartMs),
            endTimeMs: exactEnd,
            originalText: leadText,
            words: leadWords,
            vocalAgent: vocalAgent,
            backgroundText: null,
            backgroundWords: const [],
            hasExactWordTiming: leadWords.length > 1 || trailingEndTagMs != null,
          ),
        );
      }
    }

    // Filter out explicit empty LRC markers unless they mark a true musical interlude (>= 7s gap)
    final cleaned = <LyricLine>[];
    for (int i = 0; i < rawParsed.length; i++) {
      final cur = rawParsed[i];
      if (cur.originalText.isNotEmpty) {
        cleaned.add(cur);
      } else if (cleaned.isNotEmpty && i + 1 < rawParsed.length) {
        final next = rawParsed[i + 1];
        if (next.originalText.isEmpty) continue;
        final gapMs =
            next.timestamp.inMilliseconds - cur.timestamp.inMilliseconds;
        if (gapMs >= 7000 && !cleaned.last.originalText.contains('•')) {
          cleaned.add(
            LyricLine(
              timestamp: cur.timestamp,
              endTimeMs: next.timestamp.inMilliseconds,
              originalText: '♪ • • • ♪',
              hasExactWordTiming: true,
            ),
          );
        }
      }
    }

    return _finalizeWordTimingsAndInterludes(cleaned);
  }

  /// Finalizes vocal timings & inserts `♪ • • • ♪` ONLY on genuine instrumental breaks
  /// (never interrupting a line that is still being sung!).
  List<LyricLine> _finalizeWordTimingsAndInterludes(List<LyricLine> input) {
    if (input.isEmpty) return input;
    final out = <LyricLine>[];

    // 1. Intro dots ONLY when first actual lyric starts >= 4.5s into the track
    final firstStartMs = input.first.timestamp.inMilliseconds;
    if (firstStartMs >= 4500 && !input.first.originalText.contains('•')) {
      out.add(
        LyricLine(
          timestamp: Duration.zero,
          endTimeMs: firstStartMs,
          originalText: '♪ • • • ♪',
          hasExactWordTiming: true,
        ),
      );
    }

    for (int i = 0; i < input.length; i++) {
      final cur = input[i];
      if (cur.originalText.contains('•')) {
        final nextMs = i + 1 < input.length
            ? input[i + 1].timestamp.inMilliseconds
            : (cur.timestamp.inMilliseconds + 6000);
        out.add(cur.copyWith(endTimeMs: nextMs));
        continue;
      }

      final startMs = cur.timestamp.inMilliseconds;
      final nextLineStartMs = i + 1 < input.length
          ? input[i + 1].timestamp.inMilliseconds
          : (startMs + 5000);
      final availableSpanMs = (nextLineStartMs - startMs).clamp(600, 60000);

      List<LyricWord> words = cur.words;
      int lineEndMs = cur.endTimeMs ?? (startMs + availableSpanMs);

      if (words.isEmpty) {
        final rawTokens = cur.originalText
            .trim()
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .toList();

        if (rawTokens.isNotEmpty) {
          final weights = <int>[];
          int naturalTotalMs = 180;
          for (int wIdx = 0; wIdx < rawTokens.length; wIdx++) {
            final token = rawTokens[wIdx];
            final cleanLen = token
                .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
                .length
                .clamp(1, 14);
            int wMs = 175 + (cleanLen * 62);
            if (token.endsWith(',') ||
                token.endsWith('.') ||
                token.endsWith('!') ||
                token.endsWith('?')) {
              wMs += 200;
            }
            if (wIdx == rawTokens.length - 1) {
              wMs += 280;
            }
            weights.add(wMs);
            naturalTotalMs += wMs;
          }

          // Smoothly fit word fill to actual available span (without finishing way too early!)
          final maxSingSpan = (availableSpanMs - 100).clamp(500, 8800);
          final minLongSpan = maxSingSpan < 1800 ? maxSingSpan : 1800;
          final targetSpan = (availableSpanMs <= 8800)
              ? (availableSpanMs * 0.86).round().clamp(500, maxSingSpan)
              : naturalTotalMs.clamp(minLongSpan, maxSingSpan);
          final actualSingSpanMs = targetSpan > maxSingSpan
              ? maxSingSpan
              : targetSpan;
          lineEndMs = startMs + actualSingSpanMs;

          final totalWeight =
              weights.fold<int>(0, (a, b) => a + b).clamp(1, 999999);
          int cursorMs = startMs;
          final builtWords = <LyricWord>[];
          for (int wIdx = 0; wIdx < rawTokens.length; wIdx++) {
            final sliceMs =
                ((weights[wIdx] / totalWeight) * actualSingSpanMs).round();
            final minWordEnd =
                (cursorMs + 60) > lineEndMs ? lineEndMs : (cursorMs + 60);
            final wEnd = (wIdx == rawTokens.length - 1)
                ? lineEndMs
                : (cursorMs + sliceMs).clamp(minWordEnd, lineEndMs);
            builtWords.add(
              LyricWord(
                text: rawTokens[wIdx],
                startMs: cursorMs,
                endMs: wEnd,
              ),
            );
            cursorMs = wEnd;
          }
          words = builtWords;
        }
      }

      out.add(
        cur.copyWith(
          endTimeMs: lineEndMs,
          words: words,
        ),
      );

      // 2. Insert mid-song interlude dots ONLY on a genuine long instrumental break
      //    so filler dots NEVER cut off a singer mid-phrase!
      if (i + 1 < input.length && !input[i + 1].originalText.contains('•')) {
        if (cur.hasExactWordTiming && cur.endTimeMs != null) {
          final realSilentRestMs = nextLineStartMs - cur.endTimeMs!;
          if (realSilentRestMs >= 7500) {
            out.add(
              LyricLine(
                timestamp: Duration(milliseconds: cur.endTimeMs! + 700),
                endTimeMs: nextLineStartMs,
                originalText: '♪ • • • ♪',
                hasExactWordTiming: true,
              ),
            );
          }
        } else {
          // For line-only LRC without explicit word end times, only insert dots on a huge >= 14s gap
          final lineGapMs = nextLineStartMs - startMs;
          if (lineGapMs >= 14000) {
            final dotStartMs = startMs + 6200;
            if (nextLineStartMs - dotStartMs >= 7000) {
              out.add(
                LyricLine(
                  timestamp: Duration(milliseconds: dotStartMs),
                  endTimeMs: nextLineStartMs,
                  originalText: '♪ • • • ♪',
                  hasExactWordTiming: false,
                ),
              );
            }
          }
        }
      }
    }

    return out;
  }

  List<LyricLine> _parsePlainLines(String plain, int totalDurationSec) {
    final rawLines = plain
        .split('\n')
        .map((e) => _cleanAndSanitizeLyricText(e))
        .where((e) => e.isNotEmpty)
        .toList();
    if (rawLines.isEmpty) return [];

    final effectiveDur = totalDurationSec > 30 ? totalDurationSec : 210;
    final stepMs = ((effectiveDur * 1000) / rawLines.length).round();
    return List.generate(
      rawLines.length,
      (i) => LyricLine(
        timestamp: Duration(milliseconds: i * stepMs),
        originalText: rawLines[i],
      ),
    );
  }

  bool _isTranslateProviderCoolingDown(String providerKey) {
    final until = _translateCooldownUntil[providerKey];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _translateCooldownUntil.remove(providerKey);
      return false;
    }
    return true;
  }

  void _coolDownTranslateProvider(String providerKey, {int minutes = 3}) {
    _translateCooldownUntil[providerKey] =
        DateTime.now().add(Duration(minutes: minutes));
  }

  /// Resilient 4-Tier Chunked & Deduplicated Translator to Bahasa Indonesia:
  /// 1. Google Translate POST (`gtx`)
  /// 2. Google Clients5 POST (`dict-chrome-ex`)
  /// 3. MyMemory API (`autodetect|id` — works even when Google returns HTTP 429!)
  /// 4. Lingva Public Mirror (`lingva.lunar.icu`)
  Future<({List<LyricLine> lines, bool confirmedIndonesian, bool translatedAny})>
      _translateLinesResilient(List<LyricLine> lines) async {
    // 1. Deduplicate chorus/repeated lines -> ~60% fewer requests & faster!
    final uniqueOrder = <String>[];
    final seen = <String>{};
    for (final l in lines) {
      final orig = l.originalText.trim();
      if (orig.isEmpty || orig.contains('•')) continue;
      if (seen.add(orig)) {
        uniqueOrder.add(orig);
      }
    }
    if (uniqueOrder.isEmpty) {
      return (lines: lines, confirmedIndonesian: false, translatedAny: false);
    }

    // 2. Pack unique lines into compact chunks (<= 10 lines & <= 380 chars)
    //    so Google POST, Clients5, and MyMemory (500-char max) ALL accept every chunk!
    final chunks = <List<String>>[];
    var curChunk = <String>[];
    int curChars = 0;
    for (final text in uniqueOrder) {
      final nextChars = curChars + text.length + 1;
      if (curChunk.isNotEmpty && (curChunk.length >= 10 || nextChars > 380)) {
        chunks.add(curChunk);
        curChunk = <String>[];
        curChars = 0;
      }
      curChunk.add(text);
      curChars += text.length + 1;
    }
    if (curChunk.isNotEmpty) {
      chunks.add(curChunk);
    }

    final translatedMap = <String, String>{};
    int indoDetections = 0;
    int successfulChunks = 0;

    for (final chunk in chunks) {
      final chunkRes = await _translateChunkCascade(chunk);
      if (chunkRes == null) continue;
      successfulChunks++;
      if (chunkRes.isIndonesian) {
        indoDetections++;
        continue;
      }
      if (chunkRes.translations.length == chunk.length) {
        for (int i = 0; i < chunk.length; i++) {
          final tr = chunkRes.translations[i].trim();
          if (tr.isNotEmpty) {
            translatedMap[chunk[i]] = tr;
          }
        }
      } else {
        // Line count shifted by provider newline merge -> translate individually cleanly
        for (final singleLine in chunk) {
          final singleRes = await _translateChunkCascade([singleLine]);
          if (singleRes != null &&
              !singleRes.isIndonesian &&
              singleRes.translations.isNotEmpty) {
            final tr = singleRes.translations.join(' ').trim();
            if (tr.isNotEmpty) {
              translatedMap[singleLine] = tr;
            }
          }
        }
      }
    }

    // Only confirm Indonesian if translation API actually succeeded & explicitly reported `id`
    if (successfulChunks > 0 &&
        translatedMap.isEmpty &&
        indoDetections == successfulChunks) {
      return (lines: lines, confirmedIndonesian: true, translatedAny: false);
    }

    if (translatedMap.isEmpty) {
      return (lines: lines, confirmedIndonesian: false, translatedAny: false);
    }

    bool anyApplied = false;
    final updated = <LyricLine>[];
    for (final line in lines) {
      final orig = line.originalText.trim();
      if (orig.isEmpty || orig.contains('•')) {
        updated.add(line);
        continue;
      }
      final tr = translatedMap[orig];
      final shouldKeep = tr != null &&
          tr.isNotEmpty &&
          tr.toLowerCase() != orig.toLowerCase();
      if (shouldKeep) anyApplied = true;
      updated.add(line.copyWith(translatedIndoText: shouldKeep ? tr : null));
    }

    return (
      lines: updated,
      confirmedIndonesian: false,
      translatedAny: anyApplied,
    );
  }

  Future<({List<String> translations, bool isIndonesian})?>
      _translateChunkCascade(List<String> chunk) async {
    final joined = chunk.join('\n');

    // Tier 1: Google Translate POST (gtx)
    if (!_isTranslateProviderCoolingDown('google_gtx')) {
      final res = await _translateViaGoogleGtxPost(joined);
      if (res != null) return res;
    }

    // Tier 2: Google Clients5 POST (separate rate-limit bucket)
    if (!_isTranslateProviderCoolingDown('google_c5')) {
      final res = await _translateViaGoogleClients5(joined);
      if (res != null) return res;
    }

    // Tier 3: MyMemory Free Translation API (autodetect|id — proven immune to Google 429!)
    if (!_isTranslateProviderCoolingDown('mymemory')) {
      final res = await _translateViaMyMemory(joined);
      if (res != null) return res;
    }

    // Tier 4: Lingva Public Mirror
    if (!_isTranslateProviderCoolingDown('lingva')) {
      final res = await _translateViaLingva(joined);
      if (res != null) return res;
    }

    return null;
  }

  Future<({List<String> translations, bool isIndonesian})?>
      _translateViaGoogleGtxPost(String text) async {
    try {
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=id&dt=t',
      );
      final res = await _http
          .post(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/126.0 Mobile Safari/537.36',
              'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8',
            },
            body: {'q': text},
          )
          .timeout(const Duration(seconds: 6));

      if (res.statusCode == 429 || res.statusCode == 403) {
        _coolDownTranslateProvider('google_gtx', minutes: 4);
        return null;
      }
      if (res.statusCode != 200) return null;

      final decoded = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
      final detectedLang =
          decoded.length > 2 ? decoded[2]?.toString().toLowerCase() : null;
      if (detectedLang == 'id') {
        return (translations: const <String>[], isIndonesian: true);
      }

      final segments = decoded[0] as List<dynamic>;
      final buf = StringBuffer();
      for (final seg in segments) {
        if (seg is List && seg.isNotEmpty && seg[0] != null) {
          buf.write(seg[0].toString());
        }
      }
      final full = buf.toString().trim();
      if (full.isEmpty) return null;
      return (translations: full.split('\n'), isIndonesian: false);
    } catch (_) {
      return null;
    }
  }

  Future<({List<String> translations, bool isIndonesian})?>
      _translateViaGoogleClients5(String text) async {
    try {
      final uri = Uri.parse(
        'https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=auto&tl=id',
      );
      final res = await _http
          .post(
            uri,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/126.0 Mobile Safari/537.36',
              'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8',
            },
            body: {'q': text},
          )
          .timeout(const Duration(seconds: 6));

      if (res.statusCode == 429 || res.statusCode == 403) {
        _coolDownTranslateProvider('google_c5', minutes: 4);
        return null;
      }
      if (res.statusCode != 200) return null;

      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is List && decoded.isNotEmpty) {
        final first = decoded.first;
        if (first is List && first.isNotEmpty) {
          final lang = first.length > 1 ? first[1]?.toString().toLowerCase() : null;
          if (lang == 'id') {
            return (translations: const <String>[], isIndonesian: true);
          }
          final full = first[0]?.toString().trim() ?? '';
          if (full.isNotEmpty) {
            return (translations: full.split('\n'), isIndonesian: false);
          }
        } else if (first is String && first.trim().isNotEmpty) {
          return (translations: first.trim().split('\n'), isIndonesian: false);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<({List<String> translations, bool isIndonesian})?>
      _translateViaMyMemory(String text) async {
    try {
      final uri = Uri.parse('https://api.mymemory.translated.net/get').replace(
        queryParameters: {
          'q': text,
          'langpair': 'autodetect|id',
        },
      );
      final res = await _http
          .get(
            uri,
            headers: const {
              'User-Agent': 'Zunify/3.0',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 7));

      if (res.statusCode == 429) {
        _coolDownTranslateProvider('mymemory', minutes: 5);
        return null;
      }
      if (res.statusCode != 200) return null;

      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      if (decoded['quotaFinished'] == true) {
        _coolDownTranslateProvider('mymemory', minutes: 10);
        return null;
      }
      final respData = decoded['responseData'] as Map<String, dynamic>?;
      if (respData == null) return null;

      final detected = respData['detectedLanguage']?.toString().toLowerCase();
      if (detected == 'id' || detected == 'id-id') {
        return (translations: const <String>[], isIndonesian: true);
      }

      final rawTrans = respData['translatedText']?.toString().trim() ?? '';
      if (rawTrans.isEmpty ||
          rawTrans.toUpperCase().contains('MYMEMORY WARNING') ||
          rawTrans.toUpperCase().contains('PLEASE SELECT TWO DISTINCT')) {
        return null;
      }

      final decodedTrans = _decodeXmlEntities(rawTrans);
      return (translations: decodedTrans.split('\n'), isIndonesian: false);
    } catch (_) {
      return null;
    }
  }

  Future<({List<String> translations, bool isIndonesian})?>
      _translateViaLingva(String text) async {
    try {
      final encoded = Uri.encodeComponent(text);
      final uri = Uri.parse('https://lingva.lunar.icu/api/v1/auto/id/$encoded');
      final res = await _http
          .get(uri, headers: const {'User-Agent': 'Zunify/3.0'})
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        if (res.statusCode >= 400) {
          _coolDownTranslateProvider('lingva', minutes: 5);
        }
        return null;
      }
      final decoded =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final detected = decoded['info']?['detectedSource']?.toString().toLowerCase();
      if (detected == 'id') {
        return (translations: const <String>[], isIndonesian: true);
      }
      final tr = decoded['translation']?.toString().trim() ?? '';
      if (tr.isEmpty) return null;
      return (translations: tr.split('\n'), isIndonesian: false);
    } catch (_) {
      _coolDownTranslateProvider('lingva', minutes: 5);
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // ROMANIZATION ENGINE (Romaji / Revised Korean / Pinyin / Cyrillic / Thai)
  // Online Google `dt=rm` batch transliteration + offline deterministic fallback
  // ---------------------------------------------------------------------------
  static final RegExp _nonLatinCharRe = RegExp(
    r'[\u3040-\u30FF\u4E00-\u9FFF\uAC00-\uD7AF\u1100-\u11FF\u0400-\u04FF\u0E00-\u0E7F\u0600-\u06FF]',
  );

  Future<SyncedLyrics> romanizeLyrics(SyncedLyrics rawLyrics) async {
    if (rawLyrics.lines.isEmpty || !rawLyrics.hasNonLatinScript) {
      return rawLyrics;
    }
    if (rawLyrics.lines.any((l) => (l.romanizedText ?? '').isNotEmpty)) {
      return rawLyrics;
    }

    // Collect unique non-Latin lines (deduplicated so choruses only process once)
    final uniqueLines = <String>[];
    final seen = <String>{};
    for (final line in rawLyrics.lines) {
      final t = line.originalText.trim();
      if (t.isEmpty || t.startsWith('♪') || !_nonLatinCharRe.hasMatch(t)) {
        continue;
      }
      if (seen.add(t)) uniqueLines.add(t);
    }
    if (uniqueLines.isEmpty) return rawLyrics;

    final romanMap = <String, String>{};

    // Process in chunks of 16 lines via Google `dt=rm` POST
    const chunkSize = 16;
    for (int i = 0; i < uniqueLines.length; i += chunkSize) {
      final chunk = uniqueLines.sublist(
        i,
        (i + chunkSize).clamp(0, uniqueLines.length),
      );
      final online = await _fetchGoogleRomanizationChunk(chunk);
      if (online != null && online.length == chunk.length) {
        for (int j = 0; j < chunk.length; j++) {
          final r = online[j].trim();
          if (r.isNotEmpty && r.toLowerCase() != chunk[j].toLowerCase()) {
            romanMap[chunk[j]] = r;
          }
        }
      } else {
        // Fallback per-line parallel batch (max 4 concurrent) if chunk alignment drifted
        for (final line in chunk) {
          final single = await _fetchGoogleRomanizationChunk([line]);
          final r = (single != null && single.isNotEmpty)
              ? single.first.trim()
              : _localOfflineRomanize(line);
          if (r.isNotEmpty && r.toLowerCase() != line.toLowerCase()) {
            romanMap[line] = r;
          }
        }
      }
    }

    // Fill any remaining un-romanized lines using local Hangul/Kana/Cyrillic fallback
    for (final line in uniqueLines) {
      if (!romanMap.containsKey(line)) {
        final local = _localOfflineRomanize(line);
        if (local.isNotEmpty && local.toLowerCase() != line.toLowerCase()) {
          romanMap[line] = local;
        }
      }
    }

    if (romanMap.isEmpty) return rawLyrics;

    final updatedLines = rawLyrics.lines.map((l) {
      final rom = romanMap[l.originalText.trim()];
      return rom != null ? l.copyWith(romanizedText: rom) : l;
    }).toList();

    final updated = SyncedLyrics(
      videoId: rawLyrics.videoId,
      isSynced: rawLyrics.isSynced,
      isOriginalIndonesian: rawLyrics.isOriginalIndonesian,
      lines: updatedLines,
      sourceName: rawLyrics.sourceName,
    );
    _cacheLyrics(rawLyrics.videoId, updated);
    return updated;
  }

  Future<List<String>?> _fetchGoogleRomanizationChunk(List<String> lines) async {
    try {
      final joined = lines.join('\n');
      final uri = Uri.parse(
        'https://translate.googleapis.com/translate_a/single'
        '?client=gtx&sl=auto&tl=en&dt=rm',
      );
      final res = await _http
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8',
              'User-Agent': 'Mozilla/5.0 (Linux; Android 14)',
            },
            body: {'q': joined},
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;

      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! List || decoded.isEmpty || decoded[0] is! List) {
        return null;
      }

      // Google `dt=rm` returns source transliteration at index [3] of the entry list
      final entries = decoded[0] as List;
      final buf = StringBuffer();
      for (final e in entries) {
        if (e is List && e.length > 3 && e[3] is String) {
          buf.write(e[3] as String);
        }
      }
      final fullRom = buf.toString().trim();
      if (fullRom.isEmpty) return null;

      final split = fullRom
          .split('\n')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (split.length == lines.length) return split;
      if (lines.length == 1) return [fullRom.replaceAll('\n', ' ').trim()];
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Zero-dependency deterministic local transliterator for Korean Hangul (Revised Romanization),
  /// Japanese Hiragana/Katakana (Hepburn Romaji), and Russian Cyrillic.
  String _localOfflineRomanize(String input) {
    const hangulInit = [
      'g', 'kk', 'n', 'd', 'tt', 'r', 'm', 'b', 'pp', 's',
      'ss', '', 'j', 'jj', 'ch', 'k', 't', 'p', 'h',
    ];
    const hangulMed = [
      'a', 'ae', 'ya', 'yae', 'eo', 'e', 'yeo', 'ye', 'o', 'wa',
      'wae', 'oe', 'yo', 'u', 'wo', 'we', 'wi', 'yu', 'eu', 'ui', 'i',
    ];
    const hangulFin = [
      '', 'k', 'k', 'k', 'n', 'n', 'n', 't', 'l', 'l',
      'l', 'l', 'l', 'l', 'l', 'l', 'm', 'p', 'p', 't',
      't', 'ng', 't', 't', 'k', 't', 'p', 't',
    ];
    const kanaMap = <String, String>{
      'きゃ': 'kya', 'きゅ': 'kyu', 'きょ': 'kyo',
      'しゃ': 'sha', 'しゅ': 'shu', 'しょ': 'sho',
      'ちゃ': 'cha', 'ちゅ': 'chu', 'ちょ': 'cho',
      'にゃ': 'nya', 'にゅ': 'nyu', 'にょ': 'nyo',
      'ひゃ': 'hya', 'ひゅ': 'hyu', 'ひょ': 'hyo',
      'みゃ': 'mya', 'みゅ': 'myu', 'みょ': 'myo',
      'りゃ': 'rya', 'りゅ': 'ryu', 'りょ': 'ryo',
      'ぎゃ': 'gya', 'ぎゅ': 'gyu', 'ぎょ': 'gyo',
      'じゃ': 'ja', 'じゅ': 'ju', 'じょ': 'jo',
      'びゃ': 'bya', 'びゅ': 'byu', 'びょ': 'byo',
      'ぴゃ': 'pya', 'ぴゅ': 'pyu', 'ぴょ': 'pyo',
      'あ': 'a', 'い': 'i', 'う': 'u', 'え': 'e', 'お': 'o',
      'か': 'ka', 'き': 'ki', 'く': 'ku', 'け': 'ke', 'こ': 'ko',
      'さ': 'sa', 'し': 'shi', 'す': 'su', 'せ': 'se', 'そ': 'so',
      'た': 'ta', 'ち': 'chi', 'つ': 'tsu', 'て': 'te', 'と': 'to',
      'な': 'na', 'に': 'ni', 'ぬ': 'nu', 'ね': 'ne', 'の': 'no',
      'は': 'ha', 'ひ': 'hi', 'ふ': 'fu', 'へ': 'he', 'ほ': 'ho',
      'ま': 'ma', 'み': 'mi', 'む': 'mu', 'め': 'me', 'も': 'mo',
      'や': 'ya', 'ゆ': 'yu', 'よ': 'yo',
      'ら': 'ra', 'り': 'ri', 'る': 'ru', 'れ': 're', 'ろ': 'ro',
      'わ': 'wa', 'を': 'o', 'ん': 'n',
      'が': 'ga', 'ぎ': 'gi', 'ぐ': 'gu', 'げ': 'ge', 'ご': 'go',
      'ざ': 'za', 'じ': 'ji', 'ず': 'zu', 'ぜ': 'ze', 'ぞ': 'zo',
      'だ': 'da', 'ぢ': 'ji', 'づ': 'zu', 'で': 'de', 'ど': 'do',
      'ば': 'ba', 'び': 'bi', 'ぶ': 'bu', 'べ': 'be', 'ぼ': 'bo',
      'ぱ': 'pa', 'ぴ': 'pi', 'ぷ': 'pu', 'ぺ': 'pe', 'ぽ': 'po',
      'ぁ': 'a', 'ぃ': 'i', 'ぅ': 'u', 'ぇ': 'e', 'ぉ': 'o',
    };
    const cyrMap = <String, String>{
      'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e', 'ё': 'yo',
      'ж': 'zh', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k', 'л': 'l', 'м': 'm',
      'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r', 'с': 's', 'т': 't', 'у': 'u',
      'ф': 'f', 'х': 'kh', 'ц': 'ts', 'ч': 'ch', 'ш': 'sh', 'щ': 'shch',
      'ъ': '', 'ы': 'y', 'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya',
    };

    // Normalize Katakana (U+30A1..U+30F6) -> Hiragana (U+3041..U+3096) for unified mapping
    final normBuf = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x30A1 && rune <= 0x30F6) {
        normBuf.writeCharCode(rune - 0x60);
      } else {
        normBuf.writeCharCode(rune);
      }
    }
    final normalized = normBuf.toString();

    final out = StringBuffer();
    bool geminateNext = false;
    bool changed = false;

    for (int i = 0; i < normalized.length; i++) {
      final code = normalized.codeUnitAt(i);

      // Korean Hangul syllable block (U+AC00..U+D7A3)
      if (code >= 0xAC00 && code <= 0xD7A3) {
        final sIdx = code - 0xAC00;
        final lead = sIdx ~/ 588;
        final vowel = (sIdx % 588) ~/ 28;
        final tail = sIdx % 28;
        out.write(hangulInit[lead]);
        out.write(hangulMed[vowel]);
        out.write(hangulFin[tail]);
        changed = true;
        continue;
      }

      final ch = normalized[i];

      // Japanese small tsu (geminates next consonant)
      if (ch == 'っ') {
        geminateNext = true;
        changed = true;
        continue;
      }
      // Prolonged sound mark 'ー'
      if (ch == 'ー') {
        final prev = out.toString();
        if (prev.isNotEmpty) {
          final last = prev[prev.length - 1];
          if ('aeiou'.contains(last)) out.write(last);
        }
        changed = true;
        continue;
      }

      // 2-char kana digraphs (しゃ, きょ, etc.)
      if (i + 1 < normalized.length) {
        final pair = normalized.substring(i, i + 2);
        final mappedPair = kanaMap[pair];
        if (mappedPair != null) {
          if (geminateNext && mappedPair.isNotEmpty) {
            out.write(mappedPair[0]);
            geminateNext = false;
          }
          out.write(mappedPair);
          i++;
          changed = true;
          continue;
        }
      }

      final mappedKana = kanaMap[ch];
      if (mappedKana != null) {
        if (geminateNext && mappedKana.isNotEmpty) {
          out.write(mappedKana[0]);
          geminateNext = false;
        }
        out.write(mappedKana);
        changed = true;
        continue;
      }

      final mappedCyr = cyrMap[ch.toLowerCase()];
      if (mappedCyr != null) {
        out.write(mappedCyr);
        changed = true;
        continue;
      }

      geminateNext = false;
      out.write(ch);
    }

    return changed ? out.toString().replaceAll(RegExp(r'\s+'), ' ').trim() : '';
  }

  SyncedLyrics _emptyFallback(String videoId) {
    return SyncedLyrics(
      videoId: videoId,
      isSynced: false,
      isOriginalIndonesian: true,
      sourceName: 'Instrumental',
      lines: const [
        LyricLine(
          timestamp: Duration.zero,
          originalText: '♪ Instrumental / Lirik belum tersedia ♪',
        ),
      ],
    );
  }
}
