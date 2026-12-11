package com.laura.spindle

import java.io.IOException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

const val PRO_PRODUCT = "com.laura.spindle.pro_unlock"

enum class BillingPhase { IDLE, LOADING, READY, BUYING, RESTORING, PENDING, OWNED, UNAVAILABLE }
enum class PurchaseResult { OK, CANCELLED, ALREADY_OWNED, ERROR }
data class OwnedItem(val product: String, val token: String, val paid: Boolean, val pending: Boolean, val acknowledged: Boolean)
data class BillingState(val pro: Boolean, val phase: BillingPhase = BillingPhase.IDLE, val price: String? = null, val notice: String = "")

interface BillingGateway {
    suspend fun connect()
    suspend fun price(): String?
    suspend fun purchases(): List<OwnedItem>
    suspend fun acknowledge(token: String)
}

class ProBillingRepository(private val gateway: BillingGateway, cached: Boolean, private val persist: (Boolean) -> Unit) {
    private val lock = Mutex()
    private val mutable = MutableStateFlow(BillingState(cached))
    val state = mutable.asStateFlow()
    private fun change(phase: BillingPhase, notice: String = "") {
        mutable.value = mutable.value.copy(phase = phase, notice = notice)
    }

    private suspend fun settle(items: List<OwnedItem>, authoritative: Boolean, restoring: Boolean = false) {
        val matching = items.filter { it.product == PRO_PRODUCT }
        val paid = matching.filter { it.paid && it.token.isNotBlank() }
        val owned = paid.isNotEmpty() || (!authoritative && mutable.value.pro)
        if (owned != mutable.value.pro) persist(owned)
        mutable.value = mutable.value.copy(pro = owned)
        val phase = when {
            owned -> BillingPhase.OWNED
            matching.any { it.pending } -> BillingPhase.PENDING
            mutable.value.price == null -> BillingPhase.UNAVAILABLE
            else -> BillingPhase.READY
        }
        val notice = when {
            phase == BillingPhase.PENDING -> "pending"
            restoring -> if (owned) "restored" else "no_purchase"
            else -> ""
        }
        change(phase, notice)
        // Grant first. A later foreground inventory retries any acknowledgement that failed offline.
        paid.filterNot { it.acknowledged }.distinctBy { it.token }.forEach { gateway.acknowledge(it.token) }
    }

    suspend fun refresh(restore: Boolean = false) = lock.withLock {
        if (mutable.value.phase == BillingPhase.BUYING) return@withLock
        change(if (restore) BillingPhase.RESTORING else BillingPhase.LOADING)
        try {
            gateway.connect()
            val price = try { gateway.price() } catch (_: IOException) { null }
            mutable.value = mutable.value.copy(price = price)
            settle(gateway.purchases(), true, restore)
        } catch (_: IOException) {
            change(BillingPhase.UNAVAILABLE, "store_error")
        }
    }

    suspend fun buy(launch: () -> PurchaseResult) = lock.withLock {
        if (mutable.value.phase != BillingPhase.READY || mutable.value.pro || mutable.value.price == null) return@withLock
        change(BillingPhase.BUYING)
        when (launch()) {
            PurchaseResult.OK -> Unit
            PurchaseResult.CANCELLED -> change(BillingPhase.READY)
            PurchaseResult.ALREADY_OWNED -> inventory()
            PurchaseResult.ERROR -> change(BillingPhase.UNAVAILABLE, "store_error")
        }
    }

    private suspend fun inventory() {
        try { settle(gateway.purchases(), true) }
        catch (_: IOException) { change(BillingPhase.UNAVAILABLE, "store_error") }
    }

    suspend fun updated(result: PurchaseResult, items: List<OwnedItem>) = lock.withLock {
        when (result) {
            PurchaseResult.OK -> try {
                if (items.none { it.product == PRO_PRODUCT }) inventory() else settle(items, false)
            } catch (_: IOException) { change(BillingPhase.UNAVAILABLE, "store_error") }
            PurchaseResult.ALREADY_OWNED -> inventory()
            PurchaseResult.CANCELLED -> change(if (mutable.value.pro) BillingPhase.OWNED else BillingPhase.READY)
            PurchaseResult.ERROR -> change(BillingPhase.UNAVAILABLE, "store_error")
        }
    }
}
