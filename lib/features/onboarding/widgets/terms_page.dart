// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/legal_texts.dart';

class TermsPage extends StatelessWidget {
  final bool termsAccepted;
  final ValueChanged<bool> onTermsAcceptedChanged;

  const TermsPage({
    super.key,
    required this.termsAccepted,
    required this.onTermsAcceptedChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),

          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorScheme.card,
                border: Border.all(
                  color: colorScheme.primary.withAlpha(100),
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.gavel_rounded,
                size: 36,
                color: colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 24),

          Center(
            child: Text(
              'Terms & Privacy',
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),

          Center(
            child: Text(
              'Please review and accept to continue',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withAlpha(50),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.outlineVariant.withAlpha(100),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTermsItem(
                  colorScheme,
                  Icons.check_circle_outline,
                  'App is for personal use only',
                ),
                const SizedBox(height: 12),
                _buildTermsItem(
                  colorScheme,
                  Icons.check_circle_outline,
                  'All data stays on your device',
                ),
                const SizedBox(height: 12),
                _buildTermsItem(
                  colorScheme,
                  Icons.check_circle_outline,
                  'Requires phone permissions to work',
                ),
                const SizedBox(height: 12),
                _buildTermsItem(
                  colorScheme,
                  Icons.check_circle_outline,
                  'Not responsible for missed calls',
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: _buildViewButton(
                  colorScheme,
                  'Terms of Service',
                  () => _showLegalDocument(
                    context,
                    LegalTexts.termsTitle,
                    LegalTexts.termsContent,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildViewButton(
                  colorScheme,
                  'Privacy Policy',
                  () => _showLegalDocument(
                    context,
                    LegalTexts.privacyTitle,
                    LegalTexts.privacyContent,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onTermsAcceptedChanged(!termsAccepted);
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: termsAccepted
                    ? colorScheme.success.withAlpha(15)
                    : colorScheme.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: termsAccepted
                      ? colorScheme.success.withAlpha(100)
                      : colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: termsAccepted
                          ? colorScheme.success
                          : Colors.transparent,
                      border: Border.all(
                        color: termsAccepted
                            ? colorScheme.success
                            : colorScheme.outline,
                        width: 2,
                      ),
                    ),
                    child: termsAccepted
                        ? const Icon(Icons.check, size: 18, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'I accept the Terms of Service and Privacy Policy',
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildTermsItem(ColorScheme colorScheme, IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.success),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildViewButton(
    ColorScheme colorScheme,
    String label,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.primary.withAlpha(15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: colorScheme.primary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  void _showLegalDocument(BuildContext context, String title, String content) {
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close_rounded,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colorScheme.outlineVariant),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    content,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
