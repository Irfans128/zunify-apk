import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CachedAudioHit {
  final String filePath;
  final String formatBadge;

  const CachedAudioHit({
    required this.filePath,
    required this.formatBadge,
  });
}

class AudioCacheStats {
  final bool enabled;
  final int maxMb;
  final int usedBytes;
  final int trackCount;

  const AudioCacheStats({
    this.enabled = true,
    this.maxMb = 300,
    this.usedBytes = 0,
    this.trackCount = 0,
  });

  double get usedMb => usedBytes / (1024.0 * 1024.0);

  String get formattedUsage {
    if (usedBytes < 1024 * 1024) {
      final kb = (usedBytes / 1024).round();
      return '$kb KB';
    }
    return '${usedMb.toStringAsFixed(1)} MB';
  }

  double get fillRatio =>
      maxMb <= 0 ? 0.0 : (usedMb / maxMb).clamp(0.0, 1.0);
}

class _CacheEntry {
  final String videoId;
  final String fileName;
  final int sizeBytes;
  final String formatBadge;
  final String qualityTier;
  int lastAccessMs;

  _CacheEntry({
    required this.videoId,
    required this.fileName,
    required this.sizeBytes,
    required this.formatBadge,
    this.qualityTier = 'high',
    required this.lastAccessMs,
  });

  Map<String, dynamic> toMap() => {
        'videoId': videoId,
        'fileName': fileName,
        'sizeBytes': sizeBytes,
        'formatBadge': formatBadge,
        'qualityTier': qualityTier,
        'lastAccessMs': lastAccessMs,
      };

  factory _CacheEntry.fromMap(Map<String, dynamic> m) => _CacheEntry(
        videoId: (m['videoId'] ?? '').toString(),
        fileName: (m['fileName'] ?? '').toString(),
        sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
        formatBadge: (m['formatBadge'] ?? '160 kbps').toString(),
        qualityTier: (m['qualityTier'] ?? '').toString(),
        lastAccessMs: (m['lastAccessMs'] as num?)?.toInt() ?? 0,
      );
}

/// Smart LRU Audio Cache for instant 0ms replays & mobile data savings.
class AudioCacheService {
  AudioCacheService._();
  static final AudioCacheService instance = AudioCacheService._();

  static const int _maxSingleTrackBytes = 75 * 1024 * 1024; // 75 MB cap

  final ValueNotifier<AudioCacheStats> stats =
      ValueNotifier<AudioCacheStats>(const AudioCacheStats());

  bool _initialized = false;
  bool _enabled = true;
  int _maxMb = 300;
  Directory? _cacheDir;
  final Map<String, _CacheEntry> _entries = {};
  final Set<String> _inFlight = {};

  bool get enabled => _enabled;
  int get maxMb => _maxMb;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool('smart_cache_enabled_v3') ?? true;
      _maxMb = prefs.getInt('smart_cache_max_mb_v3') ?? 300;

      final supportDir = await getApplicationSupportDirectory();
      final dir = Directory('${supportDir.path}/smart_audio_cache');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheDir = dir;
      await _loadIndex();
      await _cleanupOrphanTempFiles(dir);
      await _evictLruIfNeeded();
      _emitStats();
    } catch (_) {}
  }

  /// Removes stale interrupted `.part`/`.tmp` cache files, unindexed ghost files,
  /// and old Hi-Res DASH `.mpd` temp manifests so storage never bloats over years of use.
  Future<void> _cleanupOrphanTempFiles(Directory cacheDir) async {
    try {
      final indexedNames = _entries.values.map((e) => e.fileName).toSet();
      final cutoff = DateTime.now().subtract(const Duration(minutes: 30));
      await for (final entity in cacheDir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name == 'index.json') continue;
        if (name.endsWith('.part') || name.endsWith('.tmp')) {
          final st = await entity.stat();
          if (st.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        } else if (!indexedNames.contains(name)) {
          final st = await entity.stat();
          if (st.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        }
      }
      final tmpDir = await getTemporaryDirectory();
      final mpdCutoff = DateTime.now().subtract(const Duration(hours: 2));
      await for (final entity in tmpDir.list()) {
        if (entity is File) {
          final name = entity.uri.pathSegments.last;
          if (name.startsWith('zunify_hires_') && name.endsWith('.mpd')) {
            final st = await entity.stat();
            if (st.modified.isBefore(mpdCutoff)) {
              await entity.delete();
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> setMaxMb(int mb) async {
    await init();
    _maxMb = mb.clamp(0, 2048);
    _enabled = _maxMb > 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('smart_cache_enabled_v3', _enabled);
    await prefs.setInt('smart_cache_max_mb_v3', _maxMb);
    if (!_enabled) {
      await clearAll();
    } else {
      await _evictLruIfNeeded();
      _emitStats();
    }
  }

  int _tierRank(String tier, String badge) {
    final t = tier.toLowerCase();
    if (t == 'lossless' || badge.toUpperCase().contains('FLAC')) return 4;
    if (t == 'high') return 3;
    if (t == 'standard') return 2;
    if (t == 'low') return 1;
    // Legacy entries without explicit tier: infer from badge
    if (badge.contains('48') || badge.contains('64')) return 1;
    if (badge.contains('96') || badge.contains('128')) return 2;
    return 3;
  }

  Future<CachedAudioHit?> getCachedTrack(
    String videoId, {
    String? requestedTier,
  }) async {
    await init();
    if (!_enabled || _cacheDir == null) return null;
    final entry = _entries[videoId];
    if (entry == null) return null;
    if (requestedTier != null && requestedTier.isNotEmpty) {
      final cachedRank = _tierRank(entry.qualityTier, entry.formatBadge);
      final reqRank = _tierRank(requestedTier, '');
      // Skip cache if user specifically wants higher quality than what was cached
      if (cachedRank < reqRank) return null;
    }
    final file = File('${_cacheDir!.path}/${entry.fileName}');
    if (!await file.exists()) {
      _entries.remove(videoId);
      unawaited(_saveIndex());
      _emitStats();
      return null;
    }
    final len = await file.length();
    if (len < 16 * 1024) {
      try {
        await file.delete();
      } catch (_) {}
      _entries.remove(videoId);
      unawaited(_saveIndex());
      _emitStats();
      return null;
    }
    entry.lastAccessMs = DateTime.now().millisecondsSinceEpoch;
    unawaited(_saveIndex());
    // Strip any legacy "Cache" / "Smart Cache" tag so the player header stays clean
    final cleanBadge = entry.formatBadge
        .replaceAll(RegExp(r'\s*[•·\-|]\s*Smart\s*Cache\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*[•·\-|]\s*Cache\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\bSmart\s*Cache\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\bCache\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*[•·]\s*$'), '')
        .replaceAll(RegExp(r'^\s*[•·]\s*'), '')
        .trim();
    return CachedAudioHit(
      filePath: file.path,
      formatBadge: cleanBadge.isNotEmpty ? cleanBadge : '160 kbps',
    );
  }

  /// Streams the track to disk cleanly in the background so the next play is instant (0ms).
  void cacheInBackground({
    required String videoId,
    required Uri uri,
    required String formatBadge,
    String qualityTier = 'high',
    Map<String, String>? headers,
  }) {
    if (!_enabled || _maxMb <= 0 || _cacheDir == null) return;
    if (_inFlight.contains(videoId)) return;
    final existing = _entries[videoId];
    if (existing != null) {
      final existingRank = _tierRank(existing.qualityTier, existing.formatBadge);
      final newRank = _tierRank(qualityTier, formatBadge);
      if (existingRank >= newRank) return;
    }
    // Only cache direct HTTP/HTTPS audio streams (skip local files & MPD manifests)
    if (uri.scheme != 'http' && uri.scheme != 'https') return;
    final lowerPath = uri.path.toLowerCase();
    if (lowerPath.endsWith('.mpd') || lowerPath.endsWith('.m3u8')) return;

    _inFlight.add(videoId);
    unawaited(_downloadToCache(videoId, uri, formatBadge, qualityTier, headers));
  }

  Future<void> _downloadToCache(
    String videoId,
    Uri uri,
    String formatBadge,
    String qualityTier,
    Map<String, String>? headers,
  ) async {
    File? partFile;
    final client = http.Client();
    try {
      final dir = _cacheDir;
      if (dir == null) return;

      final req = http.Request('GET', uri);
      if (headers != null && headers.isNotEmpty) {
        req.headers.addAll(headers);
      }
      final resp = await client.send(req).timeout(const Duration(seconds: 20));
      if (resp.statusCode < 200 || resp.statusCode >= 300) return;

      final contentLen = resp.contentLength ?? 0;
      if (contentLen > _maxSingleTrackBytes) return;

      final ct = (resp.headers['content-type'] ?? '').toLowerCase();
      final isFlac = ct.contains('flac') ||
          formatBadge.toUpperCase().contains('FLAC');
      final isOpus = ct.contains('webm') ||
          ct.contains('opus') ||
          formatBadge.toUpperCase().contains('OPUS');
      final ext = isFlac ? 'flac' : (isOpus ? 'webm' : 'm4a');
      final safeId = videoId.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
      final fileName = '$safeId.$ext';
      partFile = File('${dir.path}/$fileName.part');
      final finalFile = File('${dir.path}/$fileName');

      final sink = partFile.openWrite();
      int written = 0;
      try {
        await for (final chunk
            in resp.stream.timeout(const Duration(seconds: 25))) {
          if (!_enabled) {
            await sink.close();
            return;
          }
          written += chunk.length;
          if (written > _maxSingleTrackBytes) {
            await sink.close();
            return;
          }
          sink.add(chunk);
        }
        await sink.flush();
        await sink.close();
      } catch (_) {
        try {
          await sink.close();
        } catch (_) {}
        return;
      }

      if (written < 24 * 1024) return;
      if (contentLen > 0 && written < (contentLen * 0.96).round()) return;

      // Clean up old lower-quality cached variant if extension changed (e.g. m4a -> webm/flac)
      final prevEntry = _entries[videoId];
      if (prevEntry != null && prevEntry.fileName != fileName) {
        try {
          final prevFile = File('${dir.path}/${prevEntry.fileName}');
          if (await prevFile.exists()) await prevFile.delete();
        } catch (_) {}
      }
      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalFile.path);
      partFile = null;

      _entries[videoId] = _CacheEntry(
        videoId: videoId,
        fileName: fileName,
        sizeBytes: written,
        formatBadge: formatBadge,
        qualityTier: qualityTier,
        lastAccessMs: DateTime.now().millisecondsSinceEpoch,
      );
      await _evictLruIfNeeded();
      await _saveIndex();
      _emitStats();
    } catch (_) {
    } finally {
      client.close();
      if (partFile != null) {
        try {
          if (await partFile.exists()) await partFile.delete();
        } catch (_) {}
      }
      _inFlight.remove(videoId);
    }
  }

  Future<void> clearAll() async {
    await init();
    final dir = _cacheDir;
    _entries.clear();
    if (dir != null && await dir.exists()) {
      try {
        await for (final entity in dir.list()) {
          if (entity is File) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      } catch (_) {}
    }
    await _saveIndex();
    _emitStats();
  }

  Future<void> _evictLruIfNeeded() async {
    final dir = _cacheDir;
    if (dir == null) return;
    final budgetBytes = _maxMb * 1024 * 1024;
    int total = _entries.values.fold(0, (acc, e) => acc + e.sizeBytes);
    if (total <= budgetBytes) return;

    final sorted = _entries.values.toList()
      ..sort((a, b) => a.lastAccessMs.compareTo(b.lastAccessMs));
    for (final old in sorted) {
      if (total <= budgetBytes) break;
      final f = File('${dir.path}/${old.fileName}');
      try {
        if (await f.exists()) await f.delete();
      } catch (_) {}
      _entries.remove(old.videoId);
      total -= old.sizeBytes;
    }
  }

  Future<void> _loadIndex() async {
    final dir = _cacheDir;
    if (dir == null) return;
    final idxFile = File('${dir.path}/index.json');
    _entries.clear();
    if (!await idxFile.exists()) return;
    try {
      final raw = jsonDecode(await idxFile.readAsString());
      if (raw is List) {
        for (final item in raw) {
          if (item is Map<String, dynamic>) {
            final entry = _CacheEntry.fromMap(item);
            if (entry.videoId.isEmpty || entry.fileName.isEmpty) continue;
            final f = File('${dir.path}/${entry.fileName}');
            if (await f.exists()) {
              _entries[entry.videoId] = entry;
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _saveIndex() async {
    final dir = _cacheDir;
    if (dir == null) return;
    try {
      final idxFile = File('${dir.path}/index.json');
      final list = _entries.values.map((e) => e.toMap()).toList();
      await idxFile.writeAsString(jsonEncode(list));
    } catch (_) {}
  }

  void _emitStats() {
    final totalBytes = _entries.values.fold(0, (acc, e) => acc + e.sizeBytes);
    stats.value = AudioCacheStats(
      enabled: _enabled,
      maxMb: _maxMb,
      usedBytes: totalBytes,
      trackCount: _entries.length,
    );
  }
}
