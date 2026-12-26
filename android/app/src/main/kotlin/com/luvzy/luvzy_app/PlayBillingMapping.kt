package com.luvzy.luvzy_app

import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase

/**
 * Pure mapping from Play Billing objects to the plain maps that cross `luvzy/play_billing`.
 * The primitive overloads hold the logic so JVM unit tests need no Play Billing objects.
 */
object PlayBillingMapping {
    const val STATE_PURCHASED = "purchased"
    const val STATE_PENDING = "pending"
    const val STATE_UNSPECIFIED = "unspecified"

    /** [state] is a [Purchase.PurchaseState] value. */
    fun purchaseState(state: Int): String = when (state) {
        Purchase.PurchaseState.PURCHASED -> STATE_PURCHASED
        Purchase.PurchaseState.PENDING -> STATE_PENDING
        else -> STATE_UNSPECIFIED
    }

    fun purchase(
        purchaseToken: String,
        productIds: List<String>,
        orderId: String?,
        state: Int,
        isAcknowledged: Boolean,
        obfuscatedAccountId: String?,
        obfuscatedProfileId: String?,
    ): Map<String, Any?> = mapOf(
        "purchaseToken" to purchaseToken,
        "productIds" to productIds,
        "orderId" to orderId,
        "purchaseState" to purchaseState(state),
        "isAcknowledged" to isAcknowledged,
        "obfuscatedAccountId" to obfuscatedAccountId,
        "obfuscatedProfileId" to obfuscatedProfileId,
    )

    fun purchase(source: Purchase): Map<String, Any?> = purchase(
        purchaseToken = source.purchaseToken,
        productIds = source.products,
        orderId = source.orderId,
        state = source.purchaseState,
        isAcknowledged = source.isAcknowledged,
        obfuscatedAccountId = source.accountIdentifiers?.obfuscatedAccountId,
        obfuscatedProfileId = source.accountIdentifiers?.obfuscatedProfileId,
    )

    fun purchases(source: List<Purchase>?): List<Map<String, Any?>> =
        source.orEmpty().map { purchase(it) }

    fun product(
        productId: String,
        formattedPrice: String,
        priceMicros: Long,
        currencyCode: String,
    ): Map<String, Any?> = mapOf(
        "productId" to productId,
        "formattedPrice" to formattedPrice,
        "priceMicros" to priceMicros,
        "currencyCode" to currencyCode,
    )

    /** Null when the product has no one-time offer. */
    fun product(source: ProductDetails): Map<String, Any?>? {
        val offer = source.oneTimePurchaseOfferDetails ?: return null
        return product(
            source.productId,
            offer.formattedPrice,
            offer.priceAmountMicros,
            offer.priceCurrencyCode,
        )
    }

    fun userChoice(externalTransactionToken: String, productIds: List<String>): Map<String, Any?> = mapOf(
        "type" to "userChoice",
        "externalTransactionToken" to externalTransactionToken,
        "productIds" to productIds,
    )

    fun purchasesEvent(responseCode: Int, purchases: List<Map<String, Any?>>): Map<String, Any?> = mapOf(
        "type" to "purchases",
        "responseCode" to responseCode,
        "purchases" to purchases,
    )
}
