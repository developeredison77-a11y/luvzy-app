package com.luvzy.luvzy_app

import android.app.KeyguardManager
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())
    private var ringback: CallRingback? = null
    private var phoneAuth: PhoneAuthChannel? = null
    private var developerOptions: DeveloperOptionsChannel? = null
    private var playBilling: PlayBillingChannel? = null
    private var started = false

    /** Left PiP while still started: expanded (onResume) or dismissed (onStop) is not known yet. */
    private var exitPending = false
    private val resolveExit = Runnable {
        if (!exitPending) return@Runnable
        finishPipExit(PipExitResolver.resolve(PipExitEvent.SETTLE_TIMEOUT, started) == PipExitOutcome.DISMISSED)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyScreenCaptureProtection()
        // A recreated activity gets its old intent back; only a fresh start is a new call action.
        if (savedInstanceState == null) {
            handleCallIntent(intent)
            handleNotificationIntent(intent)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleCallIntent(intent)
        handleNotificationIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        applyScreenCaptureProtection()
        // PiP keeps the activity resumed on some versions: Flutter must not own the incoming ring then.
        AppVisibility.resumed = !isInPictureInPictureMode
        AppVisibility.focused = hasWindowFocus()
        if (exitPending && !isInPictureInPictureMode) finishPipExit(dismissed = false)
        // Without window focus (shade down, split screen) the notification keeps ringing until focus returns.
        if (AppVisibility.flutterOwnsRing()) reclaimPendingRing()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        AppVisibility.focused = hasFocus
        main.removeCallbacks(handOffIfUnfocused)
        if (hasFocus) {
            if (AppVisibility.flutterOwnsRing()) reclaimPendingRing()
        } else if (AppVisibility.resumed) {
            main.postDelayed(handOffIfUnfocused, FOCUS_LOSS_DEBOUNCE_MS)
        }
    }

    /** Focus stayed lost after the debounce: the notification takes over the ring. */
    private val handOffIfUnfocused = Runnable {
        val handOff = RingOwnership.shouldHandOffOnFocusLoss(
            resumed = AppVisibility.resumed,
            focused = AppVisibility.focused,
            hasPending = AppVisibility.pending != null,
            callInProgress = AppVisibility.callInProgress,
            launchedForCall = AppVisibility.launchedForCall,
        )
        if (handOff) handOffPendingRing()
    }

    /** The Flutter UI owns the screen again: the pending ring moves from the notification to the in-app screen. */
    private fun reclaimPendingRing() {
        val pending = AppVisibility.pending ?: return
        // Opened for this very call (full-screen or tap): the native ring keeps sounding until
        // Answer, Decline, cancel, the deadline or Dart's dismiss, because the in-app ring is silent.
        // Opened normally: the Flutter overlay takes over, so the native ring stops.
        if (!AppVisibility.launchedForCall) {
            val callId = pending.payload.callId
            // Already ringing in-app (a pause/resume): leave it be, never restart the ringtone.
            if (!IncomingRingAudio.isActive(callId)) {
                IncomingCallRinger.cancel(this, callId)
                // The notification just stopped ringing: the in-app screen rings instead, without a gap.
                if (!AppVisibility.callInProgress) {
                    IncomingRingAudio.start(this, callId, pending.deadlineMs, checkNotification = false)
                }
            }
        }
        IncomingCallEvents.dispatch(IncomingCallEvents.HINT, pending.payload.callId)
    }

    override fun onStart() {
        super.onStart()
        started = true
        AppVisibility.onCallStateChanged = { updateLockScreenFlags(dismissKeyguard = true) }
        CallUiState.onChanged = { CallPip.refresh(this) }
        CallPip.refresh(this)
    }

    override fun onStop() {
        started = false
        main.removeCallbacks(handOffIfUnfocused)
        AppVisibility.focused = false
        CallUiState.onChanged = null
        // Stopped while a PiP exit is undecided: the window was dismissed (X or swipe), not expanded.
        if (exitPending) finishPipExit(dismissed = true)
        AppVisibility.onCallStateChanged = null
        AppVisibility.resumed = false
        AppVisibility.launchedForCall = false
        updateLockScreenFlags(dismissKeyguard = false)
        handOffPendingRing()
        super.onStop()
    }

    override fun onDestroy() {
        phoneAuth?.stopSmsConsent()
        CallUiState.onChanged = null
        CallUiState.inPip = false
        ringback?.stop()
        AppVisibility.focused = false
        AppVisibility.launchedForCall = false
        AppVisibility.onCallStateChanged = null
        main.removeCallbacksAndMessages(null)
        updateLockScreenFlags(dismissKeyguard = false)
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (phoneAuth?.onActivityResult(requestCode, resultCode, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        CallPip.onUserLeaveHint(this)
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        CallUiState.inPip = isInPictureInPictureMode
        if (isInPictureInPictureMode) {
            exitPending = false
            main.removeCallbacks(resolveExit)
            // Flutter is no longer in charge of the screen: an incoming call must ring natively.
            AppVisibility.resumed = false
            PipEvents.emit(inPip = true, dismissed = false)
        } else {
            main.removeCallbacks(resolveExit)
            // On dismiss AOSP stops the activity BEFORE this callback; on expand it resumes after it.
            if (PipExitResolver.resolve(PipExitEvent.MODE_EXITED, started) == PipExitOutcome.DISMISSED) {
                finishPipExit(dismissed = true)
            } else {
                exitPending = true
                main.postDelayed(resolveExit, PIP_EXIT_SETTLE_MS)
            }
        }
    }

    private fun finishPipExit(dismissed: Boolean) {
        exitPending = false
        main.removeCallbacks(resolveExit)
        if (!dismissed) AppVisibility.resumed = true
        PipEvents.emit(inPip = false, dismissed = dismissed)
        if (dismissed && PipPolicy.END_CALL_ON_DISMISS) CallControlEvents.dispatch(CallActions.HANG_UP)
    }

    /** Dart's Minimize button: PiP when possible, otherwise the app goes to the background. */
    private fun minimizeCall(): String {
        val phase = CallUiState.snapshot.phase
        if (phase != CallPhase.RINGING && phase != CallPhase.ONGOING) return "unavailable"
        if (CallPip.enter(this)) return "pip"
        if (!moveTaskToBack(true)) return "unavailable"
        // No window is left to show the call: Dart treats it like a dismissed PiP window (camera off).
        PipEvents.emit(inPip = false, dismissed = true)
        return "background"
    }

    private fun pipStatus(): Map<String, Boolean> =
        mapOf("pipSupported" to CallPip.supported(this), "inPip" to isInPictureInPictureMode)

    /** FLAG_SECURE for the whole app lifetime, in every build type (see [ScreenCapturePolicy]). */
    private fun applyScreenCaptureProtection() = ScreenCapturePolicy.apply(this)

    /** Leaving the screen while a call still rings in-app: the native ring takes over. */
    private fun handOffPendingRing() {
        val ring = AppVisibility.pending ?: return
        val now = System.currentTimeMillis()
        if (ring.deadlineMs <= now || HandledCallStore.isHandled(this, ring.payload.callId, now)) {
            IncomingRingAudio.stop(ring.payload.callId, "handoff-expired")
            AppVisibility.clearPending(ring.payload.callId)
            return
        }
        // Already ringing (launched for the call): never re-post, it would re-alert.
        if (IncomingCallRinger.isRinging(this, ring.payload.callId)) return
        IncomingCallRinger.post(this, ring.payload, ring.deadlineMs, now)
    }

    private fun handleCallIntent(intent: Intent?) {
        val action = intent?.action ?: return
        if (action != IncomingCallRinger.ACTION_ANSWER_CALL && action != IncomingCallRinger.ACTION_SHOW_INCOMING) return
        // A Recents relaunch must not replay an old Answer.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val callId = intent.getStringExtra(IncomingCallRinger.EXTRA_CALL_ID)
        if (callId.isNullOrEmpty()) return
        // This activity is exported: only the notification's own PendingIntents carry the nonce.
        if (!CallNonceStore.verify(this, callId, intent.getStringExtra(IncomingCallRinger.EXTRA_NONCE))) return
        val now = System.currentTimeMillis()
        if (HandledCallStore.isHandled(this, callId, now)) return
        AppVisibility.launchedForCall = true
        AppVisibility.launchGraceUntilMs = now + LAUNCH_GRACE_MS
        if (action == IncomingCallRinger.ACTION_ANSWER_CALL) {
            IncomingCallRinger.cancel(this, callId)
            HandledCallStore.markHandled(this, callId)
            // The 15 s launch grace keeps the screen up until Dart reports the live call.
            AppVisibility.clearPending(callId)
            IncomingCallEvents.dispatch(IncomingCallEvents.ANSWER, callId)
        } else {
            IncomingCallEvents.dispatch(IncomingCallEvents.SHOW, callId)
        }
        updateLockScreenFlags(dismissKeyguard = false)
    }

    /**
     * A tap on a general notification. The extras are only a link and ids: Dart checks the
     * link against its own allowlist and the server checks the id's owner.
     */
    private fun handleNotificationIntent(intent: Intent?) {
        if (intent?.action != GeneralNotificationPoster.ACTION_OPEN) return
        // A Recents relaunch must not replay an old tap.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        // This activity is exported: only the notification's own PendingIntent carries a one-time nonce.
        if (!NotificationNonceStore.consume(this, intent.getStringExtra(GeneralNotificationPoster.EXTRA_NONCE))) return
        NotificationTapEvents.dispatchTap(intent)
        // Consume the action so a later re-delivery of this intent is not a second tap.
        intent.action = null
    }

    private var lockFlagsOn = false
    private val recheck = Runnable { updateLockScreenFlags(dismissKeyguard = true) }

    /**
     * Shows over the lock screen only while a call launched this activity and a ring is
     * pending, a call is live, or the launch is still being handed to Dart. When that ends
     * while the phone is still locked, the keyguard is requested so the app is not left open.
     */
    private fun updateLockScreenFlags(dismissKeyguard: Boolean) {
        val now = System.currentTimeMillis()
        val deadline = AppVisibility.pending?.deadlineMs
        val enable = LockScreenPolicy.shouldShow(
            AppVisibility.launchedForCall,
            AppVisibility.callInProgress,
            AppVisibility.callScreenVisible,
            deadline,
            AppVisibility.launchGraceUntilMs,
            now,
        )
        // The ring end and the launch grace end silently; re-check exactly then.
        main.removeCallbacks(recheck)
        if (enable) {
            LockScreenPolicy.nextRecheckDelayMs(deadline, AppVisibility.launchGraceUntilMs, now)
                ?.let { main.postDelayed(recheck, it) }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(enable)
            setTurnScreenOn(enable)
        } else {
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            @Suppress("DEPRECATION")
            if (enable) window.addFlags(flags) else window.clearFlags(flags)
        }
        val wasOn = lockFlagsOn
        lockFlagsOn = enable
        if (wasOn && !enable && dismissKeyguard && AppVisibility.resumed &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
        ) {
            val keyguard = getSystemService(KeyguardManager::class.java)
            if (keyguard.isKeyguardLocked) keyguard.requestDismissKeyguard(this, null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        PushChannel(applicationContext, messenger)
        NotificationTapChannel(messenger)
        AppInfoChannel(applicationContext, messenger)
        IncomingCallChannel(this, messenger) { updateLockScreenFlags(dismissKeyguard = true) }
        PermissionAccessChannel(this, messenger)
        developerOptions?.dispose()
        developerOptions = DeveloperOptionsChannel(this, messenger)
        phoneAuth?.dispose()
        phoneAuth = PhoneAuthChannel(this, messenger)
        playBilling?.dispose()
        playBilling = PlayBillingChannel(this, messenger)
        ringback = CallRingback(messenger, applicationContext)
        CallUiChannel(applicationContext, messenger, ::minimizeCall, ::pipStatus)
        MethodChannel(messenger, CALL_SERVICE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> guarded(result, "start_failed") {
                        CallForegroundService.start(
                            applicationContext,
                            call.argument<Boolean>("video") ?: false,
                        )
                    }
                    "stop" -> guarded(result, "stop_failed") {
                        CallForegroundService.stop(applicationContext)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        phoneAuth?.dispose()
        phoneAuth = null
        developerOptions?.dispose()
        developerOptions = null
        playBilling?.dispose()
        playBilling = null
        ringback?.stop()
        ringback = null
        IncomingCallEvents.attach(null)
        CallControlEvents.attach(null)
        PipEvents.attach(null)
        PushRegistrationEvents.attach(null)
        NotificationTapEvents.attach(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** Never lets a service failure crash the app; Dart gets an error instead. */
    private fun guarded(result: MethodChannel.Result, code: String, action: () -> Unit) {
        try {
            action()
            result.success(null)
        } catch (error: Exception) {
            result.error(code, error.message, null)
        }
    }

    private companion object {
        const val CALL_SERVICE_CHANNEL = "luvzy/call_service"
        const val LAUNCH_GRACE_MS = 15_000L
        const val PIP_EXIT_SETTLE_MS = 400L
        const val FOCUS_LOSS_DEBOUNCE_MS = 400L
    }
}
