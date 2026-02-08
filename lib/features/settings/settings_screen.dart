// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/constants/legal_texts.dart';
import '../../core/services/calibration_service.dart';
import '../../core/services/slap_service.dart';
import 'about_app_screen.dart';
import 'about_developer_screen.dart';
import 'calibration_screen.dart';
import 'legal_document_screen.dart';
import 'widgets/advanced_section.dart';
import 'widgets/settings_tile.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> {
  final CalibrationService _calibrationService = CalibrationService();
  final SlapService _slapService = SlapService();
  bool _isCalibrated = false;
  String _calibrationInfo = 'Not calibrated';
  bool _riderMode = false;

  bool _useManualOverride = false;
  double _lowThreshold = 5.0;
  double _mediumThreshold = 3.5;
  double _highThreshold = 2.5;

  @override
  void initState() {
    super.initState();
    _loadCalibrationStatus();
    _loadRiderMode();
    _loadAdvancedSettings();
  }

  Future<void> _loadAdvancedSettings() async {
    final useOverride = await _slapService.getUseManualOverride();
    final low = await _slapService.getLowThreshold();
    final medium = await _slapService.getMediumThreshold();
    final high = await _slapService.getHighThreshold();
    if (mounted) {
      setState(() {
        _useManualOverride = useOverride;
        _lowThreshold = low;
        _mediumThreshold = medium;
        _highThreshold = high;
      });
    }
  }

  /// Reload all settings - can be called externally when tab becomes active
  Future<void> refreshSettings() async {
    await _loadCalibrationStatus();
    await _loadRiderMode();
    await _loadAdvancedSettings();
  }

  Future<void> _loadCalibrationStatus() async {
    await _calibrationService.initialize();
    if (mounted) {
      setState(() {
        _isCalibrated = _calibrationService.isCalibrated;
        if (_isCalibrated) {
          final data = _calibrationService.calibrationData;
          _calibrationInfo =
              'Last calibrated ${_formatDate(data.calibratedAt)}';
        }
      });
    }
  }

  Future<void> _loadRiderMode() async {
    final enabled = await _slapService.getDoubleTapMode();
    if (mounted) {
      setState(() => _riderMode = enabled);
    }
  }

  Future<void> _setRiderMode(bool enabled) async {
    HapticFeedback.mediumImpact();
    setState(() => _riderMode = enabled);
    await _slapService.setDoubleTapMode(enabled);
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays == 0) return 'today';
    if (diff.inDays == 1) return 'yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Settings',
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: _buildSection(
                context,
                title: 'Calibration',
                children: [
                  SettingsTile(
                    icon: Icons.tune_rounded,
                    iconColor: colorScheme.warning,
                    title: 'Recalibrate',
                    subtitle: _calibrationInfo,
                    onTap: () async {
                      final result = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CalibrationScreen(),
                        ),
                      );
                      if (result == true) {
                        _loadCalibrationStatus();
                      }
                    },
                  ),
                  SettingsTile(
                    icon: _isCalibrated
                        ? Icons.check_circle_outline
                        : Icons.error_outline,
                    iconColor: _isCalibrated
                        ? colorScheme.success
                        : colorScheme.error,
                    title: 'Status',
                    subtitle: _isCalibrated
                        ? 'Calibration complete'
                        : 'Using default settings',
                    showArrow: false,
                  ),
                ],
              ),
            ),

            SliverToBoxAdapter(
              child: _buildSection(
                context,
                title: 'Detection',
                children: [
                  SettingsToggleTile(
                    icon: Icons.two_wheeler_rounded,
                    iconColor: colorScheme.primary,
                    title: 'Rider Mode',
                    subtitle: 'Double-slap required (for bumpy roads)',
                    value: _riderMode,
                    onChanged: _setRiderMode,
                  ),
                  SettingsTile(
                    icon: Icons.info_outline_rounded,
                    iconColor: colorScheme.onSurfaceVariant,
                    title: 'How it works',
                    subtitle: _riderMode
                        ? 'Two quick slaps within 400ms triggers action'
                        : 'Single slap triggers action immediately',
                    showArrow: false,
                  ),
                ],
              ),
            ),

            SliverToBoxAdapter(
              child: AdvancedSection(
                useManualOverride: _useManualOverride,
                lowThreshold: _lowThreshold,
                mediumThreshold: _mediumThreshold,
                highThreshold: _highThreshold,
                onOverrideChanged: (value) async {
                  await _slapService.setUseManualOverride(value);
                  await _loadAdvancedSettings();
                },
                onLowChanged: (v) => setState(() => _lowThreshold = v),
                onMediumChanged: (v) => setState(() => _mediumThreshold = v),
                onHighChanged: (v) => setState(() => _highThreshold = v),
                onLowChangeEnd: (v) => _slapService.setLowThreshold(v),
                onMediumChangeEnd: (v) => _slapService.setMediumThreshold(v),
                onHighChangeEnd: (v) => _slapService.setHighThreshold(v),
              ),
            ),

            SliverToBoxAdapter(
              child: _buildSection(
                context,
                title: 'App',
                children: [
                  SettingsTile(
                    icon: Icons.info_outline_rounded,
                    iconColor: colorScheme.primary,
                    title: 'About ${AppConstants.appName}',
                    subtitle: 'App information and features',
                    onTap: () => _navigateTo(context, const AboutAppScreen()),
                  ),
                  SettingsTile(
                    icon: Icons.new_releases_outlined,
                    iconColor: colorScheme.success,
                    title: 'Version',
                    subtitle: AppConstants.appVersion,
                    showArrow: false,
                  ),
                ],
              ),
            ),

            SliverToBoxAdapter(
              child: _buildSection(
                context,
                title: 'Developer',
                children: [
                  SettingsTile(
                    icon: Icons.person_outline_rounded,
                    iconColor: colorScheme.secondary,
                    title: 'About Developer',
                    subtitle: LegalTexts.developerName,
                    onTap: () =>
                        _navigateTo(context, const AboutDeveloperScreen()),
                  ),
                  SettingsTile(
                    icon: Icons.business_rounded,
                    iconColor: colorScheme.warning,
                    title: 'Company',
                    subtitle: LegalTexts.companyName,
                    showArrow: false,
                  ),
                ],
              ),
            ),

            SliverToBoxAdapter(
              child: _buildSection(
                context,
                title: 'Legal',
                children: [
                  SettingsTile(
                    icon: Icons.description_outlined,
                    iconColor: colorScheme.error,
                    title: 'Terms and Conditions',
                    subtitle: 'Usage terms and restrictions',
                    onTap: () => _navigateTo(
                      context,
                      LegalDocumentScreen(
                        title: LegalTexts.termsTitle,
                        content: LegalTexts.termsContent,
                      ),
                    ),
                  ),
                  SettingsTile(
                    icon: Icons.privacy_tip_outlined,
                    iconColor: colorScheme.tertiary,
                    title: 'Privacy Policy',
                    subtitle: 'How we handle your data',
                    onTap: () => _navigateTo(
                      context,
                      LegalDocumentScreen(
                        title: LegalTexts.privacyTitle,
                        content: LegalTexts.privacyContent,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: colorScheme.primaryGradient,
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.primary.withAlpha(60),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Image.asset(
                          'assets/images/hand.png',
                          width: 36,
                          height: 36,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppConstants.appName,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Made by ${LegalTexts.developerName}',
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '© ${DateTime.now().year} ${LegalTexts.companyName}',
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: colorScheme.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.outlineVariant.withAlpha(100),
              ),
            ),
            child: Column(
              children: [
                for (int i = 0; i < children.length; i++) ...[
                  children[i],
                  if (i < children.length - 1)
                    Divider(
                      height: 1,
                      indent: 56,
                      color: colorScheme.outlineVariant,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _navigateTo(BuildContext context, Widget screen) {
    HapticFeedback.selectionClick();
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }
}
