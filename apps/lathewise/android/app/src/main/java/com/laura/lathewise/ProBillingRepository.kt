package com.laura.lathewise

import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

const val PRO_PRODUCT = "com.laura.lathewise.pro_unlock"

enum class ResultCode { OK, CANCELED, OWNED, ERROR }
enum class Payment { PURCHASED, PENDING, UNKNOWN }
data class Order(val products: List<String>, val token: String, val state: Payment, val acknowledged: Boolean)
data class Update(val code: ResultCode, val orders: List<Order> = emptyList())
enum class Notice { UNLOCKED, RESTORED, WAITING, CANCELED, FAILURE, EMPTY, TIMEOUT, UNAVAILABLE }

interface BillingGateway {
    var onUpdate: (Update) -> Unit
    var onDisconnect: () -> Unit
    suspend fun connect(): Boolean
    suspend fun price(product: String): String?
    fun launch(product: String): ResultCode
    suspend fun purchases(): Update
    suspend fun acknowledge(token: String): Boolean
    fun close()
}

interface Entitlements {
    var pro: Boolean
    var pending: Boolean
    var needsAck: Boolean
}

/** All entry points and Play callbacks are serialized on the owning (main) dispatcher. */
class ProBillingRepository(
    private val gateway: BillingGateway,
    private val store: Entitlements,
    private val scope: CoroutineScope,
    private val now: () -> Long
) {
    private val entitled = MutableStateFlow(store.pro)
    val isPro = entitled.asStateFlow()
    private val buying = MutableStateFlow(false)
    val isPurchasing = buying.asStateFlow()
    private val restoring = MutableStateFlow(false)
    val isRestoring = restoring.asStateFlow()
    private val pending = MutableStateFlow(store.pending)
    val hasPendingPurchase = pending.asStateFlow()
    val needsAcknowledgement get() = store.needsAck
    private val price = MutableStateFlow<String?>(null)
    val formattedPrice = price.asStateFlow()
    private val retrying = MutableStateFlow(false)
    val isRetrying = retrying.asStateFlow()
    private val events = Channel<Notice>(Channel.UNLIMITED)
    val notices = events.receiveAsFlow()
    private var connection: Job? = null
    private var connected = false
    private val queryLock = Mutex()
    private val confirming = mutableSetOf<String>()
    private var lastQuery: Long? = null
    private var purchaseRevision = 0L

    init {
        gateway.onUpdate = { result -> scope.launch { handle(result) } }
        gateway.onDisconnect = {
            connected = false
            price.value = null
            if (buying.value) events.trySend(Notice.FAILURE)
            buying.value = false
            reconnect()
        }
    }

    fun retryPrice() {
        if (retrying.value || buying.value) return
        retrying.value = true
        connection?.cancel()
        reconnect()
    }

    fun reconnect() {
        if (connection?.isActive == true) return
        connection = scope.launch {
            var attempt = 0
            while (isActive) {
                val wasConnected = connected
                connected = withTimeoutOrNull(12_000) { gateway.connect() } == true
                if (connected) {
                    if (!wasConnected) resume()
                    val offer = withTimeoutOrNull(12_000) { gateway.price(PRO_PRODUCT) }
                    price.value = offer.takeIf { connected }
                }
                if (retrying.value) {
                    retrying.value = false
                    if (!connected || price.value == null) events.send(Notice.UNAVAILABLE)
                }
                if (price.value != null && connected) break
                delay(listOf(2_000L, 5_000L, 10_000L)[minOf(attempt++, 2)])
            }
        }
    }

    fun resume() {
        if (!connected) { reconnect(); return }
        if (store.pro && !store.pending && !store.needsAck) return
        if (lastQuery?.let { now() - it < 10_000 } == true) return
        lastQuery = now()
        scope.launch { query(manual = false) }
    }

    fun buy() {
        if (buying.value || restoring.value || store.pro || store.pending) return
        if (price.value == null || !connected) { reconnect(); return }
        buying.value = true
        val code = gateway.launch(PRO_PRODUCT)
        if (code != ResultCode.OK) scope.launch { handle(Update(code)) }
    }

    private suspend fun handle(update: Update) {
        buying.value = false
        when (update.code) {
            ResultCode.OK -> {
                if (update.orders.any { PRO_PRODUCT in it.products }) purchaseRevision++
                applyOrders(update.orders, restored = false, manual = false)
            }
            ResultCode.CANCELED -> events.send(Notice.CANCELED)
            ResultCode.OWNED -> restore()
            ResultCode.ERROR -> events.send(Notice.FAILURE)
        }
    }

    fun restore() {
        if (restoring.value || buying.value) return
        restoring.value = true
        scope.launch {
            try { query(manual = true) } finally { restoring.value = false }
        }
    }

    private suspend fun query(manual: Boolean) {
        val done = withTimeoutOrNull(15_000) {
            queryLock.withLock {
                if (!connected) reconnect()
                while (!connected) delay(100)
                // A purchase callback can arrive while Play is answering an older ownership query.
                var revision: Long
                var result: Update
                do {
                    revision = purchaseRevision
                    result = gateway.purchases()
                } while (revision != purchaseRevision)
                if (result.code == ResultCode.OK) applyOrders(result.orders, true, manual)
                else if (manual) events.send(Notice.FAILURE)
            }
            true
        }
        if (done == null && manual) events.send(Notice.TIMEOUT)
    }

    private suspend fun applyOrders(orders: List<Order>, restored: Boolean, manual: Boolean) {
        val matching = orders.filter { PRO_PRODUCT in it.products }
        val paid = matching.filter { it.state == Payment.PURCHASED }
        val waiting = matching.any { it.state == Payment.PENDING }
        if (paid.isNotEmpty() || waiting) buying.value = false
        if (restored || matching.isNotEmpty()) {
            store.pending = waiting
            pending.value = waiting
        }
        if (paid.isNotEmpty()) {
            val fresh = !store.pro
            val unconfirmed = paid.filterNot { it.acknowledged }
            if (unconfirmed.isNotEmpty()) store.needsAck = true
            store.pro = true
            entitled.value = true
            if (manual || fresh) events.send(if (restored) Notice.RESTORED else Notice.UNLOCKED)
            for (order in unconfirmed) confirm(order.token)
            if (unconfirmed.isEmpty() && confirming.isEmpty()) store.needsAck = false
        } else if (waiting && (manual || !restored)) events.send(Notice.WAITING)
        else if (manual) events.send(Notice.EMPTY)
    }

    fun close() {
        gateway.onUpdate = {}
        gateway.onDisconnect = {}
        scope.cancel()
        gateway.close()
        events.close()
    }

    private fun confirm(token: String) {
        if (!confirming.add(token)) return
        scope.launch {
            try {
                var attempt = 0
                while (withTimeoutOrNull(12_000) { gateway.acknowledge(token) } != true) {
                    delay(listOf(2_000L, 5_000L, 10_000L)[minOf(attempt++, 2)])
                }
                if (confirming.size == 1) store.needsAck = false
            } finally { confirming.remove(token) }
        }
    }
}
