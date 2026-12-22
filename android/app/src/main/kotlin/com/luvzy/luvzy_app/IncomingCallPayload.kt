package com.luvzy.luvzy_app

/**
 * The `call.incoming` data message. Only a call id, call type, caller name, ring
 * length and a signed decline URL travel in the push; nothing else is trusted.
 */
data class IncomingCallPayload(
    val callId: String,
    val isVideo: Boolean,
    val callerName: String,
    val ringSeconds: Int,
    val declineUrl: String?,
    /** Server ring expiry (epoch ms), or null from an older server. */
    val ringExpiresAtMs: Long? = null,
) {
    companion object {
        const val TYPE_INCOMING = "call.incoming"
        const val TYPE_CANCEL = "call.cancel"
        const val DEFAULT_RING_SECONDS = 45
        const val MAX_RING_SECONDS = 120

        /** Returns null when the message is not a usable incoming call. */
        fun parse(data: Map<String, String>): IncomingCallPayload? {
            if (data["type"] != TYPE_INCOMING) return null
            val callId = data["call_id"]?.trim().orEmpty()
            if (callId.isEmpty()) return null
            val ring = data["ring_seconds"]?.trim()?.toIntOrNull()
                ?.takeIf { it > 0 }
                ?.coerceAtMost(MAX_RING_SECONDS)
                ?: DEFAULT_RING_SECONDS
            return IncomingCallPayload(
                callId = callId,
                isVideo = data["call_type"]?.trim().equals("video", ignoreCase = true),
                callerName = data["caller_name"]?.trim().orEmpty(),
                ringSeconds = ring,
                declineUrl = data["decline_url"]?.trim()?.takeIf { it.isNotEmpty() },
                ringExpiresAtMs = data["ring_expires_at_ms"]?.trim()?.toLongOrNull()?.takeIf { it > 0 },
            )
        }

        /** Returns the call id of a `call.cancel` message, or null. */
        fun parseCancel(data: Map<String, String>): String? {
            if (data["type"] != TYPE_CANCEL) return null
            return data["call_id"]?.trim()?.takeIf { it.isNotEmpty() }
        }

        /**
         * The decline URL must be https (plain http only for debug builds, local dev)
         * and its host must equal the API host Dart reported. No known host: refuse.
         */
        fun isAllowedDeclineUrl(url: String, allowHttp: Boolean, apiHost: String?): Boolean {
            val host = apiHost?.trim()?.lowercase()?.takeIf { it.isNotEmpty() } ?: return false
            val uri = try {
                java.net.URI(url.trim())
            } catch (error: Exception) {
                return false
            }
            val scheme = uri.scheme?.lowercase() ?: return false
            if (scheme != "https" && !(allowHttp && scheme == "http")) return false
            return uri.host?.lowercase() == host
        }

        /** Dart sends call ids as ints or strings; accept both. */
        fun callIdArg(value: Any?): String? = value?.toString()?.trim()?.takeIf { it.isNotEmpty() }
    }
}
