package com.luvzy.luvzy_app

import android.app.Activity
import android.os.Handler
import android.os.Looper
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * `luvzy/play_billing` (+ `/events`): a thin wrapper over Play Billing Library for one-time coin
 * packs. The client never consumes or acknowledges: the server verifies and consumes. Every reply
 * and event is posted on the main thread. Purchase tokens and external transaction tokens are
 * only passed to Dart, never logged.
 */
class PlayBillingChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val main = Handler(Looper.getMainLooper())
    private val methods = MethodChannel(messenger, METHOD_CHANNEL)
    private val events = EventChannel(messenger, EVENT_CHANNEL)
    private var sink: EventChannel.EventSink? = null
    private val backlog = ArrayDeque<Map<String, Any?>>()

    private var client: BillingClient? = null
    private var clientUserChoice = false
    private var ready = false
    private var connecting = false
    private val connectWaiters = mutableListOf<MethodChannel.Result>()
    private val products = HashMap<String, ProductDetails>()
    private var disposed = false

    init {
        methods.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "connect" -> connect(call.argument<Boolean>("userChoice") ?: false, result)
                    "queryProducts" -> queryProducts(stringList(call.argument<Any>("productIds")), result)
                    "launch" -> launch(
                        call.argument<String>("productId"),
                        call.argument<String>("obfuscatedAccountId"),
                        call.argument<String>("obfuscatedProfileId"),
                        result,
                    )
                    "queryPurchases" -> queryPurchases(result)
                    "endConnection" -> {
                        endClient()
                        reply { result.success(null) }
                    }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                reply { result.error("play_billing_failed", error.javaClass.simpleName, null) }
            }
        }
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                sink = events
                while (backlog.isNotEmpty()) events?.success(backlog.removeFirst())
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        })
    }

    private fun stringList(raw: Any?): List<String> =
        (raw as? List<*>)?.filterIsInstance<String>()?.filter { it.isNotBlank() }?.distinct().orEmpty()

    private fun reply(action: () -> Unit) {
        main.post {
            if (disposed) return@post
            try {
                action()
            } catch (error: Exception) {
                // The engine is gone: nobody is waiting.
            }
        }
    }

    private fun emit(event: Map<String, Any?>) {
        reply {
            val current = sink
            if (current != null) {
                current.success(event)
            } else {
                // Dart is not listening yet: keep the newest few successful purchase
                // updates so a purchase is not lost. Errors, cancellations and user
                // choice events are stale by the time Dart listens; recovery covers them.
                if (!isBacklogWorthy(event)) return@reply
                if (backlog.size >= MAX_BACKLOG) backlog.removeFirst()
                backlog.addLast(event)
            }
        }
    }

    private fun isBacklogWorthy(event: Map<String, Any?>): Boolean {
        if (event["type"] != "purchases") return false
        if (event["responseCode"] != BillingClient.BillingResponseCode.OK) return false
        return (event["purchases"] as? List<*>)?.isNotEmpty() == true
    }

    private fun codeMap(code: BillingResult): Map<String, Any?> {
        val map = mutableMapOf<String, Any?>("responseCode" to code.responseCode)
        if (code.debugMessage.isNotEmpty()) map["debugMessage"] = code.debugMessage
        return map
    }

    private fun build(userChoice: Boolean): BillingClient {
        val builder = BillingClient.newBuilder(activity.applicationContext)
            .setListener(PurchasesUpdatedListener { billingResult, purchases ->
                emit(
                    PlayBillingMapping.purchasesEvent(
                        billingResult.responseCode,
                        PlayBillingMapping.purchases(purchases),
                    ),
                )
            })
            .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
            .enableAutoServiceReconnection()
        if (userChoice) {
            builder.enableUserChoiceBilling { details ->
                emit(
                    PlayBillingMapping.userChoice(
                        details.externalTransactionToken,
                        details.products.map { it.id },
                    ),
                )
            }
        }
        return builder.build()
    }

    private fun endClient() {
        val current = client
        client = null
        ready = false
        connecting = false
        products.clear()
        try {
            current?.endConnection()
        } catch (error: Exception) {
            // Already closed.
        }
        // Pending connect calls get a service-disconnected answer.
        val waiters = connectWaiters.toList()
        connectWaiters.clear()
        waiters.forEach { waiter -> reply { waiter.success(mapOf("responseCode" to SERVICE_DISCONNECTED)) } }
    }

    private fun connect(userChoice: Boolean, result: MethodChannel.Result) {
        if (client != null && clientUserChoice != userChoice) endClient()
        val existing = client
        if (existing != null && ready && existing.isReady) {
            reply { result.success(mapOf("responseCode" to BillingClient.BillingResponseCode.OK)) }
            return
        }
        connectWaiters.add(result)
        if (connecting) return
        val fresh = existing ?: build(userChoice).also {
            client = it
            clientUserChoice = userChoice
        }
        connecting = true
        fresh.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(billingResult: BillingResult) {
                main.post {
                    if (client !== fresh) return@post
                    connecting = false
                    ready = billingResult.responseCode == BillingClient.BillingResponseCode.OK
                    val waiters = connectWaiters.toList()
                    connectWaiters.clear()
                    waiters.forEach { waiter -> reply { waiter.success(codeMap(billingResult)) } }
                }
            }

            override fun onBillingServiceDisconnected() {
                // Auto reconnection is on; calls made meanwhile fail with SERVICE_DISCONNECTED.
                main.post { if (client === fresh) ready = false }
            }
        })
    }

    private fun activeClient(result: MethodChannel.Result): BillingClient? {
        val current = client
        if (current == null || !current.isReady) {
            reply { result.error("not_connected", "Play Billing is not connected", null) }
            return null
        }
        return current
    }

    private fun fetch(
        current: BillingClient,
        ids: List<String>,
        done: (BillingResult, List<ProductDetails>) -> Unit,
    ) {
        val params = QueryProductDetailsParams.newBuilder()
            .setProductList(
                ids.map {
                    QueryProductDetailsParams.Product.newBuilder()
                        .setProductId(it)
                        .setProductType(BillingClient.ProductType.INAPP)
                        .build()
                },
            )
            .build()
        current.queryProductDetailsAsync(params) { billingResult, queryResult ->
            // Unfetched products are dropped: only what Play returned is sellable.
            val found = queryResult.productDetailsList
            main.post {
                found.forEach { products[it.productId] = it }
                done(billingResult, found)
            }
        }
    }

    private fun queryProducts(ids: List<String>, result: MethodChannel.Result) {
        val current = activeClient(result) ?: return
        if (ids.isEmpty()) {
            reply { result.success(emptyList<Map<String, Any?>>()) }
            return
        }
        fetch(current, ids) { billingResult, found ->
            if (billingResult.responseCode != BillingClient.BillingResponseCode.OK) {
                reply {
                    result.error(
                        "query_failed",
                        billingResult.debugMessage,
                        billingResult.responseCode,
                    )
                }
            } else {
                val mapped = found.mapNotNull { PlayBillingMapping.product(it) }
                reply { result.success(mapped) }
            }
        }
    }

    private fun launch(
        productId: String?,
        accountId: String?,
        profileId: String?,
        result: MethodChannel.Result,
    ) {
        if (productId.isNullOrBlank()) {
            reply { result.error("bad_args", "productId is required", null) }
            return
        }
        val current = activeClient(result) ?: return
        val cached = products[productId]
        if (cached != null) {
            startFlow(current, cached, accountId, profileId, result)
            return
        }
        fetch(current, listOf(productId)) { billingResult, found ->
            val details = found.firstOrNull { it.productId == productId }
            if (details == null) {
                reply {
                    result.success(
                        mapOf(
                            "responseCode" to if (billingResult.responseCode == BillingClient.BillingResponseCode.OK) {
                                BillingClient.BillingResponseCode.ITEM_UNAVAILABLE
                            } else {
                                billingResult.responseCode
                            },
                        ),
                    )
                }
            } else {
                startFlow(current, details, accountId, profileId, result)
            }
        }
    }

    private fun startFlow(
        current: BillingClient,
        details: ProductDetails,
        accountId: String?,
        profileId: String?,
        result: MethodChannel.Result,
    ) {
        val builder = BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(
                listOf(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(details).build()),
            )
        if (!accountId.isNullOrEmpty()) builder.setObfuscatedAccountId(accountId)
        if (!profileId.isNullOrEmpty()) builder.setObfuscatedProfileId(profileId)
        activity.runOnUiThread {
            try {
                val outcome = current.launchBillingFlow(activity, builder.build())
                val map = mutableMapOf<String, Any?>("responseCode" to outcome.responseCode)
                reply { result.success(map) }
            } catch (error: Exception) {
                reply { result.error("launch_failed", error.javaClass.simpleName, null) }
            }
        }
    }

    private fun queryPurchases(result: MethodChannel.Result) {
        val current = activeClient(result) ?: return
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        current.queryPurchasesAsync(params) { billingResult: BillingResult, purchases: List<Purchase> ->
            if (billingResult.responseCode != BillingClient.BillingResponseCode.OK) {
                reply {
                    result.error(
                        "query_failed",
                        billingResult.debugMessage,
                        billingResult.responseCode,
                    )
                }
            } else {
                val mapped = PlayBillingMapping.purchases(purchases)
                reply { result.success(mapped) }
            }
        }
    }

    /** Ends the connection and detaches the channels. */
    fun dispose() {
        endClient()
        disposed = true
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        sink = null
        backlog.clear()
    }

    companion object {
        const val METHOD_CHANNEL = "luvzy/play_billing"
        const val EVENT_CHANNEL = "luvzy/play_billing/events"
        private const val MAX_BACKLOG = 20
        private const val SERVICE_DISCONNECTED = BillingClient.BillingResponseCode.SERVICE_DISCONNECTED
    }
}
