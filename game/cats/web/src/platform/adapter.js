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
  const storage = {
    getItem(key){try{return root.localStorage.getItem(key);}catch{return null;}},
    setItem(key,value){try{root.localStorage.setItem(key,String(value));return true;}catch{return false;}}
  };
  let identity;
  function getIdentity() {
    if (!identity) {
      let id, nickname;
      try {
        id = storage.getItem('cats.id');
        nickname = storage.getItem('cats.nickname');
      } catch {}
      id ||= Array.from(crypto.getRandomValues(new Uint8Array(12)), n=>n.toString(16).padStart(2,'0')).join('');
      nickname = nickname?.trim().slice(0,20) || 'Paw-' + id.slice(0,5);
      try {
        storage.setItem('cats.id',id);
        storage.setItem('cats.nickname',nickname);
      } catch {}
      identity = {id,nickname};
    }
    return {...identity};
  }
  SG.platform = {
    storage,
    // Represent a synced avatar on the wire without distributing profile URLs.
    displayName(){
      const {nickname,avatar}=getIdentity();
      if(!avatar)return nickname;
      const icons=['🐱','🐶','🐾','🐯','🐼','🦊','🐰','🐹'];
      let hash=0;
      for(const ch of avatar)hash=(hash*31+ch.codePointAt(0))>>>0;
      return icons[hash%icons.length]+' '+nickname;
    },
    setProfile(nickname,avatar=''){
      nickname=String(nickname||'').replace(/[<>&\x00-\x1f]/g,'').trim().slice(0,20);
      if(!nickname)return false;
      identity={...getIdentity(),nickname,avatar:typeof avatar==='string'&&/^https:\/\//i.test(avatar)?avatar:''};
      storage.setItem('cats.nickname',nickname);
      return true;
    },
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
