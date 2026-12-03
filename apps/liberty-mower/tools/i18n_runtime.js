// v2.33 多語言：L(原文) 依目前語言回傳譯文；原文是繁體中文。語言存在 localStorage 'spin_lang'
const LANGS = [['zh-Hant', '繁體中文'], ['zh-Hans', '简体中文'], ['en', 'English'], ['ja', '日本語'], ['ko', '한국어'], ['de', 'Deutsch'], ['fr', 'Français'], ['es', 'Español'], ['ar', 'العربية']];
let LANG = (() => { try { const s = localStorage.getItem('spin_lang'); if (s && LANGS.some(l => l[0] === s)) return s; } catch (e) {} const n = ((navigator.languages && navigator.languages[0]) || navigator.language || 'en').toLowerCase(); if (n.startsWith('zh')) return /hant|tw|hk|mo/.test(n) ? 'zh-Hant' : 'zh-Hans'; const b = n.slice(0, 2); return LANGS.some(l => l[0] === b) ? b : 'en'; })();
function __L(s) { if (LANG === 'zh-Hant') return s; const d = I18N[LANG], v = d && d[s]; return v === undefined ? s : v; }
function setLang(l) { if (!LANGS.some(x => x[0] === l)) return false; try { localStorage.setItem('spin_lang', l); } catch (e) {} LANG = l; return true; }
// 靜態 HTML 的文字與 aria-label、title、placeholder：載入時翻一次（換語言時整頁重新載入）
function translateDom(root) { if (LANG === 'zh-Hant') return; const CJK = /[㐀-鿿]/; const w = document.createTreeWalker(root || document.body, NodeFilter.SHOW_TEXT, { acceptNode: n => n.parentNode && /^(SCRIPT|STYLE)$/.test(n.parentNode.nodeName) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT }); const list = []; while (w.nextNode()) list.push(w.currentNode);
  for (const n of list) { const v = n.nodeValue; if (!CJK.test(v)) continue; const t = v.trim(), r = __L(t); if (r !== t) n.nodeValue = v.replace(t, r); }
  for (const el of (root || document.body).querySelectorAll('[aria-label],[title],[placeholder],[data-tip],[alt]')) for (const a of ['aria-label', 'title', 'placeholder', 'data-tip', 'alt']) { const v = el.getAttribute(a); if (v && CJK.test(v)) el.setAttribute(a, __L(v.trim())); }
  document.documentElement.lang = LANG; document.documentElement.style.setProperty('--ult-tag', JSON.stringify(__L('大招'))); }
