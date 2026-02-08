// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorManager
import android.hardware.TriggerEvent
import android.hardware.TriggerEventListener
import android.os.Handler
import android.os.Looper
import android.util.Log
import kotlin.math.sqrt

class ActivityDetector(private val context: Context) {

    companion object {
        private const val TAG = "ActivityDetector"

        const val STATE_UNKNOWN = 0
        const val STATE_STATIONARY = 1
        const val STATE_WALKING = 2
        const val STATE_IN_VEHICLE = 3

        private const val STATIONARY_VARIANCE_THRESHOLD = 0.3f
        private const val WALKING_VARIANCE_THRESHOLD = 2.0f

        private const val ANALYSIS_WINDOW_MS = 2000L
        private const val SAMPLE_INTERVAL_MS = 50L
    }

    interface StateListener {
        fun onStateChanged(state: Int, stateName: String)
    }

    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val significantMotionSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_SIGNIFICANT_MOTION)
    private val stationarySensor = sensorManager?.getDefaultSensor(Sensor.TYPE_STATIONARY_DETECT)
    private val motionSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_MOTION_DETECT)
    private val accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

    private var listener: StateListener? = null
    private var currentState = STATE_UNKNOWN
    private var isActive = false

    private val handler = Handler(Looper.getMainLooper())

    private val recentMagnitudes = mutableListOf<Float>()
    private var lastSampleTime = 0L

    private val significantMotionListener = object : TriggerEventListener() {
        override fun onTrigger(event: TriggerEvent?) {
            Log.i(TAG, "Significant motion detected!")
            analyzeMovementPattern()
            reRegisterSignificantMotion()
        }
    }

    private val stationaryListener = object : TriggerEventListener() {
        override fun onTrigger(event: TriggerEvent?) {
            Log.i(TAG, "Device became stationary")
            updateState(STATE_STATIONARY)
            reRegisterMotionSensor()
        }
    }

    private val motionListener = object : TriggerEventListener() {
        override fun onTrigger(event: TriggerEvent?) {
            Log.i(TAG, "Device started moving")
            analyzeMovementPattern()
            reRegisterStationarySensor()
        }
    }

    private val accelListener = object : android.hardware.SensorEventListener {
        override fun onSensorChanged(event: android.hardware.SensorEvent) {
            if (!isActive) return

            val currentTime = System.currentTimeMillis()
            if (currentTime - lastSampleTime < SAMPLE_INTERVAL_MS) return
            lastSampleTime = currentTime

            val x = event.values[0]
            val y = event.values[1]
            val z = event.values[2]
            val magnitude = sqrt(x * x + y * y + z * z)

            synchronized(recentMagnitudes) {
                recentMagnitudes.add(magnitude)
                val maxSamples = (ANALYSIS_WINDOW_MS / SAMPLE_INTERVAL_MS).toInt()
                while (recentMagnitudes.size > maxSamples) {
                    recentMagnitudes.removeAt(0)
                }
            }
        }

        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
    }

    fun setListener(listener: StateListener) {
        this.listener = listener
    }

    fun start() {
        if (isActive) return
        isActive = true
        recentMagnitudes.clear()

        Log.i(TAG, "Starting activity detection")

        var usedLowPower = false

        stationarySensor?.let { sensor ->
            sensorManager?.requestTriggerSensor(stationaryListener, sensor)
            usedLowPower = true
            Log.d(TAG, "Using TYPE_STATIONARY_DETECT sensor")
        }

        motionSensor?.let { sensor ->
            sensorManager?.requestTriggerSensor(motionListener, sensor)
            usedLowPower = true
            Log.d(TAG, "Using TYPE_MOTION_DETECT sensor")
        }

        significantMotionSensor?.let { sensor ->
            sensorManager?.requestTriggerSensor(significantMotionListener, sensor)
            usedLowPower = true
            Log.d(TAG, "Using TYPE_SIGNIFICANT_MOTION sensor")
        }

        accelerometer?.let { sensor ->
            sensorManager?.registerListener(
                accelListener,
                sensor,
                SensorManager.SENSOR_DELAY_NORMAL
            )
            Log.d(TAG, "Using accelerometer for movement analysis")
        }

        startPeriodicAnalysis()

        updateState(STATE_UNKNOWN)
    }

    fun stop() {
        if (!isActive) return
        isActive = false

        Log.i(TAG, "Stopping activity detection")

        significantMotionSensor?.let { sensorManager?.cancelTriggerSensor(significantMotionListener, it) }
        stationarySensor?.let { sensorManager?.cancelTriggerSensor(stationaryListener, it) }
        motionSensor?.let { sensorManager?.cancelTriggerSensor(motionListener, it) }

        sensorManager?.unregisterListener(accelListener)

        handler.removeCallbacksAndMessages(null)
    }

    fun getCurrentState(): Int = currentState

    fun getStateName(state: Int = currentState): String {
        return when (state) {
            STATE_STATIONARY -> "STATIONARY"
            STATE_WALKING -> "WALKING"
            STATE_IN_VEHICLE -> "IN_VEHICLE"
            else -> "UNKNOWN"
        }
    }

    private fun reRegisterSignificantMotion() {
        if (!isActive) return
        significantMotionSensor?.let { sensor ->
            handler.postDelayed({
                if (isActive) {
                    sensorManager?.requestTriggerSensor(significantMotionListener, sensor)
                }
            }, 100)
        }
    }

    private fun reRegisterStationarySensor() {
        if (!isActive) return
        stationarySensor?.let { sensor ->
            handler.postDelayed({
                if (isActive) {
                    sensorManager?.requestTriggerSensor(stationaryListener, sensor)
                }
            }, 100)
        }
    }

    private fun reRegisterMotionSensor() {
        if (!isActive) return
        motionSensor?.let { sensor ->
            handler.postDelayed({
                if (isActive) {
                    sensorManager?.requestTriggerSensor(motionListener, sensor)
                }
            }, 100)
        }
    }

    private fun startPeriodicAnalysis() {
        handler.postDelayed(object : Runnable {
            override fun run() {
                if (!isActive) return
                analyzeMovementPattern()
                handler.postDelayed(this, ANALYSIS_WINDOW_MS)
            }
        }, ANALYSIS_WINDOW_MS)
    }

    private fun analyzeMovementPattern() {
        if (!isActive) return

        val magnitudes: List<Float>
        synchronized(recentMagnitudes) {
            if (recentMagnitudes.size < 10) return
            magnitudes = recentMagnitudes.toList()
        }

        val mean = magnitudes.average().toFloat()
        val variance = magnitudes.map { (it - mean) * (it - mean) }.average().toFloat()

        val newState = when {
            variance < STATIONARY_VARIANCE_THRESHOLD -> STATE_STATIONARY
            variance < WALKING_VARIANCE_THRESHOLD -> STATE_WALKING
            else -> STATE_IN_VEHICLE
        }

        Log.d(TAG, "Movement analysis: variance=${"%.3f".format(variance)}, state=${getStateName(newState)}")

        if (newState != currentState) {
            updateState(newState)
        }
    }

    private fun updateState(state: Int) {
        if (state == currentState) return

        currentState = state
        val stateName = getStateName(state)
        Log.i(TAG, "State changed to: $stateName")

        handler.post {
            listener?.onStateChanged(state, stateName)
        }
    }
}
