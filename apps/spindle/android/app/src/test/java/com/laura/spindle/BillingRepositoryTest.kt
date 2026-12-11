package com.laura.spindle

import java.io.IOException
import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test

class BillingRepositoryTest {
    private class Store : BillingGateway {
        var online=true
        var inventory=emptyList<OwnedItem>()
        var catalog: String?="€10,49"
        var failAck=false
        val acknowledged=mutableListOf<String>()
        override suspend fun connect() { if(!online) throw IOException("offline") }
        override suspend fun price()=catalog
        override suspend fun purchases(): List<OwnedItem> { connect(); return inventory }
        override suspend fun acknowledge(token: String) {
            if(failAck) throw IOException("offline")
            acknowledged += token
        }
    }
    private val store=Store()
    private var cache=false
    private fun repository()=ProBillingRepository(store,cache) {cache=it}
    private val paid=OwnedItem(PRO_PRODUCT,"first",true,false,false)

    @Test fun successfulOneTimePurchaseAcknowledgesAndPersists() = runBlocking {
        val repo=repository()
        repo.refresh()
        assertEquals(store.catalog,repo.state.value.price)
        var calls=0
        repeat(2) { repo.buy { calls++; PurchaseResult.OK } }
        assertEquals(1,calls)
        assertEquals(BillingPhase.BUYING,repo.state.value.phase)
        repo.updated(PurchaseResult.OK,listOf(paid))
        assertTrue(cache)
        assertEquals(BillingPhase.OWNED,repo.state.value.phase)
        assertEquals(listOf("first"),store.acknowledged)
    }

    @Test fun pendingOnlyGrantsWhenPaid() = runBlocking {
        val repo=repository()
        repo.refresh()
        repo.updated(PurchaseResult.OK,listOf(paid.copy(paid=false,pending=true)))
        assertEquals(BillingPhase.PENDING,repo.state.value.phase)
        assertFalse(cache)
        assertTrue(store.acknowledged.isEmpty())
        repo.updated(PurchaseResult.OK,listOf(paid))
        assertTrue(cache)
    }

    @Test fun cancellationReleasesCheckoutAndUnrelatedSkuNeverGrants() = runBlocking {
        val repo=repository()
        repo.refresh()
        repo.buy {PurchaseResult.OK}
        repo.updated(PurchaseResult.CANCELLED,emptyList())
        assertEquals(BillingPhase.READY,repo.state.value.phase)
        repo.updated(PurchaseResult.OK,listOf(paid.copy(product="another.product")))
        assertFalse(cache)
        assertTrue(store.acknowledged.isEmpty())
    }

    @Test fun restoreAndAlreadyOwnedReconcileWithPlay() = runBlocking {
        val repo=repository()
        repo.refresh(restore=true)
        assertEquals("no_purchase",repo.state.value.notice)
        store.inventory=listOf(paid.copy(acknowledged=true))
        repo.buy {PurchaseResult.ALREADY_OWNED}
        assertTrue(cache)
        cache=false
        val fresh=repository()
        fresh.refresh(restore=true)
        assertEquals("restored",fresh.state.value.notice)
        assertTrue(cache)
        assertTrue(store.acknowledged.isEmpty())
    }

    @Test fun failedConnectionPreservesCachedOwnershipSuccessfulEmptyQueryRevokes() = runBlocking {
        cache=true
        store.online=false
        val repo=repository()
        repo.refresh(restore=true)
        assertTrue(repo.state.value.pro)
        assertEquals(BillingPhase.UNAVAILABLE,repo.state.value.phase)
        store.online=true
        repo.refresh()
        assertFalse(cache)
        assertEquals(BillingPhase.READY,repo.state.value.phase)
    }

    @Test fun missingProductCheckoutFailureAndAcknowledgeRetryAreRecoverable() = runBlocking {
        val repo=repository()
        store.catalog=null
        repo.refresh()
        assertNull(repo.state.value.price)
        repo.buy { fail("Checkout without price"); PurchaseResult.OK }
        store.catalog="¥1,600"
        repo.refresh()
        repo.buy {PurchaseResult.ERROR}
        assertEquals(BillingPhase.UNAVAILABLE,repo.state.value.phase)
        store.inventory=listOf(paid)
        store.failAck=true
        repo.refresh()
        assertTrue(cache)
        assertTrue(store.acknowledged.isEmpty())
        store.failAck=false
        repo.refresh()
        assertEquals(listOf("first"),store.acknowledged)
        assertEquals(BillingPhase.OWNED,repo.state.value.phase)
    }
}
