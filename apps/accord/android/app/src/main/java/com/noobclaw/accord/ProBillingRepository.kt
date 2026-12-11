package com.noobclaw.accord

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

const val PRO_PRODUCT = "com.noobclaw.accord.pro_unlock"
enum class PlayResult { OK, CANCELED, OWNED, ERROR }
data class Receipt(val products: List<String>, val token: String, val purchased: Boolean,
    val pending: Boolean, val acknowledged: Boolean)
data class Purchases(val result: PlayResult, val records: List<Receipt> = emptyList())

interface BillingGateway {
    var updates: (Purchases) -> Unit
    suspend fun price(): String?
    suspend fun owned(): Purchases
    suspend fun launch(): PlayResult
    suspend fun acknowledge(token: String): Boolean
    fun close()
}

data class StoreState(val pro: Boolean, val price: String? = null, val buying: Boolean = false,
    val restoring: Boolean = false, val pricing: Boolean = false, val message: String = "") {
    val busy get() = buying || restoring
}

// All transitions and gateway callbacks are dispatched on the activity's main scope.
class ProBillingRepository(private val gateway: BillingGateway, private val scope: CoroutineScope,
    cached: Boolean, private val persist: (Boolean) -> Unit, private val now: () -> Long) {
    private val state = MutableStateFlow(StoreState(cached))
    val ui = state.asStateFlow()
    private var lastQuery: Long? = null
    private var query: Job? = null
    private var purchaseGuard: Job? = null
    private var revision = 0L
    private val acknowledgments = mutableSetOf<String>()

    init {
        gateway.updates = { result -> scope.launch {
            revision++
            purchaseGuard?.cancel()
            change { copy(buying = false) }
            handle(result, authoritative = false, silent = false)
        } }
    }

    private fun change(block: StoreState.() -> StoreState) { state.value = state.value.block() }

    fun loadPrice() {
        if (state.value.pricing) return
        change { copy(pricing = true) }
        scope.launch {
            try {
                repeat(3) { attempt ->
                    val price = withTimeoutOrNull(5000) { gateway.price() }
                    if (price != null) {
                        change { copy(price = price) }
                        return@launch
                    }
                    if (attempt < 2) delay(500L shl attempt)
                }
                change { copy(price = null) }
            } finally { change { copy(pricing = false) } }
        }
    }

    fun resume() {
        if (!state.value.pricing && state.value.price == null) loadPrice()
        if (state.value.buying) {
            // The Play activity has returned. Reconcile even when the update callback was lost.
            query?.cancel()
            reconcile(true)
            return
        }
        if (query?.isActive == true) return
        if (lastQuery?.let { now() - it < 30_000 } == true) return
        reconcile(true)
    }

    fun restore() {
        if (state.value.busy) return
        query?.cancel()
        reconcile(false)
    }

    private fun reconcile(silent: Boolean) {
        lastQuery = now()
        val start = revision
        val returningFromPlay = state.value.buying
        if (!silent) change { copy(restoring = true, message = "") }
        query = scope.launch {
            try {
                val result = withTimeoutOrNull(15_000) { gateway.owned() }
                if (start == revision) {
                    if (returningFromPlay) {
                        purchaseGuard?.cancel()
                        change { copy(buying = false) }
                    }
                    if (result != null) handle(result, true, silent && !returningFromPlay)
                    else if (!silent) change { copy(message = "Restore timed out") }
                }
            } finally { if (!silent) change { copy(restoring = false) } }
        }
    }

    fun buy() {
        if (state.value.busy || state.value.pro || state.value.price == null) return
        revision++
        change { copy(buying = true, message = "") }
        scope.launch {
            val result = withTimeoutOrNull(15_000) { gateway.launch() } ?: PlayResult.ERROR
            if (result != PlayResult.OK) {
                change { copy(buying = false) }
                handle(Purchases(result), false, false)
            } else if (state.value.buying) {
                purchaseGuard?.cancel()
                purchaseGuard = scope.launch {
                    delay(120_000)
                    if (state.value.buying) reconcile(true)
                }
            }
        }
    }

    private fun handle(result: Purchases, authoritative: Boolean, silent: Boolean) {
        when (result.result) {
            PlayResult.OWNED -> if (!authoritative) restore()
            PlayResult.CANCELED -> if (!silent) change { copy(message = "Purchase canceled") }
            PlayResult.ERROR -> if (!silent) change { copy(message = "Google Play unavailable") }
            PlayResult.OK -> {
                val own = result.records.filter { PRO_PRODUCT in it.products }
                val paid = own.filter { it.purchased }
                val pending = own.any { it.pending }
                if (paid.isNotEmpty() || authoritative) {
                    val entitled = paid.isNotEmpty()
                    if (entitled != state.value.pro) {
                        persist(entitled)
                        change { copy(pro = entitled) }
                    }
                }
                if (!silent || pending) change { copy(message = when {
                    paid.isNotEmpty() -> "Everything is unlocked. Thank you."
                    pending -> "Awaiting payment"
                    else -> "No purchase found"
                }) }
                paid.filter { !it.acknowledged }.forEach { receipt ->
                    if (acknowledgments.add(receipt.token)) scope.launch {
                        try {
                            repeat(3) { attempt ->
                                if (withTimeoutOrNull(5000) { gateway.acknowledge(receipt.token) } == true) return@launch
                                if (attempt < 2) delay(1000)
                            }
                        } finally { acknowledgments.remove(receipt.token) }
                    }
                }
            }
        }
    }
    fun close() = gateway.close()
}
