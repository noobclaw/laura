// ================= SVG icons =================
function starPts(n, ro, ri, cx, cy, rot) {
  const p = []; for (let i = 0; i < n * 2; i++) { const a = (rot || -Math.PI / 2) + i * Math.PI / n, r = i % 2 ? ri : ro; p.push((cx + Math.cos(a) * r).toFixed(1) + ',' + (cy + Math.sin(a) * r).toFixed(1)); }
  return p.join(' ');
}
const SV = (b) => `<svg viewBox="0 0 48 48" xmlns="http://www.w3.org/2000/svg"><defs><filter id="g" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="1.6" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs><g filter="url(#g)" stroke="#0b0f22" stroke-width="2" stroke-linejoin="round">${b}</g></svg>`;
const ICON = {
  disc: SV(`<polygon points="${starPts(10, 20, 14, 24, 24)}" fill="#d9e2f2"/><circle cx="24" cy="24" r="6" fill="#ff3b4e"/>`),
  rocket: SV(`<path d="M24 4 L31 16 L31 34 L17 34 L17 16 Z" fill="#f4f6ff"/><rect x="17" y="18" width="14" height="6" fill="#ff3b4e"/><path d="M17 28 L10 38 L17 35 Z M31 28 L38 38 L31 35Z" fill="#3d7bff"/><path d="M19 35 L24 46 L29 35Z" fill="#ffb02e"/>`),
  flamer: SV(`<path d="M24 4 C34 16 38 24 34 34 C31 42 17 42 14 34 C10 24 18 18 20 10 C22 16 24 18 26 18 C26 12 25 8 24 4Z" fill="#ff7a2a"/><path d="M24 22 C30 28 30 36 24 38 C18 36 19 29 24 22Z" fill="#ffe14d"/>`),
  sprinkler: SV(`<circle cx="24" cy="30" r="8" fill="#9aa7c0"/><path d="M24 22 C14 14 8 14 4 18 M24 22 C34 14 40 14 44 18 M24 22 C24 12 24 8 24 4" fill="none" stroke="#5ad8ff" stroke-width="4" stroke-linecap="round"/><circle cx="6" cy="22" r="3" fill="#5ad8ff"/><circle cx="42" cy="22" r="3" fill="#5ad8ff"/>`),
  zapper: SV(`<rect x="12" y="8" width="24" height="32" rx="6" fill="#26304f"/><path d="M27 10 L17 26 L24 26 L20 40 L32 21 L25 21 L29 10Z" fill="#ffe14d"/>`),
  golf: SV(`<circle cx="24" cy="22" r="14" fill="#f4f6ff"/><circle cx="19" cy="18" r="2" fill="#c8cfe0" stroke="none"/><circle cx="26" cy="16" r="2" fill="#c8cfe0" stroke="none"/><circle cx="28" cy="24" r="2" fill="#c8cfe0" stroke="none"/><circle cx="21" cy="26" r="2" fill="#c8cfe0" stroke="none"/><rect x="21" y="36" width="6" height="8" fill="#ffd24a"/>`),
  nail: SV(`<rect x="8" y="16" width="26" height="14" rx="3" fill="#ffb02e"/><rect x="30" y="20" width="14" height="6" fill="#d9e2f2"/><rect x="12" y="28" width="8" height="14" rx="2" fill="#26304f"/>`),
  football: SV(`<ellipse cx="24" cy="24" rx="20" ry="12" transform="rotate(-30 24 24)" fill="#a0522d"/><path d="M17 28 L31 20 M20 22 L22 26 M23 20 L25 24 M26 18 L28 22" stroke="#fff" stroke-width="2.4"/>`),
  meteor: SV(`<path d="M44 4 L20 22" stroke="#c78bff" stroke-width="7" stroke-linecap="round"/><polygon points="${starPts(5, 15, 7, 18, 30)}" fill="#c78bff"/><circle cx="18" cy="30" r="4" fill="#fff"/>`),
  blower: SV(`<path d="M8 30 Q24 6 40 30" fill="none" stroke="#5ad8ff" stroke-width="5" stroke-linecap="round"/><path d="M14 38 Q24 22 34 38" fill="none" stroke="#bff0ff" stroke-width="4" stroke-linecap="round"/><circle cx="24" cy="42" r="3" fill="#fff"/>`),
  // passives / catalysts
  oil: SV(`<path d="M14 14 L30 14 L36 22 L36 42 L12 42 L12 18Z" fill="#26304f"/><rect x="18" y="6" width="8" height="8" fill="#ffd24a"/><path d="M20 26 C24 32 28 32 28 36 C28 40 20 40 20 36 C20 32 24 32 20 26" fill="#ffd24a"/>`),
  decl: SV(`<rect x="10" y="6" width="28" height="36" rx="3" fill="#f1dfb0"/><path d="M15 14 H33 M15 20 H33 M15 26 H28 M15 32 H31" stroke="#8a6a3a" stroke-width="2"/><circle cx="34" cy="38" r="6" fill="#ff3b4e"/>`),
  coal: SV(`<polygon points="10,34 16,18 30,14 40,26 34,40 18,42" fill="#26304f"/><path d="M18 30 L24 22 L30 30" stroke="#ff7a2a" stroke-width="3" fill="none"/>`),
  cooler: SV(`<rect x="8" y="16" width="32" height="24" rx="4" fill="#3d7bff"/><rect x="8" y="12" width="32" height="8" rx="3" fill="#f4f6ff"/><rect x="18" y="26" width="12" height="4" rx="2" fill="#bff0ff"/>`),
  gen: SV(`<rect x="8" y="14" width="32" height="24" rx="4" fill="#ffb02e"/><circle cx="18" cy="26" r="6" fill="#26304f"/><path d="M30 18 L26 26 L31 26 L28 34" stroke="#26304f" stroke-width="3" fill="none"/>`),
  bag: SV(`<rect x="16" y="12" width="16" height="32" rx="6" fill="#2fbf71"/><path d="M18 12 L14 4 M24 12 L24 3 M30 12 L34 4" stroke="#d9e2f2" stroke-width="3"/><circle cx="14" cy="4" r="3" fill="#fff"/><circle cx="34" cy="4" r="3" fill="#fff"/>`),
  toolbox: SV(`<rect x="6" y="18" width="36" height="22" rx="3" fill="#ff3b4e"/><path d="M17 18 V12 H31 V18" fill="none" stroke="#26304f" stroke-width="4"/><rect x="6" y="26" width="36" height="4" fill="#7d0a24"/>`),
  jersey: SV(`<path d="M16 6 L24 10 L32 6 L44 14 L38 22 L34 20 L34 42 L14 42 L14 20 L10 22 L4 14Z" fill="#3d7bff"/><text x="24" y="34" font-family="Bungee,sans-serif" font-size="13" text-anchor="middle" fill="#fff" stroke="none">76</text>`),
  scope: SV(`<rect x="6" y="18" width="30" height="12" rx="4" transform="rotate(-25 21 24)" fill="#c78bff"/><circle cx="36" cy="14" r="7" fill="#26304f"/><path d="M16 30 L10 44 M20 30 L26 44" stroke="#9aa7c0" stroke-width="3"/>`),
  fan: SV(`<circle cx="24" cy="22" r="17" fill="#26304f"/><path d="M24 22 C20 10 28 8 28 14Z M24 22 C36 18 36 26 30 26Z M24 22 C28 34 20 36 20 30Z M24 22 C12 26 12 18 18 18Z" fill="#bff0ff"/><rect x="21" y="38" width="6" height="8" fill="#9aa7c0"/>`),
  burger: SV(`<path d="M8 22 C8 10 40 10 40 22Z" fill="#ffb02e"/><rect x="7" y="24" width="34" height="5" rx="2" fill="#2fbf71"/><rect x="8" y="29" width="32" height="6" rx="2" fill="#7a3b1c"/><path d="M8 36 H40 C40 42 8 42 8 36Z" fill="#ffb02e"/>`),
  coin: SV(`<circle cx="24" cy="24" r="18" fill="#ffd24a"/><polygon points="${starPts(5, 10, 4.5, 24, 25)}" fill="#fff"/>`),
  magnet: SV(`<path d="M10 8 V26 A14 14 0 0 0 38 26 V8 H30 V26 A6 6 0 0 1 18 26 V8Z" fill="#ff3b4e"/><rect x="10" y="6" width="8" height="8" fill="#d9e2f2"/><rect x="30" y="6" width="8" height="8" fill="#d9e2f2"/>`),
  eagle: SV(`<path d="M4 22 Q14 10 24 20 Q34 10 44 22 Q34 20 28 26 L24 34 L20 26 Q14 20 4 22Z" fill="#6a4426"/><circle cx="24" cy="18" r="5" fill="#f7f5ee"/><path d="M27 18 L32 20 L27 21Z" fill="#ffc23a"/>`),
  star: SV(`<polygon points="${starPts(5, 19, 8, 24, 25)}" fill="#ffd24a"/><circle cx="24" cy="25" r="4" fill="#3d7bff"/>`),
  turkey: SV(`<ellipse cx="24" cy="38" rx="20" ry="5" fill="#f4f6ff"/><ellipse cx="23" cy="27" rx="15" ry="10" fill="#c06a2c"/><path d="M34 22 L42 14 M34 30 L43 30" stroke="#9a4e1c" stroke-width="5" stroke-linecap="round"/><circle cx="43" cy="13" r="3" fill="#fff"/><circle cx="44" cy="30" r="3" fill="#fff"/>`),
  gemB: SV(`<polygon points="24,4 38,20 24,44 10,20" fill="#4aa8ff"/><polygon points="24,4 30,20 24,44 18,20" fill="#9fd4ff"/>`),
  gemG: SV(`<polygon points="24,4 38,20 24,44 10,20" fill="#3ddc6a"/><polygon points="24,4 30,20 24,44 18,20" fill="#a6ffbf"/>`),
  gemR: SV(`<polygon points="24,4 38,20 24,44 10,20" fill="#ff4a6a"/><polygon points="24,4 30,20 24,44 18,20" fill="#ffadbb"/>`),
  chest: SV(`<rect x="6" y="18" width="36" height="24" rx="4" fill="#2a4fae"/><path d="M6 22 Q24 4 42 22Z" fill="#3d6fd8"/><rect x="6" y="20" width="36" height="5" fill="#ffd24a"/><rect x="21" y="16" width="6" height="26" fill="#ffd24a"/>`),
  bomb: SV(`<rect x="16" y="14" width="16" height="26" rx="4" fill="#e23a48"/><path d="M16 14 L24 4 L32 14Z" fill="#f4f6ff"/><rect x="16" y="24" width="16" height="5" fill="#3d7bff"/><circle cx="24" cy="4" r="3" fill="#fff3a8"/>`),
  trash: SV(`<path d="M12 14 H36 L33 42 H15Z" fill="#7a8594"/><rect x="9" y="9" width="30" height="6" rx="3" fill="#9aa6b5"/><path d="M19 18 V38 M24 18 V38 M29 18 V38" stroke="#5a6474" stroke-width="2"/>`),
};
