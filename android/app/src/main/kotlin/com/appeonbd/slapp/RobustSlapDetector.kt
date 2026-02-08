// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import kotlin.math.abs
import kotlin.math.sqrt

class RobustSlapDetector(private val context: Context) : SensorEventListener {

    interface SlapListener {
        fun onSlapDetected(confidence: Float)
    }

    companion object {
        private const val TAG = "RobustSlapDetector"

        private const val SAMPLE_RATE = SensorManager.SENSOR_DELAY_GAME

        private const val HIGH_PASS_ALPHA = 0.8f
        private const val LOW_PASS_ALPHA = 0.2f
        private const val BASELINE_ALPHA = 0.995f

        private const val THRESHOLD_STATIONARY = 2.5f
        private const val THRESHOLD_WALKING = 3.5f
        private const val THRESHOLD_IN_VEHICLE = 3.5f
        private const val DEFAULT_Z_AXIS_RATIO = 0.55f
        private const val GYRO_THRESHOLD = 6.0f

        private const val IMPULSE_MAX_DURATION_MS = 180L
        private const val COOLDOWN_MS = 500L
        private const val DOUBLE_TAP_WINDOW_MS = 500L
        private const val DOUBLE_TAP_MIN_INTERVAL_MS = 80L
        private const val STARTUP_IGNORE_MS = 1000L  // Ignore first 1s while phone vibrates from incoming call

        private const val NOISE_MULTIPLIER = 2.0f
        private const val MIN_ABOVE_NOISE = 1.0f

        private const val BASELINE_WINDOW_SIZE = 50

        private const val OSCILLATION_CHECK_WINDOW = 10
        private const val OSCILLATION_THRESHOLD = 5
        private const val SUSTAINED_VIBRATION_WINDOW = 20
        private const val SUSTAINED_VIBRATION_THRESHOLD = 0.7f

        private const val MIN_SLAP_THRESHOLD = 6.0f
        private const val RIDER_MODE_THRESHOLD = 2.5f
    }

    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val linearAccelSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION)
    private val accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val gyroscope = sensorManager?.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
    private val gravitySensor = sensorManager?.getDefaultSensor(Sensor.TYPE_GRAVITY)

    private var listener: SlapListener? = null
    private var isActive = false
    private val handler = Handler(Looper.getMainLooper())

    enum class DetectionMode {
        SINGLE_TAP,
        DOUBLE_TAP
    }
    private var detectionMode = DetectionMode.SINGLE_TAP

    private var highPassX = 0f
    private var highPassY = 0f
    private var highPassZ = 0f
    private var lastRawX = 0f
    private var lastRawY = 0f
    private var lastRawZ = 0f

    private val baselineWindow = ArrayDeque<Float>(BASELINE_WINDOW_SIZE)
    private var baselineMagnitude = 1.0f
    private var noiseLevel = 0.5f

    private var isTrackingImpulse = false
    private var impulseStartTime = 0L
    private var impulsePeakMagnitude = 0f
    private var impulsePeakZRatio = 0f
    private var impulseGyroPeak = 0f

    private val recentMagnitudes = ArrayDeque<Float>(OSCILLATION_CHECK_WINDOW)
    private val recentDirections = ArrayDeque<Int>(OSCILLATION_CHECK_WINDOW)

    private var lastGyroMagnitude = 0f
    private var gyroSmoothed = 0f

    private var gravityX = 0f
    private var gravityY = 0f
    private var gravityZ = 9.81f

    private var lastSlapTime = 0L
    private var pendingFirstTap = false
    private var firstTapTime = 0L
    private var activationTime = 0L

    private val recentHighReadings = ArrayDeque<Boolean>(SUSTAINED_VIBRATION_WINDOW)

    private var currentActivityState = ActivityDetector.STATE_UNKNOWN
    private var autoDoubleTapForVehicle = false

    private var soundDetector: SoundDetector? = null
    private var useSoundDetection = true
    private var soundConfidenceBonus = 0.2f

    private var impulseThreshold = THRESHOLD_STATIONARY
    private var zAxisRatioThreshold = DEFAULT_Z_AXIS_RATIO
    private var hasCalibration = false
    private var calibratedLowThreshold = 12.0f
    private var calibratedMediumThreshold = 10.0f
    private var calibratedHighThreshold = 8.0f

    private var eventCount = 0L
    private var lastLogTime = 0L

    fun setListener(listener: SlapListener) {
        this.listener = listener
    }

    fun setDetectionMode(mode: DetectionMode) {
        detectionMode = mode
        Log.i(TAG, "Detection mode set to: $mode")
    }

    fun activate() {
        if (isActive) return
        isActive = true
        resetState()
        activationTime = System.currentTimeMillis()

        val accelSensor = linearAccelSensor ?: accelerometer
        val sensorName = if (linearAccelSensor != null) "LINEAR_ACCELERATION" else "ACCELEROMETER"

        Log.i(TAG, "Activating with $sensorName sensor, mode=$detectionMode, ignoring first ${STARTUP_IGNORE_MS}ms")

        accelSensor?.let { sensor ->
            sensorManager?.registerListener(this, sensor, SAMPLE_RATE)
        }

        gyroscope?.let { sensor ->
            sensorManager?.registerListener(this, sensor, SAMPLE_RATE)
        }

        gravitySensor?.let { sensor ->
            sensorManager?.registerListener(this, sensor, SAMPLE_RATE)
        }
    }

    fun deactivate() {
        if (!isActive) return
        isActive = false
        sensorManager?.unregisterListener(this)
        Log.i(TAG, "Deactivated")
    }

    private fun resetState() {
        highPassX = 0f; highPassY = 0f; highPassZ = 0f
        lastRawX = 0f; lastRawY = 0f; lastRawZ = 0f
        baselineWindow.clear()
        baselineMagnitude = 1.0f
        noiseLevel = 0.5f
        isTrackingImpulse = false
        recentMagnitudes.clear()
        recentDirections.clear()
        recentHighReadings.clear()
        gyroSmoothed = 0f
        pendingFirstTap = false
        eventCount = 0L
    }

    fun setSensitivity(sensitivity: Float) {
        val s = sensitivity.coerceIn(0f, 1f)

        if (hasCalibration) {
            impulseThreshold = if (s <= 0.5f) {
                val t = s * 2
                calibratedLowThreshold + (calibratedMediumThreshold - calibratedLowThreshold) * t
            } else {
                val t = (s - 0.5f) * 2
                calibratedMediumThreshold + (calibratedHighThreshold - calibratedMediumThreshold) * t
            }
        } else {
            impulseThreshold = MIN_SLAP_THRESHOLD + ((MIN_SLAP_THRESHOLD - RIDER_MODE_THRESHOLD) * (1 - s))
        }

        impulseThreshold = maxOf(impulseThreshold, RIDER_MODE_THRESHOLD)

        // Z-axis ratio: slightly more lenient at high sensitivity but still >50%
        zAxisRatioThreshold = 0.65f - (s * 0.15f)

        Log.i(TAG, "Sensitivity=${(s*100).toInt()}%, threshold=${impulseThreshold}G, zRatio=$zAxisRatioThreshold")
    }

    fun setCalibration(lowThreshold: Float, mediumThreshold: Float, highThreshold: Float) {
        calibratedLowThreshold = lowThreshold
        calibratedMediumThreshold = mediumThreshold
        calibratedHighThreshold = highThreshold
        hasCalibration = true
        Log.i(TAG, "Calibration set: low=$lowThreshold, med=$mediumThreshold, high=$highThreshold")
    }

    fun setActivityState(state: Int) {
        if (state == currentActivityState) return
        currentActivityState = state

        val stateName = when (state) {
            ActivityDetector.STATE_STATIONARY -> "STATIONARY"
            ActivityDetector.STATE_WALKING -> "WALKING"
            ActivityDetector.STATE_IN_VEHICLE -> "IN_VEHICLE"
            else -> "UNKNOWN"
        }

        Log.i(TAG, "Activity state changed: $stateName")

        if (autoDoubleTapForVehicle && state == ActivityDetector.STATE_IN_VEHICLE) {
            if (detectionMode != DetectionMode.DOUBLE_TAP) {
                Log.i(TAG, "Auto-enabling DOUBLE_TAP mode for vehicle safety")
                detectionMode = DetectionMode.DOUBLE_TAP
            }
        }
    }

    private fun getActivityBasedThreshold(): Float {
        return when (currentActivityState) {
            ActivityDetector.STATE_STATIONARY -> THRESHOLD_STATIONARY
            ActivityDetector.STATE_WALKING -> THRESHOLD_WALKING
            ActivityDetector.STATE_IN_VEHICLE -> THRESHOLD_IN_VEHICLE
            else -> THRESHOLD_WALKING
        }
    }

    fun setSoundDetector(detector: SoundDetector?) {
        soundDetector = detector
        Log.i(TAG, "SoundDetector ${if (detector != null) "enabled" else "disabled"}")
    }

    fun setUseSoundDetection(enabled: Boolean) {
        useSoundDetection = enabled
        Log.i(TAG, "Sound detection: $enabled")
    }

    fun setManualThreshold(threshold: Float) {
        impulseThreshold = threshold.coerceIn(1.0f, 10.0f)
        Log.i(TAG, "Manual threshold set: ${impulseThreshold}G")
    }

    private var useManualOverride = false
    private var manualLowThreshold = 7.0f
    private var manualMediumThreshold = 5.0f
    private var manualHighThreshold = 3.5f

    fun setUseManualOverride(enabled: Boolean) {
        useManualOverride = enabled
        if (enabled) {
            calibratedLowThreshold = manualLowThreshold
            calibratedMediumThreshold = manualMediumThreshold
            calibratedHighThreshold = manualHighThreshold
            hasCalibration = true
        }
        Log.i(TAG, "Manual override: $enabled")
    }

    fun setLowThreshold(threshold: Float) {
        manualLowThreshold = threshold.coerceIn(2.0f, 10.0f)
        if (useManualOverride) {
            calibratedLowThreshold = manualLowThreshold
        }
        Log.i(TAG, "Low threshold: ${manualLowThreshold}G")
    }

    fun setMediumThreshold(threshold: Float) {
        manualMediumThreshold = threshold.coerceIn(2.0f, 8.0f)
        if (useManualOverride) {
            calibratedMediumThreshold = manualMediumThreshold
        }
        Log.i(TAG, "Medium threshold: ${manualMediumThreshold}G")
    }

    fun setHighThreshold(threshold: Float) {
        manualHighThreshold = threshold.coerceIn(1.0f, 6.0f)
        if (useManualOverride) {
            calibratedHighThreshold = manualHighThreshold
        }
        Log.i(TAG, "High threshold: ${manualHighThreshold}G")
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_LINEAR_ACCELERATION,
            Sensor.TYPE_ACCELEROMETER -> processAcceleration(event)
            Sensor.TYPE_GYROSCOPE -> processGyroscope(event)
            Sensor.TYPE_GRAVITY -> processGravity(event)
        }
    }

    private fun processAcceleration(event: SensorEvent) {
        val currentTime = System.currentTimeMillis()
        eventCount++

        val timeSinceActivation = currentTime - activationTime
        val inStartupPeriod = timeSinceActivation < STARTUP_IGNORE_MS

        var x = event.values[0]
        var y = event.values[1]
        var z = event.values[2]

        if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) {
            x -= gravityX
            y -= gravityY
            z -= gravityZ
        }

        val filteredX = applyHighPassFilter(x, lastRawX, highPassX).also { highPassX = it }
        val filteredY = applyHighPassFilter(y, lastRawY, highPassY).also { highPassY = it }
        val filteredZ = applyHighPassFilter(z, lastRawZ, highPassZ).also { highPassZ = it }
        lastRawX = x; lastRawY = y; lastRawZ = z

        // Sensor returns m/s^2; convert to G-force (1G ~= 9.81 m/s^2)
        val rawMagnitude = sqrt(filteredX * filteredX + filteredY * filteredY + filteredZ * filteredZ)
        val filteredMagnitude = rawMagnitude / SensorManager.GRAVITY_EARTH

        updateBaseline(filteredMagnitude)

        val totalMag = sqrt(x * x + y * y + z * z)
        val zRatio = if (totalMag > 0.1f) abs(z) / totalMag else 0f

        updatePatternHistory(filteredMagnitude)

        val adaptiveThreshold = getAdaptiveThreshold()
        trackSustainedVibration(filteredMagnitude, adaptiveThreshold * 0.5f)

        if (currentTime - lastLogTime > 2000) {
            val activityName = when (currentActivityState) {
                ActivityDetector.STATE_STATIONARY -> "STILL"
                ActivityDetector.STATE_WALKING -> "WALK"
                ActivityDetector.STATE_IN_VEHICLE -> "VEHICLE"
                else -> "?"
            }
            val modeName = if (detectionMode == DetectionMode.DOUBLE_TAP) "2TAP" else "1TAP"
            Log.i(TAG, "G-Force: ${"%.1f".format(filteredMagnitude)}G | Threshold: ${"%.1f".format(adaptiveThreshold)}G | Noise: ${"%.1f".format(noiseLevel)} | Mode: $activityName/$modeName${if (inStartupPeriod) " [STARTUP]" else ""}")
            lastLogTime = currentTime
        }

        if (inStartupPeriod) {
            return
        }

        val impulseDetected = filteredMagnitude > adaptiveThreshold

        if (!isTrackingImpulse && impulseDetected) {
            startImpulseTracking(currentTime, filteredMagnitude, zRatio)
        } else if (isTrackingImpulse) {
            updateImpulseTracking(currentTime, filteredMagnitude, zRatio)
        }
    }

    private fun applyHighPassFilter(current: Float, lastRaw: Float, lastFiltered: Float): Float {
        // High-pass filter: output = alpha * (lastOutput + current - lastInput)
        // Removes low-frequency components like DC offset and slow vibrations (road bumps)
        return HIGH_PASS_ALPHA * (lastFiltered + current - lastRaw)
    }

    private fun updateBaseline(magnitude: Float) {
        if (baselineWindow.size >= BASELINE_WINDOW_SIZE) {
            baselineWindow.removeFirst()
        }
        baselineWindow.addLast(magnitude)

        if (baselineWindow.size >= 10) {
            val sorted = baselineWindow.sorted()
            baselineMagnitude = sorted[sorted.size / 2]

            // IQR as noise level estimate (robust to outliers)
            val q1 = sorted[sorted.size / 4]
            val q3 = sorted[3 * sorted.size / 4]
            noiseLevel = (q3 - q1).coerceAtLeast(0.2f)
        }
    }

    private fun getAdaptiveThreshold(): Float {
        val activityThreshold = getActivityBasedThreshold()

        val noiseAdaptedThreshold = baselineMagnitude + (noiseLevel * NOISE_MULTIPLIER) + MIN_ABOVE_NOISE

        // Cap noise adaptation so it doesn't make detection impossible
        val cappedNoiseThreshold = noiseAdaptedThreshold.coerceAtMost(activityThreshold + 5.0f)

        return maxOf(activityThreshold, cappedNoiseThreshold)
    }

    private fun updatePatternHistory(magnitude: Float) {
        if (recentMagnitudes.isNotEmpty()) {
            val direction = if (magnitude > recentMagnitudes.last()) 1 else -1
            if (recentDirections.size >= OSCILLATION_CHECK_WINDOW) {
                recentDirections.removeFirst()
            }
            recentDirections.addLast(direction)
        }

        if (recentMagnitudes.size >= OSCILLATION_CHECK_WINDOW) {
            recentMagnitudes.removeFirst()
        }
        recentMagnitudes.addLast(magnitude)
    }

    private fun isOscillating(): Boolean {
        if (recentDirections.size < 5) return false

        var signChanges = 0
        var lastDir = recentDirections.first()
        for (dir in recentDirections) {
            if (dir != lastDir) {
                signChanges++
                lastDir = dir
            }
        }

        // Many sign changes = vibration pattern, few = single impulse (slap)
        return signChanges > OSCILLATION_THRESHOLD
    }

    private fun trackSustainedVibration(magnitude: Float, threshold: Float) {
        val isHigh = magnitude > threshold
        if (recentHighReadings.size >= SUSTAINED_VIBRATION_WINDOW) {
            recentHighReadings.removeFirst()
        }
        recentHighReadings.addLast(isHigh)
    }

    private fun getSustainedVibrationRatio(): Float {
        if (recentHighReadings.isEmpty()) return 0f
        return recentHighReadings.count { it }.toFloat() / recentHighReadings.size
    }

    private fun isSustainedVibration(): Boolean {
        return getSustainedVibrationRatio() > SUSTAINED_VIBRATION_THRESHOLD
    }

    private fun startImpulseTracking(time: Long, magnitude: Float, zRatio: Float) {
        isTrackingImpulse = true
        impulseStartTime = time
        impulsePeakMagnitude = magnitude
        impulsePeakZRatio = zRatio
        impulseGyroPeak = gyroSmoothed
        Log.i(TAG, "Impact detected: ${"%.1f".format(magnitude)}G, Z-ratio: ${"%.0f".format(zRatio * 100)}%")
    }

    private fun updateImpulseTracking(time: Long, magnitude: Float, zRatio: Float) {
        val elapsed = time - impulseStartTime

        if (magnitude > impulsePeakMagnitude) {
            impulsePeakMagnitude = magnitude
            impulsePeakZRatio = zRatio
        }
        if (gyroSmoothed > impulseGyroPeak) {
            impulseGyroPeak = gyroSmoothed
        }

        val threshold = getAdaptiveThreshold()
        val impulseEnded = magnitude < threshold * 0.5f

        val timedOut = elapsed > IMPULSE_MAX_DURATION_MS

        if (impulseEnded || timedOut) {
            isTrackingImpulse = false

            if (timedOut && !impulseEnded) {
                Log.d(TAG, "Impulse rejected: too long (${elapsed}ms)")
                return
            }

            validateAndTriggerSlap(time, elapsed)
        }
    }

    private fun validateAndTriggerSlap(time: Long, impulseDuration: Long) {
        var confidence = 0f
        val threshold = getAdaptiveThreshold()

        val peakValid = impulsePeakMagnitude >= threshold
        if (peakValid) {
            val excessRatio = (impulsePeakMagnitude - threshold) / threshold
            confidence += 0.5f * (1f + excessRatio).coerceAtMost(2f)
        } else {
            Log.i(TAG, "Rejected: G-Force ${"%.1f".format(impulsePeakMagnitude)}G < threshold ${"%.1f".format(threshold)}G")
            return
        }

        val zAxisValid = impulsePeakZRatio >= zAxisRatioThreshold
        if (zAxisValid) {
            confidence += 0.3f
        } else {
            Log.i(TAG, "Rejected: Z-ratio ${"%.0f".format(impulsePeakZRatio * 100)}% < ${"%.0f".format(zAxisRatioThreshold * 100)}% (not from back)")
            return
        }

        if (impulseDuration > IMPULSE_MAX_DURATION_MS) {
            Log.i(TAG, "Rejected: duration ${impulseDuration}ms too long (max ${IMPULSE_MAX_DURATION_MS}ms)")
            return
        }
        confidence += 0.1f

        val hasGyro = impulseGyroPeak > GYRO_THRESHOLD
        if (hasGyro) {
            confidence += 0.1f
        }

        var soundConfirmed = false
        var soundDb = 0.0
        if (useSoundDetection && soundDetector != null) {
            val (hasSound, db) = soundDetector!!.wasSoundDetectedNear(time, 150)
            if (hasSound) {
                confidence += soundConfidenceBonus
                soundConfirmed = true
                soundDb = db
            }
        }

        if (time - lastSlapTime < COOLDOWN_MS) {
            Log.i(TAG, "Rejected: cooldown active (${time - lastSlapTime}ms < ${COOLDOWN_MS}ms)")
            return
        }

        Log.i(TAG, "Slap validated: ${"%.1f".format(impulsePeakMagnitude)}G (threshold=${"%.1f".format(threshold)}G), Z=${"%.0f".format(impulsePeakZRatio * 100)}%, ${impulseDuration}ms, gyro=${if (hasGyro) "${"%.1f".format(impulseGyroPeak)}" else "N/A"}, sound=${if (soundConfirmed) "${"%.0f".format(soundDb)}dB" else "N/A"}, confidence=${"%.0f".format(confidence * 100)}%")

        when (detectionMode) {
            DetectionMode.SINGLE_TAP -> {
                lastSlapTime = time
                triggerSlap(confidence)
            }
            DetectionMode.DOUBLE_TAP -> {
                handleDoubleTapMode(time, confidence)
            }
        }
    }

    private fun handleDoubleTapMode(time: Long, confidence: Float) {
        if (!pendingFirstTap) {
            pendingFirstTap = true
            firstTapTime = time
            Log.i(TAG, "First tap detected - waiting for second tap")

            handler.postDelayed({
                if (pendingFirstTap && System.currentTimeMillis() - firstTapTime > DOUBLE_TAP_WINDOW_MS) {
                    pendingFirstTap = false
                    Log.i(TAG, "Double-tap timeout - first tap cancelled")
                }
            }, DOUBLE_TAP_WINDOW_MS + 50)
        } else {
            val interval = time - firstTapTime
            if (interval >= DOUBLE_TAP_MIN_INTERVAL_MS && interval <= DOUBLE_TAP_WINDOW_MS) {
                pendingFirstTap = false
                lastSlapTime = time
                Log.i(TAG, "Double-tap confirmed, interval=${interval}ms")
                triggerSlap(confidence + 0.1f)
            } else {
                firstTapTime = time
                Log.i(TAG, "Double-tap timing invalid (${interval}ms) - resetting")
            }
        }
    }

    private fun processGyroscope(event: SensorEvent) {
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]

        val magnitude = sqrt(x * x + y * y + z * z)

        gyroSmoothed = LOW_PASS_ALPHA * magnitude + (1 - LOW_PASS_ALPHA) * gyroSmoothed
        lastGyroMagnitude = magnitude
    }

    private fun processGravity(event: SensorEvent) {
        gravityX = event.values[0]
        gravityY = event.values[1]
        gravityZ = event.values[2]
    }

    private fun triggerSlap(confidence: Float) {
        provideHapticFeedback()
        handler.post {
            listener?.onSlapDetected(confidence.coerceIn(0f, 1f))
        }
    }

    private fun provideHapticFeedback() = HapticUtils.vibrateBriefly(context)

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    fun isActive() = isActive

    fun getCurrentThreshold() = impulseThreshold

    fun getBaselineNoise() = noiseLevel

    fun getDetectionMode() = detectionMode
}
