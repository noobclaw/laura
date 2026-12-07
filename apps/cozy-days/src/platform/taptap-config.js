// TapTap rewarded-video units (激励位) for the H5 mini-game build.
// TapTap mini-games (H5 included) monetize through Dirichlet / TapADN (ssp.dirichlet.cn): the adUnitId passed to
// tap.createRewardedVideoAd is the Dirichlet 推广位 ID. Media 收纳日子 Cozy Days = 1117938; portrait rewarded
// slot 收纳日子-激励视频-竖屏 = 1081171 (created 2026-12-03 as 测试; switch to 正式 on the Dirichlet console,
// which needs an in-game screenshot + screen recording of the slot, before it serves real ads).
// While both are empty the game shows no video buttons at all.
export const TAPTAP_REWARDED_UNITS = Object.freeze({
  portrait: '1081171',
  landscape: '',
});
