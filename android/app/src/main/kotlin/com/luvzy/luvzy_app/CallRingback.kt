package com.luvzy.luvzy_app

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.ToneGenerator
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Ringback tone the caller hears while the other side rings (channel `luvzy/ringback`,
 * methods `start` and `restart` with `speaker`, and `stop`). Plays the standard cadence in a
 * loop until stopped. A loudspeaker route uses the music stream; the earpiece uses the
 * voice-call stream, where the call audio will be. `restart` replays the tone on the stream
 * of a route the member changed while it rings. Needs no permission and
 * no asset; a device that cannot create the generator stays silent.
 */
class CallRingback(messenger: BinaryMessenger, private val context: Context) {
    private var tone: ToneGenerator? = null

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    start(call.argument<Boolean>("speaker") ?: false)
                    result.success(null)
                }
                "restart" -> {
                    restart(call.argument<Boolean>("speaker") ?: false)
                    result.success(null)
                }
                "stop" -> {
                    stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Synchronized
    private fun restart(speaker: Boolean) {
        if (tone == null) return
        stop()
        start(speaker)
    }

    @Synchronized
    private fun start(speaker: Boolean) {
        if (tone != null) return
        try {
            val stream = streamFor(speaker)
            val generator = ToneGenerator(stream, VOLUME)
            if (generator.startTone(ToneGenerator.TONE_SUP_RINGTONE)) {
                tone = generator
            } else {
                generator.release()
            }
        } catch (_: RuntimeException) {
            // Some devices cannot create a ToneGenerator: the call goes on without a ringback.
        }
    }

    /**
     * A headset always wins over the loudspeaker: wired, USB and Bluetooth SCO use the voice-call
     * stream (where the call audio goes), Bluetooth A2DP-only headphones the music stream. Without
     * a headset: loudspeaker -> music stream, earpiece -> voice-call stream.
     */
    private fun streamFor(speaker: Boolean): Int {
        try {
            val manager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val types = manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS).map { it.type }.toSet()
            if (types.any { it in VOICE_HEADSET_TYPES }) return AudioManager.STREAM_VOICE_CALL
            if (AudioDeviceInfo.TYPE_BLUETOOTH_A2DP in types) return AudioManager.STREAM_MUSIC
        } catch (_: RuntimeException) {
        }
        return if (speaker) AudioManager.STREAM_MUSIC else AudioManager.STREAM_VOICE_CALL
    }

    @Synchronized
    fun stop() {
        val generator = tone ?: return
        tone = null
        try {
            generator.stopTone()
        } catch (_: RuntimeException) {
        }
        generator.release()
    }

    private companion object {
        const val CHANNEL = "luvzy/ringback"
        const val VOLUME = 80
        val VOICE_HEADSET_TYPES = setOf(
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_USB_HEADSET,
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
            AudioDeviceInfo.TYPE_BLE_HEADSET,
        )
    }
}
