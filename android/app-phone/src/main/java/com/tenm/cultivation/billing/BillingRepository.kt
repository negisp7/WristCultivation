package com.tenm.cultivation.billing

import android.app.Activity
import android.content.Context
import com.android.billingclient.api.AcknowledgePurchaseParams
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
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow

data class BillingUiState(
    val ready: Boolean = false,
    val unlocked: Boolean = false,
    val priceText: String = "¥9.90",
    val productLoaded: Boolean = false,
    val lastMessage: String? = null,
)

class BillingRepository(context: Context) : PurchasesUpdatedListener {
    private val sp = context.getSharedPreferences("billing_state", Context.MODE_PRIVATE)
    private val _uiState = MutableStateFlow(
        BillingUiState(unlocked = sp.getBoolean(KEY_UNLOCKED, false)),
    )
    val uiState = _uiState.asStateFlow()

    private var productDetails: ProductDetails? = null

    private val billingClient = BillingClient.newBuilder(context)
        .setListener(this)
        .enablePendingPurchases(
            PendingPurchasesParams.newBuilder()
                .enableOneTimeProducts()
                .build(),
        )
        .build()

    fun start() {
        billingClient.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                val ready = result.responseCode == BillingClient.BillingResponseCode.OK
                _uiState.value = _uiState.value.copy(
                    ready = ready,
                    lastMessage = if (ready) "Billing 连接成功" else "Billing 连接失败: code=${result.responseCode}, msg=${result.debugMessage}",
                )
                if (ready) {
                    queryProduct()
                    restorePurchases()
                }
            }

            override fun onBillingServiceDisconnected() {
                _uiState.value = _uiState.value.copy(ready = false)
            }
        })
    }

    fun launchPurchase(activity: Activity): Boolean {
        if (!billingClient.isReady) {
            _uiState.value = _uiState.value.copy(lastMessage = "Billing 未连接，稍后重试")
            start()
            return false
        }
        val details = productDetails
        if (details == null) {
            _uiState.value = _uiState.value.copy(lastMessage = "商品详情未就绪(productId=$PRODUCT_ID)")
            queryProduct()
            return false
        }
        val offerToken = details.subscriptionOfferDetails?.firstOrNull()?.offerToken
        val params = BillingFlowParams.ProductDetailsParams.newBuilder()
            .setProductDetails(details)
            .apply {
                if (!offerToken.isNullOrBlank()) setOfferToken(offerToken)
            }
            .build()
        val billingParams = BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(listOf(params))
            .build()
        val result = billingClient.launchBillingFlow(activity, billingParams)
        if (result.responseCode != BillingClient.BillingResponseCode.OK) {
            _uiState.value = _uiState.value.copy(lastMessage = "拉起购买失败: code=${result.responseCode}, msg=${result.debugMessage}")
        }
        return result.responseCode == BillingClient.BillingResponseCode.OK
    }

    fun restorePurchases() {
        billingClient.queryPurchasesAsync(
            QueryPurchasesParams.newBuilder()
                .setProductType(BillingClient.ProductType.INAPP)
                .build(),
        ) { _, purchases ->
            handlePurchases(purchases)
        }
    }

    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        if (result.responseCode == BillingClient.BillingResponseCode.OK && purchases != null) {
            handlePurchases(purchases)
        } else if (result.responseCode != BillingClient.BillingResponseCode.USER_CANCELED) {
            _uiState.value = _uiState.value.copy(lastMessage = result.debugMessage)
        }
    }

    private fun queryProduct() {
        val products = listOf(
            QueryProductDetailsParams.Product.newBuilder()
                .setProductId(PRODUCT_ID)
                .setProductType(BillingClient.ProductType.INAPP)
                .build(),
        )
        val params = QueryProductDetailsParams.newBuilder()
            .setProductList(products)
            .build()
        billingClient.queryProductDetailsAsync(params) { result, details ->
            val first = details.productDetailsList.firstOrNull()
            productDetails = first
            if (first != null) {
                _uiState.value = _uiState.value.copy(
                    priceText = first.oneTimePurchaseOfferDetails?.formattedPrice ?: _uiState.value.priceText,
                    productLoaded = true,
                    lastMessage = "商品已就绪(productId=$PRODUCT_ID)",
                )
            } else {
                _uiState.value = _uiState.value.copy(
                    productLoaded = false,
                    lastMessage = "未查到商品: code=${result.responseCode}, msg=${result.debugMessage}, productId=$PRODUCT_ID",
                )
            }
        }
    }

    private fun handlePurchases(purchases: List<Purchase>) {
        val target = purchases.firstOrNull { purchase ->
            purchase.products.contains(PRODUCT_ID) && purchase.purchaseState == Purchase.PurchaseState.PURCHASED
        }
        if (target == null) return

        if (!target.isAcknowledged) {
            billingClient.acknowledgePurchase(
                AcknowledgePurchaseParams.newBuilder().setPurchaseToken(target.purchaseToken).build(),
            ) { ack ->
                if (ack.responseCode == BillingClient.BillingResponseCode.OK) {
                    setUnlocked(true)
                    _uiState.value = _uiState.value.copy(lastMessage = "购买成功并已确认")
                } else {
                    _uiState.value = _uiState.value.copy(lastMessage = "确认购买失败: code=${ack.responseCode}, msg=${ack.debugMessage}")
                }
            }
        } else {
            setUnlocked(true)
            _uiState.value = _uiState.value.copy(lastMessage = "购买状态已恢复")
        }
    }

    fun updateFromRemote(unlocked: Boolean) {
        setUnlocked(unlocked)
    }

    private fun setUnlocked(unlocked: Boolean) {
        sp.edit().putBoolean(KEY_UNLOCKED, unlocked).apply()
        _uiState.value = _uiState.value.copy(unlocked = unlocked)
    }

    companion object {
        const val PRODUCT_ID = "com.10m.cultivation.lifetime"
        private const val KEY_UNLOCKED = "premium_membership_unlocked"
    }
}
