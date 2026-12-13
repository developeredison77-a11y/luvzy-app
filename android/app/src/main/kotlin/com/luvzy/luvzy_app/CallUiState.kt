package com.luvzy.luvzy_app

import android.os.Handler
import android.os.Looper

enum class CallPhase {
    NONE, RINGING, ONGOING, ENDING;

    companion object {
        fun parse(value: Any?): CallPhase = when (value) {
            "ringing" -> RINGING
            "ongoing" -> ONGOING
            "ending" -> ENDING
            else -> NONE
        }
    }
}

/** Actions a system surface (notification, PiP window) can send to Dart. Values match `luvzy/call_ui/actions`. */
object CallActions {
    const val HANG_UP = "hangUp"
    const val MUTE = "mute"
    const val UNMUTE = "unmute"
    const val CAMERA_OFF = "cameraOff"
    const val CAMERA_ON = "cameraOn"

    val all = setOf(HANG_UP, MUTE, UNMUTE, CAMERA_OFF, CAMERA_ON)
}

/** What Dart last reported about the call, for the notification and the PiP window. Pure, unit-testable. */
data class CallUiSnapshot(
    val phase: CallPhase,
    val video: Boolean,
    val muted: Boolean,
    val cameraOff: Boolean,
    val peerName: String,
    val ongoingSinceMs: Long?,
) {
    companion object {
        val NONE = CallUiSnapshot(CallPhase.NONE, false, false, false, "", null)

        /** Anything malformed collapses to [NONE]: a bad payload must never keep a call surface alive. */
        fun fromMap(map: Map<*, *>?): CallUiSnapshot {
            if (map == null) return NONE
            val phase = CallPhase.parse(map["phase"])
            if (phase == CallPhase.NONE) return NONE
            return CallUiSnapshot(
                phase = phase,
                video = map["video"] == true,
                muted = map["muted"] == true,
                cameraOff = map["cameraOff"] == true,
                peerName = (map["peerName"] as? String)?.trim().orEmpty(),
                ongoingSinceMs = (map["ongoingSinceMs"] as? Number)?.toLong(),
            )
        }
    }
}

/**
 * Process-wide call UI state shared by the channel, the activity (PiP params) and the
 * foreground service (notification). Mutated on the main thread.
 */
object CallUiState {
    @Volatile var snapshot: CallUiSnapshot = CallUiSnapshot.NONE
        private set

    /** Dart says whether the call screen is in a state where auto-entering PiP is acceptable. */
    @Volatile var pipAllowed: Boolean = false
        private set

    @Volatile var inPip: Boolean = false

    /** Set by the live MainActivity (onStart..onStop); invoked on the main thread after a change. */
    @Volatile var onChanged: (() -> Unit)? = null

    private val main by lazy { Handler(Looper.getMainLooper()) }

    fun update(next: CallUiSnapshot) {
        if (next == snapshot) return
        snapshot = next
        notifyChanged()
    }

    fun setPipAllowed(allowed: Boolean) {
        if (allowed == pipAllowed) return
        pipAllowed = allowed
        notifyChanged()
    }

    private fun notifyChanged() {
        val listener = onChanged ?: return
        main.post { listener() }
    }
}
