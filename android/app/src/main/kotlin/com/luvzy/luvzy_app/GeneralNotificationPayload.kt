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
    /** The notification template key (for example `host_offline_alert`); empty when not sent. */
    val type: String = "",
    /** `system` asks for a notification-bar entry even while the app is on screen. */
    val display: String = "",
) {
    /** True when the message must reach the notification bar even with the app in the foreground. */
    val showsInSystemBar: Boolean get() = display == DISPLAY_SYSTEM

    companion object {
        const val DISPLAY_SYSTEM = "system"
        const val TYPE_HOST_OFFLINE_ALERT = "host_offline_alert"
        const val TYPE_HOST_ONLINE_BROADCAST = "host_online_broadcast"
        const val KIND = "notif"
        private const val MAX_TITLE = 80
        private const val MAX_BODY = 180
        private const val MAX_TYPE = 60

        /** Internal app paths only; the app re-checks them against its own allowlist before navigating. */
        private val LINK = Regex("^/[A-Za-z0-9/_-]{1,60}$")

        fun isGeneral(data: Map<String, String>): Boolean = data["kind"] == KIND

        /** Returns null when the message is not a usable general notification. */
        fun parse(data: Map<String, String>): GeneralNotificationPayload? {
            if (!isGeneral(data)) return null
            val title = data["t"]?.trim().orEmpty().take(MAX_TITLE)
            val body = data["b"]?.trim().orEmpty().take(MAX_BODY)
            if (title.isEmpty() && body.isEmpty()) return null
            val type = data["type"]?.trim().orEmpty().take(MAX_TYPE)
            return GeneralNotificationPayload(
                inboxId = data["nid"]?.trim().orEmpty(),
                deliveryId = data["did"]?.trim().orEmpty(),
                title = title,
                body = body,
                imageUrl = data["img"]?.trim()?.takeIf { isHttps(it) },
                link = data["link"]?.trim()?.takeIf { LINK.matches(it) }.orEmpty(),
                channel = GeneralChannel.forType(type) ?: GeneralChannel.fromId(data["ch"]),
                type = type,
                display = data["display"]?.trim().orEmpty(),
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
    OFFERS("luvzy_offers", false),
    HOSTS_ONLINE("luvzy_hosts_online", false);

    companion object {
        /** Types that always use a fixed channel, whatever the message's `ch` says. */
        fun forType(type: String): GeneralChannel? = when (type) {
            GeneralNotificationPayload.TYPE_HOST_OFFLINE_ALERT -> ACCOUNT
            GeneralNotificationPayload.TYPE_HOST_ONLINE_BROADCAST -> HOSTS_ONLINE
            else -> null
        }

        /** Unknown or missing ids land on the quiet account channel. */
        fun fromId(id: String?): GeneralChannel = values().firstOrNull { it.id == id?.trim() } ?: ACCOUNT
    }
}
