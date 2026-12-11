package com.laura.rootpass.billing

import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

const val PRO_ID = "com.laura.rootpass.pro_unlock"

enum class Outcome { OK, CANCELED, OWNED, ERROR }
enum class Notice { UNLOCKED, RESTORED, PENDING, CANCELED, EMPTY, ERROR, TIMEOUT }
data class Receipt(val products: List<String>, val token: String, val purchased: Boolean, val pending: Boolean, val acknowledged: Boolean)
data class Reply(val code: Outcome, val receipts: List<Receipt> = emptyList())
interface BillingGateway {
    var updates: (Reply) -> Unit
    suspend fun price(): String?
    fun launch(): Outcome
    suspend fun purchases(): Reply
    suspend fun acknowledge(token: String): Boolean
}
interface Entitlement {
    var unlocked: Boolean
}
data class BillingState(val pro: Boolean, val price: String? = null, val busy: Boolean = false,
                        val loadingPrice: Boolean = false, val notice: Notice? = null)

class ProBillingRepository(private val gateway: BillingGateway, private val entitlement: Entitlement,
                           private val scope: CoroutineScope, private val clock: () -> Long) {
    private val mutable = MutableStateFlow(BillingState(entitlement.unlocked))
    val state = mutable.asStateFlow()
    private val transaction = Mutex()
    private var priceJob: Job? = null
    private var lastCheck: Long? = null
    private var revision = 0L
    private val confirmedTokens = mutableSetOf<String>()

    init {
        gateway.updates = { reply -> scope.launch { handle(reply) } }
    }
    fun refreshPrice() {
        if (priceJob?.isActive == true) return
        priceJob = scope.launch {
            mutable.update { it.copy(loadingPrice = true) }
            try {
                repeat(3) { attempt ->
                    val price = withTimeoutOrNull(5000) { gateway.price() }
                    if (price != null) {
                        mutable.update { it.copy(price = price) }
                        return@launch
                    }
                    if (attempt < 2) delay(500L shl attempt)
                }
                mutable.update { it.copy(price = null) }
            } finally { mutable.update { it.copy(loadingPrice = false) } }
        }
    }
    fun resume() {
        val now = clock()
        if (lastCheck?.let { now - it < 30000 } == true) return
        lastCheck = now
        if (state.value.price == null) refreshPrice()
        scope.launch { reconcile(false) }
    }
    fun buy() {
        if (state.value.busy || state.value.pro) return
        if (state.value.price == null) { refreshPrice(); return }
        mutable.update { it.copy(busy = true, notice = null) }
        val result = gateway.launch()
        if (result != Outcome.OK) scope.launch { handle(Reply(result)) }
    }
    fun restore() {
        if (state.value.busy) return
        mutable.update { it.copy(busy = true, notice = null) }
        scope.launch { try { reconcile(true) } finally { mutable.update { it.copy(busy = false) } } }
    }
    fun dismiss() { mutable.update { it.copy(notice = null) } }
    private suspend fun handle(reply: Reply) {
        revision++
        try {
            when (reply.code) {
                Outcome.OWNED -> reconcile(true)
                Outcome.OK -> transaction.withLock { applyReceipts(reply.receipts, true, false) }
                Outcome.CANCELED -> notify(Notice.CANCELED)
                Outcome.ERROR -> {
                    mutable.update { it.copy(price = null) }
                    refreshPrice()
                    notify(Notice.ERROR)
                }
            }
        } finally { mutable.update { it.copy(busy = false) } }
    }
    private suspend fun reconcile(manual: Boolean) {
        val started = revision
        val done = withTimeoutOrNull(15000) {
            val reply = gateway.purchases()
            transaction.withLock {
                if (reply.code == Outcome.OK && started == revision) applyReceipts(reply.receipts, manual, true)
                else if (manual && reply.code != Outcome.OK) notify(Notice.ERROR)
            }
            true
        }
        if (manual && done == null) notify(Notice.TIMEOUT)
    }
    private suspend fun applyReceipts(receipts: List<Receipt>, announce: Boolean, inventory: Boolean) {
        val relevant = receipts.filter { PRO_ID in it.products }
        val paid = relevant.filter { it.purchased }
        if (paid.isNotEmpty()) {
            val newlyUnlocked = !entitlement.unlocked
            entitlement.unlocked = true
            mutable.update { it.copy(pro = true) }
            for (receipt in paid) {
                if (!receipt.acknowledged && receipt.token !in confirmedTokens &&
                    withTimeoutOrNull(4500) { gateway.acknowledge(receipt.token) } == true) confirmedTokens += receipt.token
            }
            if (announce && (inventory || newlyUnlocked)) notify(if (inventory) Notice.RESTORED else Notice.UNLOCKED)
        } else {
            if (inventory) {
                entitlement.unlocked = false
                confirmedTokens.clear()
                mutable.update { it.copy(pro = false) }
            }
            if (announce) notify(if (relevant.any { it.pending }) Notice.PENDING else Notice.EMPTY)
        }
    }
    private fun notify(message: Notice) { mutable.update { it.copy(notice = message) } }
}
