// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "MainActivity"
        private const val CHANNEL = "com.appeonbd.slapp/service"
        private const val SLAP_CHANNEL = "com.appeonbd.slapp/slap"
        private const val PERMISSION_REQUEST_CODE = 1001
    }

    private var slapService: SlapDetectionService? = null
    private var serviceBound = false
    private var methodChannel: MethodChannel? = null
    private var slapChannel: MethodChannel? = null
    private var pendingStartService = false
    private val handler = Handler(Looper.getMainLooper())

    private var calibrationDetector: CalibrationDetector? = null

    private val serviceConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) {
            Log.d(TAG, "Service connected")
            try {
                val binder = service as SlapDetectionService.LocalBinder
                slapService = binder.getService()
                serviceBound = true
                sendServiceState()
            } catch (e: Exception) {
                Log.e(TAG, "Error on service connected", e)
            }
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            Log.d(TAG, "Service disconnected")
            slapService = null
            serviceBound = false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)

        methodChannel?.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "startService" -> {
                        startSlapService()
                        result.success(true)
                    }
                    "stopService" -> {
                        stopSlapService()
                        result.success(true)
                    }
                    "setEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        slapService?.setEnabled(enabled)
                        result.success(true)
                    }
                    "setAction" -> {
                        val action = call.argument<Int>("action") ?: 0
                        slapService?.setAction(action)
                        result.success(true)
                    }
                    "setSensitivity" -> {
                        val sensitivity = call.argument<Double>("sensitivity")?.toFloat() ?: 0.5f
                        slapService?.setSensitivity(sensitivity)
                        result.success(true)
                    }
                    "setDoubleTapMode" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        slapService?.setDoubleTapMode(enabled)
                        result.success(true)
                    }
                    "getDoubleTapMode" -> {
                        result.success(slapService?.isDoubleTapMode() ?: false)
                    }
                    "setManualThreshold" -> {
                        val threshold = call.argument<Double>("threshold")?.toFloat() ?: 10.0f
                        slapService?.setManualThreshold(threshold)
                        result.success(true)
                    }
                    "getManualThreshold" -> {
                        result.success(slapService?.getManualThreshold()?.toDouble() ?: 10.0)
                    }
                    "setSoundDetection" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        slapService?.setSoundDetectionEnabled(enabled)
                        result.success(true)
                    }
                    "getSoundDetection" -> {
                        result.success(slapService?.isSoundDetectionEnabled() ?: true)
                    }
                    "hasSoundPermission" -> {
                        result.success(slapService?.hasSoundPermission() ?: false)
                    }
                    "setSoundThreshold" -> {
                        val threshold = call.argument<Double>("threshold") ?: 75.0
                        slapService?.setSoundThreshold(threshold)
                        result.success(true)
                    }
                    "getSoundThreshold" -> {
                        result.success(slapService?.getSoundThreshold()?.toDouble() ?: 75.0)
                    }
                    "getState" -> {
                        result.success(getServiceState())
                    }
                    "requestPermissions" -> {
                        requestRequiredPermissions()
                        result.success(true)
                    }
                    "checkPermissions" -> {
                        result.success(checkAllPermissions())
                    }
                    "getPermissionStatus" -> {
                        result.success(getDetailedPermissionStatus())
                    }
                    "checkBatteryOptimization" -> {
                        result.success(isIgnoringBatteryOptimizations())
                    }
                    "requestBatteryOptimization" -> {
                        requestBatteryOptimizationExemption()
                        result.success(true)
                    }
                    "setUseManualOverride" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        slapService?.setUseManualOverride(enabled)
                        result.success(true)
                    }
                    "getUseManualOverride" -> {
                        result.success(slapService?.isUsingManualOverride() ?: false)
                    }
                    "setLowThreshold" -> {
                        val threshold = call.argument<Double>("threshold")?.toFloat() ?: 7.0f
                        slapService?.setLowThreshold(threshold)
                        result.success(true)
                    }
                    "getLowThreshold" -> {
                        result.success(slapService?.getLowThreshold()?.toDouble() ?: 7.0)
                    }
                    "setMediumThreshold" -> {
                        val threshold = call.argument<Double>("threshold")?.toFloat() ?: 5.0f
                        slapService?.setMediumThreshold(threshold)
                        result.success(true)
                    }
                    "getMediumThreshold" -> {
                        result.success(slapService?.getMediumThreshold()?.toDouble() ?: 5.0)
                    }
                    "setHighThreshold" -> {
                        val threshold = call.argument<Double>("threshold")?.toFloat() ?: 3.5f
                        slapService?.setHighThreshold(threshold)
                        result.success(true)
                    }
                    "getHighThreshold" -> {
                        result.success(slapService?.getHighThreshold()?.toDouble() ?: 3.5)
                    }
                    "hasDndAccess" -> {
                        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                        result.success(notificationManager.isNotificationPolicyAccessGranted)
                    }
                    "requestDndAccess" -> {
                        try {
                            val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            Log.e(TAG, "Failed to open DND settings", e)
                            result.error("ERROR", "Failed to open DND settings", null)
                        }
                    }
                    else -> {
                        result.notImplemented()
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error handling method call: ${call.method}", e)
                result.error("ERROR", e.message, null)
            }
        }

        slapChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SLAP_CHANNEL)
        slapChannel?.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "startCalibration" -> {
                        startCalibrationMode()
                        result.success(true)
                    }
                    "stopCalibration" -> {
                        stopCalibrationMode()
                        result.success(true)
                    }
                    "getLastGForce" -> {
                        val gForce = calibrationDetector?.getLastGForce()?.toDouble() ?: 0.0
                        result.success(gForce)
                    }
                    "hasSlapDetected" -> {
                        val detected = calibrationDetector?.hasSlapDetected() ?: false
                        result.success(detected)
                    }
                    "getConfirmedPeak" -> {
                        val peak = calibrationDetector?.getConfirmedPeak()?.toDouble() ?: 0.0
                        result.success(peak)
                    }
                    "resetForNextSample" -> {
                        calibrationDetector?.resetForNextSample()
                        result.success(true)
                    }
                    "recordCalibrationSample" -> {
                        result.success(calibrationDetector?.getLastGForce()?.toDouble())
                    }
                    "setCalibration" -> {
                        val low = call.argument<Double>("lowThreshold")?.toFloat() ?: 7.0f
                        val medium = call.argument<Double>("mediumThreshold")?.toFloat() ?: 5.0f
                        val high = call.argument<Double>("highThreshold")?.toFloat() ?: 3.5f
                        slapService?.setCalibration(low, medium, high)
                        Log.i(TAG, "Calibration set: low=$low, medium=$medium, high=$high")
                        result.success(true)
                    }
                    else -> {
                        result.notImplemented()
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error handling slap method call: ${call.method}", e)
                result.error("ERROR", e.message, null)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Log.d(TAG, "onCreate")
    }

    override fun onResume() {
        super.onResume()
        Log.d(TAG, "onResume")

        handler.postDelayed({
            if (!serviceBound && checkAllPermissions()) {
                tryBindToService()
            }
            sendServiceState()
        }, 500)
    }

    override fun onDestroy() {
        Log.d(TAG, "onDestroy")
        try {
            if (serviceBound) {
                unbindService(serviceConnection)
                serviceBound = false
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error unbinding service", e)
        }
        super.onDestroy()
    }

    private fun startSlapService() {
        Log.d(TAG, "Starting slap service")
        try {
            val serviceIntent = Intent(this, SlapDetectionService::class.java)
            startForegroundService(serviceIntent)

            handler.postDelayed({
                tryBindToService()
            }, 300)
        } catch (e: Exception) {
            Log.e(TAG, "Error starting service", e)
        }
    }

    private fun stopSlapService() {
        Log.d(TAG, "Stopping slap service")
        try {
            if (serviceBound) {
                unbindService(serviceConnection)
                serviceBound = false
            }
            slapService = null

            val serviceIntent = Intent(this, SlapDetectionService::class.java)
            stopService(serviceIntent)
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping service", e)
        }
    }

    private fun tryBindToService() {
        if (serviceBound) return

        try {
            val serviceIntent = Intent(this, SlapDetectionService::class.java)
            val bound = bindService(serviceIntent, serviceConnection, Context.BIND_AUTO_CREATE)
            Log.d(TAG, "Bind result: $bound")
        } catch (e: Exception) {
            Log.e(TAG, "Error binding to service", e)
        }
    }

    private fun getServiceState(): Map<String, Any?> {
        return mapOf(
            "isRunning" to serviceBound,
            "isEnabled" to (slapService?.isEnabled() ?: false),
            "isDetecting" to (slapService?.isDetecting() ?: false),
            "action" to (slapService?.getCurrentAction() ?: 0),
            "sensitivity" to (slapService?.getSensitivity()?.toDouble() ?: 0.5),
            "doubleTapMode" to (slapService?.isDoubleTapMode() ?: false)
        )
    }

    private fun sendServiceState() {
        try {
            methodChannel?.invokeMethod("onStateChanged", getServiceState())
        } catch (e: Exception) {
            Log.e(TAG, "Error sending service state", e)
        }
    }

    private fun requestRequiredPermissions() {
        val permissions = mutableListOf<String>()

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_PHONE_STATE)
            != PackageManager.PERMISSION_GRANTED) {
            permissions.add(Manifest.permission.READ_PHONE_STATE)
        }

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.ANSWER_PHONE_CALLS)
            != PackageManager.PERMISSION_GRANTED) {
            permissions.add(Manifest.permission.ANSWER_PHONE_CALLS)
        }

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CALL_PHONE)
            != PackageManager.PERMISSION_GRANTED) {
            permissions.add(Manifest.permission.CALL_PHONE)
        }

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED) {
            permissions.add(Manifest.permission.RECORD_AUDIO)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
                permissions.add(Manifest.permission.POST_NOTIFICATIONS)
            }
        }

        if (permissions.isNotEmpty()) {
            Log.d(TAG, "Requesting permissions: $permissions")
            ActivityCompat.requestPermissions(
                this,
                permissions.toTypedArray(),
                PERMISSION_REQUEST_CODE
            )
        } else {
            onAllPermissionsGranted()
        }
    }

    private fun checkAllPermissions(): Boolean {
        val phoneState = ContextCompat.checkSelfPermission(
            this, Manifest.permission.READ_PHONE_STATE
        ) == PackageManager.PERMISSION_GRANTED

        val answerCalls = ContextCompat.checkSelfPermission(
            this, Manifest.permission.ANSWER_PHONE_CALLS
        ) == PackageManager.PERMISSION_GRANTED

        val notifications = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                this, Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

        return phoneState && answerCalls && notifications
    }

    private fun getDetailedPermissionStatus(): Map<String, Boolean> {
        return mapOf(
            "phoneState" to (ContextCompat.checkSelfPermission(
                this, Manifest.permission.READ_PHONE_STATE
            ) == PackageManager.PERMISSION_GRANTED),

            "answerCalls" to (ContextCompat.checkSelfPermission(
                this, Manifest.permission.ANSWER_PHONE_CALLS
            ) == PackageManager.PERMISSION_GRANTED),

            "callPhone" to (ContextCompat.checkSelfPermission(
                this, Manifest.permission.CALL_PHONE
            ) == PackageManager.PERMISSION_GRANTED),

            "microphone" to (ContextCompat.checkSelfPermission(
                this, Manifest.permission.RECORD_AUDIO
            ) == PackageManager.PERMISSION_GRANTED),

            "notifications" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                ContextCompat.checkSelfPermission(
                    this, Manifest.permission.POST_NOTIFICATIONS
                ) == PackageManager.PERMISSION_GRANTED
            } else {
                true
            }
        )
    }

    private fun onAllPermissionsGranted() {
        Log.d(TAG, "All permissions granted, starting service")
        handler.postDelayed({
            startSlapService()
        }, 200)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode == PERMISSION_REQUEST_CODE) {
            val allGranted = grantResults.isNotEmpty() &&
                             grantResults.all { it == PackageManager.PERMISSION_GRANTED }

            Log.d(TAG, "Permission result: allGranted=$allGranted")

            try {
                methodChannel?.invokeMethod("onPermissionResult", mapOf(
                    "granted" to allGranted,
                    "permissions" to getDetailedPermissionStatus()
                ))
            } catch (e: Exception) {
                Log.e(TAG, "Error sending permission result", e)
            }

            if (allGranted) {
                onAllPermissionsGranted()
            }
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        return powerManager.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestBatteryOptimizationExemption() {
        try {
            if (!isIgnoringBatteryOptimizations()) {
                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                    data = Uri.parse("package:$packageName")
                }
                startActivity(intent)
                Log.d(TAG, "Requested battery optimization exemption")
            } else {
                Log.d(TAG, "Already ignoring battery optimizations")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error requesting battery optimization exemption", e)
            try {
                val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                startActivity(intent)
            } catch (e2: Exception) {
                Log.e(TAG, "Error opening battery settings", e2)
            }
        }
    }

    private fun startCalibrationMode() {
        Log.d(TAG, "Starting calibration mode")
        if (calibrationDetector == null) {
            calibrationDetector = CalibrationDetector(this)
        }
        calibrationDetector?.start()
    }

    private fun stopCalibrationMode() {
        Log.d(TAG, "Stopping calibration mode")
        calibrationDetector?.stop()
    }
}
