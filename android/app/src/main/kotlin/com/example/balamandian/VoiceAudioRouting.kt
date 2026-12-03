package com.example.balamandian

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build

class VoiceAudioRouting(context: Context) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private var hasOverride = false
    private var beforeSpeaker: Int? = null
    private var legacySpeaker: Boolean? = null
    private var requestedSpeaker: Boolean? = null

    fun routes(): List<Map<String, String>>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        return audio.availableCommunicationDevices.map { device ->
            val kind = kind(device.type)
            val label = when (kind) {
                "speaker" -> "Speaker"
                "earpiece" -> "Earpiece"
                "wired-headset" -> "Wired headset"
                else -> device.productName.toString().ifBlank { "Audio device" }
            }
            mapOf("id" to "android:${device.id}", "kind" to kind, "label" to label)
        }
    }

    @Suppress("DEPRECATION")
    fun selectedRoute(): String? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return audio.communicationDevice?.let { "android:${it.id}" }
        }
        if (audio.isBluetoothScoOn) return "bluetooth"
        if (audio.isSpeakerphoneOn) return "speaker"
        val outputs = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        if (outputs.any { kind(it.type) == "wired-headset" }) return "wired-headset"
        return if (outputs.any { it.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE }) "earpiece" else null
    }

    fun select(id: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return false
        val target = audio.availableCommunicationDevices.find { "android:${it.id}" == id }
            ?: return false
        val applied = audio.setCommunicationDevice(target)
        if (applied) {
            hasOverride = true
            requestedSpeaker = target.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER
        }
        return applied
    }

    @Suppress("DEPRECATION")
    fun speakerEnabled(): Boolean = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        requestedSpeaker ?: (audio.communicationDevice?.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER)
    } else audio.isSpeakerphoneOn

    @Suppress("DEPRECATION")
    fun speaker(enabled: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            if (legacySpeaker == null) legacySpeaker = audio.isSpeakerphoneOn
            audio.isSpeakerphoneOn = enabled
            return audio.isSpeakerphoneOn
        }
        if (enabled) {
            val current = audio.communicationDevice
            if (current?.type != AudioDeviceInfo.TYPE_BUILTIN_SPEAKER) beforeSpeaker = current?.id
            val speaker = audio.availableCommunicationDevices
                .find { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
            if (speaker != null) select("android:${speaker.id}")
        } else {
            val previous = beforeSpeaker
            beforeSpeaker = null
            audio.clearCommunicationDevice()
            hasOverride = false
            requestedSpeaker = false
            val devices = audio.availableCommunicationDevices
            val fallback = devices.find { it.id == previous }
                ?: devices.find { kind(it.type) in setOf("bluetooth", "wired-headset") }
                ?: devices.find { it.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE }
            if (fallback != null) select("android:${fallback.id}")
        }
        return speakerEnabled()
    }

    @Suppress("DEPRECATION")
    fun release() {
        beforeSpeaker = null
        requestedSpeaker = null
        legacySpeaker?.let { audio.isSpeakerphoneOn = it }
        legacySpeaker = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && hasOverride) {
            audio.clearCommunicationDevice()
            hasOverride = false
        }
    }

    private fun kind(type: Int): String = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
        AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "earpiece"
        AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
        AudioDeviceInfo.TYPE_USB_HEADSET -> "wired-headset"
        AudioDeviceInfo.TYPE_BLUETOOTH_SCO, AudioDeviceInfo.TYPE_BLE_HEADSET,
        AudioDeviceInfo.TYPE_BLE_SPEAKER, AudioDeviceInfo.TYPE_HEARING_AID -> "bluetooth"
        else -> "other"
    }
}
