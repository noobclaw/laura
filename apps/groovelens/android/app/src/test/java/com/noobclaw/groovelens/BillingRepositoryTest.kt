package com.noobclaw.groovelens

import kotlinx.coroutines.*
import kotlinx.coroutines.test.*
import org.junit.Assert.*
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class BillingRepositoryTest {
    private class Fake : BillingGateway {
        override var update: (Checkout) -> Unit = {}
        var prices = 0
        var failures = 0
        var launches = 0
        var queries = 0
        var code = StoreCode.Ok
        var wait = 0L
        var inventoryError = false
        var purchases = emptyList<Order>()
        val acknowledgements = mutableListOf<String>()
        override suspend fun price(): String? {
            prices++
            return if (prices<=failures) null else "9,49 €"
        }
        override suspend fun inventory(): List<Order> {
            queries++; delay(wait); check(!inventoryError); return purchases
        }
        override suspend fun acknowledge(token: String): Boolean { acknowledgements.add(token); return true }
        override fun launch(): StoreCode { launches++; return code }
    }
    private val bought = Order(listOf(PRO_ID),"one-time-token",true,false,false)
    @Test fun retriesPriceThenAllowsOnlyOneCheckout() = runTest {
        val api = Fake().apply { failures = 2 }
        val repo = ProBillingRepository(api,this,false) {}
        repo.refreshPrice(); repo.refreshPrice(); advanceUntilIdle()
        assertEquals("9,49 €",repo.state.value.price)
        assertEquals(3,api.prices)
        repo.buy(); repo.buy()
        assertEquals(1,api.launches); assertEquals(Phase.Buying,repo.state.value.phase)
        api.update(Checkout(StoreCode.Canceled)); runCurrent()
    }
    @Test fun purchasedUnlocksAndAcknowledgesOnlyTheMatchingProduct() = runTest {
        val api = Fake()
        var persisted = false
        val repo = ProBillingRepository(api,this,false) { persisted = it }
        api.update(Checkout(StoreCode.Ok,listOf(bought,bought.copy(products = listOf("unrelated"),token = "other"))))
        runCurrent()
        assertTrue(repo.state.value.pro); assertTrue(persisted)
        assertEquals(listOf(bought.token),api.acknowledgements)
        api.purchases = listOf(bought.copy(acknowledged = true))
        repo.reconcile(); runCurrent()
        assertEquals(1,api.acknowledgements.size)
    }
    @Test fun pendingOrderNeverUnlocksOrAcknowledgesThenCanComplete() = runTest {
        val api = Fake()
        val repo = ProBillingRepository(api,this,false) {}
        api.update(Checkout(StoreCode.Ok,listOf(bought.copy(purchased = false,pending = true))))
        runCurrent()
        assertFalse(repo.state.value.pro); assertTrue(api.acknowledgements.isEmpty())
        assertEquals(Notice.Pending,repo.state.value.notice)
        api.purchases = listOf(bought); repo.reconcile(); runCurrent()
        assertTrue(repo.state.value.pro); assertEquals(listOf(bought.token),api.acknowledgements)
    }
    @Test fun canceledCheckoutCanBeRetried() = runTest {
        val api = Fake()
        val repo = ProBillingRepository(api,this,false) {}
        repo.refreshPrice(); runCurrent()
        repo.buy(); api.update(Checkout(StoreCode.Canceled)); runCurrent()
        assertEquals(Notice.Canceled,repo.state.value.notice); assertEquals(Phase.Idle,repo.state.value.phase)
        assertFalse(repo.state.value.pro)
        api.code = StoreCode.Error; repo.buy(); runCurrent()
        assertEquals(2,api.launches); assertEquals(Notice.Unavailable,repo.state.value.notice)
    }
    @Test fun alreadyOwnedTriggersAutomaticRestore() = runTest {
        val api = Fake().apply { code = StoreCode.Owned; purchases = listOf(bought) }
        val repo = ProBillingRepository(api,this,false) {}
        repo.refreshPrice(); runCurrent(); repo.buy(); advanceUntilIdle()
        assertEquals(Notice.Restored,repo.state.value.notice)
        assertEquals(1,api.queries); assertTrue(repo.state.value.pro)
    }
    @Test fun resumeAndManualRestoreHandleTimeoutFailureAndRevocation() = runTest {
        val api = Fake().apply { wait = 20000 }
        val repo = ProBillingRepository(api,this,true) {}
        repo.reconcile(true); repo.reconcile(true)
        assertEquals(Phase.Restoring,repo.state.value.phase)
        advanceUntilIdle()
        assertEquals(1,api.queries); assertTrue(repo.state.value.pro)
        assertEquals(Phase.Idle,repo.state.value.phase); assertEquals(Notice.Unavailable,repo.state.value.notice)
        api.wait = 0; api.inventoryError = true
        repo.reconcile(); runCurrent(); assertTrue(repo.state.value.pro)
        api.inventoryError = false
        repo.reconcile(true); runCurrent()
        assertFalse(repo.state.value.pro); assertEquals(Notice.Empty,repo.state.value.notice)
        api.purchases = listOf(bought)
        repo.reconcile(); runCurrent(); assertTrue(repo.state.value.pro)
    }
}
