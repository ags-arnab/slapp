// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

enum StatusType { ready, listening, off, error, custom }

class StatusChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color? color;
  final StatusType type;
  final bool isAnimated;

  const StatusChip({
    super.key,
    required this.label,
    required this.icon,
    this.color,
    this.type = StatusType.custom,
    this.isAnimated = false,
  });

  /// Factory constructors for common states
  factory StatusChip.ready() {
    return const StatusChip(
      label: 'Ready',
      icon: Icons.check_circle_rounded,
      type: StatusType.ready,
    );
  }

  factory StatusChip.listening() {
    return const StatusChip(
      label: 'Listening',
      icon: Icons.hearing_rounded,
      type: StatusType.listening,
      isAnimated: true,
    );
  }

  factory StatusChip.off() {
    return const StatusChip(
      label: 'Off',
      icon: Icons.power_settings_new_rounded,
      type: StatusType.off,
    );
  }

  factory StatusChip.error() {
    return const StatusChip(
      label: 'Error',
      icon: Icons.error_rounded,
      type: StatusType.error,
    );
  }

  Color _getColor(ColorScheme colorScheme) {
    if (color != null) return color!;

    switch (type) {
      case StatusType.ready:
        return colorScheme.success;
      case StatusType.listening:
        return colorScheme.warning;
      case StatusType.off:
        return colorScheme.onSurfaceVariant;
      case StatusType.error:
        return colorScheme.error;
      case StatusType.custom:
        return colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final effectiveColor = _getColor(colorScheme);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: effectiveColor.withAlpha(25),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: effectiveColor.withAlpha(80),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isAnimated)
            _AnimatedIcon(icon: icon, color: effectiveColor)
          else
            Icon(icon, size: 16, color: effectiveColor),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: TextStyle(
              color: effectiveColor,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedIcon extends StatefulWidget {
  final IconData icon;
  final Color color;

  const _AnimatedIcon({required this.icon, required this.color});

  @override
  State<_AnimatedIcon> createState() => _AnimatedIconState();
}

class _AnimatedIconState extends State<_AnimatedIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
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
        return Opacity(
          opacity: _animation.value,
          child: Icon(widget.icon, size: 16, color: widget.color),
        );
      },
    );
  }
}
