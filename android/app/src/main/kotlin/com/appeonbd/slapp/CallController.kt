// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.provider.Settings
import android.telecom.TelecomManager
import android.util.Log
import androidx.core.content.ContextCompat

class CallController(private val context: Context) {

    companion object {
        private const val TAG = "CallController"

        const val ACTION_SILENCE = 0
        const val ACTION_END_CALL = 1
        const val ACTION_SILENCE_THEN_END = 2
    }

    private val audioManager: AudioManager? = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val telecomManager: TelecomManager? = context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager
    private val notificationManager: NotificationManager? = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager

    private var currentAction = ACTION_SILENCE
    private var callSilenced = false

    private var originalRingerMode: Int? = null
    private var didModifyRingerMode = false
    private var didMuteStreams = false

    private var didModifyInterruptionFilter = false
    private var originalInterruptionFilter = NotificationManager.INTERRUPTION_FILTER_ALL

    fun setAction(action: Int) {
        currentAction = action
    }

    fun executeAction(): Boolean {
        return when (currentAction) {
            ACTION_SILENCE -> silenceCall()
            ACTION_END_CALL -> endCall()
            ACTION_SILENCE_THEN_END -> {
                if (!callSilenced) {
                    callSilenced = silenceCall()
                    callSilenced
                } else {
                    endCall()
                }
            }
            else -> false
        }
    }

    fun hasDndAccess(): Boolean {
        return notificationManager?.isNotificationPolicyAccessGranted ?: false
    }

    fun requestDndAccess() {
        try {
            val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to open DND settings", e)
        }
    }

    /**
     * Silence the incoming call ringer. Tries TelecomManager.silenceRinger() first,
     * then DND interruption filter, then reflection + stream muting as fallbacks.
     */
    fun silenceCall(): Boolean {
        Log.i(TAG, "Silencing call")

        var success = false
        var methodUsed = "NONE"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                telecomManager?.silenceRinger()
                Log.i(TAG, "Called TelecomManager.silenceRinger()")
                success = true
                methodUsed = "TELECOM"
            } catch (e: SecurityException) {
                Log.w(TAG, "TelecomManager: Permission denied (not default dialer)")
            } catch (e: Exception) {
                Log.e(TAG, "TelecomManager failed: ${e.message}")
            }
        }

        // DND-based InterruptionFilter - more robust than ringerMode for stopping vibration
        if (!success && hasDndAccess()) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val currentFilter = notificationManager?.currentInterruptionFilter ?: NotificationManager.INTERRUPTION_FILTER_ALL

                    if (currentFilter != NotificationManager.INTERRUPTION_FILTER_NONE) {
                        originalInterruptionFilter = currentFilter
                        notificationManager?.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
                        didModifyInterruptionFilter = true
                        Log.i(TAG, "Set DND to INTERRUPTION_FILTER_NONE (restoring from $currentFilter)")
                        success = true
                        methodUsed = "DND_FILTER"
                    } else {
                        Log.i(TAG, "Already in DND (None) mode")
                        success = true
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to set interruption filter: ${e.message}")
            }
        } else if (!success) {
            Log.w(TAG, "Skipping DND method (No access)")
        }

        if (!success) {
            try {
                val telephonyManager = context.getSystemService(Context.TELEPHONY_SERVICE) as? android.telephony.TelephonyManager
                val getITelephony = telephonyManager?.javaClass?.getDeclaredMethod("getITelephony")
                getITelephony?.isAccessible = true
                val iTelephony = getITelephony?.invoke(telephonyManager)

                val silenceRinger = iTelephony?.javaClass?.getDeclaredMethod("silenceRinger")
                silenceRinger?.invoke(iTelephony)

                Log.i(TAG, "Called silenceRinger() via reflection")
                success = true
                methodUsed = "REFLECTION"
            } catch (e: Exception) {
                Log.w(TAG, "Reflection failed: ${e.message}")
            }

            try {
                audioManager?.let { am ->
                    am.adjustStreamVolume(AudioManager.STREAM_RING, AudioManager.ADJUST_MUTE, 0)
                    am.adjustStreamVolume(AudioManager.STREAM_NOTIFICATION, AudioManager.ADJUST_MUTE, 0)
                    didMuteStreams = true
                    Log.i(TAG, "Muted audio streams")
                    if (!success) {
                        success = true
                        methodUsed = "STREAM_MUTE"
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to mute streams: ${e.message}")
            }
        }

        Log.i(TAG, "Silence result: ${if (success) "success" else "failed"}, method=$methodUsed")
        return success
    }

    fun endCall(): Boolean {
        Log.i(TAG, "endCall() called, telecomManager=${telecomManager != null}")
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                @Suppress("DEPRECATION")
                val ended = telecomManager?.endCall() ?: false
                Log.i(TAG, ">>> Call ENDED via TelecomManager.endCall(): result=$ended")
                ended
            } else {
                endCallViaReflection()
            }
        } catch (e: SecurityException) {
            Log.e(TAG, "Permission denied for ending call", e)
            false
        } catch (e: Exception) {
            Log.e(TAG, "Failed to end call", e)
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun endCallViaReflection(): Boolean {
        return try {
            val telephonyClass = Class.forName("android.telephony.TelephonyManager")
            val telephonyManager = context.getSystemService(Context.TELEPHONY_SERVICE)

            val endCallMethod = telephonyClass.getDeclaredMethod("endCall")
            endCallMethod.isAccessible = true
            val result = endCallMethod.invoke(telephonyManager) as Boolean

            Log.d(TAG, "Call ended via reflection: $result")
            result
        } catch (e: Exception) {
            Log.e(TAG, "Failed to end call via reflection", e)
            false
        }
    }

    fun onCallEnded() {
        Log.i(TAG, "Call ended, restoring settings")

        var restored = false

        if (didModifyInterruptionFilter && hasDndAccess() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            try {
                notificationManager?.setInterruptionFilter(originalInterruptionFilter)
                didModifyInterruptionFilter = false
                Log.i(TAG, "Restored Interruption Filter to original")
                restored = true
            } catch (e: Exception) {
                Log.e(TAG, "Failed to restore Interruption Filter: ${e.message}")
            }
        }

        if (didModifyRingerMode && hasDndAccess() && !didModifyInterruptionFilter) {
            try {
                audioManager?.ringerMode = originalRingerMode ?: AudioManager.RINGER_MODE_NORMAL
                didModifyRingerMode = false
                Log.i(TAG, "Restored Ringer Mode to original")
                restored = true
            } catch (e: Exception) {
                Log.e(TAG, "Failed to restore Ringer Mode: ${e.message}")
            }
        }

        if (didMuteStreams) {
            try {
                audioManager?.let { am ->
                    am.adjustStreamVolume(AudioManager.STREAM_RING, AudioManager.ADJUST_UNMUTE, 0)
                    am.adjustStreamVolume(AudioManager.STREAM_NOTIFICATION, AudioManager.ADJUST_UNMUTE, 0)
                    didMuteStreams = false
                    Log.i(TAG, "Unmuted audio streams")
                    restored = true
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to unmute streams: ${e.message}")
            }
        }

        if (restored) {
            Log.i(TAG, "All audio settings restored")
        } else {
            Log.i(TAG, "No settings needed restoration")
        }
    }

    fun onNewCall() {
        callSilenced = false
        didModifyRingerMode = false
        didModifyInterruptionFilter = false
        didMuteStreams = false
        originalRingerMode = audioManager?.ringerMode ?: AudioManager.RINGER_MODE_NORMAL
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            originalInterruptionFilter = notificationManager?.currentInterruptionFilter ?: NotificationManager.INTERRUPTION_FILTER_ALL
        }
        Log.d(TAG, "Reset state for new call")
    }

    fun getCurrentAction(): Int = currentAction

    fun isCallSilenced(): Boolean = callSilenced

    fun hasRequiredPermissions(): Boolean {
        return when (currentAction) {
            ACTION_SILENCE -> {
                // silenceRinger() requires default dialer role which we don't have,
                // so DND access is needed as a reliable fallback to stop vibration
                hasDndAccess()
            }
            ACTION_END_CALL, ACTION_SILENCE_THEN_END -> {
                context.checkSelfPermission(android.Manifest.permission.ANSWER_PHONE_CALLS) ==
                        android.content.pm.PackageManager.PERMISSION_GRANTED
            }
            else -> false
        }
    }
}
