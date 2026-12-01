import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/theme_provider.dart';
import '../services/equalizer_service.dart';
import 'liquid_background_widget.dart';

class EqualizerSheet extends StatelessWidget {
  const EqualizerSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final theme = context.watch<ThemeProvider>();
    final accent = theme.accentColor;
    final secondary = theme.secondaryAccentColor;

    final activePreset = EqualizerService.presets
        .where((p) => p.name == player.selectedEqPresetName)
        .firstOrNull;
    final effectiveAccent =
        theme.isClassicIpod ? const Color(0xFF2563EB) : accent;
    final effectiveSecondary =
        theme.isClassicIpod ? const Color(0xFF0EA5E9) : secondary;
    final bool dspBound = player.dspStatus['sessionBound'] == true;
    final bool usingDp = player.dspStatus['usingDynamicsProcessing'] == true;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      child: ZunifySheetContainer(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Header + Reset + Switch
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: player.eqEnabled
                          ? effectiveAccent.withOpacity(
                              theme.isLightCanvas ? 0.22 : 0.18,
                            )
                          : theme.subtleFill,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: theme.isNeoBrutalism
                            ? theme.brutalBorderColor
                            : (player.eqEnabled
                                ? effectiveAccent.withOpacity(0.45)
                                : theme.dividerColor),
                        width: theme.isNeoBrutalism ? 1.8 : 1.0,
                      ),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: player.eqEnabled
                          ? (theme.isNeoBrutalism
                              ? const Color(0xFF111111)
                              : effectiveAccent)
                          : theme.textMuted,
                      size: 20,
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
                              'Equalizer DSP',
                              style: TextStyle(
                                color: theme.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: dspBound
                                    ? const Color(0xFF10B981).withOpacity(0.16)
                                    : theme.subtleFill,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                dspBound
                                    ? (usingDp ? 'DSP 32-bit' : 'DSP Aktif')
                                    : 'Siaga',
                                style: TextStyle(
                                  color: dspBound
                                      ? const Color(0xFF10B981)
                                      : theme.textMuted,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          player.eqEnabled
                              ? (activePreset != null
                                  ? activePreset.name
                                  : player.selectedEqPresetName)
                              : (player.reverbPreset > 0
                                  ? 'Soundstage: ${player.reverbPresetLabel}'
                                  : 'Nonaktif'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: (player.eqEnabled || player.reverbPreset > 0)
                                ? effectiveAccent
                                : theme.textMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (player.eqEnabled ||
                      player.reverbPreset > 0 ||
                      player.stereoBalance.abs() >= 0.04)
                    TextButton(
                      onPressed: () {
                        player.selectEqPreset(EqualizerService.presets.first);
                        player.setReverbPreset(0);
                        player.setStereoBalance(0.0);
                      },
                      child: Text(
                        'Reset',
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  Switch(
                    value: player.eqEnabled,
                    activeColor: effectiveAccent,
                    onChanged: (v) => player.setEqualizerEnabled(v),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Preset Chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: EqualizerService.presets.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final preset = EqualizerService.presets[index];
                    final isSelected =
                        player.selectedEqPresetName == preset.name;
                    return IosGlassPillButton(
                      label: preset.name,
                      height: 34,
                      activeColor: effectiveAccent,
                      isActive: isSelected,
                      onTap: () async {
                        if (!player.eqEnabled) {
                          await player.setEqualizerEnabled(true);
                        }
                        await player.selectEqPreset(preset);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Frequency Response Curve Visualizer
              Container(
                height: 64,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.isLightCanvas
                      ? const Color(0xFF18181B)
                      : Colors.black.withOpacity(0.28),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: theme.isNeoBrutalism
                        ? theme.brutalBorderColor
                        : Colors.white.withOpacity(0.08),
                    width: theme.isNeoBrutalism ? 2.0 : 1.0,
                  ),
                ),
                child: CustomPaint(
                  painter: _EqCurvePainter(
                    bandLevels: player.bandLevels,
                    enabled: player.eqEnabled,
                    accent: effectiveAccent,
                    secondary: effectiveSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 5-Band Vertical Sliders
              SizedBox(
                height: 174,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children:
                      List.generate(EqualizerService.bandLabels.length, (i) {
                    final level = player.bandLevels[i];
                    final dbValue = (level / 100).toStringAsFixed(1);
                    return Column(
                      children: [
                        Text(
                          '${level >= 0 ? '+' : ''}$dbValue',
                          style: TextStyle(
                            color: player.eqEnabled
                                ? effectiveAccent
                                : theme.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                activeTrackColor: effectiveAccent,
                                inactiveTrackColor: theme.dividerColor,
                                thumbColor: theme.textPrimary,
                                overlayColor: effectiveAccent.withOpacity(0.18),
                                trackHeight: 4.5,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                              ),
                              child: Slider(
                                value: level.toDouble().clamp(-1500, 1500),
                                min: -1500,
                                max: 1500,
                                onChanged: player.eqEnabled
                                    ? (v) => player.updateCustomBandLevel(
                                          i,
                                          v.round(),
                                        )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          EqualizerService.bandLabels[i],
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          EqualizerService.bandSubLabels[i],
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
              const SizedBox(height: 12),

              _buildEffectSlider(
                theme: theme,
                label: 'Bass Boost',
                value: player.bassBoostStrength,
                enabled: player.eqEnabled,
                accent: effectiveAccent,
                onChanged: (v) => player.updateBassBoost(v),
              ),
              const SizedBox(height: 4),
              _buildEffectSlider(
                theme: theme,
                label: 'Efek Ruang 3D',
                value: player.virtualizerStrength,
                enabled: player.eqEnabled,
                accent: effectiveSecondary,
                onChanged: (v) => player.updateVirtualizer(v),
              ),
              const SizedBox(height: 10),
              Divider(height: 1, thickness: 0.7, color: theme.dividerColor),
              const SizedBox(height: 14),

              // Soundstage / Reverb Ruangan (Hardware Android PresetReverb)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Soundstage & Reverb Ruangan',
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 13.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    player.reverbPresetLabel,
                    style: TextStyle(
                      color: player.reverbPreset > 0
                          ? effectiveAccent
                          : theme.textMuted,
                      fontSize: 11.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: EqualizerService.reverbPresets.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 7),
                  itemBuilder: (_, idx) {
                    final item = EqualizerService.reverbPresets[idx];
                    final selected = player.reverbPreset == item.$1;
                    return IosGlassPillButton(
                      label: item.$2,
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      activeColor: effectiveAccent,
                      isActive: selected,
                      fontSize: 11.5,
                      onTap: () => player.setReverbPreset(item.$1),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Balance Kiri-Kanan (L / R) — True Per-Channel DynamicsProcessing DSP
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Balance Kiri – Kanan (L / R)',
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 13.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => player.setStereoBalance(0.0),
                    child: Text(
                      player.stereoBalance.abs() < 0.04
                          ? 'Seimbang'
                          : (player.stereoBalance < 0
                              ? 'Kiri ${(player.stereoBalance.abs() * 100).round()}% • Reset'
                              : 'Kanan ${(player.stereoBalance * 100).round()}% • Reset'),
                      style: TextStyle(
                        color: player.stereoBalance.abs() < 0.04
                            ? theme.textMuted
                            : effectiveAccent,
                        fontSize: 11.6,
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
                      fontSize: 12,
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
                        onChanged: (v) => player.setStereoBalance(v),
                      ),
                    ),
                  ),
                  Text(
                    'R',
                    style: TextStyle(
                      color: player.stereoBalance > 0.04
                          ? effectiveAccent
                          : theme.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // Mono Audio (Hardware System Downmix Access)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.subtleFill,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: theme.isNeoBrutalism
                        ? theme.brutalBorderColor
                        : theme.dividerColor,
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
                              fontSize: 12.6,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Cocok saat pakai TWS sebelah saja',
                            style: TextStyle(
                              color: theme.textMuted,
                              fontSize: 10.8,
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
    required String label,
    required int value,
    required bool enabled,
    required Color accent,
    required ValueChanged<int> onChanged,
  }) {
    final pct = (value / 10).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: theme.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$pct%',
              style: TextStyle(
                color: enabled ? theme.accentText : theme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: accent,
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
            onChanged: enabled ? (v) => onChanged(v.round()) : null,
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

    final refPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), refPaint);

    if (bandLevels.length < 2) return;

    final points = <Offset>[];
    for (int i = 0; i < bandLevels.length; i++) {
      final x = (size.width / (bandLevels.length - 1)) * i;
      final norm = (enabled ? bandLevels[i] : 0).clamp(-1500, 1500) / 1500.0;
      final y = midY - (norm * (midY - 8));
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
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final activeColor = enabled ? accent : Colors.white38;
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          activeColor.withOpacity(enabled ? 0.35 : 0.08),
          secondary.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);

    final dotPaint = Paint()..color = Colors.white;
    for (final pt in points) {
      canvas.drawCircle(pt, 3.2, strokePaint);
      if (enabled) {
        canvas.drawCircle(pt, 1.8, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter oldDelegate) {
    if (oldDelegate.enabled != enabled || oldDelegate.accent != accent) {
      return true;
    }
    for (int i = 0; i < bandLevels.length; i++) {
      if (oldDelegate.bandLevels[i] != bandLevels[i]) return true;
    }
    return false;
  }
}
