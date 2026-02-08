// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.content.Context
import android.os.VibrationEffect
import android.os.VibratorManager

object HapticUtils {

    fun vibrateBriefly(context: Context, durationMs: Long = 50) {
        try {
            val vibratorManager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
            vibratorManager.defaultVibrator.vibrate(
                VibrationEffect.createOneShot(durationMs, VibrationEffect.DEFAULT_AMPLITUDE)
            )
        } catch (_: Exception) {
        }
    }
}
