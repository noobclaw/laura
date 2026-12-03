// Platform host for the web preview and the native app shells: browser storage, no ads.
// The TapTap mini-game build swaps this file for ./host-taptap.js at bundle time (web/build-taptap.mjs), so
// rewarded-video code never ships in the App Store / Play builds.
export function createPlatform(host = globalThis) {
  return {
    kind: 'web',
    storage: host.localStorage,
    ads: null,
  };
}
