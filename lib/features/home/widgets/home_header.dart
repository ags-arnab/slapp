// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../controllers/home_controller.dart';

class HomeHeader extends StatelessWidget {
  final HomeController controller;
  final Animation<double> pulseAnimation;

  const HomeHeader({
    super.key,
    required this.controller,
    required this.pulseAnimation,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: colorScheme.primaryGradient,
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withAlpha(60),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Image.asset(
                'assets/images/hand.png',
                width: 28,
                height: 28,
              ),
            ),
          ),
          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppConstants.appName,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  AppConstants.appTagline,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          _buildStatusIndicator(colorScheme),
        ],
      ),
    );
  }

  Widget _buildStatusIndicator(ColorScheme colorScheme) {
    final isActive = controller.isEnabled && controller.isRunning;
    final isDetecting = controller.isDetecting;

    Color statusColor;
    String statusText;
    IconData statusIcon;

    if (isDetecting) {
      statusColor = colorScheme.warning;
      statusText = 'Listening';
      statusIcon = Icons.hearing_rounded;
    } else if (isActive) {
      statusColor = colorScheme.success;
      statusText = 'Ready';
      statusIcon = Icons.check_circle_rounded;
    } else {
      statusColor = colorScheme.onSurfaceVariant;
      statusText = 'Off';
      statusIcon = Icons.power_settings_new_rounded;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: statusColor.withAlpha(20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor.withAlpha(50)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDetecting)
            _buildPulsingDot(statusColor)
          else
            Icon(statusIcon, color: statusColor, size: 14),
          const SizedBox(width: 6),
          Text(
            statusText,
            style: TextStyle(
              color: statusColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPulsingDot(Color color) {
    return AnimatedBuilder(
      animation: pulseAnimation,
      builder: (context, child) => Transform.scale(
        scale: pulseAnimation.value,
        child: Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [BoxShadow(color: color.withAlpha(100), blurRadius: 8)],
          ),
        ),
      ),
    );
  }
}
