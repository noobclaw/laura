// Text for the mini-game editions: the shared Simplified Chinese table (examples/strings.js) with the lines that
// talk about the browser, the App Store or in-app purchases replaced. Douyin's review asks for Simplified Chinese
// only and no English in the game, so the mini-game has one language and no language setting.
import { translator, meritTitle } from '../examples/strings.js';

export const LOCALE = 'zh-CN';
const base = translator(LOCALE);

const OVERRIDES = {
  local: '进度保存在本机',
  saveError: '这次没有保存成功，进度停在上一次保存的位置。请稍后再试，或重新进入游戏。',
  loadError: '游戏没有载入成功，你的进度还在。请退出后重新进入。',
  shareText: '我在《收纳日子》整理到第 {n} 关了，一起来收拾房间吧！',
  shareTitle: '一起来《收纳日子》收拾房间吧！',
  noCredit: '这个道具用完了。签到、过关和集满相册都会送道具。',
  storageUnavailable: '手机暂时无法保存数据。请检查可用空间后重新进入游戏，原存档会保留。',
  // Douyin sidebar revisit (侧边栏复访).
  sidebarTitle: '侧边栏奖励',
  sidebarInfo: '从抖音首页侧边栏进入《收纳日子》，每天可领 1 点体力和 1 个提示。',
  sidebarSteps: '① 点下方按钮打开侧边栏\n② 在“最近使用”里找到《收纳日子》\n③ 从侧边栏进入游戏即可领取',
  sidebarGo: '去侧边栏',
  sidebarClaim: '领取侧边栏奖励',
  sidebarGot: '侧边栏奖励已到账：体力 × 1 · 提示 × 1',
  sidebarDone: '今天的侧边栏奖励已领取，明天再来',
  loading: '加载中 {n}%',
  // 健康游戏忠告: the standard advisory shown on the start screen of games released in mainland China.
  healthAdvice: '抵制不良游戏，拒绝盗版游戏。注意自我保护，谨防受骗上当。\n适度游戏益脑，沉迷游戏伤身。合理安排时间，享受健康生活。',
  loadingFailed: '资源加载失败，请检查网络后点击重试',
  tapRetry: '点击重试',
  feedbackNote: '有问题或建议，可以在右上角“···”里反馈。',
};

export function t(key, values = {}) {
  const raw = OVERRIDES[key];
  if (raw === undefined) return base(key, values);
  return raw.replace(/\{(\w+)\}/g, (_, name) => String(values[name] ?? ''));
}
export const merit = key => meritTitle(key, LOCALE);
