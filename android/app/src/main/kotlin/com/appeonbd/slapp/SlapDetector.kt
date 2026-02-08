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

class SlapDetector(private val context: Context) : SensorEventListener {

    interface SlapListener {
        fun onSlapDetected(confidence: Float)
    }

    private val sensorManager: SensorManager? = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val accelerometer: Sensor? = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val gyroscope: Sensor? = sensorManager?.getDefaultSensor(Sensor.TYPE_GYROSCOPE)

    private var listener: SlapListener? = null
    private var isActive = false

    private var accelThreshold = 6.0f
    private var gyroThreshold = 8.0f
    private var cooldownMs = 500L

    private var lastSlapTime = 0L
    private var lastAccelMagnitude = 0f
    private var lastGyroMagnitude = 0f

    private val accelHistory = ArrayDeque<Float>(HISTORY_SIZE)
    private val gyroHistory = ArrayDeque<Float>(HISTORY_SIZE)
    private val timeHistory = ArrayDeque<Long>(HISTORY_SIZE)

    private val accelWeight = 0.7f
    private val gyroWeight = 0.3f

    private val handler = Handler(Looper.getMainLooper())

    companion object {
        private const val TAG = "SlapDetector"
        private const val HISTORY_SIZE = 10
        private const val IMPULSE_WINDOW_MS = 100L
        private const val RISE_TIME_MAX_MS = 30L
        private const val GRAVITY = 9.81f
    }

    fun setListener(listener: SlapListener) {
        this.listener = listener
    }

    fun activate() {
        if (isActive) {
            Log.i(TAG, "Already active, skipping activation")
            return
        }
        isActive = true

        val hasAccel = accelerometer != null
        val hasGyro = gyroscope != null
        Log.i(TAG, "Activating sensors: accelerometer=$hasAccel, gyroscope=$hasGyro, threshold=$accelThreshold G")

        accelerometer?.let { sensor ->
            val result = sensorManager?.registerListener(this, sensor, SensorManager.SENSOR_DELAY_FASTEST)
            Log.i(TAG, "Accelerometer registration result: $result")
        }
        gyroscope?.let { sensor ->
            val result = sensorManager?.registerListener(this, sensor, SensorManager.SENSOR_DELAY_FASTEST)
            Log.i(TAG, "Gyroscope registration result: $result")
        }
    }

    fun deactivate() {
        if (!isActive) return
        isActive = false

        sensorManager?.unregisterListener(this)
        clearHistory()
    }

    fun setSensitivity(sensitivity: Float) {
        val clampedSensitivity = sensitivity.coerceIn(0.0f, 1.0f)

        if (hasCalibration) {
            // Interpolate: 0.0 -> low (hard slap), 0.5 -> medium, 1.0 -> high (light tap)
            accelThreshold = if (clampedSensitivity <= 0.5f) {
                val t = clampedSensitivity * 2
                calibratedLowThreshold + (calibratedMediumThreshold - calibratedLowThreshold) * t
            } else {
                val t = (clampedSensitivity - 0.5f) * 2
                calibratedMediumThreshold + (calibratedHighThreshold - calibratedMediumThreshold) * t
            }
        } else {
            accelThreshold = 7.0f - (clampedSensitivity * 4.0f)
        }

        gyroThreshold = 12.0f - (clampedSensitivity * 7.0f)
        Log.i(TAG, "Sensitivity set to ${"%.0f".format(clampedSensitivity * 100)}%, accelThreshold=${"%.1f".format(accelThreshold)}G, gyroThreshold=${"%.1f".format(gyroThreshold)}, hasCalibration=$hasCalibration")
    }

    fun calibrate(slapSamples: List<Float>) {
        if (slapSamples.isEmpty()) return

        val avgForce = slapSamples.average().toFloat()
        accelThreshold = avgForce * 0.7f
    }

    fun setCalibration(lowThreshold: Float, mediumThreshold: Float, highThreshold: Float) {
        this.calibratedLowThreshold = lowThreshold
        this.calibratedMediumThreshold = mediumThreshold
        this.calibratedHighThreshold = highThreshold
        this.hasCalibration = true
        Log.i(TAG, "Calibration set: low=$lowThreshold, medium=$mediumThreshold, high=$highThreshold")
    }

    private var calibratedLowThreshold = 7.0f
    private var calibratedMediumThreshold = 5.0f
    private var calibratedHighThreshold = 3.5f
    private var hasCalibration = false

    override fun onSensorChanged(event: SensorEvent) {
        val currentTime = System.currentTimeMillis()

        when (event.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> processAccelerometer(event, currentTime)
            Sensor.TYPE_GYROSCOPE -> processGyroscope(event, currentTime)
        }
    }

    private var sensorEventCount = 0L
    private var lastLogTime = 0L

    private fun processAccelerometer(event: SensorEvent, currentTime: Long) {
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]

        val totalAccel = sqrt(x * x + y * y + z * z)
        val accelG = totalAccel / GRAVITY

        sensorEventCount++

        if (currentTime - lastLogTime > 2000) {
            Log.i(TAG, "Sensor active: events=$sensorEventCount, currentG=${"%.2f".format(accelG)}, threshold=${"%.2f".format(accelThreshold)}")
            lastLogTime = currentTime
        }

        addToHistory(accelHistory, accelG, timeHistory, currentTime)
        lastAccelMagnitude = accelG

        if (accelG > accelThreshold) {
            Log.i(TAG, "HIGH-G detected: ${"%.2f".format(accelG)}G > threshold ${"%.2f".format(accelThreshold)}G")
            checkForSlap(currentTime)
        }
    }

    private fun processGyroscope(event: SensorEvent, currentTime: Long) {
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]

        val gyroMagnitude = sqrt(x * x + y * y + z * z)

        addToHistory(gyroHistory, gyroMagnitude, null, currentTime)
        lastGyroMagnitude = gyroMagnitude
    }

    private fun addToHistory(
        history: ArrayDeque<Float>,
        value: Float,
        times: ArrayDeque<Long>?,
        currentTime: Long
    ) {
        if (history.size >= HISTORY_SIZE) {
            history.removeFirst()
            times?.removeFirst()
        }
        history.addLast(value)
        times?.addLast(currentTime)
    }

    private fun checkForSlap(currentTime: Long) {
        val timeSinceLastSlap = currentTime - lastSlapTime
        if (timeSinceLastSlap < cooldownMs) {
            Log.d(TAG, "Cooldown active: ${timeSinceLastSlap}ms < ${cooldownMs}ms")
            return
        }

        val patternValid = validateImpulsePattern(currentTime)
        Log.i(TAG, "Pattern validation: $patternValid")

        val confidence = calculateConfidence()
        Log.i(TAG, "Confidence: ${"%.2f".format(confidence)} (threshold: 0.6)")

        val strongSignal = lastAccelMagnitude > accelThreshold * 1.5f
        if (confidence > 0.5f || (strongSignal && confidence > 0.3f)) {
            lastSlapTime = currentTime
            Log.i(TAG, ">>> TRIGGERING SLAP! confidence=${"%.2f".format(confidence)}, strongSignal=$strongSignal")
            triggerSlapDetected(confidence)
        } else {
            Log.d(TAG, "Slap not triggered: confidence too low or pattern invalid")
        }
    }

    private fun validateImpulsePattern(currentTime: Long): Boolean {
        val historySize = accelHistory.size
        val timeSize = timeHistory.size

        if (historySize < 2 || timeSize < 2) {
            Log.d(TAG, "Pattern invalid: history too small ($historySize, $timeSize)")
            return false
        }

        val peakIndex = accelHistory.indices.maxByOrNull { accelHistory.elementAt(it) } ?: return false
        val peakValue = accelHistory.elementAt(peakIndex)

        if (peakValue < accelThreshold) {
            Log.d(TAG, "Pattern invalid: peak ${"%.2f".format(peakValue)} < threshold ${"%.2f".format(accelThreshold)}")
            return false
        }

        if (peakIndex > 0 && timeHistory.size > peakIndex) {
            val peakTime = timeHistory.elementAt(peakIndex)
            val prevTime = timeHistory.elementAt(peakIndex - 1)
            val riseTime = peakTime - prevTime

            if (riseTime > 100L) {
                Log.d(TAG, "Pattern invalid: rise time ${riseTime}ms > 100ms")
                return false
            }
        }

        if (peakIndex >= 2 && historySize > peakIndex) {
            val prePeakValue = accelHistory.elementAt(peakIndex - 2)
            if (prePeakValue > peakValue * 0.7f) {
                Log.d(TAG, "Pattern invalid: pre-peak ${"%.2f".format(prePeakValue)} > 70% of peak ${"%.2f".format(peakValue)}")
                return false
            }
        }

        Log.d(TAG, "Pattern VALID: peak=${"%.2f".format(peakValue)}G at index $peakIndex")
        return true
    }

    private fun calculateConfidence(): Float {
        val accelConfidence = if (lastAccelMagnitude > accelThreshold) {
            val excess = (lastAccelMagnitude - accelThreshold) / accelThreshold
            excess.coerceIn(0f, 1f)
        } else 0f

        val gyroConfidence = if (lastGyroMagnitude > gyroThreshold) {
            ((lastGyroMagnitude - gyroThreshold) / gyroThreshold).coerceIn(0f, 1f)
        } else 0f

        Log.d(TAG, "Confidence calc: accel=${"%.2f".format(accelConfidence)}, gyro=${"%.2f".format(gyroConfidence)}, lastAccel=${"%.2f".format(lastAccelMagnitude)}G, lastGyro=${"%.2f".format(lastGyroMagnitude)}")

        if (accelConfidence > 0.5f) {
            Log.d(TAG, "Strong accel signal, confidence boosted")
            return (accelConfidence * 0.9f + gyroConfidence * 0.1f + 0.2f).coerceIn(0f, 1f)
        }

        val fusedConfidence = (accelConfidence * 0.8f) + (gyroConfidence * 0.2f)

        val agreementBonus = if (accelConfidence > 0.2f && gyroConfidence > 0.2f) 0.15f else 0f

        return (fusedConfidence + agreementBonus).coerceIn(0f, 1f)
    }

    private fun triggerSlapDetected(confidence: Float) {
        provideHapticFeedback()

        handler.post {
            listener?.onSlapDetected(confidence)
        }
    }

    private fun provideHapticFeedback() = HapticUtils.vibrateBriefly(context)

    private fun clearHistory() {
        accelHistory.clear()
        gyroHistory.clear()
        timeHistory.clear()
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    fun isActive(): Boolean = isActive

    fun getCurrentThreshold(): Float = accelThreshold
}
