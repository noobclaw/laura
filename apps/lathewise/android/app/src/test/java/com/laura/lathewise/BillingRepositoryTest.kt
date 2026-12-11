package com.laura.lathewise

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.*
import org.junit.Assert.*
import org.junit.Test

private class MemoryLicense : Entitlements {
    override var pro=false
    override var pending=false
    override var needsAck=false
}
private class FakeBillingGateway : BillingGateway {
    override var onUpdate: (Update)->Unit={}
    override var onDisconnect: ()->Unit={}
    var connects=0
    var failedConnections=0
    var failedPrices=0
    val products=mutableListOf<String>()
    val launched=mutableListOf<String>()
    val confirmed=mutableListOf<String>()
    var queryDelay=0L
    var queries=0
    var owned=emptyList<Order>()
    var launchResult=ResultCode.OK
    var ackFailures=0
    override suspend fun connect(): Boolean { connects++;return connects>failedConnections }
    override suspend fun price(product: String): String? {
        products+=product
        return if(products.size<=failedPrices) null else "NT$130.00"
    }
    override fun launch(product: String): ResultCode {launched+=product;return launchResult}
    override suspend fun purchases(): Update {queries++;delay(queryDelay);return Update(ResultCode.OK,owned)}
    override suspend fun acknowledge(token: String): Boolean {confirmed+=token;return confirmed.size>ackFailures}
    override fun close() = Unit
}
@OptIn(ExperimentalCoroutinesApi::class)
class BillingRepositoryTest {
    private val play=FakeBillingGateway()
    private val license=MemoryLicense()
    private val paid=Order(listOf(PRO_PRODUCT),"token",Payment.PURCHASED,false)
    private val pending=paid.copy(state=Payment.PENDING)
    private fun TestScope.start(): ProBillingRepository {
        val r=ProBillingRepository(play,license,backgroundScope) { testScheduler.currentTime }
        r.reconnect();runCurrent()
        return r
    }
    @Test fun localOfferAndReconnectBackoff()=runTest {
        play.failedConnections=1;play.failedPrices=1
        val r=start()
        assertNull(r.formattedPrice.value)
        advanceTimeBy(1999);runCurrent();assertEquals(1,play.connects)
        advanceTimeBy(1);runCurrent();assertNull(r.formattedPrice.value)
        advanceTimeBy(5000);runCurrent()
        assertEquals("NT$130.00",r.formattedPrice.value)
        assertEquals(listOf("com.laura.lathewise.pro_unlock",PRO_PRODUCT),play.products)
        play.onDisconnect()
        runCurrent()
        assertEquals(4,play.connects)
    }
    @Test fun purchasedPersistsImmediatelyAndRetriesAcknowledgement()=runTest {
        play.ackFailures=1
        val r=start()
        r.buy();r.buy()
        assertEquals(listOf(PRO_PRODUCT),play.launched);assertTrue(r.isPurchasing.value)
        play.onUpdate(Update(ResultCode.OK,listOf(paid)));runCurrent()
        assertEquals(Notice.UNLOCKED,r.notices.first())
        assertTrue(license.pro);assertTrue(r.isPro.value);assertFalse(r.isPurchasing.value)
        assertEquals(listOf("token"),play.confirmed);assertTrue(license.needsAck)
        advanceTimeBy(2000);runCurrent()
        assertEquals(2,play.confirmed.size);assertFalse(license.needsAck)
    }
    @Test fun userCanceledAndFailureResetButton()=runTest {
        val r=start()
        r.buy();play.onUpdate(Update(ResultCode.CANCELED));runCurrent()
        assertEquals(Notice.CANCELED,r.notices.first());assertFalse(r.isPurchasing.value)
        play.launchResult=ResultCode.ERROR;r.buy();runCurrent()
        assertEquals(Notice.FAILURE,r.notices.first());assertFalse(license.pro);assertFalse(r.isPurchasing.value)
        play.onUpdate(Update(ResultCode.OK,listOf(paid.copy(products=listOf("different")))));runCurrent()
        assertFalse(r.isPro.value);assertTrue(play.confirmed.isEmpty())
    }
    @Test fun pendingOnlyUnlocksAfterForegroundSettlement()=runTest {
        val r=start()
        r.buy();play.onUpdate(Update(ResultCode.OK,listOf(pending)));runCurrent()
        assertEquals(Notice.WAITING,r.notices.first());assertFalse(r.isPurchasing.value)
        assertTrue(r.hasPendingPurchase.value);assertTrue(license.pending);assertFalse(license.pro)
        assertTrue(play.confirmed.isEmpty())
        play.owned=listOf(paid)
        advanceTimeBy(9999);r.resume();runCurrent();assertEquals(1,play.queries)
        advanceTimeBy(1);r.resume();runCurrent()
        assertFalse(r.hasPendingPurchase.value);assertTrue(r.isPro.value);assertEquals(listOf("token"),play.confirmed)
        assertEquals(Notice.RESTORED,r.notices.first())
    }
    @Test fun alreadyOwnedQueriesPlayAndAcknowledges()=runTest {
        val r=start()
        play.owned=listOf(paid);r.buy();play.onUpdate(Update(ResultCode.OWNED));runCurrent()
        assertTrue(license.pro);assertEquals(2,play.queries);assertEquals(listOf("token"),play.confirmed)
        assertEquals(Notice.RESTORED,r.notices.first());assertFalse(r.isPurchasing.value)
    }
    @Test fun reinstallFindsPurchaseAndSkipsDuplicateNotices()=runTest {
        play.owned=listOf(paid)
        val r=start()
        assertTrue(license.pro);assertEquals(listOf("token"),play.confirmed)
        assertEquals(Notice.RESTORED,r.notices.first())
        advanceTimeBy(20000);r.resume();runCurrent();assertEquals(1,play.queries)
        val next=async { r.notices.first() }
        play.onUpdate(Update(ResultCode.OK,listOf(paid.copy(acknowledged=true))));runCurrent()
        assertFalse(next.isCompleted);next.cancel()
    }
    @Test fun manualRestorePaidPendingEmptyAndTimeout()=runTest {
        val r=start()
        r.restore();r.restore();runCurrent()
        assertEquals(2,play.queries);assertEquals(Notice.EMPTY,r.notices.first());assertFalse(r.isRestoring.value)
        play.owned=listOf(pending);r.restore();runCurrent()
        assertEquals(Notice.WAITING,r.notices.first());assertFalse(license.pro);assertTrue(play.confirmed.isEmpty())
        play.queryDelay=20000;r.restore();runCurrent();assertTrue(r.isRestoring.value)
        advanceTimeBy(15000);runCurrent()
        assertEquals(Notice.TIMEOUT,r.notices.first());assertFalse(r.isRestoring.value)
        play.queryDelay=0;play.owned=listOf(paid);r.restore();runCurrent()
        assertTrue(r.isPro.value);assertEquals(Notice.RESTORED,r.notices.first());assertEquals(listOf("token"),play.confirmed)
    }
}
