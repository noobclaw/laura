package com.noobclaw.groovelens

import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

const val PRO_ID = "com.noobclaw.groovelens.pro_unlock"
enum class StoreCode { Ok, Canceled, Owned, Error }
enum class Phase { Idle, Buying, Restoring }
enum class Notice { None, Pending, Unlocked, Restored, Empty, Canceled, Unavailable }
data class Order(val products: List<String>, val token: String, val purchased: Boolean, val pending: Boolean, val acknowledged: Boolean)
data class Checkout(val code: StoreCode, val orders: List<Order> = emptyList())
interface BillingGateway {
    var update: (Checkout) -> Unit
    suspend fun price(): String?
    suspend fun inventory(): List<Order>
    suspend fun acknowledge(token: String): Boolean
    fun launch(): StoreCode
}
data class StoreState(val pro: Boolean, val price: String? = null, val phase: Phase = Phase.Idle, val notice: Notice = Notice.None)

/** Invoked on the main dispatcher, including Play callbacks. A failed query keeps the last confirmed entitlement. */
class ProBillingRepository(
    private val gateway: BillingGateway, private val scope: CoroutineScope,
    cached: Boolean, private val persist: (Boolean) -> Unit
) {
    val state = MutableStateFlow(StoreState(cached))
    private val inventoryLock = Mutex()
    private var pricing: Job? = null
    private var timeout: Job? = null
    private fun notice(value: Notice) { state.value = state.value.copy(notice = value) }
    init { gateway.update = { result -> scope.launch { handle(result) } } }
    fun refreshPrice() {
        if (pricing?.isActive == true) return
        pricing = scope.launch {
            repeat(3) { attempt ->
                val price = try { withTimeout(8000) { gateway.price() } }
                    catch (_: TimeoutCancellationException) { null }
                    catch (e: CancellationException) { throw e }
                    catch (_: Exception) { null }
                if (price != null) { state.value = state.value.copy(price = price); return@launch }
                if (attempt < 2) delay(500L shl attempt)
            }
            state.value = state.value.copy(price = null)
            if (!state.value.pro && state.value.phase == Phase.Idle && state.value.notice == Notice.None) notice(Notice.Unavailable)
        }
    }
    fun reconcile(manual: Boolean = false) {
        if (manual && state.value.phase != Phase.Idle) return
        if (manual) state.value = state.value.copy(phase = Phase.Restoring, notice = Notice.None)
        scope.launch {
            try {
                withTimeout(12000) {
                    inventoryLock.withLock {
                        val orders = gateway.inventory()
                        val result = applyOrders(orders, authoritative = true)
                        when {
                            manual -> notice(if (result == Notice.Unlocked) Notice.Restored else result)
                            result == Notice.Pending -> notice(result)
                            state.value.notice == Notice.Pending -> notice(if (result == Notice.Unlocked) result else Notice.None)
                            result == Notice.Empty && state.value.notice in listOf(Notice.Unlocked,Notice.Restored) -> notice(Notice.None)
                        }
                    }
                }
            } catch (_: TimeoutCancellationException) { if (manual) notice(Notice.Unavailable) }
            catch (e: CancellationException) { throw e }
            catch (_: Exception) { if (manual) notice(Notice.Unavailable) }
            finally { if (manual) state.value = state.value.copy(phase = Phase.Idle) }
        }
    }
    fun buy() {
        if (state.value.phase != Phase.Idle || state.value.pro || state.value.notice == Notice.Pending) return
        if (state.value.price == null) { refreshPrice(); return }
        state.value = state.value.copy(phase = Phase.Buying, notice = Notice.None)
        timeout = scope.launch {
            delay(120000)
            if (state.value.phase == Phase.Buying) {
                state.value = state.value.copy(phase = Phase.Idle)
                reconcile(true)
            }
        }
        val code = runCatching { gateway.launch() }.getOrDefault(StoreCode.Error)
        if (code != StoreCode.Ok) scope.launch { handle(Checkout(code)) }
    }
    private suspend fun handle(result: Checkout) {
        timeout?.cancel()
        when (result.code) {
            StoreCode.Owned -> {
                state.value = state.value.copy(phase = Phase.Idle)
                reconcile(true)
                return
            }
            StoreCode.Canceled -> notice(Notice.Canceled)
            StoreCode.Error -> notice(Notice.Unavailable)
            StoreCode.Ok -> inventoryLock.withLock { notice(applyOrders(result.orders, false)) }
        }
        state.value = state.value.copy(phase = Phase.Idle)
    }
    private suspend fun applyOrders(orders: List<Order>, authoritative: Boolean): Notice {
        val matching = orders.filter { PRO_ID in it.products && it.token.isNotBlank() }
        val owned = matching.filter { it.purchased }
        if (owned.isNotEmpty() || authoritative) {
            persist(owned.isNotEmpty())
            state.value = state.value.copy(pro = owned.isNotEmpty())
        }
        for (order in owned.filterNot { it.acknowledged }) {
            // Play reconciliation retries unacknowledged tokens after reconnection and resume.
            try { withTimeoutOrNull(5000) { gateway.acknowledge(order.token) } }
            catch (e: CancellationException) { throw e }
            catch (_: Exception) { }
        }
        return when { owned.isNotEmpty() -> Notice.Unlocked; matching.any { it.pending } -> Notice.Pending; else -> Notice.Empty }
    }
}
