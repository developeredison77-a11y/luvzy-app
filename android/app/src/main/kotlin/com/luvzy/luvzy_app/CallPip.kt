package com.luvzy.luvzy_app

import android.app.Activity
import android.app.AppOpsManager
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Process
import android.util.Log
import android.util.Rational

/** Picture-in-Picture glue for the call screen. Never throws: PiP may be unsupported or disabled. */
object CallPip {
    private const val TAG = "CallPip"
    private const val REQUEST_BASE = 5100

    /** The device has Picture-in-Picture at all (Android 8+ with the system feature). */
    fun featureAvailable(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
    }

    /** Whether the member left PiP on for this app in system settings; null when it cannot be read. */
    fun enabled(activity: Activity): Boolean? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        return try {
            val ops = activity.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            @Suppress("DEPRECATION")
            val mode = ops.checkOpNoThrow(
                AppOpsManager.OPSTR_PICTURE_IN_PICTURE,
                Process.myUid(),
                activity.packageName,
            )
            PipPolicy.allowedByAppOps(mode)
        } catch (error: RuntimeException) {
            null
        }
    }

    fun supported(activity: Activity): Boolean =
        featureAvailable(activity) && enabled(activity) == true

    /** Pushes the current aspect, buttons and auto-enter flag to the system. */
    fun refresh(activity: Activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            activity.setPictureInPictureParams(buildParams(activity))
        } catch (error: IllegalStateException) {
            Log.w(TAG, "setPictureInPictureParams refused: ${error.javaClass.simpleName}")
        } catch (error: IllegalArgumentException) {
            Log.w(TAG, "setPictureInPictureParams invalid: ${error.javaClass.simpleName}")
        }
    }

    /** True when the window entered PiP. */
    fun enter(activity: Activity): Boolean {
        if (!supported(activity)) return false
        return try {
            activity.enterPictureInPictureMode(buildParams(activity))
        } catch (error: IllegalStateException) {
            Log.w(TAG, "enterPictureInPictureMode refused: ${error.javaClass.simpleName}")
            false
        } catch (error: IllegalArgumentException) {
            Log.w(TAG, "enterPictureInPictureMode invalid: ${error.javaClass.simpleName}")
            false
        }
    }

    /** API 26-30 have no auto-enter: Home / Recents arrive as onUserLeaveHint. */
    fun onUserLeaveHint(activity: Activity) {
        val sdk = Build.VERSION.SDK_INT
        if (sdk < Build.VERSION_CODES.O || sdk >= Build.VERSION_CODES.S) return
        if (PipPolicy.shouldAutoEnter(supported(activity), CallUiState.pipAllowed, CallUiState.snapshot.phase)) {
            enter(activity)
        }
    }

    private fun buildParams(activity: Activity): PictureInPictureParams {
        val snapshot = CallUiState.snapshot
        val (width, height) = PipPolicy.aspect(snapshot.video)
        val max = activity.maxNumPictureInPictureActions
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational(width, height))
            .setActions(remoteActions(activity, snapshot, max))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(
                PipPolicy.shouldAutoEnter(supported(activity), CallUiState.pipAllowed, snapshot.phase),
            )
            builder.setSeamlessResizeEnabled(snapshot.video)
        }
        return builder.build()
    }

    private fun remoteActions(context: Context, snapshot: CallUiSnapshot, max: Int): List<RemoteAction> =
        PipPolicy.actions(snapshot, max).map { control ->
            val action = PipPolicy.controlAction(control, snapshot)
            val (icon, label) = when (action) {
                CallActions.HANG_UP -> R.drawable.ic_call_end to R.string.call_action_hang_up
                CallActions.MUTE -> R.drawable.ic_mic to R.string.call_action_mute
                CallActions.UNMUTE -> R.drawable.ic_mic_off to R.string.call_action_unmute
                CallActions.CAMERA_OFF -> R.drawable.ic_videocam to R.string.call_action_camera_off
                else -> R.drawable.ic_videocam_off to R.string.call_action_camera_on
            }
            val title = context.getString(label)
            RemoteAction(
                Icon.createWithResource(context, icon),
                title,
                title,
                pending(context, action),
            )
        }

    private fun pending(context: Context, action: String): PendingIntent =
        CallControlReceiver.pendingIntent(context, PipPolicy.requestCode(REQUEST_BASE, action), action)
}
