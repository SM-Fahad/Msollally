package com.nodmac.abcd

import android.app.Activity
import android.content.Intent
import android.net.Uri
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
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class PlayBillingHandler(
    private val activity: Activity,
    private val channel: MethodChannel
) : MethodChannel.MethodCallHandler, PurchasesUpdatedListener {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val cachedProductDetails = mutableMapOf<String, ProductDetails>()

    private var pendingPurchaseResult: MethodChannel.Result? = null
    private var pendingProductId: String? = null

    private val billingClient: BillingClient = BillingClient.newBuilder(activity.applicationContext)
        .setListener(this)
        .enablePendingPurchases(
            PendingPurchasesParams.newBuilder()
                .enableOneTimeProducts()
                .build()
        )
        .build()

    init {
        ensureConnected { connected, _ ->
            if (connected) {
                checkUnacknowledgedPurchasesOnStartup()
            }
        }
    }

    fun dispose() {
        if (billingClient.isReady) {
            billingClient.endConnection()
        }
    }

    private fun runOnMain(block: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            block()
        } else {
            mainHandler.post(block)
        }
    }

    private fun ensureConnected(onReady: (Boolean, BillingResult?) -> Unit) {
        if (billingClient.isReady) {
            onReady(true, null)
            return
        }

        billingClient.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(billingResult: BillingResult) {
                val ok = billingResult.responseCode == BillingClient.BillingResponseCode.OK
                runOnMain { onReady(ok, billingResult) }
            }

            override fun onBillingServiceDisconnected() {
                // Reconnected lazily on next operation
            }
        })
    }

    private fun checkUnacknowledgedPurchasesOnStartup() {
        val params = QueryPurchasesParams.newBuilder()
            .setProductType(BillingClient.ProductType.SUBS)
            .build()

        billingClient.queryPurchasesAsync(params) { billingResult, purchases ->
            if (billingResult.responseCode != BillingClient.BillingResponseCode.OK) return@queryPurchasesAsync
            for (purchase in purchases) {
                if (purchase.purchaseState == Purchase.PurchaseState.PURCHASED && !purchase.isAcknowledged) {
                    val prodId = purchase.products.firstOrNull() ?: continue
                    runOnMain {
                        channel.invokeMethod(
                            "onTransactionUpdate",
                            mapOf(
                                "platform" to "android",
                                "productId" to prodId,
                                "purchaseToken" to purchase.purchaseToken,
                                "isAcknowledged" to purchase.isAcknowledged
                            )
                        )
                    }
                }
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "queryProducts" -> handleQueryProducts(call, result)
            "purchase" -> handlePurchase(call, result)
            "restorePurchases" -> handleRestorePurchases(result)
            "showManageSubscriptions" -> handleShowManageSubscriptions(call, result)
            "finishTransaction" -> result.success(true) // Backend acknowledges Play purchases
            else -> result.notImplemented()
        }
    }

    private fun handleQueryProducts(call: MethodCall, result: MethodChannel.Result) {
        val rawProducts = call.argument<List<Map<String, Any?>>>("googleProducts")
        val fallbackIds = call.argument<List<String>>("productIds")

        val requestedPairs: List<Pair<String, String?>> = when {
            !rawProducts.isNullOrEmpty() -> rawProducts.mapNotNull { item ->
                val pId = item["productId"]?.toString()?.trim()
                val baseId = item["basePlanId"]?.toString()?.trim()
                if (pId.isNullOrEmpty()) null else Pair(pId, baseId)
            }
            !fallbackIds.isNullOrEmpty() -> fallbackIds
                .map { it.trim() }
                .filter { it.isNotEmpty() }
                .map { Pair(it, null) }
            else -> emptyList()
        }

        val uniqueProductIds = requestedPairs.map { it.first }.distinct()
        if (uniqueProductIds.isEmpty()) {
            result.success(emptyList<Map<String, Any?>>())
            return
        }

        ensureConnected { connected, connResult ->
            if (!connected) {
                result.error(
                    "billing_unavailable",
                    connResult?.debugMessage ?: "Google Play Billing is unavailable on this device.",
                    connResult?.responseCode
                )
                return@ensureConnected
            }

            val queryList = uniqueProductIds.map { productId ->
                QueryProductDetailsParams.Product.newBuilder()
                    .setProductId(productId)
                    .setProductType(BillingClient.ProductType.SUBS)
                    .build()
            }

            val params = QueryProductDetailsParams.newBuilder()
                .setProductList(queryList)
                .build()

            billingClient.queryProductDetailsAsync(params) { billingResult, detailsList ->
                runOnMain {
                    if (billingResult.responseCode != BillingClient.BillingResponseCode.OK) {
                        result.error(
                            "query_failed",
                            billingResult.debugMessage.ifBlank { "Failed to query Google Play products." },
                            billingResult.responseCode
                        )
                        return@runOnMain
                    }

                    for (detail in detailsList) {
                        cachedProductDetails[detail.productId] = detail
                    }

                    val serialized = mutableListOf<Map<String, Any?>>()
                    for ((reqProdId, reqBasePlanId) in requestedPairs) {
                        val detail = cachedProductDetails[reqProdId] ?: continue
                        val offer = selectOffer(detail, reqBasePlanId) ?: continue
                        val phase = offer.pricingPhases.pricingPhaseList.lastOrNull()
                            ?: offer.pricingPhases.pricingPhaseList.firstOrNull()

                        serialized.add(
                            mapOf(
                                "productId" to detail.productId,
                                "basePlanId" to offer.basePlanId,
                                "displayName" to detail.name,
                                "description" to detail.description,
                                "displayPrice" to (phase?.formattedPrice ?: ""),
                                "currencyCode" to (phase?.priceCurrencyCode ?: ""),
                                "offerToken" to offer.offerToken
                            )
                        )
                    }

                    result.success(serialized)
                }
            }
        }
    }

    private fun selectOffer(
        details: ProductDetails,
        basePlanId: String?
    ): ProductDetails.SubscriptionOfferDetails? {
        val offers = details.subscriptionOfferDetails ?: return null
        if (!basePlanId.isNullOrBlank()) {
            val matched = offers.firstOrNull { it.basePlanId == basePlanId }
            if (matched != null) return matched
        }
        return offers.firstOrNull()
    }

    private fun handlePurchase(call: MethodCall, result: MethodChannel.Result) {
        val productId = call.argument<String>("productId")?.trim()
        val basePlanId = call.argument<String>("basePlanId")?.trim()
        val obfuscatedAccountId = call.argument<String>("appAccountToken")?.trim()

        if (productId.isNullOrEmpty()) {
            result.error("invalid_args", "productId is required for Google Play Billing.", null)
            return
        }

        if (pendingPurchaseResult != null) {
            result.error("purchase_in_progress", "Another purchase is currently in progress.", null)
            return
        }

        ensureConnected { connected, connResult ->
            if (!connected) {
                result.error(
                    "billing_unavailable",
                    connResult?.debugMessage ?: "Google Play Store is not connected.",
                    connResult?.responseCode
                )
                return@ensureConnected
            }

            val cached = cachedProductDetails[productId]
            if (cached != null) {
                launchFlowWithDetails(cached, basePlanId, obfuscatedAccountId, result)
            } else {
                val queryProduct = QueryProductDetailsParams.Product.newBuilder()
                    .setProductId(productId)
                    .setProductType(BillingClient.ProductType.SUBS)
                    .build()
                val queryParams = QueryProductDetailsParams.newBuilder()
                    .setProductList(listOf(queryProduct))
                    .build()

                billingClient.queryProductDetailsAsync(queryParams) { billingResult, list ->
                    runOnMain {
                        if (billingResult.responseCode != BillingClient.BillingResponseCode.OK || list.isEmpty()) {
                            result.error(
                                "product_not_found",
                                "Subscription product ($productId) is not available on Google Play yet.",
                                billingResult.responseCode
                            )
                            return@runOnMain
                        }
                        val detail = list.first()
                        cachedProductDetails[detail.productId] = detail
                        launchFlowWithDetails(detail, basePlanId, obfuscatedAccountId, result)
                    }
                }
            }
        }
    }

    private fun launchFlowWithDetails(
        details: ProductDetails,
        basePlanId: String?,
        obfuscatedAccountId: String?,
        result: MethodChannel.Result
    ) {
        val offer = selectOffer(details, basePlanId)
        if (offer == null) {
            result.error(
                "offer_not_found",
                "No active subscription offer found for ${details.productId}.",
                null
            )
            return
        }

        val productDetailsParams = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(details)
            .setOfferToken(offer.offerToken)
            .build()

        val flowBuilder = BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(listOf(productDetailsParams))

        if (!obfuscatedAccountId.isNullOrEmpty()) {
            flowBuilder.setObfuscatedAccountId(obfuscatedAccountId)
        }

        pendingPurchaseResult = result
        pendingProductId = details.productId

        val launchResult = billingClient.launchBillingFlow(activity, flowBuilder.build())
        if (launchResult.responseCode != BillingClient.BillingResponseCode.OK) {
            pendingPurchaseResult = null
            pendingProductId = null
            result.error(
                "launch_failed",
                launchResult.debugMessage.ifBlank { "Unable to launch Google Play Billing." },
                launchResult.responseCode
            )
        }
    }

    override fun onPurchasesUpdated(
        billingResult: BillingResult,
        purchases: MutableList<Purchase>?
    ) {
        runOnMain {
            val activeResult = pendingPurchaseResult
            val fallbackProdId = pendingProductId
            pendingPurchaseResult = null
            pendingProductId = null

            when (billingResult.responseCode) {
                BillingClient.BillingResponseCode.OK -> {
                    if (purchases.isNullOrEmpty()) {
                        activeResult?.success(mapOf("status" to "cancelled"))
                        return@runOnMain
                    }

                    for (purchase in purchases) {
                        val resolvedProductId = purchase.products.firstOrNull() ?: fallbackProdId ?: ""
                        when (purchase.purchaseState) {
                            Purchase.PurchaseState.PURCHASED -> {
                                // Backend POST /subscriptions/iap/google/verify handles mandatory acknowledgement
                                val payload = mapOf(
                                    "status" to "purchased",
                                    "platform" to "android",
                                    "productId" to resolvedProductId,
                                    "purchaseToken" to purchase.purchaseToken,
                                    "orderId" to (purchase.orderId ?: ""),
                                    "isAcknowledged" to purchase.isAcknowledged
                                )
                                if (activeResult != null) {
                                    activeResult.success(payload)
                                } else {
                                    channel.invokeMethod("onTransactionUpdate", payload)
                                }
                            }
                            Purchase.PurchaseState.PENDING -> {
                                activeResult?.success(mapOf("status" to "pending"))
                            }
                            else -> {
                                activeResult?.success(mapOf("status" to "unknown"))
                            }
                        }
                    }
                }
                BillingClient.BillingResponseCode.USER_CANCELED -> {
                    activeResult?.success(mapOf("status" to "cancelled"))
                }
                else -> {
                    activeResult?.error(
                        "purchase_failed",
                        billingResult.debugMessage.ifBlank {
                            "Google Play purchase failed (code ${billingResult.responseCode})."
                        },
                        billingResult.responseCode
                    )
                }
            }
        }
    }

    private fun handleRestorePurchases(result: MethodChannel.Result) {
        ensureConnected { connected, connResult ->
            if (!connected) {
                result.error(
                    "billing_unavailable",
                    connResult?.debugMessage ?: "Google Play Store is unavailable.",
                    connResult?.responseCode
                )
                return@ensureConnected
            }

            val params = QueryPurchasesParams.newBuilder()
                .setProductType(BillingClient.ProductType.SUBS)
                .build()

            billingClient.queryPurchasesAsync(params) { billingResult, purchasesList ->
                runOnMain {
                    if (billingResult.responseCode != BillingClient.BillingResponseCode.OK) {
                        result.error(
                            "restore_failed",
                            billingResult.debugMessage.ifBlank { "Failed to restore Google Play subscriptions." },
                            billingResult.responseCode
                        )
                        return@runOnMain
                    }

                    val activePurchases = purchasesList
                        .filter { it.purchaseState == Purchase.PurchaseState.PURCHASED }
                        .map { purchase ->
                            mapOf(
                                "productId" to (purchase.products.firstOrNull() ?: ""),
                                "purchaseToken" to purchase.purchaseToken,
                                "orderId" to (purchase.orderId ?: ""),
                                "isAcknowledged" to purchase.isAcknowledged
                            )
                        }

                    result.success(activePurchases)
                }
            }
        }
    }

    private fun handleShowManageSubscriptions(call: MethodCall, result: MethodChannel.Result) {
        val productId = call.argument<String>("productId")?.trim()
        val url = if (!productId.isNullOrEmpty()) {
            "https://play.google.com/store/account/subscriptions?sku=${Uri.encode(productId)}&package=${Uri.encode(activity.packageName)}"
        } else {
            "https://play.google.com/store/account/subscriptions"
        }

        try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            activity.startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("open_failed", e.message, null)
        }
    }
}
