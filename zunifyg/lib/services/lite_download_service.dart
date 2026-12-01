import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/lite_song.dart';
import 'lite_ytm_service.dart';

/// Ultra-lightweight, atomic private in-app offline downloader for ZunifyG.
/// Writes to a `.part` temp file, verifies completeness, then atomically renames
/// to `.m4a` so interrupted networks never leave corrupt playable tracks behind.
class LiteDownloadService {
  final LiteYtmService _ytm;
  final http.Client _client = http.Client();
  final Set<String> _cancelledIds = {};

  LiteDownloadService(this._ytm);

  Future<Directory> _vaultDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/zunifyg_vault');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Removes leftover `.part` temp files from interrupted downloads on startup.
  Future<void> cleanOrphanPartFiles() async {
    try {
      final dir = await _vaultDir();
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.endsWith('.part')) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  void cancelDownload(String videoId) {
    _cancelledIds.add(videoId);
  }

  Future<LiteSong?> downloadSong(
    LiteSong song, {
    required String qualityTier,
    void Function(double progress)? onProgress,
  }) async {
    _cancelledIds.remove(song.videoId);
    File? partFile;
    IOSink? sink;

    try {
      final dir = await _vaultDir();
      final finalPath = '${dir.path}/track_${song.videoId}.m4a';
      partFile = File('$finalPath.part');

      // Clean any stale partial file first
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }

      final stream = await _ytm.resolveStream(
        song.videoId,
        qualityTier: qualityTier,
      );
      if (stream == null || _cancelledIds.contains(song.videoId)) return null;

      final req = http.Request('GET', stream.url);
      req.headers.addAll(stream.headers);

      final res = await _client.send(req).timeout(const Duration(seconds: 25));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;

      final total = res.contentLength ?? 0;
      int received = 0;
      double lastReported = 0.0;
      int lastReportMs = 0;

      final activeSink = partFile.openWrite();
      sink = activeSink;

      await for (final chunk in res.stream.timeout(const Duration(seconds: 20))) {
        if (_cancelledIds.contains(song.videoId)) {
          await activeSink.close();
          sink = null;
          await _safeDelete(partFile);
          return null;
        }
        activeSink.add(chunk);
        received += chunk.length;

        if (total > 0 && onProgress != null) {
          final frac = (received / total).clamp(0.0, 0.98);
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          if (frac - lastReported >= 0.025 || nowMs - lastReportMs >= 250) {
            lastReported = frac;
            lastReportMs = nowMs;
            onProgress(frac);
          }
        }
      }

      await activeSink.flush();
      await activeSink.close();
      sink = null;

      if (_cancelledIds.contains(song.videoId)) {
        await _safeDelete(partFile);
        return null;
      }

      if (!await partFile.exists()) return null;
      final fileSize = await partFile.length();
      // Reject empty or severely truncated files
      if (fileSize < 4096 || (total > 0 && fileSize < (total * 0.95).floor())) {
        await _safeDelete(partFile);
        return null;
      }

      final finalFile = File(finalPath);
      if (await finalFile.exists()) {
        await _safeDelete(finalFile);
      }
      await partFile.rename(finalPath);

      onProgress?.call(1.0);
      return song.copyWith(localPath: finalPath, isDownloaded: true);
    } catch (_) {
      try {
        await sink?.close();
      } catch (_) {}
      await _safeDelete(partFile);
      return null;
    } finally {
      _cancelledIds.remove(song.videoId);
    }
  }

  Future<void> _safeDelete(File? f) async {
    if (f == null) return;
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> deleteSong(String videoId) async {
    try {
      final dir = await _vaultDir();
      await _safeDelete(File('${dir.path}/track_$videoId.m4a'));
      await _safeDelete(File('${dir.path}/track_$videoId.m4a.part'));
    } catch (_) {}
  }

  void dispose() {
    _client.close();
  }
}
