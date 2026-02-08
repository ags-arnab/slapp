// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.TelephonyManager
import android.util.Log

class PhoneStateReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "PhoneStateReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return

        val state = intent.getStringExtra(TelephonyManager.EXTRA_STATE)
        Log.d(TAG, "Phone state changed: $state")

        when (state) {
            TelephonyManager.EXTRA_STATE_RINGING -> {
                ensureServiceRunning(context)
            }
        }
    }

    private fun ensureServiceRunning(context: Context) {
        val prefs = context.getSharedPreferences("slapp_prefs", Context.MODE_PRIVATE)
        val isEnabled = prefs.getBoolean("enabled", true)

        if (!isEnabled) return

        val serviceIntent = Intent(context, SlapDetectionService::class.java)

        try {
            context.startForegroundService(serviceIntent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to ensure service running", e)
        }
    }
}
