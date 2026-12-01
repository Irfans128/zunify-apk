import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../models/lite_song.dart';
import '../state/zunifyg_controller.dart';

// Handcrafted OLED Dark & Neutral Graphite Palette
// Zero GPU blur, zero shadow bloat, zero neon-border clutter.
const Color _kBg = Color(0xFF000000);
const Color _kSurface = Color(0xFF111114);
const Color _kSurfaceRaised = Color(0xFF1A1A1F);
const Color _kHairline = Color(0xFF222228);
const Color _kAccent = Color(0xFF1ED760);
const Color _kText = Color(0xFFF5F5F7);
const Color _kTextSub = Color(0xFF8A8A94);
const Color _kDanger = Color(0xFFFF5C5C);

const List<FontFeature> _kTabular = [FontFeature.tabularFigures()];

class HomeShell extends StatefulWidget {
  final ZunifyGController controller;

  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tabIndex = 0; // 0 = Cari, 1 = Pustaka
  bool _isForeground = true;

  final TextEditingController _searchCtrl = TextEditingController();
  final ValueNotifier<bool> _hasSearchText = ValueNotifier<bool>(false);
  Timer? _suggestDebounce;
  List<String> _suggestions = [];
  List<LiteSong> _searchResults = [];
  String _lastQuery = '';
  bool _searching = false;
  bool _hasSearched = false;
  bool _searchFailed = false;
  int _searchSeq = 0;
  int _suggestSeq = 0;

  ZunifyGController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.errorMessageNotifier.addListener(_onControllerError);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.errorMessageNotifier.removeListener(_onControllerError);
    _suggestDebounce?.cancel();
    _searchCtrl.dispose();
    _hasSearchText.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final fg = state == AppLifecycleState.resumed;
    if (fg != _isForeground && mounted) {
      setState(() => _isForeground = fg);
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // Purge decoded image memory immediately so games get maximum free RAM
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      _c.onAppBackgrounded();
    }
  }

  void _onControllerError() {
    final msg = _c.errorMessageNotifier.value;
    if (msg == null || msg.isEmpty || !mounted) return;
    _c.clearErrorMessage();
    _showToast(msg);
  }

  void _showToast(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        duration: const Duration(milliseconds: 2000),
        backgroundColor: _kSurfaceRaised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Text(
          message,
          style: const TextStyle(color: _kText, fontSize: 12.5),
        ),
      ),
    );
  }

  void _onSearchChanged(String val) {
    _suggestDebounce?.cancel();
    final trimmed = val.trim();
    _hasSearchText.value = trimmed.isNotEmpty;

    if (trimmed.isEmpty) {
      _suggestSeq++;
      _searchSeq++;
      setState(() {
        _suggestions = [];
        _searchResults = [];
        _lastQuery = '';
        _searching = false;
        _hasSearched = false;
        _searchFailed = false;
      });
      return;
    }

    final seq = ++_suggestSeq;
    _suggestDebounce = Timer(const Duration(milliseconds: 260), () async {
      final list = await _c.ytm.getSuggestions(trimmed);
      if (!mounted || seq != _suggestSeq) return;
      if (_searchCtrl.text.trim() != trimmed) return;
      setState(() => _suggestions = list);
    });
  }

  Future<void> _runSearch(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    _suggestDebounce?.cancel();
    _suggestSeq++;
    final seq = ++_searchSeq;

    FocusScope.of(context).unfocus();
    if (_searchCtrl.text != q) {
      _searchCtrl.value = TextEditingValue(
        text: q,
        selection: TextSelection.collapsed(offset: q.length),
      );
    }
    _hasSearchText.value = true;

    setState(() {
      _searching = true;
      _hasSearched = true;
      _searchFailed = false;
      _lastQuery = q;
      _suggestions = [];
    });
    unawaited(_c.addSearchHistory(q));

    final list = await _c.ytm.searchSongs(q, limit: 20);
    if (!mounted || seq != _searchSeq) return;
    setState(() {
      _searchResults = list;
      _searching = false;
      _searchFailed = list.isEmpty && _c.ytm.lastSearchHadError;
    });
  }

  Future<void> _toggleGameMix() async {
    await _c.toggleGameMixMode();
    _showToast(
      _c.gameMixMode
          ? 'Mode Game aktif — musik tetap jalan bareng game'
          : 'Mode Game mati — jeda otomatis saat app lain bersuara',
    );
  }

  void _openAudioSettingsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: _c,
        builder: (_, __) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 34,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _kHairline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Audio & Kualitas',
                  style: TextStyle(
                    color: _kText,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 14),
                _qualityOption(
                  ctx,
                  tier: 'low',
                  title: 'Hemat',
                  rate: '64 kbps',
                  subtitle: 'Ping paling stabil & file offline terkecil',
                ),
                const SizedBox(height: 6),
                _qualityOption(
                  ctx,
                  tier: 'standard',
                  title: 'Normal',
                  rate: '128 kbps',
                  subtitle: 'Seimbang untuk musik harian',
                ),
                const SizedBox(height: 6),
                _qualityOption(
                  ctx,
                  tier: 'high',
                  title: 'Tinggi',
                  rate: '160 kbps',
                  subtitle: 'Detail penuh saat Wi-Fi stabil',
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(color: _kHairline, height: 1),
                ),
                _sheetToggleRow(
                  title: 'Mode Game (Mix Audio)',
                  subtitle: 'Musik tetap jalan saat buka game & open-mic',
                  value: _c.gameMixMode,
                  onChanged: (_) => _c.toggleGameMixMode(),
                ),
                const SizedBox(height: 12),
                _sheetToggleRow(
                  title: 'Auto Radio',
                  subtitle: 'Lanjutkan lagu serupa saat antrean habis',
                  value: _c.autoRadioEnabled,
                  onChanged: (_) => _c.toggleAutoRadio(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetToggleRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _kText,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(color: _kTextSub, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch(
          value: value,
          activeColor: Colors.black,
          activeTrackColor: _kAccent,
          inactiveThumbColor: _kTextSub,
          inactiveTrackColor: _kSurfaceRaised,
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _qualityOption(
    BuildContext ctx, {
    required String tier,
    required String title,
    required String rate,
    required String subtitle,
  }) {
    final sel = _c.qualityTier == tier;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        _c.setQualityTier(tier);
        Navigator.pop(ctx);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: sel ? _kSurfaceRaised : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: sel ? _kText : _kText.withOpacity(0.9),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        rate,
                        style: TextStyle(
                          color: sel ? _kAccent : _kTextSub,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: _kTabular,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: _kTextSub, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(
              sel ? Icons.check_rounded : Icons.circle_outlined,
              color: sel ? _kAccent : _kHairline,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmDelete({
    required String title,
    required String message,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _kSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: const TextStyle(
            color: _kText,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(color: _kTextSub, fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: _kTextSub)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(color: _kDanger, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _openAddToPlaylist(LiteSong song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _kSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: _c,
        builder: (_, __) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 34,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _kHairline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Simpan ke Playlist',
                        style: TextStyle(
                          color: _kText,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showCreatePlaylistDialog(songToAdd: song);
                      },
                      child: const Text(
                        '+ Baru',
                        style: TextStyle(
                          color: _kAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_c.playlists.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Belum ada playlist. Buat satu dulu untuk menyimpan lagu.',
                      style: TextStyle(color: _kTextSub, fontSize: 13),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _c.playlists.length,
                      itemBuilder: (_, i) {
                        final pl = _c.playlists[i];
                        final exists =
                            pl.songs.any((s) => s.videoId == song.videoId);
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: _kSurfaceRaised,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.queue_music_rounded,
                              color: _kTextSub,
                              size: 19,
                            ),
                          ),
                          title: Text(
                            pl.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _kText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${pl.songs.length} lagu',
                            style: const TextStyle(
                              color: _kTextSub,
                              fontSize: 12,
                            ),
                          ),
                          trailing: exists
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: _kAccent,
                                  size: 19,
                                )
                              : null,
                          onTap: () async {
                            final ok = await _c.addSongToPlaylist(pl.id, song);
                            if (ctx.mounted) Navigator.pop(ctx);
                            _showToast(
                              ok
                                  ? 'Ditambahkan ke "${pl.name}"'
                                  : 'Sudah ada di "${pl.name}"',
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog({LiteSong? songToAdd}) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _CreatePlaylistDialog(),
    );
    if (name == null || name.isEmpty) return;
    await _c.createPlaylist(name);
    if (songToAdd != null && _c.playlists.isNotEmpty) {
      await _c.addSongToPlaylist(_c.playlists.first.id, songToAdd);
      _showToast('Disimpan ke "$name"');
    }
  }

  void _openOfflineSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.80,
        maxChildSize: 0.94,
        minChildSize: 0.45,
        builder: (_, scrollCtrl) => ListenableBuilder(
          listenable: _c,
          builder: (_, __) {
            final songs = _c.downloadedSongs;
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 34,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _kHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Lagu Offline',
                              style: TextStyle(
                                color: _kText,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${songs.length} lagu • putar tanpa kuota',
                              style: const TextStyle(
                                color: _kTextSub,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (songs.isNotEmpty)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _kText,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () {
                            _c.playSong(songs.first, queueList: songs);
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text(
                            'Putar',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(color: _kHairline, height: 1),
                Expanded(
                  child: songs.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada lagu tersimpan.\nUnduh lagu lewat ikon panah di daftar pencarian.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _kTextSub,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollCtrl,
                          itemExtent: 64,
                          cacheExtent: 256,
                          itemCount: songs.length,
                          itemBuilder: (_, i) {
                            final s = songs[i];
                            return _SongRow(
                              song: s,
                              controller: _c,
                              onTap: () => _c.playSong(s, queueList: songs),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: _kTextSub,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  final ok = await _confirmDelete(
                                    title: 'Hapus lagu offline?',
                                    message:
                                        '"${s.title}" akan dihapus dari penyimpanan HP.',
                                  );
                                  if (ok) await _c.deleteDownload(s.videoId);
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openPlaylistDetail(String playlistId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.80,
        maxChildSize: 0.94,
        minChildSize: 0.45,
        builder: (_, scrollCtrl) => ListenableBuilder(
          listenable: _c,
          builder: (_, __) {
            final idx = _c.playlists.indexWhere((p) => p.id == playlistId);
            if (idx < 0) {
              return const Center(
                child: Text(
                  'Playlist telah dihapus',
                  style: TextStyle(color: _kTextSub),
                ),
              );
            }
            final pl = _c.playlists[idx];
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 34,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _kHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pl.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _kText,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${pl.songs.length} lagu',
                              style: const TextStyle(
                                color: _kTextSub,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (pl.songs.isNotEmpty)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _kText,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () {
                            _c.playSong(pl.songs.first, queueList: pl.songs);
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text(
                            'Putar',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(color: _kHairline, height: 1),
                Expanded(
                  child: pl.songs.isEmpty
                      ? const Center(
                          child: Text(
                            'Playlist masih kosong.\nCari lagu lalu tap ikon "+" untuk menambahkan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _kTextSub,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollCtrl,
                          itemExtent: 64,
                          cacheExtent: 256,
                          itemCount: pl.songs.length,
                          itemBuilder: (_, i) {
                            final song = pl.songs[i];
                            return _SongRow(
                              song: song,
                              controller: _c,
                              onTap: () =>
                                  _c.playSong(song, queueList: pl.songs),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.remove_circle_outline_rounded,
                                  color: _kTextSub,
                                  size: 20,
                                ),
                                onPressed: () => _c.removeSongFromPlaylist(
                                  pl.id,
                                  song.videoId,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openPlayerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _kSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _NowPlayingSheet(
        controller: _c,
        onAddToPlaylist: _openAddToPlaylist,
      ),
    );
  }

  Widget _buildSearchTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: TextField(
            controller: _searchCtrl,
            style: const TextStyle(color: _kText, fontSize: 14.5),
            textInputAction: TextInputAction.search,
            onChanged: _onSearchChanged,
            onSubmitted: _runSearch,
            decoration: InputDecoration(
              hintText: 'Cari lagu atau artis',
              hintStyle: const TextStyle(color: _kTextSub, fontSize: 14),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: _kTextSub,
                size: 20,
              ),
              suffixIcon: ValueListenableBuilder<bool>(
                valueListenable: _hasSearchText,
                builder: (_, hasText, __) => hasText
                    ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: _kTextSub,
                          size: 18,
                        ),
                        onPressed: () {
                          _searchCtrl.clear();
                          _onSearchChanged('');
                        },
                      )
                    : const SizedBox.shrink(),
              ),
              filled: true,
              fillColor: _kSurface,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _kHairline, width: 1),
              ),
            ),
          ),
        ),
        Expanded(child: _buildSearchBody()),
      ],
    );
  }

  Widget _buildSearchBody() {
    if (_searching) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(color: _kText, strokeWidth: 2),
        ),
      );
    }

    if (_suggestions.isNotEmpty) {
      return ListView.builder(
        itemExtent: 46,
        itemCount: _suggestions.length,
        itemBuilder: (_, i) {
          final sug = _suggestions[i];
          return InkWell(
            onTap: () => _runSearch(sug),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  const Icon(
                    Icons.north_west_rounded,
                    color: _kTextSub,
                    size: 16,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      sug,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _kText, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    if (_searchResults.isNotEmpty) {
      return ListView.builder(
        itemExtent: 64,
        cacheExtent: 256,
        itemCount: _searchResults.length,
        itemBuilder: (_, i) {
          final s = _searchResults[i];
          return _SongRow(
            song: s,
            controller: _c,
            onTap: () => _c.playSong(s),
            onAddToPlaylist: () => _openAddToPlaylist(s),
          );
        },
      );
    }

    if (_hasSearched) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _searchFailed
                    ? Icons.wifi_off_rounded
                    : Icons.search_off_rounded,
                color: _kTextSub,
                size: 32,
              ),
              const SizedBox(height: 10),
              Text(
                _searchFailed
                    ? 'Koneksi bermasalah'
                    : 'Tidak ditemukan hasil untuk "$_lastQuery"',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _kText,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_searchFailed) ...[
                const SizedBox(height: 12),
                TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: _kSurfaceRaised,
                    foregroundColor: _kText,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => _runSearch(_lastQuery),
                  child: const Text(
                    'Coba lagi',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // Idle Search Screen: clean search history only (zero AI hype cards)
    return ListenableBuilder(
      listenable: _c,
      builder: (_, __) {
        final history = _c.searchHistory;
        if (history.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 40),
              child: Text(
                'Ketik judul lagu atau nama artis',
                style: TextStyle(color: _kTextSub, fontSize: 13.5),
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Terakhir dicari',
                  style: TextStyle(
                    color: _kTextSub,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
                GestureDetector(
                  onTap: _c.clearSearchHistory,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Hapus',
                      style: TextStyle(
                        color: _kTextSub,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final h in history)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _runSearch(h),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        color: _kTextSub,
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          h,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _kText, fontSize: 14),
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _c.removeSearchHistory(h),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.close_rounded,
                            color: _kTextSub,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildLibraryTab() {
    return ListenableBuilder(
      listenable: _c,
      builder: (_, __) {
        final dlSongs = _c.downloadedSongs;
        final playlists = _c.playlists;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
          children: [
            // Offline Vault Row (clean tonal card, direct 1-tap play)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _openOfflineSheet,
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                decoration: BoxDecoration(
                  color: _kSurface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _kSurfaceRaised,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.offline_pin_rounded,
                        color: _kAccent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Lagu Offline',
                            style: TextStyle(
                              color: _kText,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dlSongs.isEmpty
                                ? 'Belum ada lagu tersimpan'
                                : '${dlSongs.length} lagu • 0 kuota',
                            style: const TextStyle(
                              color: _kTextSub,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (dlSongs.isNotEmpty)
                      IconButton(
                        tooltip: 'Putar semua offline',
                        icon: const Icon(
                          Icons.play_circle_filled_rounded,
                          color: _kText,
                          size: 30,
                        ),
                        onPressed: () =>
                            _c.playSong(dlSongs.first, queueList: dlSongs),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: _kTextSub,
                          size: 20,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Playlist',
                    style: TextStyle(
                      color: _kText,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _showCreatePlaylistDialog(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _kSurfaceRaised,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, color: _kText, size: 16),
                        SizedBox(width: 4),
                        Text(
                          'Baru',
                          style: TextStyle(
                            color: _kText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Text(
                  'Belum ada playlist.\nTap "+ Baru" untuk membuat daftar lagu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _kTextSub,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              )
            else
              for (final pl in playlists)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openPlaylistDetail(pl.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: _kSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.queue_music_rounded,
                            color: _kTextSub,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pl.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _kText,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${pl.songs.length} lagu',
                                style: const TextStyle(
                                  color: _kTextSub,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (pl.songs.isNotEmpty)
                          IconButton(
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              color: _kText,
                              size: 24,
                            ),
                            onPressed: () =>
                                _c.playSong(pl.songs.first, queueList: pl.songs),
                          ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: _kTextSub,
                            size: 20,
                          ),
                          onPressed: () async {
                            final ok = await _confirmDelete(
                              title: 'Hapus playlist?',
                              message:
                                  'Playlist "${pl.name}" akan dihapus permanen.',
                            );
                            if (ok) await _c.deletePlaylist(pl.id);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 52,
        titleSpacing: 16,
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Zunify',
                style: TextStyle(
                  color: _kText,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              TextSpan(
                text: 'G',
                style: TextStyle(
                  color: _kAccent,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        actions: [
          ListenableBuilder(
            listenable: _c,
            builder: (_, __) {
              final mixOn = _c.gameMixMode;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: _toggleGameMix,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: mixOn ? _kSurfaceRaised : _kSurface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: mixOn ? _kAccent : _kTextSub,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Game Mix',
                            style: TextStyle(
                              color: mixOn ? _kText : _kTextSub,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _openAudioSettingsSheet,
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _kSurface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        _c.qualityShortLabel,
                        style: const TextStyle(
                          color: _kText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: _kTabular,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                _buildSearchTab(),
                _buildLibraryTab(),
              ],
            ),
          ),
          _MiniPlayerBar(
            controller: _c,
            isForeground: _isForeground,
            onOpenFull: _openPlayerSheet,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        height: 54 + bottomPad,
        padding: EdgeInsets.only(bottom: bottomPad),
        decoration: const BoxDecoration(
          color: Color(0xFF0A0A0D),
          border: Border(top: BorderSide(color: _kHairline, width: 0.7)),
        ),
        child: Row(
          children: [
            _navItem(0, Icons.search_rounded, 'Cari'),
            _navItem(1, Icons.library_music_rounded, 'Pustaka'),
          ],
        ),
      ),
    );
  }

  Widget _navItem(int idx, IconData icon, String label) {
    final sel = _tabIndex == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tabIndex = idx),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: sel ? _kText : _kTextSub, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: sel ? _kText : _kTextSub,
                fontSize: 10.5,
                fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreatePlaylistDialog extends StatefulWidget {
  const _CreatePlaylistDialog();

  @override
  State<_CreatePlaylistDialog> createState() => _CreatePlaylistDialogState();
}

class _CreatePlaylistDialogState extends State<_CreatePlaylistDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _ctrl.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _kSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text(
        'Playlist Baru',
        style: TextStyle(
          color: _kText,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        style: const TextStyle(color: _kText, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Contoh: Push Rank',
          hintStyle: const TextStyle(color: _kTextSub),
          filled: true,
          fillColor: _kSurfaceRaised,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal', style: TextStyle(color: _kTextSub)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _kText,
            foregroundColor: Colors.black,
            shape: const StadiumBorder(),
          ),
          onPressed: _submit,
          child: const Text(
            'Buat',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _SongRow extends StatelessWidget {
  final LiteSong song;
  final ZunifyGController controller;
  final VoidCallback onTap;
  final VoidCallback? onAddToPlaylist;
  final Widget? trailing;

  const _SongRow({
    required this.song,
    required this.controller,
    required this.onTap,
    this.onAddToPlaylist,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: controller,
        builder: (_, __) {
          final isActive = controller.currentSong?.videoId == song.videoId;
          final isDl = controller.isDownloaded(song.videoId);

          return InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 46,
                      height: 46,
                      color: _kSurfaceRaised,
                      child: song.thumbnailUrl.isNotEmpty
                          ? Image.network(
                              song.thumbnailUrl,
                              width: 46,
                              height: 46,
                              fit: BoxFit.cover,
                              cacheWidth: 96,
                              cacheHeight: 96,
                              filterQuality: FilterQuality.low,
                              gaplessPlayback: true,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.music_note_rounded,
                                color: _kTextSub,
                                size: 20,
                              ),
                            )
                          : const Icon(
                              Icons.music_note_rounded,
                              color: _kTextSub,
                              size: 20,
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isActive ? _kAccent : _kText,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (isDl) ...[
                              const Icon(
                                Icons.offline_pin_rounded,
                                color: _kAccent,
                                size: 13,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: Text(
                                '${song.artist} · ${song.formattedDuration}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _kTextSub,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (trailing != null)
                    trailing!
                  else ...[
                    _DownloadIconButton(
                      song: song,
                      controller: controller,
                      isDownloaded: isDl,
                      size: 20,
                    ),
                    if (onAddToPlaylist != null)
                      IconButton(
                        icon: const Icon(
                          Icons.playlist_add_rounded,
                          color: _kTextSub,
                          size: 21,
                        ),
                        onPressed: onAddToPlaylist,
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Isolated listener for download progress so downloading never rebuilds rows.
class _DownloadIconButton extends StatelessWidget {
  final LiteSong song;
  final ZunifyGController controller;
  final bool isDownloaded;
  final double size;
  final Color idleColor;

  const _DownloadIconButton({
    required this.song,
    required this.controller,
    required this.isDownloaded,
    this.size = 20,
    this.idleColor = _kTextSub,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, double>>(
      valueListenable: controller.downloadProgressNotifier,
      builder: (_, progMap, __) {
        final prog = progMap[song.videoId];
        if (prog != null) {
          return IconButton(
            tooltip: 'Batalkan unduhan',
            onPressed: () => controller.cancelDownload(song.videoId),
            icon: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                value: prog > 0.05 ? prog : null,
                color: _kAccent,
                backgroundColor: _kHairline,
                strokeWidth: 2,
              ),
            ),
          );
        }
        return IconButton(
          tooltip: isDownloaded ? 'Tersimpan offline' : 'Unduh offline',
          icon: Icon(
            isDownloaded
                ? Icons.download_done_rounded
                : Icons.arrow_circle_down_rounded,
            color: isDownloaded ? _kAccent : idleColor,
            size: size,
          ),
          onPressed: () {
            if (!isDownloaded) controller.downloadSong(song);
          },
        );
      },
    );
  }
}

class _MiniPlayerBar extends StatelessWidget {
  final ZunifyGController controller;
  final bool isForeground;
  final VoidCallback onOpenFull;

  const _MiniPlayerBar({
    required this.controller,
    required this.isForeground,
    required this.onOpenFull,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: controller,
        builder: (_, __) {
          final song = controller.currentSong;
          if (song == null) return const SizedBox.shrink();
          final offline = controller.isDownloaded(song.videoId);

          return GestureDetector(
            onTap: onOpenFull,
            child: Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              decoration: BoxDecoration(
                color: _kSurfaceRaised,
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isForeground)
                    StreamBuilder<Duration>(
                      stream: controller.player.positionStream,
                      builder: (_, snap) {
                        final pos = controller.isPendingResume
                            ? controller.position
                            : (snap.data ?? controller.position);
                        final total = controller.duration.inMilliseconds;
                        final frac = total > 0
                            ? (pos.inMilliseconds / total).clamp(0.0, 1.0)
                            : 0.0;
                        return LinearProgressIndicator(
                          value: frac,
                          minHeight: 2,
                          backgroundColor: Colors.transparent,
                          valueColor: const AlwaysStoppedAnimation(_kAccent),
                        );
                      },
                    )
                  else
                    const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 7, 4, 7),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            width: 40,
                            height: 40,
                            color: _kSurface,
                            child: song.thumbnailUrl.isNotEmpty
                                ? Image.network(
                                    song.thumbnailUrl,
                                    width: 40,
                                    height: 40,
                                    fit: BoxFit.cover,
                                    cacheWidth: 96,
                                    cacheHeight: 96,
                                    filterQuality: FilterQuality.low,
                                    gaplessPlayback: true,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.music_note_rounded,
                                      color: _kTextSub,
                                      size: 18,
                                    ),
                                  )
                                : const Icon(
                                    Icons.music_note_rounded,
                                    color: _kTextSub,
                                    size: 18,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _kText,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                offline
                                    ? '${song.artist} · Offline'
                                    : '${song.artist} · ${controller.activeBitrateKbps}k',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _kTextSub,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (controller.isLoading)
                          const Padding(
                            padding: EdgeInsets.all(11),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: _kText,
                                strokeWidth: 2,
                              ),
                            ),
                          )
                        else
                          IconButton(
                            icon: Icon(
                              controller.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: _kText,
                              size: 27,
                            ),
                            onPressed: controller.togglePlayPause,
                          ),
                        IconButton(
                          icon: const Icon(
                            Icons.skip_next_rounded,
                            color: _kText,
                            size: 24,
                          ),
                          onPressed: controller.playNext,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NowPlayingSheet extends StatefulWidget {
  final ZunifyGController controller;
  final void Function(LiteSong song) onAddToPlaylist;

  const _NowPlayingSheet({
    required this.controller,
    required this.onAddToPlaylist,
  });

  @override
  State<_NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends State<_NowPlayingSheet> {
  bool _showQueue = false;
  double? _draggingMs;

  ZunifyGController get _c => widget.controller;

  String _fmt(Duration d) {
    final total = d.inSeconds.clamp(0, 86400);
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.90;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: ListenableBuilder(
        listenable: _c,
        builder: (_, __) {
          final song = _c.currentSong;
          if (song == null) return const SizedBox.shrink();
          final isDl = _c.isDownloaded(song.videoId);

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _kHairline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Artwork + Track Info + Actions
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 72,
                          height: 72,
                          color: _kSurfaceRaised,
                          child: song.thumbnailUrl.isNotEmpty
                              ? Image.network(
                                  song.thumbnailUrl,
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  cacheWidth: 160,
                                  cacheHeight: 160,
                                  gaplessPlayback: true,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.music_note_rounded,
                                    color: _kTextSub,
                                    size: 28,
                                  ),
                                )
                              : const Icon(
                                  Icons.music_note_rounded,
                                  color: _kTextSub,
                                  size: 28,
                                ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _kText,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              song.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _kTextSub,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                if (_c.gameMixMode) ...[
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: _kAccent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Expanded(
                                  child: Text(
                                    isDl
                                        ? 'Offline · 0 kuota'
                                        : '${_c.activeBitrateKbps} kbps · ${_c.qualityLabelFull}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _kTextSub,
                                      fontSize: 11.5,
                                      fontFeatures: _kTabular,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _DownloadIconButton(
                        song: song,
                        controller: _c,
                        isDownloaded: isDl,
                        size: 23,
                        idleColor: _kText,
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.playlist_add_rounded,
                          color: _kText,
                          size: 24,
                        ),
                        onPressed: () => widget.onAddToPlaylist(song),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Zero-stutter seekbar
                  StreamBuilder<Duration>(
                    stream: _c.player.positionStream,
                    builder: (_, snap) {
                      final pos = _c.isPendingResume
                          ? _c.position
                          : (snap.data ?? _c.position);
                      final dur = _c.duration;
                      final maxMs = dur.inMilliseconds > 0
                          ? dur.inMilliseconds.toDouble()
                          : 1.0;
                      final curMs =
                          (_draggingMs ?? pos.inMilliseconds.toDouble())
                              .clamp(0.0, maxMs);
                      final shownPos = Duration(milliseconds: curMs.round());

                      return Column(
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 5.5,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 12,
                              ),
                              activeTrackColor: _kText,
                              inactiveTrackColor: _kHairline,
                              thumbColor: _kText,
                            ),
                            child: Slider(
                              value: curMs,
                              max: maxMs,
                              onChanged: (v) => setState(() => _draggingMs = v),
                              onChangeEnd: (v) async {
                                await _c.seek(Duration(milliseconds: v.round()));
                                if (mounted) {
                                  setState(() => _draggingMs = null);
                                }
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _fmt(shownPos),
                                  style: const TextStyle(
                                    color: _kTextSub,
                                    fontSize: 11,
                                    fontFeatures: _kTabular,
                                  ),
                                ),
                                Text(
                                  _fmt(dur),
                                  style: const TextStyle(
                                    color: _kTextSub,
                                    fontSize: 11,
                                    fontFeatures: _kTabular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  // Transport controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        tooltip: _c.repeatLabel,
                        icon: Icon(
                          _c.repeatMode == 2
                              ? Icons.repeat_one_rounded
                              : Icons.repeat_rounded,
                          color: _c.repeatMode == 0 ? _kTextSub : _kAccent,
                          size: 22,
                        ),
                        onPressed: _c.cycleRepeatMode,
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.skip_previous_rounded,
                          color: _kText,
                          size: 34,
                        ),
                        onPressed: _c.playPrevious,
                      ),
                      Container(
                        width: 58,
                        height: 58,
                        decoration: const BoxDecoration(
                          color: _kText,
                          shape: BoxShape.circle,
                        ),
                        child: _c.isLoading
                            ? const Padding(
                                padding: EdgeInsets.all(17),
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 2.4,
                                ),
                              )
                            : IconButton(
                                icon: Icon(
                                  _c.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.black,
                                  size: 32,
                                ),
                                onPressed: _c.togglePlayPause,
                              ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.skip_next_rounded,
                          color: _kText,
                          size: 34,
                        ),
                        onPressed: _c.playNext,
                      ),
                      IconButton(
                        tooltip: 'Auto Radio',
                        icon: Icon(
                          Icons.all_inclusive_rounded,
                          color: _c.autoRadioEnabled ? _kAccent : _kTextSub,
                          size: 22,
                        ),
                        onPressed: _c.toggleAutoRadio,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Independent Music Volume Mixer (for balancing music vs game SFX)
                  _VolumeMixerCard(controller: _c),
                  const SizedBox(height: 12),
                  // Unified segmented quality selector
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: _kBg,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Row(
                      children: [
                        _tierSegment('low', 'Hemat 64k'),
                        _tierSegment('standard', 'Normal 128k'),
                        _tierSegment('high', 'Tinggi 160k'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Expandable queue header
                  InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => setState(() => _showQueue = !_showQueue),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: _kSurfaceRaised,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.queue_music_rounded,
                            color: _kTextSub,
                            size: 18,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              _c.isFetchingRadio
                                  ? 'Menyiapkan antrean berikutnya...'
                                  : 'Antrean (${_c.queue.length} lagu)',
                              style: const TextStyle(
                                color: _kText,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            _showQueue
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.keyboard_arrow_up_rounded,
                            color: _kTextSub,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showQueue) ...[
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemExtent: 52,
                        itemCount: _c.queue.length,
                        itemBuilder: (_, i) {
                          final qSong = _c.queue[i];
                          final isCur = i == _c.currentIndex;
                          return InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _c.playAtIndex(i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    child: Text(
                                      '${i + 1}',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: isCur ? _kAccent : _kTextSub,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: _kTabular,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          qSong.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isCur ? _kAccent : _kText,
                                            fontSize: 13,
                                            fontWeight: isCur
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          qSong.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _kTextSub,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isCur)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 10),
                                      child: Icon(
                                        Icons.graphic_eq_rounded,
                                        color: _kAccent,
                                        size: 18,
                                      ),
                                    )
                                  else
                                    IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        color: _kTextSub,
                                        size: 16,
                                      ),
                                      onPressed: () => _c.removeFromQueue(i),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tierSegment(String tier, String label) {
    final sel = _c.qualityTier == tier;
    return Expanded(
      child: GestureDetector(
        onTap: () => _c.setQualityTier(tier),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: sel ? _kSurfaceRaised : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: sel ? _kText : _kTextSub,
              fontSize: 11.5,
              fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: _kTabular,
            ),
          ),
        ),
      ),
    );
  }
}

/// Scoped independent music volume control so dragging never rebuilds the sheet.
class _VolumeMixerCard extends StatelessWidget {
  final ZunifyGController controller;

  const _VolumeMixerCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: _kBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ValueListenableBuilder<double>(
        valueListenable: controller.musicVolumeNotifier,
        builder: (_, vol, __) {
          final pct = (vol * 100).round();
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    pct == 0
                        ? Icons.volume_off_rounded
                        : (pct < 50
                            ? Icons.volume_down_rounded
                            : Icons.volume_up_rounded),
                    color: _kTextSub,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Volume Musik',
                      style: TextStyle(
                        color: _kText,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: const TextStyle(
                      color: _kAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: _kTabular,
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2.5,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 5,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 11,
                  ),
                  activeTrackColor: _kAccent,
                  inactiveTrackColor: _kHairline,
                  thumbColor: _kAccent,
                ),
                child: Slider(
                  value: vol,
                  min: 0.0,
                  max: 1.0,
                  onChanged: (v) => controller.setMusicVolume(v),
                  onChangeEnd: (v) =>
                      controller.setMusicVolume(v, persist: true),
                ),
              ),
              Row(
                children: [
                  _presetBtn(0.25, '25% Step', pct),
                  const SizedBox(width: 6),
                  _presetBtn(0.50, '50% Mix', pct),
                  const SizedBox(width: 6),
                  _presetBtn(1.00, '100% Full', pct),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _presetBtn(double target, String label, int currentPct) {
    final active = (currentPct - (target * 100).round()).abs() <= 2;
    return Expanded(
      child: GestureDetector(
        onTap: () => controller.setMusicVolume(target, persist: true),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? _kSurfaceRaised : _kSurface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? _kAccent : _kTextSub,
              fontSize: 11,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: _kTabular,
            ),
          ),
        ),
      ),
    );
  }
}
