// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/slap_service.dart';

class ActionTile extends StatelessWidget {
  final SlapAction action;
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback onTap;

  const ActionTile({
    super.key,
    required this.action,
    required this.isSelected,
    required this.isEnabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: isEnabled
          ? () {
              HapticFeedback.selectionClick();
              onTap();
            }
          : null,
      child: AnimatedContainer(
        duration: AppConstants.animationFast,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.primary.withAlpha(25)
              : colorScheme.surfaceContainerHighest.withAlpha(100),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isSelected
                ? colorScheme.primary.withAlpha(100)
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: AppConstants.animationFast,
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? colorScheme.primary
                      : isEnabled
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.outlineVariant,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.primary,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    action.label,
                    style: TextStyle(
                      color: isEnabled
                          ? colorScheme.onSurface
                          : colorScheme.outlineVariant,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    action.description,
                    style: TextStyle(
                      color: isEnabled
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.outlineVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              _getActionIcon(action),
              color: isSelected
                  ? colorScheme.primary
                  : isEnabled
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.outlineVariant,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  IconData _getActionIcon(SlapAction action) {
    switch (action) {
      case SlapAction.silence:
        return Icons.volume_off_rounded;
      case SlapAction.endCall:
        return Icons.call_end_rounded;
      case SlapAction.silenceThenEnd:
        return Icons.phonelink_erase_rounded;
    }
  }
}

class ActionSelector extends StatelessWidget {
  final SlapAction selectedAction;
  final PermissionStatus permissions;
  final ValueChanged<SlapAction> onActionChanged;

  const ActionSelector({
    super.key,
    required this.selectedAction,
    required this.permissions,
    required this.onActionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.touch_app_rounded,
              color: colorScheme.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Slap Action',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        ...SlapAction.values.map((action) {
          final isEnabled = action == SlapAction.silence
              ? permissions.canSilence
              : permissions.canEndCall;

          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ActionTile(
              action: action,
              isSelected: action == selectedAction,
              isEnabled: isEnabled,
              onTap: () => onActionChanged(action),
            ),
          );
        }),
      ],
    );
  }
}
