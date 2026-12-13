package com.luvzy.luvzy_app

/**
 * The `kind=notif` data message for general (non-call) notifications. Pure
 * parsing, free of Android types, so it is unit tested. Nothing but the
 * generic title and body, an https image URL, an app link and a channel id
 * travels in it.
 */
data class GeneralNotificationPayload(
    val inboxId: String,
    val deliveryId: String,
    val title: String,
    val body: String,
    val imageUrl: String?,
    val link: String,
    val channel: GeneralChannel,
) {
    companion object {
        const val KIND = "notif"
        private const val MAX_TITLE = 80
        private const val MAX_BODY = 180

        /** Internal app paths only; the app re-checks them against its own allowlist before navigating. */
        private val LINK = Regex("^/[A-Za-z0-9/_-]{1,60}$")

        fun isGeneral(data: Map<String, String>): Boolean = data["kind"] == KIND

        /** Returns null when the message is not a usable general notification. */
        fun parse(data: Map<String, String>): GeneralNotificationPayload? {
            if (!isGeneral(data)) return null
            val title = data["t"]?.trim().orEmpty().take(MAX_TITLE)
            val body = data["b"]?.trim().orEmpty().take(MAX_BODY)
            if (title.isEmpty() && body.isEmpty()) return null
            return GeneralNotificationPayload(
                inboxId = data["nid"]?.trim().orEmpty(),
                deliveryId = data["did"]?.trim().orEmpty(),
                title = title,
                body = body,
                imageUrl = data["img"]?.trim()?.takeIf { isHttps(it) },
                link = data["link"]?.trim()?.takeIf { LINK.matches(it) }.orEmpty(),
                channel = GeneralChannel.fromId(data["ch"]),
            )
        }

        /** Only https images are downloaded. */
        fun isHttps(url: String): Boolean =
            url.length <= 500 && url.startsWith("https://", ignoreCase = true) && url.none { it.isWhitespace() }
    }
}

/** Android notification channels for general notifications; incoming calls have their own. */
enum class GeneralChannel(val id: String, val important: Boolean) {
    MESSAGES("luvzy_messages", true),
    MISSED_CALLS("luvzy_calls_missed", true),
    ACCOUNT("luvzy_account", false),
    OFFERS("luvzy_offers", false);

    companion object {
        /** Unknown or missing ids land on the quiet account channel. */
        fun fromId(id: String?): GeneralChannel = values().firstOrNull { it.id == id?.trim() } ?: ACCOUNT
    }
}
