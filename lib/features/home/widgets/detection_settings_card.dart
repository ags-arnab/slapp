// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/slap_service.dart';

class DetectionSettingsCard extends StatelessWidget {
  final bool useManualOverride;
  final bool isCalibrated;
  final double manualLowThreshold;
  final double manualMediumThreshold;
  final double manualHighThreshold;
  final double calibratedLowThreshold;
  final double calibratedMediumThreshold;
  final double calibratedHighThreshold;
  final SlapService slapService;
  final VoidCallback onCalibrate;
  final ValueChanged<bool> onManualOverrideChanged;
  final ValueChanged<double> onManualLowChanged;
  final ValueChanged<double> onManualMediumChanged;
  final ValueChanged<double> onManualHighChanged;

  const DetectionSettingsCard({
    super.key,
    required this.useManualOverride,
    required this.isCalibrated,
    required this.manualLowThreshold,
    required this.manualMediumThreshold,
    required this.manualHighThreshold,
    required this.calibratedLowThreshold,
    required this.calibratedMediumThreshold,
    required this.calibratedHighThreshold,
    required this.slapService,
    required this.onCalibrate,
    required this.onManualOverrideChanged,
    required this.onManualLowChanged,
    required this.onManualMediumChanged,
    required this.onManualHighChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant.withAlpha(100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.tertiary.withAlpha(30),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  color: colorScheme.tertiary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Detection Settings',
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      useManualOverride ? 'Manual override' : 'Calibrated',
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: useManualOverride,
                onChanged: (value) {
                  HapticFeedback.mediumImpact();
                  onManualOverrideChanged(value);
                },
                activeThumbColor: colorScheme.tertiary,
              ),
            ],
          ),

          const SizedBox(height: 16),

          if (useManualOverride) ...[
            _buildThresholdSlider(
              context: context,
              label: '💥 Hard',
              value: manualLowThreshold,
              min: 3.0,
              max: 10.0,
              color: colorScheme.error,
              onChanged: onManualLowChanged,
              onChangeEnd: (v) => slapService.setLowThreshold(v),
              colorScheme: colorScheme,
            ),
            const SizedBox(height: 12),
            _buildThresholdSlider(
              context: context,
              label: '✋ Med',
              value: manualMediumThreshold,
              min: 2.0,
              max: 8.0,
              color: colorScheme.warning,
              onChanged: onManualMediumChanged,
              onChangeEnd: (v) => slapService.setMediumThreshold(v),
              colorScheme: colorScheme,
            ),
            const SizedBox(height: 12),
            _buildThresholdSlider(
              context: context,
              label: '👆 Light',
              value: manualHighThreshold,
              min: 1.0,
              max: 6.0,
              color: colorScheme.success,
              onChanged: onManualHighChanged,
              onChangeEnd: (v) => slapService.setHighThreshold(v),
              colorScheme: colorScheme,
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _buildThresholdChip(
                    '💥 ${calibratedLowThreshold.toStringAsFixed(1)}G',
                    colorScheme.error,
                    colorScheme,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildThresholdChip(
                    '✋ ${calibratedMediumThreshold.toStringAsFixed(1)}G',
                    colorScheme.warning,
                    colorScheme,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildThresholdChip(
                    '👆 ${calibratedHighThreshold.toStringAsFixed(1)}G',
                    colorScheme.success,
                    colorScheme,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onCalibrate();
                },
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(isCalibrated ? 'Recalibrate' : 'Calibrate Now'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  side: BorderSide(color: colorScheme.primary.withAlpha(100)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildThresholdSlider({
    required BuildContext context,
    required String label,
    required double value,
    required double min,
    required double max,
    required Color color,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
    required ColorScheme colorScheme,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: color,
              inactiveTrackColor: colorScheme.surfaceContainerHighest,
              thumbColor: color,
              overlayColor: color.withAlpha(30),
              trackHeight: 4,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: ((max - min) * 2).toInt(),
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ),
        Container(
          width: 45,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: color.withAlpha(20),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            '${value.toStringAsFixed(1)}G',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _buildThresholdChip(
    String text,
    Color color,
    ColorScheme colorScheme,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(50)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
