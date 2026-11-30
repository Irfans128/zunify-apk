import 'package:flutter/services.dart';

/// Pushes live track metadata, playback status & active theme to Android's
/// native 3-Theme Home Screen Widget (`ZunifyMusicWidgetProvider`).
class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  static const MethodChannel _channel =
      MethodChannel('com.fannz.zunify/equalizer');

  String _lastTitle = '';
  String _lastArtist = '';
  String _lastArtUrl = '';
  bool _lastIsPlaying = false;
  String _lastThemeStyle = 'liquid';
  int _lastAccentColor = 0xFF38BDF8;

  Future<void> sync({
    String? title,
    String? artist,
    String? artUrl,
    bool? isPlaying,
    String? themeStyle,
    int? accentColor,
  }) async {
    if (title != null) _lastTitle = title;
    if (artist != null) _lastArtist = artist;
    if (artUrl != null) _lastArtUrl = artUrl;
    if (isPlaying != null) _lastIsPlaying = isPlaying;
    if (themeStyle != null) _lastThemeStyle = themeStyle;
    if (accentColor != null) _lastAccentColor = accentColor;

    try {
      await _channel.invokeMethod('updateHomeWidget', {
        'title': _lastTitle,
        'artist': _lastArtist,
        'artUrl': _lastArtUrl,
        'isPlaying': _lastIsPlaying,
        'themeStyle': _lastThemeStyle,
        'accentColor': _lastAccentColor,
      });
    } catch (_) {}
  }
}
