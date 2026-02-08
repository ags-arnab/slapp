// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';

class AdvancedSection extends StatelessWidget {
  final bool useManualOverride;
  final double lowThreshold;
  final double mediumThreshold;
  final double highThreshold;
  final ValueChanged<bool> onOverrideChanged;
  final ValueChanged<double> onLowChanged;
  final ValueChanged<double> onMediumChanged;
  final ValueChanged<double> onHighChanged;
  final ValueChanged<double> onLowChangeEnd;
  final ValueChanged<double> onMediumChangeEnd;
  final ValueChanged<double> onHighChangeEnd;

  const AdvancedSection({
    super.key,
    required this.useManualOverride,
    required this.lowThreshold,
    required this.mediumThreshold,
    required this.highThreshold,
    required this.onOverrideChanged,
    required this.onLowChanged,
    required this.onMediumChanged,
    required this.onHighChanged,
    required this.onLowChangeEnd,
    required this.onMediumChangeEnd,
    required this.onHighChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              'ADVANCED',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.outlineVariant.withAlpha(100),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      color: colorScheme.tertiary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Manual G-Value Override',
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Bypass calibration with custom values',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: useManualOverride,
                      onChanged: (value) {
                        HapticFeedback.mediumImpact();
                        onOverrideChanged(value);
                      },
                      activeThumbColor: colorScheme.tertiary,
                    ),
                  ],
                ),

                if (useManualOverride) ...[
                  const SizedBox(height: 20),

                  _buildThresholdSlider(
                    context: context,
                    label: '💥 Hard Slap',
                    description: 'Needs firm slap',
                    value: lowThreshold,
                    min: 3.0,
                    max: 10.0,
                    color: colorScheme.error,
                    onChanged: onLowChanged,
                    onChangeEnd: onLowChangeEnd,
                    colorScheme: colorScheme,
                  ),
                  const SizedBox(height: 16),

                  _buildThresholdSlider(
                    context: context,
                    label: '✋ Medium Slap',
                    description: 'Normal slap',
                    value: mediumThreshold,
                    min: 2.0,
                    max: 8.0,
                    color: colorScheme.warning,
                    onChanged: onMediumChanged,
                    onChangeEnd: onMediumChangeEnd,
                    colorScheme: colorScheme,
                  ),
                  const SizedBox(height: 16),

                  _buildThresholdSlider(
                    context: context,
                    label: '👆 Light Tap',
                    description: 'Gentle tap triggers',
                    value: highThreshold,
                    min: 1.0,
                    max: 6.0,
                    color: colorScheme.success,
                    onChanged: onHighChanged,
                    onChangeEnd: onHighChangeEnd,
                    colorScheme: colorScheme,
                  ),

                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withAlpha(100),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: colorScheme.onSurfaceVariant,
                          size: 14,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Order: Hard > Medium > Light',
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThresholdSlider({
    required BuildContext context,
    required String label,
    required String description,
    required double value,
    required double min,
    required double max,
    required Color color,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
    required ColorScheme colorScheme,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    description,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withAlpha(20),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${value.toStringAsFixed(1)}G',
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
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
      ],
    );
  }
}
