// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import 'widgets/terms_page.dart';
import '../../core/services/calibration_service.dart';
import '../../shared/widgets/calibration_widget.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  final CalibrationService _calibrationService = CalibrationService();

  int _currentPage = 0;
  bool _termsAccepted = false;

  bool _isCalibrationComplete = false;
  CalibrationData? _calibrationResult;

  final List<OnboardingPageData> _introPages = [
    OnboardingPageData(
      icon: Icons.waving_hand_rounded,
      title: 'Welcome to slApp',
      subtitle: 'Hands-free call control',
      description:
          'Silence or end incoming calls with a simple slap gesture on the back of your phone.',
    ),
    OnboardingPageData(
      icon: Icons.directions_bike_rounded,
      title: 'Perfect for Riders',
      subtitle: 'Stay safe on the road',
      description:
          'No need to reach for your phone. Keep your hands on the handlebars and manage calls effortlessly.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initServices();
  }

  Future<void> _initServices() async {
    await _calibrationService.initialize();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  int get _totalPages =>
      _introPages.length + 3; // intro + terms + calibration + complete

  bool get _allCalibrated =>
      _isCalibrationComplete && _calibrationResult != null;

  Future<void> _completeOnboarding() async {
    HapticFeedback.mediumImpact();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_complete', true);
    await prefs.setBool('terms_accepted', true);
    await prefs.setString(
      'terms_accepted_date',
      DateTime.now().toIso8601String(),
    );
    await _calibrationService.setOnboardingComplete();

    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: _buildProgressIndicator(colorScheme),
            ),

            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (page) {
                  setState(() => _currentPage = page);
                  HapticFeedback.selectionClick();
                },
                itemCount: _totalPages,
                itemBuilder: (context, index) {
                  if (index < _introPages.length) {
                    return _buildIntroPage(_introPages[index]);
                  } else if (index == _introPages.length) {
                    return TermsPage(
                      termsAccepted: _termsAccepted,
                      onTermsAcceptedChanged: (v) => setState(() => _termsAccepted = v),
                    );
                  } else if (index == _introPages.length + 1) {
                    return _buildCalibrationPage();
                  } else {
                    return _buildCompletePage();
                  }
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(24),
              child: _buildNavigationButtons(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressIndicator(ColorScheme colorScheme) {
    return Row(
      children: List.generate(_totalPages, (index) {
        final isActive = index <= _currentPage;
        return Expanded(
          child: Container(
            height: 4,
            margin: EdgeInsets.only(right: index < _totalPages - 1 ? 8 : 0),
            decoration: BoxDecoration(
              color: isActive
                  ? colorScheme.primary
                  : colorScheme.outlineVariant.withAlpha(50),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildIntroPage(OnboardingPageData page) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: colorScheme.primaryGradient,
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withAlpha(80),
                  blurRadius: 40,
                  spreadRadius: 10,
                ),
              ],
            ),
            child: Icon(page.icon, size: 64, color: Colors.white),
          ),
          const SizedBox(height: 48),
          Text(
            page.title,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            page.subtitle,
            style: TextStyle(
              color: colorScheme.primary,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Text(
            page.description,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 15,
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildCalibrationPage() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: CalibrationWidget(
        showHeader: true,
        autoStart: false,
        onComplete: (result) {
          setState(() {
            _calibrationResult = result;
            _isCalibrationComplete = true;
          });
        },
        onCancel: () {
          _nextPage();
        },
      ),
    );
  }

  Widget _buildCompletePage() {
    final colorScheme = Theme.of(context).colorScheme;
    final result = _calibrationResult;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.success.withAlpha(20),
            ),
            child: Icon(
              Icons.check_circle,
              size: 80,
              color: colorScheme.success,
            ),
          ),
          const SizedBox(height: 40),
          Text(
            'You\'re all set!',
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            _allCalibrated
                ? 'Calibration complete. slApp is ready!'
                : 'slApp is ready with default settings.\nYou can calibrate later in Settings.',
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 15,
              height: 1.6,
            ),
            textAlign: TextAlign.center,
          ),

          if (_allCalibrated && result != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.card,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _buildCalibrationResult(
                    colorScheme,
                    '💥 Hard Slap',
                    result.lowThreshold,
                    colorScheme.error,
                  ),
                  const SizedBox(height: 8),
                  _buildCalibrationResult(
                    colorScheme,
                    '✋ Medium Slap',
                    result.mediumThreshold,
                    colorScheme.warning,
                  ),
                  const SizedBox(height: 8),
                  _buildCalibrationResult(
                    colorScheme,
                    '👆 Light Tap',
                    result.highThreshold,
                    colorScheme.success,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCalibrationResult(
    ColorScheme colorScheme,
    String label,
    double value,
    Color color,
  ) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 16)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withAlpha(20),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '${value.toStringAsFixed(1)}G',
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNavigationButtons() {
    final colorScheme = Theme.of(context).colorScheme;
    final isTermsPage = _currentPage == _introPages.length;
    final isCalibrationPage = _currentPage == _introPages.length + 1;
    final isCompletePage = _currentPage == _totalPages - 1;

    if (isCompletePage) {
      return SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _completeOnboarding,
          style: ElevatedButton.styleFrom(
            backgroundColor: colorScheme.success,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle_rounded, size: 20),
              SizedBox(width: 8),
              Text(
                'Start Using slApp',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        if (_currentPage > 0)
          Expanded(
            child: OutlinedButton(
              onPressed: _previousPage,
              style: OutlinedButton.styleFrom(
                foregroundColor: colorScheme.onSurfaceVariant,
                side: BorderSide(color: colorScheme.outlineVariant),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Back'),
            ),
          ),
        if (_currentPage > 0) const SizedBox(width: 16),
        Expanded(
          flex: _currentPage > 0 ? 1 : 2,
          child: ElevatedButton(
            onPressed: isTermsPage && !_termsAccepted
                ? null
                : isCalibrationPage
                ? _nextPage
                : _nextPage,
            style: ElevatedButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              disabledBackgroundColor: colorScheme.outlineVariant,
              disabledForegroundColor: colorScheme.onSurfaceVariant,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  isCalibrationPage
                      ? (_allCalibrated ? 'Save' : 'Skip')
                      : 'Next',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class OnboardingPageData {
  final IconData icon;
  final String title;
  final String subtitle;
  final String description;

  const OnboardingPageData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.description,
  });
}
