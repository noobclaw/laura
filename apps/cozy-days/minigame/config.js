// Per-build settings. minigame/build.mjs overrides this file from env (MINIGAME_REWARDED_UNIT) so ad unit ids can
// live in CI variables. An empty unit hides every "watch a video" button (the game stays fully playable).
export const MINIGAME_CONFIG = Object.freeze({
  rewardedUnit: '',
  version: 'dev',
  images: 'webp',
});
