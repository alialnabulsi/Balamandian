package com.example.balamandian

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator

class VoiceCallCues(context: Context) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val power = context.getSystemService(PowerManager::class.java)
    @Suppress("DEPRECATION")
    private val vibrator = context.getSystemService(Vibrator::class.java)
    private val handler = Handler(Looper.getMainLooper())
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE).build()
    private val app = context.applicationContext
    private var ringing: Ringtone? = null
    private var ringback: ToneGenerator? = null
    private var vibrating = false
    private var routeListener: Any? = null
    private var proximity: PowerManager.WakeLock? = null
    private var earpieceAllowed = false
    private var cue: String? = null
    private val cadence = object : Runnable {
        override fun run() {
            val tone = ringback ?: return
            tone.startTone(ToneGenerator.TONE_SUP_RINGTONE, 1200)
            handler.postDelayed(this, 4000)
        }
    }
    private val timeout = Runnable { stopRinging() }

    fun update(nextCue: String?, proximityEnabled: Boolean) {
        if (cue != nextCue) {
            stopRinging()
            cue = nextCue
            when (nextCue) {
                "incoming" -> incoming()
                "outgoing" -> {
                    ringback = runCatching { ToneGenerator(AudioManager.STREAM_VOICE_CALL, 48) }.getOrNull()
                    cadence.run()
                }
            }
            if (nextCue != null) handler.postDelayed(timeout, 35_000)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && earpieceAllowed != proximityEnabled) {
            earpieceAllowed = proximityEnabled
            if (proximityEnabled) {
                val listener = AudioManager.OnCommunicationDeviceChangedListener { syncProximity() }
                audio.addOnCommunicationDeviceChangedListener(app.mainExecutor, listener)
                routeListener = listener
            } else {
                (routeListener as? AudioManager.OnCommunicationDeviceChangedListener)?.let {
                    audio.removeOnCommunicationDeviceChangedListener(it)
                }
                routeListener = null
            }
            syncProximity()
        }
    }

    @Suppress("DEPRECATION")
    private fun incoming() {
        if (notifications.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL) return
        if (audio.ringerMode == AudioManager.RINGER_MODE_NORMAL) {
            val uri = RingtoneManager.getActualDefaultRingtoneUri(app, RingtoneManager.TYPE_RINGTONE)
            ringing = uri?.let { RingtoneManager.getRingtone(app, it) }?.apply {
                audioAttributes = attributes
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) isLooping = true
                play()
            }
        } else if (audio.ringerMode == AudioManager.RINGER_MODE_VIBRATE && vibrator.hasVibrator()) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 650, 900), 0), attributes)
            } else {
                vibrator.vibrate(longArrayOf(0, 650, 900), 0)
            }
            vibrating = true
        }
    }

    private fun syncProximity() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        val earpiece = audio.communicationDevice?.type == android.media.AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
        if (earpieceAllowed && earpiece && power.isWakeLockLevelSupported(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) {
            if (proximity == null) {
                proximity = power.newWakeLock(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK, "Balamandian:VoiceProximity")
                    .apply { acquire() }
            }
        } else {
            proximity?.takeIf { it.isHeld }?.release()
            proximity = null
        }
    }

    private fun stopRinging() {
        handler.removeCallbacks(timeout)
        handler.removeCallbacks(cadence)
        ringing?.stop()
        ringing = null
        ringback?.release()
        ringback = null
        if (vibrating) vibrator.cancel()
        vibrating = false
    }

    fun stop() = update(null, false)
}
