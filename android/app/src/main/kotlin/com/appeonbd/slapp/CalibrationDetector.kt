// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.util.Log
import kotlin.math.sqrt

class CalibrationDetector(private val context: Context) : SensorEventListener {

    companion object {
        private const val TAG = "CalibrationDetector"
        private const val GRAVITY = 9.81f

        private const val SLAP_START_THRESHOLD = 2.0f
        private const val SLAP_END_THRESHOLD = 1.5f
        private const val MIN_VALID_SLAP = 2.5f
    }

    private val sensorManager: SensorManager? =
        context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val accelerometer: Sensor? =
        sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

    private var isActive = false

    private var currentGForce = 1.0f

    private var isTrackingSlap = false
    private var peakGForce = 0f
    private var slapStartTime = 0L
    private var restingReadings = 0

    private var slapDetected = false
    private var confirmedPeak = 0f

    fun start() {
        if (isActive) {
            resetState()
            return
        }

        isActive = true
        resetState()

        accelerometer?.let { sensor ->
            sensorManager?.registerListener(
                this,
                sensor,
                SensorManager.SENSOR_DELAY_GAME
            )
            Log.i(TAG, "Calibration started")
        } ?: Log.e(TAG, "No accelerometer!")
    }

    private fun resetState() {
        currentGForce = 1.0f
        isTrackingSlap = false
        peakGForce = 0f
        slapStartTime = 0L
        restingReadings = 0
        slapDetected = false
        confirmedPeak = 0f
    }

    fun stop() {
        if (!isActive) return
        isActive = false
        sensorManager?.unregisterListener(this)
        Log.i(TAG, "Calibration stopped")
    }

    fun getLastGForce(): Float {
        return when {
            slapDetected && confirmedPeak > 0 -> confirmedPeak
            isTrackingSlap && peakGForce > 0 -> peakGForce
            else -> currentGForce
        }
    }

    fun hasSlapDetected(): Boolean {
        return slapDetected && confirmedPeak >= MIN_VALID_SLAP
    }

    fun getConfirmedPeak(): Float {
        return if (slapDetected) confirmedPeak else 0f
    }

    fun resetForNextSample() {
        isTrackingSlap = false
        peakGForce = 0f
        slapDetected = false
        confirmedPeak = 0f
        restingReadings = 0
        slapStartTime = 0L
        Log.d(TAG, "Reset for next sample")
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ACCELEROMETER) return

        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]

        // Total acceleration includes gravity, so ~1G at rest
        val totalAccel = sqrt(x * x + y * y + z * z)
        val gForce = totalAccel / GRAVITY

        currentGForce = gForce
        val currentTime = System.currentTimeMillis()

        when {
            !isTrackingSlap && !slapDetected -> {
                if (gForce >= SLAP_START_THRESHOLD) {
                    isTrackingSlap = true
                    slapStartTime = currentTime
                    peakGForce = gForce
                    restingReadings = 0
                    Log.d(TAG, "Tracking started: ${gForce}G")
                }
            }

            isTrackingSlap -> {
                if (gForce > peakGForce) {
                    peakGForce = gForce
                }

                if (gForce < SLAP_END_THRESHOLD) {
                    restingReadings++

                    // Need 3 consecutive low readings to confirm return to rest
                    if (restingReadings >= 3) {
                        val duration = currentTime - slapStartTime

                        if (duration < 1000 && peakGForce >= MIN_VALID_SLAP) {
                            isTrackingSlap = false
                            confirmedPeak = peakGForce
                            slapDetected = true
                            Log.i(TAG, "SLAP! Peak: ${confirmedPeak}G, Duration: ${duration}ms")
                        } else {
                            Log.d(TAG, "Rejected: peak=${peakGForce}G, duration=${duration}ms")
                            isTrackingSlap = false
                            peakGForce = 0f
                            restingReadings = 0
                        }
                    }
                } else {
                    restingReadings = 0
                }

                if (currentTime - slapStartTime > 2000) {
                    Log.d(TAG, "Timeout")
                    isTrackingSlap = false
                    peakGForce = 0f
                    restingReadings = 0
                }
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
