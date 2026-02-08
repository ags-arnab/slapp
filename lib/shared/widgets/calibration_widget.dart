// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/calibration_service.dart';

class CalibrationWidget extends StatefulWidget {
  final Function(CalibrationData result) onComplete;
  final VoidCallback? onCancel;
  final bool showHeader;
  final bool autoStart;

  const CalibrationWidget({
    super.key,
    required this.onComplete,
    this.onCancel,
    this.showHeader = true,
    this.autoStart = false,
  });

  @override
  State<CalibrationWidget> createState() => _CalibrationWidgetState();
}

class _CalibrationWidgetState extends State<CalibrationWidget>
    with TickerProviderStateMixin {
  final CalibrationService _calibrationService = CalibrationService();

  bool _isCalibrating = false;
  bool _isComplete = false;
  final List<double> _gForceSamples = [];
  final List<double> _soundSamples = [];
  static const int _requiredSamples = 6;

  double _peakGForce = 0;
  Timer? _sensorTimer;
  String _statusText = 'Tap Start to begin';

  CalibrationData? _calibrationResult;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _initServices();

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  Future<void> _initServices() async {
    await _calibrationService.initialize();
    if (widget.autoStart) {
      _startCalibration();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _sensorTimer?.cancel();
    _calibrationService.stopCalibrationMode();
    super.dispose();
  }

  Future<void> _startCalibration() async {
    setState(() {
      _isCalibrating = true;
      _isComplete = false;
      _gForceSamples.clear();
      _soundSamples.clear();
      _peakGForce = 0;
      _statusText = 'Slap your phone!';
      _calibrationResult = null;
    });

    HapticFeedback.mediumImpact();

    await _calibrationService.resetForNextSample();
    await _calibrationService.startCalibrationMode();

    _sensorTimer = Timer.periodic(const Duration(milliseconds: 30), (_) async {
      if (!mounted) return;

      final gForce = await _calibrationService.getLastGForce();
      if (gForce != null && mounted) {
        setState(() {
          if (gForce > _peakGForce) {
            _peakGForce = gForce;
          }
        });
      }

      final slapDetected = await _calibrationService.hasSlapDetected();
      if (slapDetected && mounted) {
        final confirmedPeak = await _calibrationService.getConfirmedPeak();
        if (confirmedPeak != null && confirmedPeak > 0) {
          final soundDb = await _calibrationService.getLastSoundLevel();
          _recordSample(confirmedPeak, soundDb);
        }
      }
    });
  }

  void _recordSample(double gForce, double? soundDb) {
    if (gForce < 2.0) {
      setState(() {
        _statusText = 'Slap too weak! Try harder.';
        _peakGForce = 0;
      });
      _calibrationService.resetForNextSample();
      return;
    }

    HapticFeedback.heavyImpact();

    setState(() {
      _gForceSamples.add(gForce);
      if (soundDb != null && soundDb > 0) {
        _soundSamples.add(soundDb);
      }
      _peakGForce = 0;

      if (_gForceSamples.length >= _requiredSamples) {
        _completeCalibration();
      } else {
        _statusText = '${_requiredSamples - _gForceSamples.length} more to go!';
        _calibrationService.resetForNextSample();
      }
    });
  }

  Future<void> _completeCalibration() async {
    _sensorTimer?.cancel();
    await _calibrationService.stopCalibrationMode();

    try {
      final result = await _calibrationService.complete6SlapCalibration(
        _gForceSamples,
      );

      if (_soundSamples.isNotEmpty) {
        final avgSound =
            _soundSamples.reduce((a, b) => a + b) / _soundSamples.length;
        final soundThreshold = (avgSound - 10).clamp(60.0, 90.0);
        await _calibrationService.setSoundThreshold(soundThreshold);
      }

      setState(() {
        _isCalibrating = false;
        _isComplete = true;
        _calibrationResult = result;
        _statusText = 'Calibration complete!';
      });
      HapticFeedback.mediumImpact();

      widget.onComplete(result);
    } catch (e) {
      setState(() {
        _statusText = 'Error: ${e.toString()}';
      });
    }
  }

  void _redoCalibration() {
    HapticFeedback.lightImpact();
    _startCalibration();
  }

  double get _averageGForce {
    if (_gForceSamples.isEmpty) return 0;
    return _gForceSamples.reduce((a, b) => a + b) / _gForceSamples.length;
  }

  double get _averageSoundDb {
    if (_soundSamples.isEmpty) return 0;
    return _soundSamples.reduce((a, b) => a + b) / _soundSamples.length;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader) ...[
          Text(
            'Calibration',
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _isCalibrating
                ? 'Slap your phone $_requiredSamples times'
                : _isComplete
                ? 'Review your calibration'
                : 'Tap Start to begin',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
        ],

        Expanded(
          child: _isComplete
              ? _buildCompletionUI(colorScheme)
              : _isCalibrating
              ? _buildActiveCalibrationUI(colorScheme)
              : _buildStartUI(colorScheme),
        ),
      ],
    );
  }

  Widget _buildStartUI(ColorScheme colorScheme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary.withAlpha(20),
            border: Border.all(color: colorScheme.primary, width: 3),
          ),
          child: const Center(
            child: Text('👋', style: TextStyle(fontSize: 64)),
          ),
        ),
        const SizedBox(height: 32),
        Text(
          'Slap your phone 6 times',
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'We\'ll calibrate G-force and sound detection',
          style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 14),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 40),
        SizedBox(
          width: 200,
          child: ElevatedButton(
            onPressed: _startCalibration,
            style: ElevatedButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Start Calibration',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if (widget.onCancel != null) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: widget.onCancel,
            child: Text(
              'Skip',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActiveCalibrationUI(ColorScheme colorScheme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_requiredSamples, (index) {
            final isComplete = index < _gForceSamples.length;
            return Container(
              width: 14,
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isComplete
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
              ),
              child: isComplete
                  ? const Icon(Icons.check, size: 9, color: Colors.white)
                  : null,
            );
          }),
        ),
        const SizedBox(height: 8),
        Text(
          '${_gForceSamples.length}/$_requiredSamples',
          style: TextStyle(
            color: colorScheme.onSurfaceVariant,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 32),

        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _pulseAnimation.value,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary.withAlpha(20),
                  border: Border.all(color: colorScheme.primary, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.primary.withAlpha(40),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('👋', style: TextStyle(fontSize: 40)),
                    const SizedBox(height: 4),
                    Text(
                      '${_peakGForce.toStringAsFixed(1)}G',
                      style: TextStyle(
                        color: _peakGForce > 2.0
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 24),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: _statusText.contains('weak')
                ? colorScheme.error.withAlpha(20)
                : colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            _statusText,
            style: TextStyle(
              color: _statusText.contains('weak')
                  ? colorScheme.error
                  : colorScheme.onSurfaceVariant,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 24),

        if (_gForceSamples.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: _gForceSamples.map((s) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withAlpha(20),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${s.toStringAsFixed(1)}G',
                  style: TextStyle(
                    color: colorScheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        const SizedBox(height: 32),

        TextButton(
          onPressed: () {
            _sensorTimer?.cancel();
            _calibrationService.stopCalibrationMode();
            widget.onCancel?.call();
          },
          child: Text('Cancel', style: TextStyle(color: colorScheme.error)),
        ),
      ],
    );
  }

  Widget _buildCompletionUI(ColorScheme colorScheme) {
    final result = _calibrationResult;
    if (result == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.success.withAlpha(20),
            ),
            child: Icon(
              Icons.check_circle,
              size: 60,
              color: colorScheme.success,
            ),
          ),
          const SizedBox(height: 24),

          Text(
            'Calibration Complete!',
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Average: ${_averageGForce.toStringAsFixed(1)}G',
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 14),
          ),
          if (_soundSamples.isNotEmpty)
            Text(
              'Sound: ${_averageSoundDb.toStringAsFixed(0)}dB',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 14,
              ),
            ),
          const SizedBox(height: 24),

          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.card,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _buildThresholdRow(
                  colorScheme,
                  '💥',
                  'Hard Slap',
                  result.lowThreshold,
                  'Strong force required',
                  colorScheme.error,
                ),
                const SizedBox(height: 12),
                _buildThresholdRow(
                  colorScheme,
                  '✋',
                  'Medium Slap',
                  result.mediumThreshold,
                  'Normal slap',
                  colorScheme.warning,
                ),
                const SizedBox(height: 12),
                _buildThresholdRow(
                  colorScheme,
                  '👆',
                  'Light Tap',
                  result.highThreshold,
                  'Easy to trigger',
                  colorScheme.success,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          OutlinedButton(
            onPressed: _redoCalibration,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: 32,
                vertical: 12,
              ),
            ),
            child: const Text('Redo'),
          ),
        ],
      ),
    );
  }

  Widget _buildThresholdRow(
    ColorScheme colorScheme,
    String emoji,
    String label,
    double value,
    String description,
    Color color,
  ) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 24)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                description,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withAlpha(20),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '${value.toStringAsFixed(1)}G',
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
