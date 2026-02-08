// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class SlapButton extends StatefulWidget {
  final bool isActive;
  final bool isDetecting;
  final VoidCallback onTap;

  const SlapButton({
    super.key,
    required this.isActive,
    required this.isDetecting,
    required this.onTap,
  });

  @override
  State<SlapButton> createState() => _SlapButtonState();
}

class _SlapButtonState extends State<SlapButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    if (widget.isDetecting) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(SlapButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isDetecting && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.isDetecting && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          final scale = widget.isDetecting ? _pulseAnimation.value : 1.0;
          return Transform.scale(
            scale: scale,
            child: child,
          );
        },
        child: AnimatedContainer(
          duration: AppConstants.animationNormal,
          curve: Curves.easeOutCubic,
          width: 180,
          height: 180,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: widget.isActive
                ? colorScheme.primaryGradient
                : colorScheme.disabledGradient,
            boxShadow: widget.isActive
                ? [
                    BoxShadow(
                      color: widget.isDetecting
                          ? colorScheme.warning.withAlpha(100)
                          : colorScheme.primary.withAlpha(100),
                      blurRadius: 40,
                      spreadRadius: 5,
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSwitcher(
                duration: AppConstants.animationFast,
                child: widget.isDetecting
                    ? Icon(
                        Icons.hearing_rounded,
                        key: const ValueKey('hearing'),
                        size: 56,
                        color: widget.isActive
                            ? Colors.white
                            : colorScheme.onSurfaceVariant,
                      )
                    : Image.asset(
                        'assets/images/hand.png',
                        key: const ValueKey('hand'),
                        width: 64,
                        height: 64,
                      ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AnimatedSwitcher(
                duration: AppConstants.animationFast,
                child: Text(
                  _statusText,
                  key: ValueKey(_statusText),
                  style: TextStyle(
                    color: widget.isActive
                        ? Colors.white
                        : colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _statusText {
    if (widget.isDetecting) return 'LISTENING';
    if (widget.isActive) return 'ACTIVE';
    return 'TAP TO START';
  }
}
