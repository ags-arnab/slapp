// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';

class HorizontalBarSlider extends StatefulWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  const HorizontalBarSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
  });

  @override
  State<HorizontalBarSlider> createState() => _HorizontalBarSliderState();
}

class _HorizontalBarSliderState extends State<HorizontalBarSlider>
    with TickerProviderStateMixin {
  late AnimationController _glowController;
  late Animation<double> _glowAnimation;

  bool _isDragging = false;
  int _lastHapticBar = -1;

  static const int _barCount = 30;
  static const double _barWidth = 4.0;
  static const double _barSpacing = 6.0;
  static const double _barHeight = 40.0;

  @override
  void initState() {
    super.initState();
    _lastHapticBar = (widget.value * _barCount).round();

    _glowController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _glowAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  void _onDragStart() {
    setState(() => _isDragging = true);
    HapticFeedback.lightImpact();
  }

  void _onDragEnd() {
    setState(() => _isDragging = false);
    HapticFeedback.mediumImpact();
    widget.onChangeEnd?.call(widget.value);
  }

  void _updateValue(double localX, double width) {
    final padding = 20.0;
    final effectiveWidth = width - (padding * 2);
    final clampedX = (localX - padding).clamp(0.0, effectiveWidth);
    double value = clampedX / effectiveWidth;
    value = value.clamp(0.0, 1.0);

    final currentBar = (value * _barCount).round();
    if (currentBar != _lastHapticBar) {
      HapticFeedback.selectionClick();
      _lastHapticBar = currentBar;
    }

    widget.onChanged(value);
  }

  String _getLevelLabel(double value) {
    if (value < 0.33) return 'Low';
    if (value < 0.66) return 'Medium';
    return 'High';
  }

  String _getLevelDescription(double value) {
    if (value < 0.33) return 'Requires a firm slap';
    if (value < 0.66) return 'Balanced detection';
    return 'Sensitive to light taps';
  }

  Color _getLevelColor(double value, ColorScheme colorScheme) {
    if (value < 0.33) return colorScheme.success;
    if (value < 0.66) return colorScheme.warning;
    return colorScheme.error;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final percentage = (widget.value * 100).round();
    final levelColor = _getLevelColor(widget.value, colorScheme);

    return Column(
      children: [
        _buildHeader(colorScheme, levelColor),

        const SizedBox(height: 24),

        _buildPercentageDisplay(percentage, levelColor, colorScheme),

        const SizedBox(height: 20),

        _buildBarSlider(colorScheme),

        const SizedBox(height: 16),

        _buildQuickSelect(colorScheme),
      ],
    );
  }

  Widget _buildHeader(ColorScheme colorScheme, Color levelColor) {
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
                _getLevelDescription(widget.value),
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
          child: Text(
            _getLevelLabel(widget.value),
            style: TextStyle(
              color: levelColor,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPercentageDisplay(int percentage, Color levelColor, ColorScheme colorScheme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        AnimatedCounter(
          value: percentage,
          duration: const Duration(milliseconds: 300),
          style: TextStyle(
            color: levelColor,
            fontSize: 56,
            fontWeight: FontWeight.bold,
            height: 1,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10, left: 2),
          child: Text(
            '%',
            style: TextStyle(
              color: levelColor.withAlpha(180),
              fontSize: 24,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBarSlider(ColorScheme colorScheme) {
    return GestureDetector(
      onHorizontalDragStart: (details) {
        _onDragStart();
        _updateValue(details.localPosition.dx, _calculateSliderWidth());
      },
      onHorizontalDragUpdate: (details) {
        _updateValue(details.localPosition.dx, _calculateSliderWidth());
      },
      onHorizontalDragEnd: (_) => _onDragEnd(),
      onTapDown: (details) {
        _onDragStart();
        _updateValue(details.localPosition.dx, _calculateSliderWidth());
      },
      onTapUp: (_) => _onDragEnd(),
      child: AnimatedBuilder(
        animation: _glowAnimation,
        builder: (context, child) {
          return Container(
            height: _barHeight + 40,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withAlpha(50),
              borderRadius: BorderRadius.circular(16),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return CustomPaint(
                  size: Size(constraints.maxWidth, _barHeight),
                  painter: _BarSliderPainter(
                    value: widget.value,
                    barCount: _barCount,
                    barWidth: _barWidth,
                    barSpacing: _barSpacing,
                    barHeight: _barHeight,
                    isDragging: _isDragging,
                    glowValue: _glowAnimation.value,
                    successColor: colorScheme.success,
                    warningColor: colorScheme.warning,
                    errorColor: colorScheme.error,
                    inactiveColor: colorScheme.outlineVariant.withAlpha(60),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  double _calculateSliderWidth() {
    return (_barCount * (_barWidth + _barSpacing)) + 40;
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
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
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
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _BarSliderPainter extends CustomPainter {
  final double value;
  final int barCount;
  final double barWidth;
  final double barSpacing;
  final double barHeight;
  final bool isDragging;
  final double glowValue;
  final Color successColor;
  final Color warningColor;
  final Color errorColor;
  final Color inactiveColor;

  _BarSliderPainter({
    required this.value,
    required this.barCount,
    required this.barWidth,
    required this.barSpacing,
    required this.barHeight,
    required this.isDragging,
    required this.glowValue,
    required this.successColor,
    required this.warningColor,
    required this.errorColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final totalBarWidth = barWidth + barSpacing;
    final totalWidth = barCount * totalBarWidth;
    final startX = (size.width - totalWidth) / 2;
    final centerY = size.height / 2;

    final activeBarCount = (value * barCount).round();

    for (int i = 0; i < barCount; i++) {
      final x = startX + (i * totalBarWidth);
      final isActive = i < activeBarCount;
      final position = i / barCount;

      Color barColor;
      if (isActive) {
        barColor = _getColorForPosition(position);
      } else {
        barColor = inactiveColor;
      }

      if (isActive && i >= activeBarCount - 3) {
        final glowIntensity = (1 - (activeBarCount - 1 - i) / 3) * glowValue;
        final glowPaint = Paint()
          ..color = barColor.withAlpha((60 * glowIntensity).round())
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x + barWidth / 2, centerY),
              width: barWidth + 8,
              height: barHeight + 8,
            ),
            const Radius.circular(4),
          ),
          glowPaint,
        );
      }

      final barPaint = Paint()..color = barColor;
      final scale = isActive && isDragging ? 1.05 : 1.0;
      final scaledHeight = barHeight * scale;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x + barWidth / 2, centerY),
            width: barWidth,
            height: scaledHeight,
          ),
          const Radius.circular(2),
        ),
        barPaint,
      );
    }
  }

  Color _getColorForPosition(double position) {
    if (position < 0.33) {
      final t = position / 0.33;
      return Color.lerp(successColor, successColor, t) ?? successColor;
    } else if (position < 0.66) {
      final t = (position - 0.33) / 0.33;
      return Color.lerp(successColor, warningColor, t) ?? warningColor;
    } else {
      final t = (position - 0.66) / 0.34;
      return Color.lerp(warningColor, errorColor, t) ?? errorColor;
    }
  }

  @override
  bool shouldRepaint(covariant _BarSliderPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.glowValue != glowValue;
  }
}

class AnimatedCounter extends StatefulWidget {
  final int value;
  final Duration duration;
  final TextStyle style;

  const AnimatedCounter({
    super.key,
    required this.value,
    required this.duration,
    required this.style,
  });

  @override
  State<AnimatedCounter> createState() => _AnimatedCounterState();
}

class _AnimatedCounterState extends State<AnimatedCounter>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  int _previousValue = 0;

  @override
  void initState() {
    super.initState();
    _previousValue = widget.value;
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
    _animation = Tween<double>(
      begin: widget.value.toDouble(),
      end: widget.value.toDouble(),
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));
  }

  @override
  void didUpdateWidget(AnimatedCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _previousValue = oldWidget.value;
      _animation = Tween<double>(
        begin: _previousValue.toDouble(),
        end: widget.value.toDouble(),
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ));
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final currentValue = _animation.value.round();
        final digits = currentValue.toString().split('');

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: digits.map((digit) {
            return _AnimatedDigit(
              digit: digit,
              style: widget.style,
            );
          }).toList(),
        );
      },
    );
  }
}

class _AnimatedDigit extends StatefulWidget {
  final String digit;
  final TextStyle style;

  const _AnimatedDigit({
    required this.digit,
    required this.style,
  });

  @override
  State<_AnimatedDigit> createState() => _AnimatedDigitState();
}

class _AnimatedDigitState extends State<_AnimatedDigit>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));
    _fadeAnimation = Tween<double>(
      begin: 1.0,
      end: 1.0,
    ).animate(_controller);
  }

  @override
  void didUpdateWidget(_AnimatedDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.digit != widget.digit) {
      final goingUp = int.tryParse(widget.digit) != null &&
          int.tryParse(oldWidget.digit) != null &&
          int.parse(widget.digit) > int.parse(oldWidget.digit);

      _slideAnimation = Tween<Offset>(
        begin: Offset(0, goingUp ? 0.5 : -0.5),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ));
      _fadeAnimation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ));

      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: Text(
              widget.digit,
              style: widget.style,
            ),
          ),
        );
      },
    );
  }
}
