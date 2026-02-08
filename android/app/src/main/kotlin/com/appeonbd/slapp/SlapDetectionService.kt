// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Binder
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.telephony.TelephonyCallback
import android.telephony.TelephonyManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

class SlapDetectionService : Service(), RobustSlapDetector.SlapListener {

    companion object {
        private const val TAG = "SlapDetectionService"
        private const val CHANNEL_ID = "slapp_channel"
        private const val NOTIFICATION_ID = 1
        private const val PREFS_NAME = "slapp_prefs"
        private const val PREF_ACTION = "slap_action"
        private const val PREF_SENSITIVITY = "sensitivity"
        private const val PREF_ENABLED = "enabled"
        private const val PREF_DOUBLE_TAP_MODE = "double_tap_mode"

        const val ACTION_STATE_CHANGED = "com.appeonbd.slapp.STATE_CHANGED"
        const val EXTRA_IS_ACTIVE = "is_active"
        const val EXTRA_IS_DETECTING = "is_detecting"
    }

    private var slapDetector: RobustSlapDetector? = null
    private var callController: CallController? = null
    private var telephonyManager: TelephonyManager? = null
    private var activityDetector: ActivityDetector? = null
    private var soundDetector: SoundDetector? = null
    private lateinit var prefs: SharedPreferences
    private var wakeLock: PowerManager.WakeLock? = null

    private var isEnabled = true
    private var isCallActive = false
    private var telephonyCallback: TelephonyCallback? = null
    private var isPhoneListenerRegistered = false

    private val binder = LocalBinder()

    inner class LocalBinder : Binder() {
        fun getService(): SlapDetectionService = this@SlapDetectionService
    }

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "Service onCreate")

        try {
            prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

            createNotificationChannel()

            slapDetector = RobustSlapDetector(this).also {
                it.setListener(this)
            }
            callController = CallController(this)

            activityDetector = ActivityDetector(this).also {
                it.setListener(object : ActivityDetector.StateListener {
                    override fun onStateChanged(state: Int, stateName: String) {
                        Log.i(TAG, "Activity state: $stateName")
                        slapDetector?.setActivityState(state)
                    }
                })
                it.start()
            }

            soundDetector = SoundDetector(this).also {
                if (it.hasPermission()) {
                    slapDetector?.setSoundDetector(it)
                    Log.i(TAG, "Sound detector initialized")
                } else {
                    Log.w(TAG, "RECORD_AUDIO permission not granted, sound detection disabled")
                }
            }

            val doubleTapMode = prefs.getBoolean(PREF_DOUBLE_TAP_MODE, false)
            if (doubleTapMode) {
                slapDetector?.setDetectionMode(RobustSlapDetector.DetectionMode.DOUBLE_TAP)
            }

            loadSettings()

            telephonyManager = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager

        } catch (e: Exception) {
            Log.e(TAG, "Error in onCreate", e)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "Service onStartCommand")

        try {
            startForegroundWithType()
            registerPhoneStateListener()
        } catch (e: Exception) {
            Log.e(TAG, "Error in onStartCommand", e)
            stopSelf()
            return START_NOT_STICKY
        }

        return START_STICKY
    }

    private fun startForegroundWithType() {
        val notification = createNotification()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE or
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                )
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, notification)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            Log.i(TAG, "Foreground service started successfully")
        } catch (e: Exception) {
            Log.e(TAG, "Error starting foreground with type, trying without", e)
            try {
                startForeground(NOTIFICATION_ID, notification)
                Log.i(TAG, "Foreground service started without type")
            } catch (e2: Exception) {
                Log.e(TAG, "Failed to start foreground service", e2)
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder {
        return binder
    }

    override fun onDestroy() {
        Log.d(TAG, "Service onDestroy")
        try {
            slapDetector?.deactivate()
            soundDetector?.stop()
            activityDetector?.stop()
            callController?.onCallEnded()
            unregisterPhoneStateListener()
            releaseWakeLock()
        } catch (e: Exception) {
            Log.e(TAG, "Error in onDestroy", e)
        }
        super.onDestroy()
    }

    private fun registerPhoneStateListener() {
        if (isPhoneListenerRegistered) return

        if (ContextCompat.checkSelfPermission(this, android.Manifest.permission.READ_PHONE_STATE)
            != PackageManager.PERMISSION_GRANTED) {
            Log.w(TAG, "READ_PHONE_STATE permission not granted")
            return
        }

        try {
            val tm = telephonyManager ?: return

            telephonyCallback = object : TelephonyCallback(), TelephonyCallback.CallStateListener {
                override fun onCallStateChanged(state: Int) {
                    handleCallState(state)
                }
            }

            tm.registerTelephonyCallback(mainExecutor, telephonyCallback!!)
            isPhoneListenerRegistered = true
            Log.d(TAG, "Phone state listener registered")

        } catch (e: SecurityException) {
            Log.e(TAG, "SecurityException registering phone listener", e)
        } catch (e: Exception) {
            Log.e(TAG, "Error registering phone listener", e)
        }
    }

    private fun unregisterPhoneStateListener() {
        if (!isPhoneListenerRegistered) return

        try {
            telephonyCallback?.let { callback ->
                telephonyManager?.unregisterTelephonyCallback(callback)
            }
            isPhoneListenerRegistered = false
            Log.d(TAG, "Phone state listener unregistered")
        } catch (e: Exception) {
            Log.e(TAG, "Error unregistering phone listener", e)
        }
    }

    private fun handleCallState(state: Int) {
        val stateName = when (state) {
            TelephonyManager.CALL_STATE_RINGING -> "RINGING"
            TelephonyManager.CALL_STATE_OFFHOOK -> "OFFHOOK"
            TelephonyManager.CALL_STATE_IDLE -> "IDLE"
            else -> "UNKNOWN($state)"
        }
        Log.i(TAG, "Call state: $stateName")

        when (state) {
            TelephonyManager.CALL_STATE_RINGING -> onIncomingCall()
            TelephonyManager.CALL_STATE_IDLE -> onCallEnded()
            TelephonyManager.CALL_STATE_OFFHOOK -> onCallAnswered()
        }
    }

    private fun onIncomingCall() {
        if (isCallActive) {
            Log.d(TAG, "Ignoring redundant incoming call event")
            return
        }

        Log.i(TAG, "Incoming call detected, enabled=$isEnabled")

        if (!isEnabled) {
            Log.w(TAG, "Service disabled - ignoring call")
            return
        }

        isCallActive = true
        acquireWakeLock()

        callController?.onNewCall()

        slapDetector?.activate()

        val soundEnabled = soundDetector?.hasPermission() == true
        if (soundEnabled) {
            soundDetector?.start()
        }

        Log.i(TAG, "Listening for slap: accelerometer=ACTIVE, microphone=${if (soundEnabled) "ACTIVE" else "DISABLED"}")

        updateNotification("Listening for slap...")
        broadcastState()
    }

    private fun onCallEnded() {
        Log.i(TAG, "Call ended")
        isCallActive = false
        slapDetector?.deactivate()
        soundDetector?.stop()
        callController?.onCallEnded()
        releaseWakeLock()
        updateNotification("Ready")
        broadcastState()
    }

    private fun onCallAnswered() {
        Log.i(TAG, "Call answered")
        isCallActive = false
        slapDetector?.deactivate()
        soundDetector?.stop()
        callController?.onCallEnded()
        releaseWakeLock()
        updateNotification("Ready")
        broadcastState()
    }

    override fun onSlapDetected(confidence: Float) {
        val actionName = when (callController?.getCurrentAction() ?: 0) {
            CallController.ACTION_SILENCE -> "SILENCE"
            CallController.ACTION_END_CALL -> "END_CALL"
            CallController.ACTION_SILENCE_THEN_END -> "SILENCE_THEN_END"
            else -> "UNKNOWN"
        }

        Log.i(TAG, "Slap detected: confidence=${"%.0f".format(confidence * 100)}%, callActive=$isCallActive, action=$actionName")

        if (!isCallActive || !isEnabled) {
            Log.w(TAG, "Ignoring slap - call not active or service disabled")
            return
        }

        val action = callController?.getCurrentAction() ?: 0
        val wasAlreadySilenced = callController?.isCallSilenced() ?: false

        val success = callController?.executeAction() ?: false

        Log.i(TAG, "Action executed: action=$actionName, wasSilenced=$wasAlreadySilenced, success=$success")

        val shouldDeactivate = when (action) {
            CallController.ACTION_END_CALL -> true
            CallController.ACTION_SILENCE_THEN_END -> wasAlreadySilenced
            else -> false
        }

        if (shouldDeactivate) {
            Log.i(TAG, "Deactivating detector after action")
            slapDetector?.deactivate()
        }
    }

    private fun loadSettings() {
        isEnabled = prefs.getBoolean(PREF_ENABLED, true)
        val action = prefs.getInt(PREF_ACTION, CallController.ACTION_SILENCE)
        val sensitivity = prefs.getFloat(PREF_SENSITIVITY, 0.5f)

        callController?.setAction(action)
        slapDetector?.setSensitivity(sensitivity)
    }

    fun setEnabled(enabled: Boolean) {
        isEnabled = enabled
        prefs.edit().putBoolean(PREF_ENABLED, enabled).apply()

        if (!enabled && isCallActive) {
            slapDetector?.deactivate()
        }

        updateNotification(if (enabled) "Ready" else "Disabled")
        broadcastState()
    }

    fun setAction(action: Int) {
        callController?.setAction(action)
        prefs.edit().putInt(PREF_ACTION, action).apply()
    }

    fun setSensitivity(sensitivity: Float) {
        slapDetector?.setSensitivity(sensitivity)
        prefs.edit().putFloat(PREF_SENSITIVITY, sensitivity).apply()
    }

    fun isEnabled(): Boolean = isEnabled
    fun isDetecting(): Boolean = slapDetector?.isActive() ?: false
    fun getCurrentAction(): Int = callController?.getCurrentAction() ?: 0
    fun getSensitivity(): Float = prefs.getFloat(PREF_SENSITIVITY, 0.5f)

    fun setCalibration(lowThreshold: Float, mediumThreshold: Float, highThreshold: Float) {
        slapDetector?.setCalibration(lowThreshold, mediumThreshold, highThreshold)
        val currentSensitivity = getSensitivity()
        slapDetector?.setSensitivity(currentSensitivity)
    }

    fun setDoubleTapMode(enabled: Boolean) {
        val mode = if (enabled) {
            RobustSlapDetector.DetectionMode.DOUBLE_TAP
        } else {
            RobustSlapDetector.DetectionMode.SINGLE_TAP
        }
        slapDetector?.setDetectionMode(mode)
        prefs.edit().putBoolean(PREF_DOUBLE_TAP_MODE, enabled).apply()
        Log.i(TAG, "Double-tap mode: $enabled")
    }

    fun isDoubleTapMode(): Boolean = prefs.getBoolean(PREF_DOUBLE_TAP_MODE, false)

    fun setManualThreshold(threshold: Float) {
        slapDetector?.setManualThreshold(threshold)
        prefs.edit().putFloat("manual_threshold", threshold).apply()
        Log.i(TAG, "Manual threshold: ${threshold}G")
    }

    fun getManualThreshold(): Float = prefs.getFloat("manual_threshold", 10.0f)

    fun setSoundDetectionEnabled(enabled: Boolean) {
        slapDetector?.setUseSoundDetection(enabled)
        prefs.edit().putBoolean("sound_detection", enabled).apply()
        Log.i(TAG, "Sound detection: $enabled")
    }

    fun isSoundDetectionEnabled(): Boolean = prefs.getBoolean("sound_detection", true)

    fun setSoundThreshold(thresholdDb: Double) {
        soundDetector?.setSpikeThreshold(thresholdDb)
        prefs.edit().putFloat("sound_threshold", thresholdDb.toFloat()).apply()
        Log.i(TAG, "Sound threshold: ${thresholdDb}dB")
    }

    fun getSoundThreshold(): Float = prefs.getFloat("sound_threshold", 75.0f)

    fun hasSoundPermission(): Boolean = soundDetector?.hasPermission() ?: false

    fun hasDndAccess(): Boolean = callController?.hasDndAccess() ?: false

    fun requestDndAccess() {
        callController?.requestDndAccess()
    }

    fun setUseManualOverride(enabled: Boolean) {
        slapDetector?.setUseManualOverride(enabled)
        prefs.edit().putBoolean("use_manual_override", enabled).apply()
        Log.i(TAG, "Manual override: $enabled")
    }

    fun isUsingManualOverride(): Boolean = prefs.getBoolean("use_manual_override", false)

    fun setLowThreshold(threshold: Float) {
        slapDetector?.setLowThreshold(threshold)
        prefs.edit().putFloat("low_threshold", threshold).apply()
        Log.i(TAG, "Low threshold: ${threshold}G")
    }

    fun getLowThreshold(): Float = prefs.getFloat("low_threshold", 7.0f)

    fun setMediumThreshold(threshold: Float) {
        slapDetector?.setMediumThreshold(threshold)
        prefs.edit().putFloat("medium_threshold", threshold).apply()
        Log.i(TAG, "Medium threshold: ${threshold}G")
    }

    fun getMediumThreshold(): Float = prefs.getFloat("medium_threshold", 5.0f)

    fun setHighThreshold(threshold: Float) {
        slapDetector?.setHighThreshold(threshold)
        prefs.edit().putFloat("high_threshold", threshold).apply()
        Log.i(TAG, "High threshold: ${threshold}G")
    }

    fun getHighThreshold(): Float = prefs.getFloat("high_threshold", 3.5f)

    private fun acquireWakeLock() {
        try {
            if (wakeLock == null) {
                val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = powerManager.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "slApp::DetectionLock"
                ).apply {
                    setReferenceCounted(false)
                }
            }
            if (wakeLock?.isHeld == false) {
                wakeLock?.acquire(10 * 60 * 1000L)
                Log.d(TAG, "Wake lock acquired")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error acquiring wake lock", e)
        }
    }

    private fun releaseWakeLock() {
        try {
            wakeLock?.let {
                if (it.isHeld) {
                    it.release()
                    Log.d(TAG, "Wake lock released")
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error releasing wake lock", e)
        }
    }

    private fun createNotificationChannel() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            "slApp Service",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Shows when slApp is active"
            setShowBadge(false)
        }

        val notificationManager = getSystemService(NotificationManager::class.java)
        notificationManager?.createNotificationChannel(channel)
    }

    private fun createNotification(status: String = "Ready"): Notification {
        val intent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = if (intent != null) {
            PendingIntent.getActivity(
                this, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        } else null

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("slApp")
            .setContentText(status)
            .setSmallIcon(android.R.drawable.ic_menu_call)
            .apply { if (pendingIntent != null) setContentIntent(pendingIntent) }
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    private fun updateNotification(status: String) {
        try {
            val notification = createNotification(status)
            val notificationManager = getSystemService(NotificationManager::class.java)
            notificationManager?.notify(NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            Log.e(TAG, "Error updating notification", e)
        }
    }

    private fun broadcastState() {
        try {
            val intent = Intent(ACTION_STATE_CHANGED).apply {
                putExtra(EXTRA_IS_ACTIVE, isEnabled)
                putExtra(EXTRA_IS_DETECTING, slapDetector?.isActive() ?: false)
                setPackage(packageName)
            }
            sendBroadcast(intent)
        } catch (e: Exception) {
            Log.e(TAG, "Error broadcasting state", e)
        }
    }
}
