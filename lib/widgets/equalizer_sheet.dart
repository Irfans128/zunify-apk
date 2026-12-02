import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import '../services/equalizer_service.dart';
import 'liquid_background_widget.dart';

class EqualizerSheet extends StatefulWidget {
  const EqualizerSheet({super.key});

  @override
  State<EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends State<EqualizerSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PlayerProvider>().refreshDspBinding();
    });
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final theme = context.watch<ThemeProvider>();
    final accent = theme.accentColor;
    final secondary = theme.secondaryAccentColor;

    final activePreset = EqualizerService.findPresetByName(
      player.selectedEqPresetName,
    );
    final effectiveAccent =
        theme.isClassicIpod ? const Color(0xFF2563EB) : accent;
    final effectiveSecondary =
        theme.isClassicIpod ? const Color(0xFF0EA5E9) : secondary;
    final bool dspBound = player.dspStatus['sessionBound'] == true;
    final bool hasCustomChanges = player.bandLevels.any((v) => v != 0) ||
        player.bassBoostStrength > 0 ||
        player.virtualizerStrength > 0 ||
        player.reverbPreset > 0 ||
        player.stereoBalance.abs() >= 0.04;

    final Color cardBg = theme.isNeoBrutalism
        ? theme.cardBgColor
        : (theme.isLightCanvas
            ? const Color(0xFFF3F4F6)
            : Colors.white.withOpacity(0.045));
    final Color cardBorder = theme.isNeoBrutalism
        ? theme.brutalBorderColor
        : (theme.isLightCanvas
            ? Colors.black.withOpacity(0.08)
            : Colors.white.withOpacity(0.08));
    final Color consoleBg = theme.isLightCanvas
        ? const Color(0xFF141519)
        : const Color(0xFF0C0E14);
    final Color consoleBorder = theme.isNeoBrutalism
        ? theme.brutalBorderColor
        : Colors.white.withOpacity(0.09);

    final String statusText;
    final Color statusColor;
    if (!player.eqEnabled && player.reverbPreset == 0 && player.stereoBalance.abs() < 0.04) {
      statusText = 'Nonaktif';
      statusColor = theme.textMuted;
    } else if (dspBound) {
      statusText = 'Aktif';
      statusColor = const Color(0xFF22C55E);
    } else {
      statusText = 'Siaga';
      statusColor = const Color(0xFFF59E0B);
    }

    final String subtitleText = player.eqEnabled
        ? (activePreset != null
            ? '${activePreset.name} · ${activePreset.subtitle}'
            : 'Pengaturan Kustom')
        : (player.reverbPreset > 0
            ? 'Ruangan: ${player.reverbPresetLabel} · Geser slider untuk aktifkan EQ'
            : 'Geser band atau pilih preset untuk langsung aktif');

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: ZunifySheetContainer(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Header Row
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: player.eqEnabled
                            ? effectiveAccent.withOpacity(
                                theme.isLightCanvas ? 0.16 : 0.18,
                              )
                            : theme.subtleFill,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.isNeoBrutalism
                              ? theme.brutalBorderColor
                              : (player.eqEnabled
                                  ? effectiveAccent.withOpacity(0.40)
                                  : cardBorder),
                          width: theme.isNeoBrutalism ? 1.8 : 1.0,
                        ),
                      ),
                      child: Icon(
                        Icons.equalizer_rounded,
                        color: player.eqEnabled
                            ? (theme.isNeoBrutalism
                                ? const Color(0xFF111111)
                                : effectiveAccent)
                            : theme.textMuted,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Equalizer',
                                style: TextStyle(
                                  color: theme.textPrimary,
                                  fontSize: 17.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.35,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5.5,
                                      height: 5.5,
                                      decoration: BoxDecoration(
                                        color: statusColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 4.5),
                                    Text(
                                      statusText,
                                      style: TextStyle(
                                        color: statusColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2.5),
                          Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasCustomChanges)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            player.selectEqPreset(EqualizerService.presets.first);
                            player.setReverbPreset(0);
                            player.setStereoBalance(0.0);
                          },
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: theme.subtleFill,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: cardBorder, width: 0.9),
                            ),
                            child: Text(
                              'Reset',
                              style: TextStyle(
                                color: theme.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Switch.adaptive(
                      value: player.eqEnabled,
                      activeColor: effectiveAccent,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        player.setEqualizerEnabled(v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Preset Chips (single atomic tap enables & applies cleanly!)
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: EqualizerService.presets.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 7),
                    itemBuilder: (context, index) {
                      final preset = EqualizerService.presets[index];
                      final isSelected =
                          player.selectedEqPresetName == preset.name &&
                              (player.eqEnabled || preset.name == 'Normal');
                      return IosGlassPillButton(
                        label: preset.name,
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        activeColor: effectiveAccent,
                        isActive: isSelected,
                        fontSize: 12,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          player.selectEqPreset(preset, autoEnable: true);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),

                // Unified Console Card: Live Curve + 5-Band Precision Faders
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  decoration: BoxDecoration(
                    color: consoleBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: consoleBorder,
                      width: theme.isNeoBrutalism ? 2.0 : 1.0,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Curve Visualizer
                      SizedBox(
                        height: 62,
                        width: double.infinity,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '+15',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.32),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '0dB',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.45),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '-15',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.32),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: CustomPaint(
                                size: Size.infinite,
                                painter: _EqCurvePainter(
                                  bandLevels: player.bandLevels,
                                  enabled: player.eqEnabled,
                                  accent: effectiveAccent,
                                  secondary: effectiveSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(
                          height: 1,
                          thickness: 0.7,
                          color: Colors.white.withOpacity(0.08),
                        ),
                      ),

                      // 5-Band Interactive Vertical Sliders (ALWAYS draggable!)
                      SizedBox(
                        height: 174,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: List.generate(
                            EqualizerService.bandLabels.length,
                            (i) {
                              final level = player.bandLevels[i];
                              final dbValue = (level / 100).toStringAsFixed(1);
                              final bool isBoosted = level != 0 && player.eqEnabled;
                              return Expanded(
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5.5,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isBoosted
                                            ? effectiveAccent.withOpacity(0.18)
                                            : Colors.white.withOpacity(0.05),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${level > 0 ? '+' : ''}$dbValue',
                                        style: TextStyle(
                                          color: isBoosted
                                              ? effectiveAccent
                                              : Colors.white.withOpacity(0.55),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [
                                            ui.FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          // Subtle 0dB center reference tick
                                          Container(
                                            width: 14,
                                            height: 1.2,
                                            color: Colors.white.withOpacity(0.16),
                                          ),
                                          RotatedBox(
                                            quarterTurns: 3,
                                            child: SliderTheme(
                                              data: SliderTheme.of(context).copyWith(
                                                activeTrackColor: player.eqEnabled
                                                    ? effectiveAccent
                                                    : Colors.white.withOpacity(0.35),
                                                inactiveTrackColor:
                                                    Colors.white.withOpacity(0.13),
                                                thumbColor: Colors.white,
                                                overlayColor:
                                                    effectiveAccent.withOpacity(0.20),
                                                trackHeight: 4.5,
                                                thumbShape:
                                                    const RoundSliderThumbShape(
                                                  enabledThumbRadius: 7.5,
                                                ),
                                              ),
                                              child: Slider(
                                                value: level
                                                    .toDouble()
                                                    .clamp(-1500, 1500),
                                                min: -1500,
                                                max: 1500,
                                                onChanged: (v) {
                                                  final rounded = v.round();
                                                  // Gentle detent near 0 dB
                                                  final snapped = rounded.abs() < 45
                                                      ? 0
                                                      : rounded;
                                                  player.updateCustomBandLevel(
                                                    i,
                                                    snapped,
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      EqualizerService.bandLabels[i],
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      EqualizerService.bandSubLabels[i],
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.45),
                                        fontSize: 9.2,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Bass Boost & 3D Spatial Card (always interactive!)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: cardBorder,
                      width: theme.isNeoBrutalism ? 1.8 : 0.9,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildEffectSlider(
                        theme: theme,
                        icon: Icons.speaker_rounded,
                        label: 'Bass Boost',
                        value: player.bassBoostStrength,
                        enabled: player.eqEnabled,
                        accent: effectiveAccent,
                        onChanged: (v) => player.updateBassBoost(v),
                      ),
                      Divider(
                        height: 8,
                        thickness: 0.6,
                        color: theme.dividerColor.withOpacity(0.6),
                      ),
                      _buildEffectSlider(
                        theme: theme,
                        icon: Icons.surround_sound_rounded,
                        label: 'Efek Ruang 3D',
                        value: player.virtualizerStrength,
                        enabled: player.eqEnabled,
                        accent: effectiveSecondary,
                        onChanged: (v) => player.updateVirtualizer(v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Soundstage Reverb + L/R Balance Card
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: cardBorder,
                      width: theme.isNeoBrutalism ? 1.8 : 0.9,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Ruangan & Soundstage',
                            style: TextStyle(
                              color: theme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            player.reverbPresetLabel,
                            style: TextStyle(
                              color: player.reverbPreset > 0
                                  ? effectiveAccent
                                  : theme.textMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      SizedBox(
                        height: 33,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: EqualizerService.reverbPresets.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (_, idx) {
                            final item = EqualizerService.reverbPresets[idx];
                            final selected = player.reverbPreset == item.$1;
                            return IosGlassPillButton(
                              label: item.$2,
                              height: 31,
                              padding: const EdgeInsets.symmetric(horizontal: 11.5),
                              activeColor: effectiveAccent,
                              isActive: selected,
                              fontSize: 11.3,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                player.setReverbPreset(item.$1);
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        color: theme.dividerColor.withOpacity(0.6),
                      ),
                      const SizedBox(height: 12),

                      // Stereo Balance L / R
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Balance Kiri – Kanan',
                            style: TextStyle(
                              color: theme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              player.setStereoBalance(0.0);
                            },
                            child: Text(
                              player.stereoBalance.abs() < 0.04
                                  ? 'Seimbang'
                                  : (player.stereoBalance < 0
                                      ? 'Kiri ${(player.stereoBalance.abs() * 100).round()}% · Reset'
                                      : 'Kanan ${(player.stereoBalance * 100).round()}% · Reset'),
                              style: TextStyle(
                                color: player.stereoBalance.abs() < 0.04
                                    ? theme.textMuted
                                    : effectiveAccent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Text(
                            'L',
                            style: TextStyle(
                              color: player.stereoBalance < -0.04
                                  ? effectiveAccent
                                  : theme.textMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: effectiveAccent,
                                inactiveTrackColor: theme.dividerColor,
                                thumbColor: theme.textPrimary,
                                overlayColor: effectiveAccent.withOpacity(0.16),
                                trackHeight: 4,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                              ),
                              child: Slider(
                                value: player.stereoBalance.clamp(-1.0, 1.0),
                                min: -1.0,
                                max: 1.0,
                                onChanged: (v) {
                                  final snapped = v.abs() < 0.04 ? 0.0 : v;
                                  player.setStereoBalance(snapped);
                                },
                              ),
                            ),
                          ),
                          Text(
                            'R',
                            style: TextStyle(
                              color: player.stereoBalance > 0.04
                                  ? effectiveAccent
                                  : theme.textMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Audio Mono (System Accessibility Shortcut)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: cardBorder,
                      width: theme.isNeoBrutalism ? 1.6 : 0.9,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.hearing_rounded,
                        color: player.systemMonoAudio
                            ? effectiveAccent
                            : theme.textSecondary,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Audio Mono (Gabung L + R)',
                              style: TextStyle(
                                color: theme.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Berguna saat memakai TWS sebelah saja',
                              style: TextStyle(
                                color: theme.textMuted,
                                fontSize: 10.6,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IosGlassPillButton(
                        label: player.systemMonoAudio ? 'Aktif' : 'Atur',
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        activeColor: effectiveAccent,
                        isActive: player.systemMonoAudio,
                        fontSize: 11,
                        onTap: () => player.openSystemMonoAudioSettings(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEffectSlider({
    required ThemeProvider theme,
    required IconData icon,
    required String label,
    required int value,
    required bool enabled,
    required Color accent,
    required ValueChanged<int> onChanged,
  }) {
    final pct = (value / 10).round();
    final bool isActive = enabled && value > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isActive ? accent : theme.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: theme.textPrimary,
                  fontSize: 12.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '$pct%',
              style: TextStyle(
                color: isActive ? accent : theme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: enabled ? accent : theme.textMuted.withOpacity(0.45),
            inactiveTrackColor: theme.dividerColor,
            thumbColor: theme.textPrimary,
            overlayColor: accent.withOpacity(0.16),
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          ),
          child: Slider(
            value: value.toDouble().clamp(0, 1000),
            min: 0,
            max: 1000,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }
}

class _EqCurvePainter extends CustomPainter {
  final List<int> bandLevels;
  final bool enabled;
  final Color accent;
  final Color secondary;

  const _EqCurvePainter({
    required this.bandLevels,
    required this.enabled,
    required this.accent,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;

    // Dashed 0 dB centerline
    final refPaint = Paint()
      ..color = Colors.white.withOpacity(0.16)
      ..strokeWidth = 1;
    const dashW = 4.0;
    const gapW = 4.0;
    double dx = 0;
    while (dx < size.width) {
      canvas.drawLine(
        Offset(dx, midY),
        Offset((dx + dashW).clamp(0, size.width), midY),
        refPaint,
      );
      dx += dashW + gapW;
    }

    if (bandLevels.length < 2) return;

    // Subtle vertical frequency gridlines
    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..strokeWidth = 1;

    final points = <Offset>[];
    for (int i = 0; i < bandLevels.length; i++) {
      final x = (size.width / (bandLevels.length - 1)) * i;
      canvas.drawLine(Offset(x, 4), Offset(x, size.height - 4), gridPaint);
      final norm = (enabled ? bandLevels[i] : 0).clamp(-1500, 1500) / 1500.0;
      final y = midY - (norm * (midY - 7));
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final ctrlX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(ctrlX, p0.dy, ctrlX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, midY)
      ..lineTo(0, midY)
      ..close();

    final activeColor = enabled ? accent : Colors.white38;
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          activeColor.withOpacity(enabled ? 0.30 : 0.07),
          secondary.withOpacity(0.02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);

    final dotFill = Paint()..color = const Color(0xFF0C0E14);
    final dotCore = Paint()..color = enabled ? Colors.white : Colors.white54;
    for (final pt in points) {
      canvas.drawCircle(pt, 4.0, dotFill);
      canvas.drawCircle(pt, 3.2, strokePaint);
      canvas.drawCircle(pt, 1.7, dotCore);
    }
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter oldDelegate) {
    if (oldDelegate.enabled != enabled ||
        oldDelegate.accent != accent ||
        oldDelegate.secondary != secondary) {
      return true;
    }
    if (oldDelegate.bandLevels.length != bandLevels.length) return true;
    for (int i = 0; i < bandLevels.length; i++) {
      if (oldDelegate.bandLevels[i] != bandLevels[i]) return true;
    }
    return false;
  }
}
