import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/song_model.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/artist_profile_screen.dart';
import '../screens/library_screen.dart';
import 'liquid_background_widget.dart';
import 'share_card_modal.dart';
import 'vinyl_disc_widget.dart';

/// Clean Song Row (Adapts seamlessly to Liquid Glass & Neo-Brutalism)
class ZunifySongTile extends StatelessWidget {
  final ZunifySong song;
  final List<ZunifySong> queueContext;
  final String? contextName;
  final int? rank;
  final String? playlistIdForRemoval;
  final VoidCallback? onTapOverride;

  const ZunifySongTile({
    super.key,
    required this.song,
    required this.queueContext,
    this.contextName,
    this.rank,
    this.playlistIdForRemoval,
    this.onTapOverride,
  });

  @override
  Widget build(BuildContext context) {
    final playSlice = context.select<PlayerProvider, (bool, bool)>((p) {
      final cur = p.currentSong?.videoId == song.videoId;
      return (cur, cur && p.isPlaying);
    });
    final libSlice = context.select<LibraryProvider, (bool, bool, double?)>(
      (l) => (
        l.isFavorite(song.videoId),
        l.isDownloaded(song.videoId),
        l.activeDownloadProgress[song.videoId],
      ),
    );
    final theme = context.watch<ThemeProvider>();
    final accent = theme.accentColor;
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;

    // Check remaining references safely via context.read inside callbacks
    final isCurrent = playSlice.$1;
    final isPlayingCurrent = playSlice.$2;
    final isFav = libSlice.$1;
    final isDownloaded = libSlice.$2;
    final downloadProgress = libSlice.$3;

    // Clean, de-cluttered row styling across all 3 themes (Zero stacked box noise!)
    final BoxDecoration rowDecoration;
    if (isIpod) {
      rowDecoration = BoxDecoration(
        color: isCurrent ? accent : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: isCurrent
            ? null
            : Border(
                bottom: BorderSide(
                  color: theme.dividerColor.withOpacity(0.55),
                  width: 0.7,
                ),
              ),
      );
    } else if (isBrutal) {
      rowDecoration = isCurrent
          ? BoxDecoration(
              color: Color.lerp(theme.cardBgColor, accent, 0.32),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: theme.brutalBorderColor,
                width: 1.7,
              ),
              boxShadow: [
                BoxShadow(
                  color: theme.brutalShadowColor.withOpacity(0.90),
                  blurRadius: 0,
                  offset: const Offset(2.5, 2.5),
                ),
              ],
            )
          : BoxDecoration(
              color: Colors.transparent,
              border: Border(
                bottom: BorderSide(
                  color: theme.dividerColor.withOpacity(0.55),
                  width: 0.8,
                ),
              ),
            );
    } else {
      rowDecoration = BoxDecoration(
        color: isCurrent ? accent.withOpacity(0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      );
    }

    final Color onIpodActive = accent.computeLuminance() > 0.45
        ? const Color(0xFF111111)
        : Colors.white;
    final Color titleColor = isIpod
        ? (isCurrent ? onIpodActive : theme.textPrimary)
        : (isBrutal
            ? (isCurrent ? const Color(0xFF111111) : theme.textPrimary)
            : (isCurrent ? accent : theme.textPrimary));

    return RepaintBoundary(
      child: IosSpringButton(
        scaleDown: 0.97,
        borderRadius: isBrutal ? 13 : (isIpod ? 10 : 14),
        enableBloom: false,
        onTap: onTapOverride ??
            () => context.read<PlayerProvider>().playSong(
                  song,
                  customQueue: queueContext,
                  contextName: contextName,
                ),
        onLongPress: () => showSongActionSheet(
          context,
          song: song,
          playlistIdForRemoval: playlistIdForRemoval,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: isCurrent ? 12 : 6,
            vertical: 9,
          ),
          margin: EdgeInsets.only(bottom: isCurrent ? 6 : 2),
          decoration: rowDecoration,
          child: Row(
            children: [
              if (rank != null) ...[
                SizedBox(
                  width: 24,
                  child: Text(
                    '$rank',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isIpod && isCurrent
                          ? onIpodActive
                          : (isCurrent
                              ? theme.accentText
                              : (rank! <= 3
                                  ? theme.textPrimary
                                  : theme.textMuted)),
                      fontWeight:
                          rank! <= 3 ? FontWeight.w900 : FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],

              // Cover Art Thumbnail (Clean, unboxed)
              ClipRRect(
                borderRadius: BorderRadius.circular(isIpod ? 7 : 10),
                child: CachedNetworkImage(
                  imageUrl: song.thumbnailUrl,
                  width: 48,
                  height: 48,
                  memCacheWidth: 144,
                  fadeInDuration: const Duration(milliseconds: 120),
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    width: 48,
                    height: 48,
                    color: theme.subtleFill,
                    child: Icon(
                      Icons.music_note_rounded,
                      color: theme.accentText,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Song Title & Subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (isCurrent) ...[
                          MiniAudioSpectrumBars(
                            isPlaying: isPlayingCurrent,
                            color: isIpod
                                ? onIpodActive
                                : (isBrutal
                                    ? const Color(0xFF111111)
                                    : accent),
                            height: 12,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: titleColor,
                              fontWeight: isCurrent
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              fontSize: 14.5,
                              letterSpacing: -0.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (isDownloaded) ...[
                          Icon(
                            Icons.download_done_rounded,
                            color: isIpod && isCurrent
                                ? onIpodActive
                                : theme.accentText,
                            size: 13.5,
                          ),
                          const SizedBox(width: 4),
                        ] else if (downloadProgress != null) ...[
                          SizedBox(
                            width: 11,
                            height: 11,
                            child: CircularProgressIndicator(
                              value: downloadProgress,
                              strokeWidth: 1.8,
                              color: isIpod && isCurrent
                                  ? onIpodActive
                                  : theme.accentText,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        if (isFav) ...[
                          Icon(
                            Icons.favorite_rounded,
                            color: isIpod && isCurrent
                                ? onIpodActive
                                : (isBrutal
                                    ? const Color(0xFFE11D48)
                                    : accent),
                            size: 12.5,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            song.duration.inSeconds > 0
                                ? '${song.artist} • ${song.formattedDuration}'
                                : song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isIpod && isCurrent
                                  ? onIpodActive.withOpacity(0.80)
                                  : (isBrutal && isCurrent
                                      ? const Color(0xFF27272A)
                                      : theme.textMuted),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              IconButton(
                visualDensity: VisualDensity.compact,
                splashRadius: 20,
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: isIpod && isCurrent
                      ? onIpodActive
                      : (isBrutal && isCurrent
                          ? const Color(0xFF111111)
                          : theme.textMuted),
                  size: 20,
                ),
                onPressed: () => showSongActionSheet(
                  context,
                  song: song,
                  playlistIdForRemoval: playlistIdForRemoval,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean Song Action Bottom Sheet
void showSongActionSheet(
  BuildContext context, {
  required ZunifySong song,
  String? playlistIdForRemoval,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final player = ctx.watch<PlayerProvider>();
      final library = ctx.watch<LibraryProvider>();
      final theme = ctx.watch<ThemeProvider>();
      final accent = theme.accentColor;

      final isFav = library.isFavorite(song.videoId);
      final isDownloaded = library.isDownloaded(song.videoId);

      return ZunifySheetContainer(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 16),

              // Song Header Preview
              Row(
                children: [
                  Container(
                    decoration: theme.isNeoBrutalism
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: theme.brutalBorderColor,
                              width: 1.8,
                            ),
                          )
                        : null,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        theme.isNeoBrutalism ? 9 : 12,
                      ),
                      child: CachedNetworkImage(
                        imageUrl: song.highResArtUrl,
                        width: 52,
                        height: 52,
                        memCacheWidth: 160,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          width: 52,
                          height: 52,
                          color: theme.subtleFill,
                          child: Icon(
                            Icons.music_note_rounded,
                            color: theme.accentText,
                          ),
                        ),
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          song.duration.inSeconds > 0
                              ? '${song.artist} • ${song.formattedDuration}'
                              : song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 12.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IosGlassIconButton(
                    icon: isFav
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 38,
                    iconSize: 19,
                    isActive: isFav,
                    activeColor: accent,
                    onTap: () => library.toggleFavorite(song),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(color: theme.dividerColor, height: 1),
              const SizedBox(height: 6),

              _sheetActionTile(
                theme: theme,
                icon: Icons.playlist_play_rounded,
                title: 'Putar Berikutnya',
                onTap: () {
                  player.playNextInQueue(song);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: accent,
                      duration: const Duration(seconds: 1),
                      content: Text(
                        'Diputar berikutnya: ${song.title}',
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
              ),
              _sheetActionTile(
                theme: theme,
                icon: Icons.queue_music_rounded,
                title: 'Tambahkan ke Antrean',
                onTap: () {
                  player.addToQueue(song);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: accent,
                      duration: const Duration(seconds: 1),
                      content: Text(
                        'Ditambahkan ke antrean: ${song.title}',
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
              ),
              _sheetActionTile(
                theme: theme,
                icon: Icons.person_search_rounded,
                title: 'Profil Artis',
                onTap: () {
                  final primaryArtist = song.artist
                      .split(
                        RegExp(
                          r'\s*(?:,|&|\bfeat\.?|\bft\.?)\s*',
                          caseSensitive: false,
                        ),
                      )
                      .first
                      .trim();
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ArtistProfileScreen(
                        artistName: primaryArtist.isNotEmpty
                            ? primaryArtist
                            : song.artist,
                      ),
                    ),
                  );
                },
              ),
              _sheetActionTile(
                theme: theme,
                icon: Icons.playlist_add_rounded,
                title: 'Simpan ke Playlist',
                onTap: () {
                  Navigator.pop(ctx);
                  _showPlaylistPickerSheet(context, library, song, accent);
                },
              ),
              _sheetActionTile(
                theme: theme,
                icon: isDownloaded
                    ? Icons.delete_outline_rounded
                    : Icons.download_rounded,
                title: isDownloaded ? 'Hapus Unduhan' : 'Unduh Lagu',
                onTap: () {
                  Navigator.pop(ctx);
                  if (isDownloaded) {
                    library.removeDownloadedSong(song.videoId);
                  } else {
                    library.downloadSong(song, highQuality: true);
                  }
                },
              ),
              _sheetActionTile(
                theme: theme,
                icon: Icons.ios_share_rounded,
                title: 'Bagikan Lirik / Lagu',
                onTap: () {
                  Navigator.pop(ctx);
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => ShareCardModal(
                      song: song,
                      lyrics: player.currentSong?.videoId == song.videoId
                          ? player.currentLyrics
                          : null,
                      initialLyricIndex: player.activeLyricIndex < 0
                          ? 0
                          : player.activeLyricIndex,
                    ),
                  );
                },
              ),
              if (playlistIdForRemoval != null)
                _sheetActionTile(
                  theme: theme,
                  icon: Icons.remove_circle_outline_rounded,
                  title: 'Hapus dari Playlist Ini',
                  isDestructive: true,
                  onTap: () {
                    library.removeSongFromPlaylist(
                      playlistIdForRemoval,
                      song.videoId,
                    );
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _sheetActionTile({
  required ThemeProvider theme,
  required IconData icon,
  required String title,
  required VoidCallback onTap,
  bool isDestructive = false,
}) {
  final color = isDestructive ? Colors.redAccent : theme.textPrimary;
  return IosSpringButton(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isDestructive
                  ? Colors.redAccent.withOpacity(0.14)
                  : theme.subtleFill,
              borderRadius: BorderRadius.circular(10),
              border: theme.isNeoBrutalism
                  ? Border.all(
                      color: isDestructive
                          ? Colors.redAccent
                          : theme.brutalBorderColor,
                      width: 1.5,
                    )
                  : null,
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.textMuted,
            size: 18,
          ),
        ],
      ),
    ),
  );
}

void _showPlaylistPickerSheet(
  BuildContext context,
  LibraryProvider library,
  ZunifySong song,
  Color accent,
) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final theme = ctx.watch<ThemeProvider>();
      return ZunifySheetContainer(
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Simpan ke Playlist',
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  IosGlassPillButton(
                    icon: Icons.add_rounded,
                    label: 'Playlist Baru',
                    height: 31,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    activeColor: accent,
                    isActive: true,
                    fontSize: 11.5,
                    onTap: () {
                      Navigator.pop(ctx);
                      showCreatePlaylistSheet(context, initialSong: song);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (library.playlists.isEmpty)
                LiquidGlassBox(
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  tintOpacity: 0.08,
                  rimIntensity: 0.36,
                  onTap: () {
                    Navigator.pop(ctx);
                    showCreatePlaylistSheet(context, initialSong: song);
                  },
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_circle_outline_rounded,
                        color: theme.accentText,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Belum ada playlist • Ketuk untuk buat baru',
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...library.playlists.take(6).map((pl) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: LiquidGlassBox(
                      borderRadius: 15,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      tintOpacity: 0.07,
                      rimIntensity: 0.34,
                      onTap: () async {
                        await library.addSongToPlaylist(pl.id, song);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: accent,
                              duration: const Duration(seconds: 1),
                              content: Text(
                                'Ditambahkan ke "${pl.name}"',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          );
                        }
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(10),
                              border: theme.isNeoBrutalism
                                  ? Border.all(
                                      color: theme.brutalBorderColor,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: Icon(
                              Icons.queue_music_rounded,
                              color: theme.isLightCanvas
                                  ? const Color(0xFF111111)
                                  : accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pl.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: theme.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.8,
                                  ),
                                ),
                                Text(
                                  '${pl.songs.length} lagu',
                                  style: TextStyle(
                                    color: theme.textMuted,
                                    fontSize: 11.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.add_rounded,
                            color: theme.accentText,
                            size: 19,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      );
    },
  );
}
