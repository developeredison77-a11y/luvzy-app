package com.luvzy.luvzy_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL

/**
 * Posts the general (non-call) notifications: messages, missed calls, account
 * updates and offers. Runs without the Flutter engine. Incoming calls keep
 * their own channel and ringer ([IncomingCallRinger]); nothing here touches it.
 */
object GeneralNotificationPoster {
    const val ACTION_OPEN = "com.luvzy.luvzy_app.action.OPEN_NOTIFICATION"
    const val EXTRA_NOTIF_ID = "notif_id"
    const val EXTRA_DELIVERY_ID = "notif_did"
    const val EXTRA_LINK = "notif_link"

    private const val TAG = "GeneralNotification"
    private const val NOTIFICATION_TAG = "luvzy_general"
    private const val IMAGE_CONNECT_TIMEOUT_MS = 3_000
    private const val IMAGE_READ_TIMEOUT_MS = 5_000
    private const val IMAGE_MAX_BYTES = 2 * 1024 * 1024
    private const val IMAGE_MAX_SIDE = 1280
    private const val IMAGE_MAX_PIXELS = 1_500_000L
    const val EXTRA_NONCE = "notif_nonce"
    private val VIBRATION = longArrayOf(0, 250, 200, 250)

    /**
     * Delivers [payload]: to Flutter as an in-app event while the app is on
     * screen, otherwise as a system notification. A `display=system` message
     * always goes to the notification bar. Returns true when a system
     * notification was posted.
     */
    fun handle(context: Context, payload: GeneralNotificationPayload): Boolean {
        if (AppVisibility.resumed && !payload.showsInSystemBar) {
            NotificationTapEvents.dispatchForeground(payload)
            return false
        }
        return post(context, payload)
    }

    fun post(context: Context, payload: GeneralNotificationPayload): Boolean {
        val app = context.applicationContext
        if (!canPost(app)) return false
        return try {
            ensureChannels(app)
            val notification = build(app, payload)
            NotificationManagerCompat.from(app).notify(NOTIFICATION_TAG, notificationId(payload), notification)
            true
        } catch (error: SecurityException) {
            Log.w(TAG, "Notification permission revoked")
            false
        } catch (error: Exception) {
            Log.w(TAG, "Notification was not posted: " + error.javaClass.simpleName)
            false
        }
    }

    /** Android 13+ needs the runtime permission; skipping is silent, the inbox still holds the item. */
    private fun canPost(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    /** Creates every general channel (idempotent). Below API 26 there are no channels. */
    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java)
        for (channel in GeneralChannel.values()) {
            if (manager.getNotificationChannel(channel.id) != null) continue
            val created = NotificationChannel(
                channel.id,
                context.getString(nameRes(channel)),
                if (channel.important) NotificationManager.IMPORTANCE_HIGH else NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = context.getString(descriptionRes(channel))
                setSound(
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                enableVibration(true)
                vibrationPattern = VIBRATION
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
                setShowBadge(true)
            }
            manager.createNotificationChannel(created)
        }
    }

    private fun nameRes(channel: GeneralChannel): Int = when (channel) {
        GeneralChannel.MESSAGES -> R.string.notif_channel_messages
        GeneralChannel.MISSED_CALLS -> R.string.notif_channel_missed_calls
        GeneralChannel.ACCOUNT -> R.string.notif_channel_account
        GeneralChannel.OFFERS -> R.string.notif_channel_offers
        GeneralChannel.HOSTS_ONLINE -> R.string.notif_channel_hosts_online
    }

    private fun descriptionRes(channel: GeneralChannel): Int = when (channel) {
        GeneralChannel.MESSAGES -> R.string.notif_channel_messages_description
        GeneralChannel.MISSED_CALLS -> R.string.notif_channel_missed_calls_description
        GeneralChannel.ACCOUNT -> R.string.notif_channel_account_description
        GeneralChannel.OFFERS -> R.string.notif_channel_offers_description
        GeneralChannel.HOSTS_ONLINE -> R.string.notif_channel_hosts_online_description
    }

    private fun build(context: Context, payload: GeneralNotificationPayload): Notification {
        val title = payload.title.ifBlank { context.getString(R.string.notif_fallback_title) }
        val builder = NotificationCompat.Builder(context, payload.channel.id)
            .setSmallIcon(R.drawable.ic_stat_luvzy)
            .setContentTitle(title)
            .setContentText(payload.body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(payload.body))
            .setPriority(
                if (payload.channel.important) NotificationCompat.PRIORITY_HIGH else NotificationCompat.PRIORITY_DEFAULT,
            )
            .setCategory(categoryOf(payload.channel))
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion(context, payload.channel))
            .setAutoCancel(true)
            .setContentIntent(openIntent(context, payload))
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            builder.setDefaults(Notification.DEFAULT_SOUND or Notification.DEFAULT_VIBRATE)
        }
        payload.imageUrl?.let { url ->
            downloadImage(url)?.let { bitmap ->
                builder.setLargeIcon(bitmap)
                builder.setStyle(
                    NotificationCompat.BigPictureStyle()
                        .bigPicture(bitmap)
                        .bigLargeIcon(null as Bitmap?)
                        .setSummaryText(payload.body),
                )
            }
        }
        return builder.build()
    }

    /** Lock-screen version when sensitive content is hidden: no title or body of the message. */
    private fun publicVersion(context: Context, channel: GeneralChannel): Notification =
        NotificationCompat.Builder(context, channel.id)
            .setSmallIcon(R.drawable.ic_stat_luvzy)
            .setContentTitle(context.getString(R.string.notif_public_title))
            .setCategory(categoryOf(channel))
            .build()

    private fun categoryOf(channel: GeneralChannel): String = when (channel) {
        GeneralChannel.MESSAGES -> NotificationCompat.CATEGORY_MESSAGE
        GeneralChannel.MISSED_CALLS -> NotificationCompat.CATEGORY_MISSED_CALL
        GeneralChannel.ACCOUNT -> NotificationCompat.CATEGORY_STATUS
        GeneralChannel.OFFERS -> NotificationCompat.CATEGORY_PROMO
        GeneralChannel.HOSTS_ONLINE -> NotificationCompat.CATEGORY_STATUS
    }

    /** Direct activity PendingIntent; carries only the link, inbox id and delivery id. */
    private fun openIntent(context: Context, payload: GeneralNotificationPayload): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(ACTION_OPEN)
            .putExtra(EXTRA_NOTIF_ID, payload.inboxId)
            .putExtra(EXTRA_DELIVERY_ID, payload.deliveryId)
            .putExtra(EXTRA_LINK, payload.link)
            .putExtra(EXTRA_NONCE, NotificationNonceStore.issue(context))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(
            context,
            notificationId(payload),
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun notificationId(payload: GeneralNotificationPayload): Int {
        val key = payload.deliveryId.ifEmpty { payload.inboxId }
        return if (key.isEmpty()) (System.currentTimeMillis() and 0x7fffffff).toInt() else "g:$key".hashCode()
    }

    /**
     * https only, short timeouts, no redirects, size cap, downscaled. Any failure
     * returns null so the notification is posted as plain text.
     */
    private fun downloadImage(url: String): Bitmap? {
        if (!GeneralNotificationPayload.isHttps(url)) return null
        var connection: HttpURLConnection? = null
        return try {
            connection = (URL(url).openConnection() as HttpURLConnection).apply {
                connectTimeout = IMAGE_CONNECT_TIMEOUT_MS
                readTimeout = IMAGE_READ_TIMEOUT_MS
                instanceFollowRedirects = false
                requestMethod = "GET"
            }
            if (connection.responseCode != HttpURLConnection.HTTP_OK) return null
            val bytes = readCapped(connection) ?: return null
            decodeScaled(bytes)
        } catch (error: OutOfMemoryError) {
            Log.w(TAG, "Image too large to decode")
            null
        } catch (error: Exception) {
            Log.w(TAG, "Image download failed: " + error.javaClass.simpleName)
            null
        } finally {
            connection?.disconnect()
        }
    }

    private fun readCapped(connection: HttpURLConnection): ByteArray? {
        if (connection.contentLength > IMAGE_MAX_BYTES) return null
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(8 * 1024)
        connection.inputStream.use { input ->
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                out.write(buffer, 0, read)
                if (out.size() > IMAGE_MAX_BYTES) return null
            }
        }
        return out.toByteArray()
    }

    /** Power-of-two sample so both sides fit [IMAGE_MAX_SIDE] and the pixel count stays under [IMAGE_MAX_PIXELS]. */
    internal fun sampleSizeFor(width: Int, height: Int): Int {
        var sample = 1
        while (maxOf(width, height) / sample > IMAGE_MAX_SIDE ||
            (width / sample).toLong() * (height / sample) > IMAGE_MAX_PIXELS
        ) {
            sample *= 2
        }
        return sample
    }

    private fun decodeScaled(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val sample = sampleSizeFor(bounds.outWidth, bounds.outHeight)
        val hasAlpha = bounds.outMimeType.let { it == "image/png" || it == "image/webp" || it == "image/gif" }
        val options = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = if (hasAlpha) Bitmap.Config.ARGB_8888 else Bitmap.Config.RGB_565
        }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
    }
}
