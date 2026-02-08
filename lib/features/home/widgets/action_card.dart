// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/slap_service.dart';
import '../controllers/home_controller.dart';

class ActionCard extends StatelessWidget {
  final HomeController controller;

  const ActionCard({
    super.key,
    required this.controller,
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colorScheme.secondary.withAlpha(30),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.touch_app_rounded,
                  color: colorScheme.secondary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Slap Action',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          _buildActionOption(
            colorScheme: colorScheme,
            title: 'Silence',
            subtitle: 'Mute the ringer',
            icon: Icons.volume_off_rounded,
            isSelected: controller.currentAction == SlapAction.silence,
            onTap: () => controller.setAction(SlapAction.silence),
          ),
          const SizedBox(height: 8),
          _buildActionOption(
            colorScheme: colorScheme,
            title: 'End Call',
            subtitle: 'Reject the call',
            icon: Icons.call_end_rounded,
            isSelected: controller.currentAction == SlapAction.endCall,
            onTap: () => controller.setAction(SlapAction.endCall),
          ),
          const SizedBox(height: 8),
          _buildActionOption(
            colorScheme: colorScheme,
            title: 'Silence then End',
            subtitle: '1st slap silences, 2nd ends call',
            icon: Icons.phonelink_erase_rounded,
            isSelected: controller.currentAction == SlapAction.silenceThenEnd,
            onTap: () => controller.setAction(SlapAction.silenceThenEnd),
          ),
        ],
      ),
    );
  }

  Widget _buildActionOption({
    required ColorScheme colorScheme,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.primary.withAlpha(15)
              : colorScheme.surfaceContainerHighest.withAlpha(100),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? colorScheme.primary.withAlpha(60)
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected
                    ? colorScheme.primary.withAlpha(30)
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isSelected
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? colorScheme.primary : Colors.transparent,
                border: Border.all(
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.outline.withAlpha(100),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Icon(Icons.check, color: colorScheme.onPrimary, size: 14)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
