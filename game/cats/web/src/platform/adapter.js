// Shared protocol constants. Node loads this same dependency in the desktop bundle.
(function (root) {
  'use strict';
  const PROTO_VERSION = 2;
  const regions = ['all','asia-east','asia-se','eu','us-west','us-east'];
  if (typeof module !== 'undefined' && typeof window === 'undefined') {
    module.exports = {PROTO_VERSION, regions};
    return;
  }
  const SG = root.SG ||= {};
  let identity;
  function getIdentity() {
    if (!identity) {
      let id, nickname;
      try {
        id = localStorage.getItem('cats.id');
        nickname = localStorage.getItem('cats.nickname');
      } catch {}
      id ||= Array.from(crypto.getRandomValues(new Uint8Array(12)), n=>n.toString(16).padStart(2,'0')).join('');
      nickname = nickname?.trim().slice(0,20) || 'Paw-' + id.slice(0,5);
      try {
        localStorage.setItem('cats.id',id);
        localStorage.setItem('cats.nickname',nickname);
      } catch {}
      identity = {id,nickname};
    }
    return {...identity};
  }
  SG.platform = {
    name: root.CATS_DESKTOP ? 'electron' : 'web', PROTO_VERSION, getIdentity,
    // Optional per-region overrides, e.g. SG.regionServers.eu = 'wss://…/ws'.
    getMapCdnBase(){return SG.mapCdnBase||'';},
    getRegions() {
      const fallback = SG.net?.address() || root.CATS_DESKTOP?.defaultServerUrl || 'wss://256btc.com/ws';
      return regions.map(id=>({id,url:SG.regionServers?.[id] || fallback}));
    },
    ads: {
      supported:false,
      async showRewarded(placement) { return false; },
      async showInterstitial(placement) { return false; }
    }
  };
})(globalThis);
