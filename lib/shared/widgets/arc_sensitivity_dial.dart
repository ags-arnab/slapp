// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';

enum SensitivityLevel {
  low('Low', 'Requires a firm slap'),
  medium('Medium', 'Balanced detection'),
  high('High', 'Sensitive to light taps');

  const SensitivityLevel(this.label, this.description);
  final String label;
  final String description;

  static SensitivityLevel fromValue(double value) {
    if (value < 0.33) return SensitivityLevel.low;
    if (value < 0.66) return SensitivityLevel.medium;
    return SensitivityLevel.high;
  }

  IconData get icon {
    switch (this) {
      case SensitivityLevel.low:
        return Icons.back_hand_rounded;
      case SensitivityLevel.medium:
        return Icons.pan_tool_rounded;
      case SensitivityLevel.high:
        return Icons.touch_app_rounded;
    }
  }
}

class ArcSensitivityDial extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  const ArcSensitivityDial({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
  });

  @override
  State<ArcSensitivityDial> createState() => _ArcSensitivityDialState();
}

class _ArcSensitivityDialState extends State<ArcSensitivityDial>
    with TickerProviderStateMixin {
  late AnimationController _arcController;
  late Animation<double> _arcAnimation;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _isDragging = false;
  double _lastHapticValue = 0;

  static const int _steps = 20;

  @override
  void initState() {
    super.initState();
    _lastHapticValue = widget.value;

    _arcController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _arcAnimation = CurvedAnimation(
      parent: _arcController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _arcController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onDragStart() {
    setState(() => _isDragging = true);
    _arcController.forward();
    HapticFeedback.lightImpact();
  }

  void _onDragEnd() {
    setState(() => _isDragging = false);
    _arcController.reverse();
    HapticFeedback.mediumImpact();
    widget.onChangeEnd?.call(widget.value);
  }

  void _updateValue(double localY, double height) {
    final padding = 30.0;
    final effectiveHeight = height - (padding * 2);
    final clampedY = (localY - padding).clamp(0.0, effectiveHeight);
    double value = 1.0 - (clampedY / effectiveHeight);
    value = value.clamp(0.0, 1.0);

    final stepValue = (value * _steps).round() / _steps;

    if ((stepValue - _lastHapticValue).abs() >= 1 / _steps) {
      HapticFeedback.selectionClick();
      _lastHapticValue = stepValue;
    }

    widget.onChanged(stepValue);
  }

  Color _getLevelColor(SensitivityLevel level, ColorScheme colorScheme) {
    switch (level) {
      case SensitivityLevel.low:
        return colorScheme.success;
      case SensitivityLevel.medium:
        return colorScheme.warning;
      case SensitivityLevel.high:
        return colorScheme.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final level = SensitivityLevel.fromValue(widget.value);
    final percentage = (widget.value * 100).round();
    final levelColor = _getLevelColor(level, colorScheme);

    return Column(
      children: [
        _buildHeader(colorScheme, level, levelColor),

        const SizedBox(height: 24),

        SizedBox(
          height: 220,
          child: Row(
            children: [
              Expanded(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_arcAnimation, _pulseAnimation]),
                  builder: (context, child) {
                    return CustomPaint(
                      painter: _ArcIndicatorPainter(
                        value: widget.value,
                        arcVisibility: _arcAnimation.value,
                        pulseValue: _pulseAnimation.value,
                        isDragging: _isDragging,
                        successColor: colorScheme.success,
                        warningColor: colorScheme.warning,
                        errorColor: colorScheme.error,
                        trackColor: colorScheme.outlineVariant.withAlpha(60),
                        surfaceColor: colorScheme.surface,
                      ),
                      child: Center(
                        child: _buildCenterDisplay(percentage, levelColor, colorScheme),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(width: 16),

              _buildVerticalSlider(colorScheme, levelColor),
            ],
          ),
        ),

        const SizedBox(height: 20),

        _buildQuickSelect(colorScheme),
      ],
    );
  }

  Widget _buildHeader(ColorScheme colorScheme, SensitivityLevel level, Color levelColor) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colorScheme.primary.withAlpha(25),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.tune_rounded,
            color: colorScheme.primary,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sensitivity',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                level.description,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: levelColor.withAlpha(25),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: levelColor.withAlpha(80)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(level.icon, color: levelColor, size: 14),
              const SizedBox(width: 4),
              Text(
                level.label,
                style: TextStyle(
                  color: levelColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCenterDisplay(int percentage, Color levelColor, ColorScheme colorScheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (child, animation) {
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.3),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                );
              },
              child: Text(
                '$percentage',
                key: ValueKey(percentage),
                style: TextStyle(
                  color: levelColor,
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  height: 1,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 2),
              child: Text(
                '%',
                style: TextStyle(
                  color: levelColor.withAlpha(150),
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            _isDragging ? 'Adjusting...' : 'Drag to adjust',
            key: ValueKey(_isDragging),
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalSlider(ColorScheme colorScheme, Color levelColor) {
    return GestureDetector(
      onVerticalDragStart: (details) {
        _onDragStart();
        _updateValue(details.localPosition.dy, 220);
      },
      onVerticalDragUpdate: (details) {
        _updateValue(details.localPosition.dy, 220);
      },
      onVerticalDragEnd: (_) => _onDragEnd(),
      onTapDown: (details) {
        _onDragStart();
        _updateValue(details.localPosition.dy, 220);
      },
      onTapUp: (_) => _onDragEnd(),
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return CustomPaint(
            size: const Size(60, 220),
            painter: _VerticalSliderPainter(
              value: widget.value,
              isDragging: _isDragging,
              pulseValue: _pulseAnimation.value,
              trackColor: colorScheme.outlineVariant.withAlpha(80),
              successColor: colorScheme.success,
              warningColor: colorScheme.warning,
              errorColor: colorScheme.error,
              surfaceColor: colorScheme.surface,
              levelColor: levelColor,
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickSelect(ColorScheme colorScheme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildQuickButton('Low', 0.15, colorScheme.success, colorScheme),
        const SizedBox(width: 8),
        _buildQuickButton('Medium', 0.5, colorScheme.warning, colorScheme),
        const SizedBox(width: 8),
        _buildQuickButton('High', 0.85, colorScheme.error, colorScheme),
      ],
    );
  }

  Widget _buildQuickButton(
    String label,
    double targetValue,
    Color color,
    ColorScheme colorScheme,
  ) {
    final isSelected = (widget.value - targetValue).abs() < 0.2;

    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        widget.onChanged(targetValue);
        widget.onChangeEnd?.call(targetValue);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withAlpha(25) : colorScheme.surfaceContainerHighest.withAlpha(80),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color.withAlpha(100) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? color : colorScheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ArcIndicatorPainter extends CustomPainter {
  final double value;
  final double arcVisibility;
  final double pulseValue;
  final bool isDragging;
  final Color successColor;
  final Color warningColor;
  final Color errorColor;
  final Color trackColor;
  final Color surfaceColor;

  static const double _startAngle = 0.65 * math.pi;
  static const double _sweepAngle = 1.7 * math.pi;

  _ArcIndicatorPainter({
    required this.value,
    required this.arcVisibility,
    required this.pulseValue,
    required this.isDragging,
    required this.successColor,
    required this.warningColor,
    required this.errorColor,
    required this.trackColor,
    required this.surfaceColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (arcVisibility <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 20;

    canvas.save();
    final scale = 0.8 + (0.2 * arcVisibility);
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    canvas.translate(-center.dx, -center.dy);

    final trackAlpha = (trackColor.a * 255 * arcVisibility).round().clamp(0, 255);
    final trackPaint = Paint()
      ..color = trackColor.withAlpha(trackAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      _startAngle,
      _sweepAngle,
      false,
      trackPaint,
    );

    if (value > 0) {
      _drawGradientArc(canvas, center, radius);
    }

    canvas.restore();
  }

  void _drawGradientArc(Canvas canvas, Offset center, double radius) {
    final sweepForValue = _sweepAngle * value;
    const segmentCount = 40;
    final segmentAngle = sweepForValue / segmentCount;

    for (int i = 0; i < segmentCount; i++) {
      final segmentProgress = i / segmentCount;
      final startAngle = _startAngle + (i * segmentAngle);
      final color = _getColorForPosition(segmentProgress * value);

      if (i == segmentCount - 1) {
        final glowPaint = Paint()
          ..color = color.withAlpha((40 * arcVisibility * (0.5 + pulseValue * 0.5)).round())
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          startAngle,
          segmentAngle * 1.5,
          false,
          glowPaint,
        );
      }

      final paint = Paint()
        ..color = color.withAlpha((255 * arcVisibility).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        segmentAngle * 1.2,
        false,
        paint,
      );
    }
  }

  Color _getColorForPosition(double position) {
    if (position < 0.33) {
      return successColor;
    } else if (position < 0.66) {
      final t = (position - 0.33) * 3;
      return Color.lerp(successColor, warningColor, t) ?? warningColor;
    } else {
      final t = (position - 0.66) * 3;
      return Color.lerp(warningColor, errorColor, t) ?? errorColor;
    }
  }

  @override
  bool shouldRepaint(covariant _ArcIndicatorPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.arcVisibility != arcVisibility ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.isDragging != isDragging;
  }
}

class _VerticalSliderPainter extends CustomPainter {
  final double value;
  final bool isDragging;
  final double pulseValue;
  final Color trackColor;
  final Color successColor;
  final Color warningColor;
  final Color errorColor;
  final Color surfaceColor;
  final Color levelColor;

  _VerticalSliderPainter({
    required this.value,
    required this.isDragging,
    required this.pulseValue,
    required this.trackColor,
    required this.successColor,
    required this.warningColor,
    required this.errorColor,
    required this.surfaceColor,
    required this.levelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final trackWidth = 8.0;
    final thumbRadius = isDragging ? 16.0 : 14.0;
    final padding = 30.0;
    final trackHeight = size.height - (padding * 2);

    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        centerX - trackWidth / 2,
        padding,
        trackWidth,
        trackHeight,
      ),
      const Radius.circular(4),
    );

    final trackPaint = Paint()..color = trackColor;
    canvas.drawRRect(trackRect, trackPaint);

    final activeHeight = trackHeight * value;
    if (activeHeight > 0) {
      _drawGradientTrack(canvas, centerX, trackWidth, padding, trackHeight, activeHeight);
    }

    final thumbY = padding + trackHeight * (1.0 - value);
    final thumbCenter = Offset(centerX, thumbY);

    final glowPaint = Paint()
      ..color = levelColor.withAlpha((60 + 30 * pulseValue).round())
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(thumbCenter, thumbRadius + 6, glowPaint);

    final shadowPaint = Paint()
      ..color = Colors.black.withAlpha(40)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(thumbCenter.translate(0, 2), thumbRadius, shadowPaint);

    final thumbFillPaint = Paint()..color = surfaceColor;
    canvas.drawCircle(thumbCenter, thumbRadius, thumbFillPaint);

    final thumbBorderPaint = Paint()
      ..color = levelColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(thumbCenter, thumbRadius, thumbBorderPaint);

    final dotPaint = Paint()..color = levelColor;
    canvas.drawCircle(thumbCenter, 4, dotPaint);

    _drawTickMarks(canvas, centerX, padding, trackHeight);
  }

  void _drawGradientTrack(Canvas canvas, double centerX, double trackWidth,
      double padding, double trackHeight, double activeHeight) {
    const segments = 30;
    final segmentHeight = activeHeight / segments;

    for (int i = 0; i < segments; i++) {
      final segmentProgress = i / segments;
      final segmentTop = padding + trackHeight - activeHeight + (i * segmentHeight);
      final color = _getColorForPosition(segmentProgress * value);

      final paint = Paint()..color = color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            centerX - trackWidth / 2,
            segmentTop,
            trackWidth,
            segmentHeight + 1,
          ),
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  void _drawTickMarks(Canvas canvas, double centerX, double padding, double trackHeight) {
    final tickPaint = Paint()
      ..color = trackColor.withAlpha(100)
      ..strokeWidth = 1;

    for (int i = 0; i <= 4; i++) {
      final y = padding + (trackHeight * i / 4);
      final tickWidth = i == 0 || i == 4 ? 12.0 : 8.0;
      canvas.drawLine(
        Offset(centerX - 20 - tickWidth, y),
        Offset(centerX - 20, y),
        tickPaint,
      );
    }
  }

  Color _getColorForPosition(double position) {
    if (position < 0.33) {
      return successColor;
    } else if (position < 0.66) {
      final t = (position - 0.33) * 3;
      return Color.lerp(successColor, warningColor, t) ?? warningColor;
    } else {
      final t = (position - 0.66) * 3;
      return Color.lerp(warningColor, errorColor, t) ?? errorColor;
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalSliderPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.levelColor != levelColor;
  }
}
