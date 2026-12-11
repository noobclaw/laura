package com.noobclaw.accord

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.*
import org.junit.Assert.*
import org.junit.Test

private class FakeBillingGateway : BillingGateway {
    override var updates: (Purchases) -> Unit = {}
    var order = PlayResult.OK
    var snapshot = Purchases(PlayResult.OK)
    var queryDelay = 0L
    var priceFailures = 0
    var queries = 0
    var offers = 0
    var launches = 0
    val acknowledgments = mutableListOf<String>()
    override suspend fun price(): String? { offers++; return if (offers<=priceFailures) null else "€ 8,49" }
    override suspend fun owned(): Purchases { queries++; delay(queryDelay);return snapshot }
    override suspend fun launch(): PlayResult { launches++;return order }
    override suspend fun acknowledge(token: String): Boolean { acknowledgments.add(token);return true }
    override fun close() {}
}
@OptIn(ExperimentalCoroutinesApi::class)
class BillingRepositoryTest {
    private val fake=FakeBillingGateway()
    private val disk=mutableListOf<Boolean>()
    private val purchased=Receipt(listOf(PRO_PRODUCT),"token",true,false,false)
    private val pending=purchased.copy(purchased=false,pending=true)
    private fun TestScope.repo(cached:Boolean=false)=ProBillingRepository(fake,this,cached,{disk.add(it)},{testScheduler.currentTime})

    @Test fun localPriceRetriesAndRepeatedBuyLaunchesOnce()=runTest {
        fake.priceFailures=2
        val repo=repo()
        repo.loadPrice();repo.loadPrice();advanceUntilIdle()
        assertEquals("€ 8,49",repo.ui.value.price);assertEquals(3,fake.offers)
        repo.buy();repo.buy();runCurrent()
        assertEquals(1,fake.launches);assertTrue(repo.ui.value.buying)
    }

    @Test fun purchasedPersistsBeforeAcknowledgmentAndFiltersProduct()=runTest {
        val repo=repo()
        fake.updates(Purchases(PlayResult.OK,listOf(purchased.copy(products=listOf("other")))));runCurrent()
        assertTrue(disk.isEmpty()); assertTrue(fake.acknowledgments.isEmpty())
        fake.updates(Purchases(PlayResult.OK,listOf(purchased)));advanceUntilIdle()
        assertTrue(repo.ui.value.pro);assertEquals(listOf(true),disk)
        assertEquals(listOf("token"),fake.acknowledgments)
        fake.updates(Purchases(PlayResult.OK,listOf(purchased.copy(acknowledged=true))));runCurrent()
        assertEquals(1,fake.acknowledgments.size)
    }

    @Test fun pendingWaitsWithoutGrantingOrAcknowledging()=runTest {
        val repo=repo()
        fake.updates(Purchases(PlayResult.OK,listOf(pending)));runCurrent()
        assertFalse(repo.ui.value.pro);assertEquals("Awaiting payment",repo.ui.value.message)
        assertTrue(disk.isEmpty());assertTrue(fake.acknowledgments.isEmpty())
    }

    @Test fun canceledPurchaseClearsBusyAndCanRetry()=runTest {
        val repo=repo()
        repo.loadPrice();runCurrent();repo.buy();runCurrent()
        fake.updates(Purchases(PlayResult.CANCELED));runCurrent()
        assertFalse(repo.ui.value.busy);assertFalse(repo.ui.value.pro);assertEquals("Purchase canceled",repo.ui.value.message)
        repo.buy();runCurrent();assertEquals(2,fake.launches)
    }

    @Test fun alreadyOwnedRestoresAndAcknowledges()=runTest {
        fake.order=PlayResult.OWNED;fake.snapshot=Purchases(PlayResult.OK,listOf(purchased))
        val repo=repo()
        repo.loadPrice();runCurrent();repo.buy();advanceUntilIdle()
        assertEquals(1,fake.queries);assertTrue(repo.ui.value.pro)
        assertFalse(repo.ui.value.busy);assertEquals(listOf("token"),fake.acknowledgments)
    }

    @Test fun timeoutAndFailureKeepCacheAndSuccessfulEmptyRestoreRevokes()=runTest {
        val repo=repo(true)
        fake.queryDelay=20_000;repo.restore();repo.restore();advanceTimeBy(15_000);runCurrent()
        assertEquals(1,fake.queries);assertFalse(repo.ui.value.busy);assertTrue(repo.ui.value.pro)
        assertEquals("Restore timed out",repo.ui.value.message)
        fake.queryDelay=0;fake.snapshot=Purchases(PlayResult.ERROR);repo.restore();runCurrent()
        assertTrue(repo.ui.value.pro)
        fake.snapshot=Purchases(PlayResult.OK);repo.restore();runCurrent()
        assertFalse(repo.ui.value.pro);assertEquals(listOf(false),disk)
    }

    @Test fun resumeIsThrottledAndStaleQueryCannotUndoPurchase()=runTest {
        val repo=repo()
        fake.queryDelay=1000;repo.resume();repo.resume();runCurrent()
        fake.updates(Purchases(PlayResult.OK,listOf(purchased)));runCurrent();advanceUntilIdle()
        repo.resume();runCurrent();assertEquals(1,fake.queries);assertTrue(repo.ui.value.pro)
        advanceTimeBy(30_000);repo.resume();advanceUntilIdle();assertEquals(2,fake.queries);assertFalse(repo.ui.value.pro)
    }
}
