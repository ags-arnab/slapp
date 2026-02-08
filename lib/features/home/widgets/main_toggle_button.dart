// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../controllers/home_controller.dart';

class MainToggleButton extends StatelessWidget {
  final HomeController controller;
  final Animation<double> pulseAnimation;

  const MainToggleButton({
    super.key,
    required this.controller,
    required this.pulseAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          const SizedBox(height: 20),

          GestureDetector(
            onTap: () {
              HapticFeedback.mediumImpact();
              controller.toggleEnabled();
            },
            child: AnimatedBuilder(
              animation: pulseAnimation,
              builder: (context, child) {
                final isActive = controller.isEnabled;
                return Transform.scale(
                  scale: isActive && controller.isDetecting
                      ? pulseAnimation.value
                      : 1.0,
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: isActive
                          ? colorScheme.primaryGradient
                          : colorScheme.disabledGradient,
                      boxShadow: [
                        BoxShadow(
                          color: isActive
                              ? colorScheme.primary.withAlpha(80)
                              : Colors.black.withAlpha(20),
                          blurRadius: 40,
                          spreadRadius: 10,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/images/hand.png',
                          width: 64,
                          height: 64,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isActive ? 'ACTIVE' : 'TAP TO START',
                          style: TextStyle(
                            color: Colors.white.withAlpha(isActive ? 255 : 200),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              controller.isDetecting
                  ? 'Slap the back of your phone!'
                  : controller.isEnabled
                  ? 'Waiting for incoming call...'
                  : 'Tap to enable slap detection',
              key: ValueKey(controller.isEnabled),
              style: TextStyle(
                color: controller.isDetecting
                    ? colorScheme.warning
                    : colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
