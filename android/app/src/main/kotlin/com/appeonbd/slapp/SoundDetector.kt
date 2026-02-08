// Copyright (c) 2026 Arnab Ghosh. All rights reserved.
// SPDX-License-Identifier: MIT

package com.appeonbd.slapp

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.content.ContextCompat
import kotlin.math.abs
import kotlin.math.log10

class SoundDetector(private val context: Context) {

    companion object {
        private const val TAG = "SoundDetector"

        private const val SAMPLE_RATE = 44100
        private const val CHANNEL_CONFIG = AudioFormat.CHANNEL_IN_MONO
        private const val AUDIO_FORMAT = AudioFormat.ENCODING_PCM_16BIT

        private const val DEFAULT_SPIKE_THRESHOLD_DB = 75.0
        private const val AMBIENT_NOISE_WINDOW_MS = 500L
        private const val SPIKE_DURATION_MAX_MS = 200L

        private const val MAX_AMPLITUDE = 32767.0
        private const val MAX_DB = 90.31  // 20 * log10(32767)

        private const val CORRELATION_WINDOW_MS = 150L
    }

    interface SoundListener {
        fun onLoudSoundDetected(decibels: Double, timestamp: Long)
    }

    private var audioRecord: AudioRecord? = null
    private var bufferSize = 0
    private var isRecording = false
    private var recordingThread: Thread? = null

    private var listener: SoundListener? = null
    private val handler = Handler(Looper.getMainLooper())

    private var spikeThresholdDb = DEFAULT_SPIKE_THRESHOLD_DB
    private var lastSpikeTime = 0L
    private var ambientNoiseDb = 50.0
    private var ambientSamples = mutableListOf<Double>()

    private val recentSoundSpikes = mutableListOf<Pair<Long, Double>>()
    private val maxRecentSpikes = 10

    fun setListener(listener: SoundListener) {
        this.listener = listener
    }

    fun setSpikeThreshold(thresholdDb: Double) {
        spikeThresholdDb = thresholdDb
        Log.i(TAG, "Spike threshold set to ${thresholdDb}dB")
    }

    fun hasPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun start(): Boolean {
        if (isRecording) return true

        if (!hasPermission()) {
            Log.e(TAG, "RECORD_AUDIO permission not granted")
            return false
        }

        try {
            bufferSize = AudioRecord.getMinBufferSize(
                SAMPLE_RATE,
                CHANNEL_CONFIG,
                AUDIO_FORMAT
            )

            if (bufferSize == AudioRecord.ERROR || bufferSize == AudioRecord.ERROR_BAD_VALUE) {
                Log.e(TAG, "Invalid buffer size: $bufferSize")
                return false
            }

            bufferSize = maxOf(bufferSize, SAMPLE_RATE / 10)

            audioRecord = AudioRecord(
                MediaRecorder.AudioSource.MIC,
                SAMPLE_RATE,
                CHANNEL_CONFIG,
                AUDIO_FORMAT,
                bufferSize * 2
            )

            if (audioRecord?.state != AudioRecord.STATE_INITIALIZED) {
                Log.e(TAG, "AudioRecord failed to initialize")
                audioRecord?.release()
                audioRecord = null
                return false
            }

            isRecording = true
            audioRecord?.startRecording()

            recordingThread = Thread { processAudio() }.apply {
                name = "SoundDetector"
                start()
            }

            Log.i(TAG, "Microphone started, threshold=${spikeThresholdDb}dB")
            return true

        } catch (e: SecurityException) {
            Log.e(TAG, "SecurityException starting audio recording", e)
            return false
        } catch (e: Exception) {
            Log.e(TAG, "Error starting audio recording", e)
            return false
        }
    }

    fun stop() {
        if (!isRecording) return

        isRecording = false

        try {
            recordingThread?.interrupt()
            recordingThread = null

            audioRecord?.stop()
            audioRecord?.release()
            audioRecord = null

            Log.i(TAG, "Microphone stopped")
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping audio recording", e)
        }
    }

    fun wasSoundDetectedNear(timestamp: Long, windowMs: Long = CORRELATION_WINDOW_MS): Pair<Boolean, Double> {
        synchronized(recentSoundSpikes) {
            for ((spikeTime, decibels) in recentSoundSpikes) {
                val timeDiff = abs(timestamp - spikeTime)
                if (timeDiff <= windowMs) {
                    return Pair(true, decibels)
                }
            }
        }
        return Pair(false, 0.0)
    }

    fun getLastSpikeInfo(): Pair<Long, Double>? {
        synchronized(recentSoundSpikes) {
            return recentSoundSpikes.lastOrNull()
        }
    }

    private fun processAudio() {
        val buffer = ShortArray(bufferSize)
        var lastLogTime = 0L

        while (isRecording) {
            try {
                val readResult = audioRecord?.read(buffer, 0, bufferSize) ?: -1

                if (readResult > 0) {
                    val currentTime = System.currentTimeMillis()

                    var sum = 0.0
                    for (i in 0 until readResult) {
                        sum += buffer[i].toDouble() * buffer[i].toDouble()
                    }
                    val rms = kotlin.math.sqrt(sum / readResult)

                    val decibels = if (rms > 0) {
                        MAX_DB + 20 * log10(rms / MAX_AMPLITUDE)
                    } else {
                        0.0
                    }

                    updateAmbientNoise(decibels)

                    val isSpike = decibels > spikeThresholdDb &&
                                  decibels > ambientNoiseDb + 15  // Must be 15dB above ambient

                    if (isSpike) {
                        val timeSinceLastSpike = currentTime - lastSpikeTime
                        if (timeSinceLastSpike > 100) {
                            lastSpikeTime = currentTime

                            synchronized(recentSoundSpikes) {
                                recentSoundSpikes.add(Pair(currentTime, decibels))
                                while (recentSoundSpikes.size > maxRecentSpikes) {
                                    recentSoundSpikes.removeAt(0)
                                }
                            }

                            val aboveAmbient = decibels - ambientNoiseDb
                            Log.i(TAG, "Sound spike: ${"%.1f".format(decibels)}dB (+${"%.1f".format(aboveAmbient)}dB above ambient)")

                            handler.post {
                                listener?.onLoudSoundDetected(decibels, currentTime)
                            }
                        }
                    }

                    if (currentTime - lastLogTime > 2000) {
                        Log.i(TAG, "Mic level: ${"%.1f".format(decibels)}dB | Ambient: ${"%.1f".format(ambientNoiseDb)}dB | Threshold: ${"%.1f".format(spikeThresholdDb)}dB")
                        lastLogTime = currentTime
                    }
                }

                Thread.sleep(10)

            } catch (e: InterruptedException) {
                break
            } catch (e: Exception) {
                Log.e(TAG, "Error processing audio", e)
            }
        }
    }

    private fun updateAmbientNoise(decibels: Double) {
        if (decibels < spikeThresholdDb - 10) {
            ambientSamples.add(decibels)

            val maxSamples = (AMBIENT_NOISE_WINDOW_MS / 10).toInt()
            while (ambientSamples.size > maxSamples) {
                ambientSamples.removeAt(0)
            }

            if (ambientSamples.size >= 10) {
                val sorted = ambientSamples.sorted()
                ambientNoiseDb = sorted[sorted.size / 2]
            }
        }
    }

    fun isActive(): Boolean = isRecording

    fun getAmbientNoiseLevel(): Double = ambientNoiseDb

    fun getCurrentThreshold(): Double = spikeThresholdDb
}
