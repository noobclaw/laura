// TapTap H5 mini-game bridge for the WebGL build (Game/TapHost.cs). The page (WebGLTemplates/SouqTap/index.html)
// defines window.souqTap; without it (plain browser) every call answers "no ads" / empty storage.
mergeInto(LibraryManager.library, {
  SouqTapHasAds: function () {
    try { return (window.souqTap && window.souqTap.hasAds()) ? 1 : 0; } catch (e) { return 0; }
  },
  SouqTapWatch: function (receiver) {
    var name = UTF8ToString(receiver);
    var answer = function (result) { try { SendMessage(name, 'OnTapAd', result); } catch (e) {} };
    try { if (window.souqTap) window.souqTap.watch(answer); else answer('unavailable'); } catch (e) { answer('unavailable'); }
  },
  SouqTapSave: function (key, value) {
    try { if (window.souqTap) window.souqTap.save(UTF8ToString(key), UTF8ToString(value)); } catch (e) {}
  },
  SouqTapLoad: function (key) {
    var text = '';
    try { if (window.souqTap) text = window.souqTap.load(UTF8ToString(key)) || ''; } catch (e) { text = ''; }
    var size = lengthBytesUTF8(text) + 1, buffer = _malloc(size);
    stringToUTF8(text, buffer, size);
    return buffer;
  },
  SouqTapReady: function (version) {
    try { if (window.souqTap) window.souqTap.ready(UTF8ToString(version)); } catch (e) {}
  }
});
