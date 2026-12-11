package com.laura.rootpass.billing

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.*
import org.junit.Assert.*
import org.junit.Test

private class FakeBillingGateway : BillingGateway {
    override var updates: (Reply) -> Unit = {}
    var localPrice: String? = "9,49 €"
    var flow = Outcome.OK
    var inventory = Reply(Outcome.OK)
    val acknowledgements = mutableListOf<String>()
    var launches = 0
    var queries = 0
    var latency = 0L
    var ackSuccess = true
    override suspend fun price() = localPrice
    override fun launch(): Outcome { launches++; return flow }
    override suspend fun purchases(): Reply { queries++; delay(latency); return inventory }
    override suspend fun acknowledge(token: String): Boolean { acknowledgements += token; return ackSuccess }
}

@OptIn(ExperimentalCoroutinesApi::class)
class BillingRepositoryTest {
    private val gateway = FakeBillingGateway()
    private val cache = object : Entitlement { override var unlocked = false }
    private val paid = Receipt(listOf(PRO_ID), "receipt", true, false, false)
    private val pending = paid.copy(purchased = false, pending = true)
    private fun TestScope.repository() = ProBillingRepository(gateway, cache, this) { testScheduler.currentTime }
    @Test fun localizedPriceAndRetry() = runTest {
        gateway.localPrice = null
        val r = repository()
        r.refreshPrice(); runCurrent()
        assertNull(r.state.value.price)
        gateway.localPrice = "9,49 €"
        advanceUntilIdle()
        assertEquals(gateway.localPrice, r.state.value.price)
    }
    @Test fun purchasePersistsAndAcknowledgesOnlyOnce() = runTest {
        val r = repository()
        r.refreshPrice(); runCurrent()
        r.buy(); r.buy()
        assertTrue(r.state.value.busy); assertEquals(1, gateway.launches)
        gateway.updates(Reply(Outcome.OK, listOf(paid))); runCurrent()
        assertTrue(cache.unlocked && r.state.value.pro); assertFalse(r.state.value.busy)
        gateway.updates(Reply(Outcome.OK, listOf(paid))); runCurrent()
        assertEquals(listOf("receipt"), gateway.acknowledgements)
    }
    @Test fun cancellationLeavesEntitlementUntouched() = runTest {
        val r = repository()
        r.refreshPrice(); runCurrent(); r.buy()
        gateway.updates(Reply(Outcome.CANCELED)); runCurrent()
        assertEquals(Notice.CANCELED, r.state.value.notice); assertFalse(cache.unlocked)
        assertFalse(r.state.value.busy); assertTrue(gateway.acknowledgements.isEmpty())
    }
    @Test fun pendingIsNeverAcknowledgedAndCanCompleteLater() = runTest {
        val r = repository()
        gateway.updates(Reply(Outcome.OK, listOf(pending))); runCurrent()
        assertEquals(Notice.PENDING, r.state.value.notice)
        assertFalse(r.state.value.pro); assertFalse(cache.unlocked); assertTrue(gateway.acknowledgements.isEmpty())
        gateway.updates(Reply(Outcome.OK, listOf(paid))); runCurrent()
        assertTrue(r.state.value.pro); assertEquals(listOf("receipt"), gateway.acknowledgements)
    }
    @Test fun alreadyOwnedReconcilesAutomatically() = runTest {
        gateway.flow = Outcome.OWNED
        gateway.inventory = Reply(Outcome.OK, listOf(paid.copy(acknowledged = true)))
        val r = repository()
        r.refreshPrice(); runCurrent(); r.buy(); runCurrent()
        assertEquals(1, gateway.queries); assertTrue(cache.unlocked)
        assertEquals(Notice.RESTORED, r.state.value.notice); assertTrue(gateway.acknowledgements.isEmpty())
    }
    @Test fun reinstallSilentReconciliationAndManualRestore() = runTest {
        gateway.inventory = Reply(Outcome.OK, listOf(paid))
        val r = repository()
        r.resume(); r.resume(); runCurrent()
        assertEquals(1, gateway.queries); assertTrue(cache.unlocked); assertNull(r.state.value.notice)
        r.restore(); runCurrent()
        assertEquals(Notice.RESTORED, r.state.value.notice)
        r.dismiss()
        val old = repository()
        assertTrue(old.state.value.pro)
        gateway.inventory = Reply(Outcome.ERROR)
        old.resume(); runCurrent()
        assertNull(old.state.value.notice); assertTrue(cache.unlocked)
        gateway.inventory = Reply(Outcome.OK)
        old.restore(); runCurrent()
        assertEquals(Notice.EMPTY, old.state.value.notice); assertFalse(cache.unlocked)
    }
    @Test fun timeoutReleasesManualRestoreAndAcknowledgementCanRetry() = runTest {
        val r = repository()
        gateway.latency = 20000
        r.restore(); runCurrent()
        advanceTimeBy(15000); runCurrent()
        assertEquals(Notice.TIMEOUT, r.state.value.notice); assertFalse(r.state.value.busy)
        gateway.latency = 0
        gateway.ackSuccess = false
        gateway.updates(Reply(Outcome.OK, listOf(paid))); runCurrent()
        gateway.ackSuccess = true
        gateway.inventory = Reply(Outcome.OK, listOf(paid))
        r.resume(); runCurrent()
        assertEquals(listOf("receipt", "receipt"), gateway.acknowledgements)
    }
}
