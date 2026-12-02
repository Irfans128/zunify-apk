import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../services/audio_output_service.dart';
import 'liquid_background_widget.dart';

IconData audioOutputCategoryIcon(String category) {
  switch (category) {
    case 'bluetooth':
      return Icons.headphones_rounded;
    case 'wired':
      return Icons.headset_rounded;
    case 'usb':
      return Icons.usb_rounded;
    default:
      return Icons.smartphone_rounded;
  }
}

String audioOutputCategorySubtitle(String category) {
  switch (category) {
    case 'bluetooth':
      return 'Bluetooth / TWS Audio';
    case 'wired':
      return 'Headset Kabel / Aux';
    case 'usb':
      return 'USB-C DAC / Audio Eksternal';
    default:
      return 'Speaker Bawaan HP';
  }
}

Future<void> showAudioOutputSheet(BuildContext context) async {
  AudioOutputService.instance.ensureInitialized();
  unawaited(AudioOutputService.instance.refresh());
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _AudioOutputSheet(),
  );
}

class _AudioOutputSheet extends StatefulWidget {
  const _AudioOutputSheet();

  @override
  State<_AudioOutputSheet> createState() => _AudioOutputSheetState();
}

class _AudioOutputSheetState extends State<_AudioOutputSheet> {
  double? _draggingVolume;
  String? _switchTipMessage;

  @override
  void initState() {
    super.initState();
    unawaited(AudioOutputService.instance.refresh());
  }

  Future<void> _triggerOutputSwitch() async {
    HapticFeedback.lightImpact();
    final mode = await AudioOutputService.instance.openSystemOutputSwitcher();
    if (!mounted) return;
    if (mode == 'volume_panel') {
      setState(() {
        _switchTipMessage =
            'Di HP ini, pilih output (TWS / Speaker) lewat tombol Output Media di Panel Volume atau Control Center / Notifikasi Pemutar.';
      });
    } else if (mode == 'bluetooth_settings') {
      setState(() {
        _switchTipMessage =
            'Matikan / pilih perangkat audio Bluetooth di Pengaturan Bluetooth untuk pindah suara.';
      });
    } else if (mode == 'none') {
      setState(() {
        _switchTipMessage =
            'Tarik panel notifikasi atas lalu ketuk ikon Output Media di kartu pemutar Zunify untuk pindah TWS ↔ Speaker HP.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final isBrutal = theme.isNeoBrutalism;
    final isIpod = theme.isClassicIpod;
    final accent = isIpod
        ? theme.ipodAccent
        : (theme.isLightCanvas ? theme.accentText : theme.accentColor);
    final onAccent = accent.computeLuminance() > 0.45
        ? const Color(0xFF111111)
        : Colors.white;
    final maxH = MediaQuery.of(context).size.height * 0.80;

    Widget cardSurface({
      required Widget child,
      EdgeInsetsGeometry padding = const EdgeInsets.all(14),
      bool highlighted = false,
    }) {
      if (isBrutal) {
        return Container(
          padding: padding,
          decoration: BoxDecoration(
            color: highlighted
                ? theme.accentColor.withOpacity(0.22)
                : theme.cardBgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: theme.brutalBorderColor, width: 1.8),
            boxShadow: [
              BoxShadow(
                color: theme.brutalShadowColor,
                blurRadius: 0,
                offset: const Offset(2.5, 2.5),
              ),
            ],
          ),
          child: child,
        );
      }
      if (isIpod) {
        final isLightIpod = theme.isLightCanvas;
        return Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isLightIpod
                  ? (highlighted
                      ? const [Color(0xFFEBF3FF), Color(0xFFDCE8FC)]
                      : const [Color(0xFFF8FAFC), Color(0xFFEAEFF4)])
                  : (highlighted
                      ? const [Color(0xFF1A2438), Color(0xFF131B2B)]
                      : const [Color(0xFF1B1F2A), Color(0xFF13161F)]),
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: highlighted
                  ? theme.ipodAccent.withOpacity(0.48)
                  : (isLightIpod
                      ? const Color(0xFFC4CCD6)
                      : theme.ipodWheelBorder),
              width: 1.0,
            ),
          ),
          child: child,
        );
      }
      return LiquidGlassBox(
        borderRadius: 20,
        tintColor: highlighted ? accent : null,
        tintOpacity: highlighted ? 0.14 : 0.06,
        rimIntensity: highlighted ? 0.50 : 0.34,
        padding: padding,
        child: child,
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: ZunifySheetContainer(
        child: SafeArea(
          top: false,
          child: ValueListenableBuilder<AudioOutputState>(
            valueListenable: AudioOutputService.instance.state,
            builder: (_, outState, __) {
              final vol = (_draggingVolume ?? outState.volume).clamp(0.0, 1.0);
              final activeIcon = audioOutputCategoryIcon(outState.activeCategory);
              final liveGreen = isIpod
                  ? theme.ipodAccent
                  : const Color(0xFF22C55E);

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: theme.dividerColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    // Header
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Perangkat Audio',
                                style: GoogleFonts.plusJakartaSans(
                                  color: theme.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.35,
                                ),
                              ),
                              Text(
                                'Pilih output suara ke TWS, Speaker HP, atau DAC',
                                style: TextStyle(
                                  color: theme.textMuted,
                                  fontSize: 11.4,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IosGlassIconButton(
                          icon: Icons.refresh_rounded,
                          size: 34,
                          iconSize: 17,
                          tooltip: 'Segarkan Perangkat',
                          onTap: () {
                            HapticFeedback.selectionClick();
                            AudioOutputService.instance.refresh();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Active Device Hero Card + Live Media Volume Slider (Spotify Style!)
                    cardSurface(
                      highlighted: true,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: liveGreen.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(
                                    color: liveGreen.withOpacity(0.45),
                                    width: 1.1,
                                  ),
                                ),
                                child: Icon(
                                  activeIcon,
                                  color: liveGreen,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: liveGreen,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'MEMUTAR DI',
                                          style: TextStyle(
                                            color: liveGreen,
                                            fontSize: 9.8,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.9,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      outState.activeDeviceName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(
                                        color: theme.textPrimary,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    Text(
                                      audioOutputCategorySubtitle(
                                        outState.activeCategory,
                                      ),
                                      style: TextStyle(
                                        color: theme.textSecondary,
                                        fontSize: 11.2,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Live Volume Control Bar
                          Row(
                            children: [
                              Icon(
                                vol <= 0.01
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_down_rounded,
                                color: theme.textSecondary,
                                size: 19,
                              ),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 4.0,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 7,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 15,
                                    ),
                                    activeTrackColor: liveGreen,
                                    inactiveTrackColor:
                                        theme.dividerColor.withOpacity(0.6),
                                    thumbColor: liveGreen,
                                  ),
                                  child: Slider(
                                    value: vol,
                                    onChanged: (v) {
                                      setState(() => _draggingVolume = v);
                                      AudioOutputService.instance
                                          .setMediaVolume(v);
                                    },
                                    onChangeEnd: (_) {
                                      setState(() => _draggingVolume = null);
                                    },
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '${(vol * 100).round()}%',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: theme.textSecondary,
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Connected Devices Section
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 8),
                      child: Text(
                        'Perangkat Terhubung',
                        style: GoogleFonts.plusJakartaSans(
                          color: theme.textPrimary,
                          fontSize: 13.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    cardSurface(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(outState.devices.length, (idx) {
                          final dev = outState.devices[idx];
                          final isLast = idx == outState.devices.length - 1;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _triggerOutputSwitch,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: dev.isActive
                                              ? liveGreen.withOpacity(0.16)
                                              : theme.subtleFill,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          audioOutputCategoryIcon(dev.category),
                                          color: dev.isActive
                                              ? liveGreen
                                              : theme.textSecondary,
                                          size: 18,
                                        ),
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              dev.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.plusJakartaSans(
                                                color: dev.isActive
                                                    ? liveGreen
                                                    : theme.textPrimary,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            Text(
                                              audioOutputCategorySubtitle(
                                                dev.category,
                                              ),
                                              style: TextStyle(
                                                color: theme.textMuted,
                                                fontSize: 11.0,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (dev.isActive)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: liveGreen.withOpacity(0.16),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            'Aktif',
                                            style: TextStyle(
                                              color: liveGreen,
                                              fontSize: 10.6,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        )
                                      else
                                        Text(
                                          'Pindah',
                                          style: TextStyle(
                                            color: accent,
                                            fontSize: 11.4,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              if (!isLast)
                                Divider(
                                  height: 1,
                                  thickness: 0.6,
                                  indent: 58,
                                  color: theme.dividerColor,
                                ),
                            ],
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Action Buttons: Native System Media Output Switcher + Bluetooth Pair
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: IosSpringButton(
                            borderRadius: isBrutal ? 12 : 16,
                            onTap: _triggerOutputSwitch,
                            child: Container(
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: accent,
                                borderRadius: BorderRadius.circular(
                                  isBrutal ? 12 : 16,
                                ),
                                border: isBrutal
                                    ? Border.all(
                                        color: theme.brutalBorderColor,
                                        width: 2.0,
                                      )
                                    : null,
                                boxShadow: isBrutal
                                    ? [
                                        BoxShadow(
                                          color: theme.brutalShadowColor,
                                          blurRadius: 0,
                                          offset: const Offset(3.0, 3.0),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.speaker_group_rounded,
                                    size: 17,
                                    color: onAccent,
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    'Pindah Output Audio',
                                    style: TextStyle(
                                      color: onAccent,
                                      fontSize: 12.8,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          flex: 2,
                          child: IosSpringButton(
                            borderRadius: isBrutal ? 12 : 16,
                            onTap: () async {
                              HapticFeedback.selectionClick();
                              await AudioOutputService.instance
                                  .openBluetoothSettings();
                            },
                            child: Container(
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: theme.subtleFill,
                                borderRadius: BorderRadius.circular(
                                  isBrutal ? 12 : 16,
                                ),
                                border: Border.all(
                                  color: isBrutal
                                      ? theme.brutalBorderColor
                                      : theme.dividerColor,
                                  width: isBrutal ? 1.8 : 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.bluetooth_rounded,
                                    size: 16.5,
                                    color: theme.textPrimary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Bluetooth',
                                    style: TextStyle(
                                      color: theme.textPrimary,
                                      fontSize: 12.4,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_switchTipMessage != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: theme.subtleFill,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isBrutal
                                ? theme.brutalBorderColor
                                : theme.dividerColor,
                            width: isBrutal ? 1.4 : 0.8,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _switchTipMessage!,
                                style: TextStyle(
                                  color: theme.textSecondary,
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w600,
                                  height: 1.32,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
