import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lyric_model.dart';
import '../models/song_model.dart';
import 'lyrics_translation_service.dart';
import 'ytmusic_service.dart';

/// Zunify Private In-App Offline Downloader
/// Uses the authenticated `ResolvedAudioStream` headers (`User-Agent`) so downloads
/// from YouTube Music never get HTTP 403.
class DownloadService {
  final YTMusicService _ytMusicService;
  final LyricsTranslationService _lyricsService;

  DownloadService(this._ytMusicService, this._lyricsService);

  Future<Directory> _getVaultDir() async {
    final base = await getApplicationSupportDirectory();
    final vault = Directory(p.join(base.path, 'zunify_private_vault'));
    if (!await vault.exists()) {
      await vault.create(recursive: true);
    }
    return vault;
  }

  Future<ZunifySong?> downloadSongToPrivateVault(
    ZunifySong song, {
    required bool highQuality,
    bool? preferLossless,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final vaultDir = await _getVaultDir();
      bool useLossless = preferLossless ?? false;
      if (preferLossless == null) {
        try {
          final prefs = await SharedPreferences.getInstance();
          useLossless = prefs.getString('audio_quality_tier_v2') == 'lossless';
        } catch (_) {}
      }
      // Download in direct 16-bit FLAC (preferHiRes: false so we save a real single .flac file, not DASH .mpd)
      final resolvedStream = await _ytMusicService.resolveAudioStream(
        song.videoId,
        highQuality: true,
        qualityTier: useLossless ? 'lossless' : 'high',
        song: song,
        preferHiRes: false,
      );
      if (resolvedStream == null ||
          resolvedStream.isDashManifest ||
          resolvedStream.mimeType.toLowerCase().contains('mpegurl') ||
          resolvedStream.url.toString().contains('.m3u8')) {
        return null;
      }

      final ext = switch (resolvedStream.fileExtension) {
        'flac' => 'flac',
        'webm' => 'webm',
        'opus' => 'opus',
        _ => 'm4a',
      };
      final audioPath = p.join(vaultDir.path, 'track_${song.videoId}.$ext');
      final tempPath =
          p.join(vaultDir.path, 'track_${song.videoId}_${DateTime.now().microsecondsSinceEpoch}.part');
      final artPath = p.join(vaultDir.path, 'art_${song.videoId}.jpg');
      final lyricsPath = p.join(vaultDir.path, 'lyrics_${song.videoId}.json');

      // Clean up any stale interrupted .part files older than 30 min
      await _cleanupStalePartFiles(vaultDir);

      // 1. Atomic stream download to .part file with timeout, leak-free sink cleanup & truncation guard
      final client = http.Client();
      final tempFile = File(tempPath);
      IOSink? sink;
      try {
        final request = http.Request('GET', resolvedStream.url);
        request.headers.addAll(resolvedStream.headers);

        final streamedResponse =
            await client.send(request).timeout(const Duration(seconds: 20));
        if (streamedResponse.statusCode < 200 ||
            streamedResponse.statusCode >= 300) {
          return null;
        }

        final totalBytes = streamedResponse.contentLength ?? 0;
        const maxBytes = 150 * 1024 * 1024; // 150 MB safety cap
        if (totalBytes > maxBytes) return null;

        int receivedBytes = 0;
        final activeSink = tempFile.openWrite();
        sink = activeSink;

        await for (final chunk
            in streamedResponse.stream.timeout(const Duration(seconds: 25))) {
          receivedBytes += chunk.length;
          if (receivedBytes > maxBytes) {
            await activeSink.close();
            sink = null;
            if (await tempFile.exists()) await tempFile.delete();
            return null;
          }
          activeSink.add(chunk);
          if (totalBytes > 0) {
            onProgress?.call((receivedBytes / totalBytes).clamp(0.0, 0.95));
          }
        }
        await activeSink.flush();
        await activeSink.close();
        sink = null;

        // Reject empty or truncated partial downloads so corrupt tracks never enter offline vault
        final minExpected =
            totalBytes > 0 ? (totalBytes * 0.96).round() : 16 * 1024;
        if (receivedBytes < 16 * 1024 || receivedBytes < minExpected) {
          if (await tempFile.exists()) await tempFile.delete();
          return null;
        }

        // Remove any previous variant with different extension (e.g. upgrading m4a -> flac/webm)
        for (final oldExt in const ['m4a', 'flac', 'webm', 'opus']) {
          if (oldExt != ext) {
            final oldFile = File(p.join(vaultDir.path, 'track_${song.videoId}.$oldExt'));
            if (await oldFile.exists()) await oldFile.delete();
          }
        }
        final audioFile = File(audioPath);
        if (await audioFile.exists()) await audioFile.delete();
        await tempFile.rename(audioPath);
      } catch (_) {
        try {
          await sink?.close();
        } catch (_) {}
        try {
          if (await tempFile.exists()) await tempFile.delete();
        } catch (_) {}
        return null;
      } finally {
        client.close();
      }

      // 2. Cache high-res album art locally
      String? savedArtPath;
      try {
        final artRes = await http
            .get(Uri.parse(song.highResArtUrl))
            .timeout(const Duration(seconds: 8));
        if (artRes.statusCode == 200) {
          final artFile = File(artPath);
          await artFile.writeAsBytes(artRes.bodyBytes);
          savedArtPath = artPath;
        }
      } catch (_) {}

      // 3. Cache synced + translated lyrics locally
      try {
        final syncedLyrics = await _lyricsService.fetchSyncedBilingualLyrics(song);
        final lyricsFile = File(lyricsPath);
        await lyricsFile.writeAsString(jsonEncode(syncedLyrics.toJson()));
      } catch (_) {}

      onProgress?.call(1.0);

      return song.copyWith(
        localFilePath: audioPath,
        localArtPath: savedArtPath,
        isDownloaded: true,
        audioBitrateKbps: resolvedStream.bitrateKbps,
      );
    } catch (_) {
      return null;
    }
  }

  Future<SyncedLyrics?> getOfflineCachedLyrics(String videoId) async {
    try {
      final vaultDir = await _getVaultDir();
      final lyricsFile = File(p.join(vaultDir.path, 'lyrics_$videoId.json'));
      if (await lyricsFile.exists()) {
        final raw = await lyricsFile.readAsString();
        return SyncedLyrics.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _cleanupStalePartFiles(Directory vaultDir) async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(minutes: 30));
      await for (final entity in vaultDir.list()) {
        if (entity is File && entity.path.endsWith('.part')) {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoff)) {
            await entity.delete();
          }
        }
      }
    } catch (_) {}
  }

  Future<void> deleteDownloadedSong(String videoId) async {
    try {
      final vaultDir = await _getVaultDir();
      for (final name in [
        'track_$videoId.m4a',
        'track_$videoId.flac',
        'track_$videoId.webm',
        'track_$videoId.opus',
        'art_$videoId.jpg',
        'lyrics_$videoId.json',
      ]) {
        final f = File(p.join(vaultDir.path, name));
        if (await f.exists()) {
          await f.delete();
        }
      }
    } catch (_) {}
  }
}
