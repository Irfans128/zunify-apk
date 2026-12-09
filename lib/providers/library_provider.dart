import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist_model.dart';
import '../models/song_model.dart';
import '../models/user_profile_model.dart';
import '../services/download_service.dart';
import '../services/playlist_importer_service.dart';

class TasteArtistSeed {
  final String name;
  final String thumbnailUrl;
  final String? browseId;

  const TasteArtistSeed({
    required this.name,
    this.thumbnailUrl = '',
    this.browseId,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'thumbnailUrl': thumbnailUrl,
        'browseId': browseId,
      };

  factory TasteArtistSeed.fromMap(Map<String, dynamic> m) => TasteArtistSeed(
        name: (m['name'] ?? '').toString(),
        thumbnailUrl: (m['thumbnailUrl'] ?? '').toString(),
        browseId: m['browseId']?.toString(),
      );
}

class LibraryProvider extends ChangeNotifier {
  final DownloadService _downloadService;
  final PlaylistImporterService _importerService;

  LocalUserProfile _profile = const LocalUserProfile(
    username: 'Fannz',
    bioTagline: 'Zunify Music',
  );
  bool _hasCompletedOnboarding = false;
  bool _hasCompletedTasteSetup = false;
  int _tasteVersion = 0;

  List<TasteArtistSeed> _tasteSeedArtists = [];
  List<ZunifySong> _tasteSeedSongs = [];
  List<ZunifySong> _favorites = [];
  List<ZunifySong> _downloadedSongs = [];
  List<ZunifySong> _recentlyPlayed = [];
  List<ZunifyPlaylist> _playlists = [];

  final Map<String, double> _activeDownloadProgress = {};
  final Map<String, ({int done, int total})> _playlistDownloadProgress = {};
  final Set<String> _cancelledPlaylistDownloads = {};

  LibraryProvider(this._downloadService, this._importerService);

  LocalUserProfile get profile => _profile;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get hasCompletedTasteSetup => _hasCompletedTasteSetup;
  int get tasteVersion => _tasteVersion;
  List<TasteArtistSeed> get tasteSeedArtists =>
      List.unmodifiable(_tasteSeedArtists);
  List<ZunifySong> get tasteSeedSongs => List.unmodifiable(_tasteSeedSongs);
  bool get hasTasteSeeds =>
      _tasteSeedArtists.isNotEmpty || _tasteSeedSongs.isNotEmpty;
  List<ZunifySong> get favorites => List.unmodifiable(_favorites);
  List<ZunifySong> get downloadedSongs => List.unmodifiable(_downloadedSongs);
  List<ZunifySong> get recentlyPlayed => List.unmodifiable(_recentlyPlayed);
  List<ZunifyPlaylist> get playlists => List.unmodifiable(_playlists);
  Map<String, double> get activeDownloadProgress => _activeDownloadProgress;

  ({int done, int total})? getPlaylistDownloadProgress(String playlistId) =>
      _playlistDownloadProgress[playlistId];

  bool isPlaylistDownloading(String playlistId) =>
      _playlistDownloadProgress.containsKey(playlistId);

  bool isPlaylistFullyDownloaded(ZunifyPlaylist pl) =>
      pl.songs.isNotEmpty && pl.songs.every((s) => isDownloaded(s.videoId));

  Future<void> loadLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    _hasCompletedOnboarding = prefs.getBool('onboarding_completed') ?? false;
    _hasCompletedTasteSetup = prefs.getBool('taste_setup_completed_v3') ?? false;

    final rawTasteArtists = prefs.getStringList('taste_seed_artists_v3') ?? [];
    _tasteSeedArtists = rawTasteArtists
        .map((s) {
          try {
            return TasteArtistSeed.fromMap(
              jsonDecode(s) as Map<String, dynamic>,
            );
          } catch (_) {
            return null;
          }
        })
        .whereType<TasteArtistSeed>()
        .where((a) => a.name.trim().isNotEmpty)
        .toList();

    final rawTasteSongs = prefs.getStringList('taste_seed_songs_v3') ?? [];
    _tasteSeedSongs = rawTasteSongs
        .map((s) {
          try {
            return ZunifySong.fromMap(jsonDecode(s) as Map<String, dynamic>);
          } catch (_) {
            return null;
          }
        })
        .whereType<ZunifySong>()
        .toList();

    final rawProfile = prefs.getString('local_user_profile');
    if (rawProfile != null) {
      _profile = LocalUserProfile.fromJson(jsonDecode(rawProfile) as Map<String, dynamic>);
    }

    final rawFavs = prefs.getStringList('favorite_songs') ?? [];
    _favorites = rawFavs
        .map((s) => ZunifySong.fromMap(jsonDecode(s) as Map<String, dynamic>))
        .toList();

    final rawDown = prefs.getStringList('downloaded_songs') ?? [];
    _downloadedSongs = rawDown
        .map((s) => ZunifySong.fromMap(jsonDecode(s) as Map<String, dynamic>))
        .toList();

    final rawRecent = prefs.getStringList('recently_played') ?? [];
    _recentlyPlayed = rawRecent
        .map((s) => ZunifySong.fromMap(jsonDecode(s) as Map<String, dynamic>))
        .toList();

    final rawPlaylists = prefs.getStringList('user_playlists') ?? [];
    _playlists = rawPlaylists
        .map((p) => ZunifyPlaylist.fromJson(jsonDecode(p) as Map<String, dynamic>))
        .toList();
    _sortPlaylistsByPin();

    notifyListeners();
  }

  Future<void> completeOnboarding(String username) async {
    final cleanName = username.trim().isNotEmpty ? username.trim() : 'Fannz';
    _profile = _profile.copyWith(username: cleanName, bioTagline: 'Zunify Music');
    _hasCompletedOnboarding = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_completed', true);
    await prefs.setString('local_user_profile', jsonEncode(_profile.toJson()));
  }

  Future<void> saveTastePreferences({
    required List<TasteArtistSeed> artists,
    required List<ZunifySong> songs,
  }) async {
    _tasteSeedArtists = List.from(artists);
    _tasteSeedSongs = List.from(songs);
    _hasCompletedTasteSetup = true;
    _tasteVersion++;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('taste_setup_completed_v3', true);
    await prefs.setStringList(
      'taste_seed_artists_v3',
      _tasteSeedArtists.map((e) => jsonEncode(e.toMap())).toList(),
    );
    await prefs.setStringList(
      'taste_seed_songs_v3',
      _tasteSeedSongs.map((e) => jsonEncode(e.toMap())).toList(),
    );
  }

  Future<void> markTasteSetupSkipped() async {
    _hasCompletedTasteSetup = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('taste_setup_completed_v3', true);
  }

  Future<void> updateUserProfile({
    String? username,
    String? bioTagline,
    int? avatarPresetIndex,
    String? customAvatarFilePath,
  }) async {
    _profile = _profile.copyWith(
      username: username,
      bioTagline: bioTagline,
      avatarPresetIndex: avatarPresetIndex,
      customAvatarFilePath: customAvatarFilePath,
    );
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_user_profile', jsonEncode(_profile.toJson()));
  }

  bool isFavorite(String videoId) => _favorites.any((s) => s.videoId == videoId);

  bool isDownloaded(String videoId) => _downloadedSongs.any((s) => s.videoId == videoId);

  ZunifySong? getDownloadedSong(String videoId) {
    for (final s in _downloadedSongs) {
      if (s.videoId == videoId) return s;
    }
    return null;
  }

  Future<void> toggleFavorite(ZunifySong song) async {
    final idx = _favorites.indexWhere((s) => s.videoId == song.videoId);
    if (idx >= 0) {
      _favorites.removeAt(idx);
    } else {
      _favorites.insert(0, song);
    }
    notifyListeners();
    await _saveList('favorite_songs', _favorites.map((e) => e.toMap()).toList());
  }

  Future<void> addToRecentlyPlayed(ZunifySong song) async {
    _recentlyPlayed.removeWhere((s) => s.videoId == song.videoId);
    _recentlyPlayed.insert(0, song);
    if (_recentlyPlayed.length > 25) {
      _recentlyPlayed = _recentlyPlayed.take(25).toList();
    }
    notifyListeners();
    await _saveList('recently_played', _recentlyPlayed.map((e) => e.toMap()).toList());
  }

  /// Downloads song into Private In-App Storage Vault
  Future<bool> downloadSong(ZunifySong song, {required bool highQuality}) async {
    if (isDownloaded(song.videoId) || _activeDownloadProgress.containsKey(song.videoId)) {
      return true;
    }

    _activeDownloadProgress[song.videoId] = 0.01;
    notifyListeners();

    final downloaded = await _downloadService.downloadSongToPrivateVault(
      song,
      highQuality: highQuality,
      onProgress: (p) {
        _activeDownloadProgress[song.videoId] = p;
        notifyListeners();
      },
    );

    _activeDownloadProgress.remove(song.videoId);

    if (downloaded != null) {
      _downloadedSongs.removeWhere((s) => s.videoId == song.videoId);
      _downloadedSongs.insert(0, downloaded);
      notifyListeners();
      await _saveList('downloaded_songs', _downloadedSongs.map((e) => e.toMap()).toList());
      return true;
    }

    notifyListeners();
    return false;
  }

  Future<void> removeDownloadedSong(String videoId) async {
    await _downloadService.deleteDownloadedSong(videoId);
    _downloadedSongs.removeWhere((s) => s.videoId == videoId);
    notifyListeners();
    await _saveList('downloaded_songs', _downloadedSongs.map((e) => e.toMap()).toList());
  }

  void cancelPlaylistDownload(String playlistId) {
    if (_playlistDownloadProgress.containsKey(playlistId)) {
      _cancelledPlaylistDownloads.add(playlistId);
      notifyListeners();
    }
  }

  /// Downloads all non-downloaded songs in a playlist sequentially with live progress
  Future<int> downloadEntirePlaylist(
    String playlistId, {
    bool highQuality = true,
  }) async {
    if (_playlistDownloadProgress.containsKey(playlistId)) return 0;
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return 0;

    final pending = _playlists[idx]
        .songs
        .where((s) => !isDownloaded(s.videoId))
        .toList();
    if (pending.isEmpty) return 0;

    _cancelledPlaylistDownloads.remove(playlistId);
    _playlistDownloadProgress[playlistId] = (done: 0, total: pending.length);
    notifyListeners();

    int completed = 0;
    try {
      for (final song in pending) {
        if (_cancelledPlaylistDownloads.contains(playlistId)) break;
        final ok = await downloadSong(song, highQuality: highQuality);
        if (ok) completed++;
        _playlistDownloadProgress[playlistId] = (
          done: completed,
          total: pending.length,
        );
        notifyListeners();
      }
    } finally {
      _cancelledPlaylistDownloads.remove(playlistId);
      _playlistDownloadProgress.remove(playlistId);
      notifyListeners();
    }
    return completed;
  }

  void _sortPlaylistsByPin() {
    final pinned = _playlists.where((p) => p.isPinned).toList();
    final unpinned = _playlists.where((p) => !p.isPinned).toList();
    _playlists = [...pinned, ...unpinned];
  }

  /// Create a new local playlist
  Future<void> createLocalPlaylist(String name, String description) async {
    final newPlaylist = ZunifyPlaylist(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      description: description.trim().isEmpty ? 'Playlist Lokal Zunify' : description.trim(),
      origin: PlaylistOrigin.local,
      songs: const [],
      createdAt: DateTime.now(),
    );
    _playlists.insert(0, newPlaylist);
    _sortPlaylistsByPin();
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> renamePlaylist(String playlistId, String newName) async {
    final clean = newName.trim();
    if (clean.isEmpty) return;
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    _playlists[idx] = _playlists[idx].copyWith(name: clean);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> togglePinPlaylist(String playlistId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final target = _playlists[idx];
    _playlists[idx] = target.copyWith(isPinned: !target.isPinned);
    _sortPlaylistsByPin();
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> addSongToPlaylist(String playlistId, ZunifySong song) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;

    final existing = _playlists[idx];
    if (existing.songs.any((s) => s.videoId == song.videoId)) return;

    final updatedSongs = [...existing.songs, song];
    _playlists[idx] = existing.copyWith(
      songs: updatedSongs,
      coverUrl: existing.coverUrl ?? song.highResArtUrl,
    );
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> removeSongFromPlaylist(String playlistId, String videoId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;

    final existing = _playlists[idx];
    final updatedSongs = existing.songs.where((s) => s.videoId != videoId).toList();
    _playlists[idx] = existing.copyWith(songs: updatedSongs);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> reorderPlaylistSongs(String playlistId, int oldIndex, int newIndex) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;

    final existing = _playlists[idx];
    if (oldIndex < 0 || oldIndex >= existing.songs.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= existing.songs.length) return;

    final updatedSongs = List<ZunifySong>.from(existing.songs);
    final item = updatedSongs.removeAt(oldIndex);
    updatedSongs.insert(newIndex, item);

    _playlists[idx] = existing.copyWith(songs: updatedSongs);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> deletePlaylist(String playlistId) async {
    _playlists.removeWhere((p) => p.id == playlistId);
    notifyListeners();
    await _savePlaylists();
  }

  /// Import playlist from Spotify or YouTube Music URL
  Future<ZunifyPlaylist?> importExternalPlaylist(
    String url, {
    ImportProgressCallback? onProgress,
  }) async {
    final imported = await _importerService.importFromUrl(url, onProgress: onProgress);
    if (imported != null) {
      _playlists.insert(0, imported);
      _sortPlaylistsByPin();
      notifyListeners();
      await _savePlaylists();
    }
    return imported;
  }

  Future<void> _saveList(String key, List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, items.map(jsonEncode).toList());
  }

  Future<void> _savePlaylists() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'user_playlists',
      _playlists.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }
}
