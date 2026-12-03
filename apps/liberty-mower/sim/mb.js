'use strict';
// ================= R3D: tiny WebGL2 3D renderer (procedural meshes, sun shadows, point lights, toon-PBR, outlines, bloom) =================
const M4 = {
  id() { const m = new Float32Array(16); m[0] = m[5] = m[10] = m[15] = 1; return m; },
  mul(a, b, o) { o = o || new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) { let s = 0; for (let k = 0; k < 4; k++) s += a[k * 4 + r] * b[c * 4 + k]; o[c * 4 + r] = s; } return o; },
  T(x, y, z) { const m = M4.id(); m[12] = x; m[13] = y; m[14] = z; return m; },
  S(x, y, z) { const m = M4.id(); m[0] = x; m[5] = y === undefined ? x : y; m[10] = z === undefined ? x : z; return m; },
  RX(a) { const m = M4.id(), c = Math.cos(a), s = Math.sin(a); m[5] = c; m[6] = s; m[9] = -s; m[10] = c; return m; },
  RY(a) { const m = M4.id(), c = Math.cos(a), s = Math.sin(a); m[0] = c; m[2] = -s; m[8] = s; m[10] = c; return m; },
  RZ(a) { const m = M4.id(), c = Math.cos(a), s = Math.sin(a); m[0] = c; m[1] = s; m[4] = -s; m[5] = c; return m; },
  persp(fov, asp, n, f) { const m = new Float32Array(16), t = 1 / Math.tan(fov / 2); m[0] = t / asp; m[5] = t; m[10] = (f + n) / (n - f); m[11] = -1; m[14] = 2 * f * n / (n - f); return m; },
  ortho(l, r, b, t, n, f) { const m = M4.id(); m[0] = 2 / (r - l); m[5] = 2 / (t - b); m[10] = -2 / (f - n); m[12] = -(r + l) / (r - l); m[13] = -(t + b) / (t - b); m[14] = -(f + n) / (f - n); return m; },
  look(e, c, u) {
    let zx = e[0] - c[0], zy = e[1] - c[1], zz = e[2] - c[2]; let l = Math.hypot(zx, zy, zz); zx /= l; zy /= l; zz /= l;
    let xx = u[1] * zz - u[2] * zy, xy = u[2] * zx - u[0] * zz, xz = u[0] * zy - u[1] * zx; l = Math.hypot(xx, xy, xz); xx /= l; xy /= l; xz /= l;
    const yx = zy * xz - zz * xy, yy = zz * xx - zx * xz, yz = zx * xy - zy * xx;
    const m = new Float32Array(16);
    m[0] = xx; m[1] = yx; m[2] = zx; m[4] = xy; m[5] = yy; m[6] = zy; m[8] = xz; m[9] = yz; m[10] = zz;
    m[12] = -(xx * e[0] + xy * e[1] + xz * e[2]); m[13] = -(yx * e[0] + yy * e[1] + yz * e[2]); m[14] = -(zx * e[0] + zy * e[1] + zz * e[2]); m[15] = 1; return m;
  },
  inv3T(m) { // inverse-transpose of upper 3x3 -> 9 floats
    const a = m[0], b = m[4], c = m[8], d = m[1], e = m[5], f = m[9], g = m[2], h = m[6], i = m[10];
    const A = e * i - f * h, B = -(d * i - f * g), C = d * h - e * g, D = -(b * i - c * h), E = a * i - c * g, F = -(a * h - b * g), G = b * f - c * e, H = -(a * f - c * d), I = a * e - b * d;
    const det = a * A + b * B + c * C || 1e-9;
    return [A / det, B / det, C / det, D / det, E / det, F / det, G / det, H / det, I / det];
  },
};
// ---------------- mesh builder ----------------
class MB {
  constructor() { this.p = []; this.n = []; this.c = []; this.m = []; this.pt = []; this.pat = 0; this.idx = []; this.T = M4.id(); this.st = []; this.col = [1, 1, 1]; this.em = 0; this.gloss = .25; this.rim = 1; }
  // v2.31：只留下「不是車」的部分（英雄本人），並平移到別的車的座位上
  riderOnly(dx, dy) { const o = new MB(), V = this.vf || [], map = new Map(); for (let i = 0; i < this.idx.length; i += 3) { const a = this.idx[i], b = this.idx[i + 1], c = this.idx[i + 2]; if (V[a] || V[b] || V[c]) continue; for (const v of [a, b, c]) { if (!map.has(v)) { map.set(v, o.p.length / 3); o.p.push(this.p[v * 3] + dx, this.p[v * 3 + 1] + dy, this.p[v * 3 + 2]); o.n.push(this.n[v * 3], this.n[v * 3 + 1], this.n[v * 3 + 2]); o.c.push(this.c[v * 4], this.c[v * 4 + 1], this.c[v * 4 + 2], this.c[v * 4 + 3]); o.m.push(this.m[v * 2], this.m[v * 2 + 1]); o.pt.push(this.pt[v]); } o.idx.push(map.get(v)); } } return o; }
  push() { this.st.push(this.T); return this; }
  pop() { this.T = this.st.pop(); return this; }
  apply(m) { this.T = M4.mul(this.T, m); return this; }
  t(x, y, z) { return this.apply(M4.T(x, y, z)); }
  s(x, y, z) { return this.apply(M4.S(x, y, z)); }
  rx(a) { return this.apply(M4.RX(a)); } ry(a) { return this.apply(M4.RY(a)); } rz(a) { return this.apply(M4.RZ(a)); }
  mat(col, gloss, em, rim, pat) { this.col = typeof col === 'string' ? hex3(col) : col; this.gloss = gloss === undefined ? .25 : gloss; this.em = em || 0; this.rim = rim === undefined ? 1 : rim; this.pat = pat || 0; return this; }
  pattern(p) { this.pat = p; return this; }
  _begin() { this._N = M4.inv3T(this.T); return this.p.length / 3; }
  _v(x, y, z, nx, ny, nz, col) {
    const T = this.T, N = this._N;
    this.p.push(T[0] * x + T[4] * y + T[8] * z + T[12], T[1] * x + T[5] * y + T[9] * z + T[13], T[2] * x + T[6] * y + T[10] * z + T[14]);
    let a = N[0] * nx + N[1] * ny + N[2] * nz, b = N[3] * nx + N[4] * ny + N[5] * nz, c = N[6] * nx + N[7] * ny + N[8] * nz; const l = Math.hypot(a, b, c) || 1;
    this.n.push(a / l, b / l, c / l);
    const cc = col || this.col; this.c.push(cc[0], cc[1], cc[2], this.em); this.m.push(this.gloss, this.rim); this.pt.push(this.pat); (this.vf || (this.vf = [])).push(this.veh ? 1 : 0);
  }
  _grid(base, rows, cols, flip) { for (let r = 0; r < rows - 1; r++) for (let q = 0; q < cols - 1; q++) { const a = base + r * cols + q, b = a + 1, c = a + cols, d = c + 1; if (flip) this.idx.push(a, b, c, b, d, c); else this.idx.push(a, c, b, b, c, d); } }
  // rounded box via Minkowski sum (exact flat faces + rounded edges)
  rbox(hx, hy, hz, r, seg, colFn) {
    seg = seg || 4; r = Math.min(r, hx, hy, hz);
    const lat = [], lon = [];
    for (let i = 0; i <= seg; i++) lat.push([Math.PI / 2 - i / seg * Math.PI / 2, 1]);
    for (let i = 0; i <= seg; i++) lat.push([-i / seg * Math.PI / 2, -1]);
    for (let q = 0; q < 4; q++) for (let i = 0; i <= seg; i++) lon.push([(q + i / seg) * Math.PI / 2, q]);
    const base = this._begin();
    for (const [la, sy] of lat) for (const [lo, q] of lon) {
      const nx = Math.cos(la) * Math.cos(lo), ny = Math.sin(la), nz = Math.cos(la) * Math.sin(lo);
      const sx = (q === 0 || q === 3) ? 1 : -1, sz = (q === 0 || q === 1) ? 1 : -1;
      const x = sx * (hx - r) + nx * r, y = sy * (hy - r) + ny * r, z = sz * (hz - r) + nz * r;
      this._v(x, y, z, nx, ny, nz, colFn && colFn(x, y, z));
    }
    this._grid(base, lat.length, lon.length, true);
    for (const sy of [1, -1]) { // fill flat top/bottom caps
      const b2 = this.p.length / 3, ax = hx - r, az = hz - r, y = sy * hy;
      for (const [x, z] of [[ax, az], [-ax, az], [-ax, -az], [ax, -az]]) this._v(x, y, z, 0, sy, 0, colFn && colFn(x, y, z));
      if (sy > 0) this.idx.push(b2, b2 + 2, b2 + 1, b2, b2 + 3, b2 + 2); else this.idx.push(b2, b2 + 1, b2 + 2, b2, b2 + 2, b2 + 3);
    }
    return this;
  }
  box(hx, hy, hz, colFn) { return this.rbox(hx, hy, hz, Math.min(hx, hy, hz) * .12, 1, colFn); }
  sphere(r, seg, colFn) { return this.rbox(r, r, r, r, seg || 8, colFn); }
  // lathe around Y. prof: [[radius, y], ...]. smooth: average normals across profile points
  lathe(prof, seg, smooth, colFn, a0, a1) {
    seg = seg || 24; a0 = a0 || 0; a1 = a1 === undefined ? Math.PI * 2 : a1;
    const pn = [];
    for (let j = 0; j < prof.length - 1; j++) { const dx = prof[j + 1][0] - prof[j][0], dy = prof[j + 1][1] - prof[j][1], l = Math.hypot(dx, dy) || 1; pn.push([dy / l, -dx / l]); }
    const bands = smooth ? [prof.map((p, j) => { const a = pn[Math.max(0, j - 1)], b = pn[Math.min(pn.length - 1, j)]; const x = a[0] + b[0], y = a[1] + b[1], l = Math.hypot(x, y) || 1; return [p[0], p[1], x / l, y / l]; })]
      : pn.map((n, j) => [[prof[j][0], prof[j][1], n[0], n[1]], [prof[j + 1][0], prof[j + 1][1], n[0], n[1]]]);
    for (const band of bands) {
      const base = this._begin();
      for (const [r, y, nr, ny] of band) for (let i = 0; i <= seg; i++) { const a = a0 + (a1 - a0) * i / seg, c = Math.cos(a), s = Math.sin(a); this._v(r * c, y, r * s, nr * c, ny, nr * s, colFn && colFn(r * c, y, r * s)); }
      this._grid(base, band.length, seg + 1, false);
    }
    return this;
  }
  cyl(r, h, seg, bevel) { const b = bevel || 0; return this.lathe(b ? [[0, 0], [r - b, 0], [r, b], [r, h - b], [r - b, h], [0, h]] : [[0, 0], [r, 0], [r, 0], [r, h], [r, h], [0, h]], seg || 20, false); }
  cone(r, h, seg) { return this.lathe([[0, 0], [r, 0], [r, 0], [0, h]], seg || 20, false); }
  torus(R, r, su, sv) {
    su = su || 24; sv = sv || 12; const base = this._begin();
    for (let i = 0; i <= sv; i++) { const v = i / sv * Math.PI * 2, cv = Math.cos(v), sn = Math.sin(v); for (let j = 0; j <= su; j++) { const u = j / su * Math.PI * 2, cu = Math.cos(u), su_ = Math.sin(u); this._v((R + r * cv) * cu, r * sn, (R + r * cv) * su_, cv * cu, sn, cv * su_); } }
    this._grid(base, sv + 1, su + 1, false); return this;
  }
  // extrude a 2D polygon (x,y) along z, centered, flat shaded
  extrude(poly, depth) {
    const h = depth / 2, n = poly.length;
    for (const [z, nz] of [[h, 1], [-h, -1]]) { const base = this._begin(); for (const [x, y] of poly) this._v(x, y, z, 0, 0, nz); for (let i = 1; i < n - 1; i++) nz > 0 ? this.idx.push(base, base + i, base + i + 1) : this.idx.push(base, base + i + 1, base + i); }
    let area = 0; for (let i = 0; i < n; i++) { const a = poly[i], b = poly[(i + 1) % n]; area += a[0] * b[1] - b[0] * a[1]; }
    const sgn = area > 0 ? 1 : -1;
    for (let i = 0; i < n; i++) { const a = poly[i], b = poly[(i + 1) % n], dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1, nx = dy / l * sgn, ny = -dx / l * sgn; const base = this._begin(); this._v(a[0], a[1], h, nx, ny, 0); this._v(b[0], b[1], h, nx, ny, 0); this._v(a[0], a[1], -h, nx, ny, 0); this._v(b[0], b[1], -h, nx, ny, 0); this.idx.push(base, base + 2, base + 1, base + 1, base + 2, base + 3); }
    return this;
  }
  // tube along a 3D polyline with radii
  tube(pts, radii, seg) {
    seg = seg || 10; const base = this._begin();
    for (let i = 0; i < pts.length; i++) {
      const p = pts[i], q = pts[Math.min(i + 1, pts.length - 1)], o = pts[Math.max(i - 1, 0)];
      let tx = q[0] - o[0], ty = q[1] - o[1], tz = q[2] - o[2]; const tl = Math.hypot(tx, ty, tz) || 1; tx /= tl; ty /= tl; tz /= tl;
      let ax = Math.abs(ty) < .9 ? 0 : 1, ay = Math.abs(ty) < .9 ? 1 : 0, az = 0;
      let ux = ty * az - tz * ay, uy = tz * ax - tx * az, uz = tx * ay - ty * ax; let ul = Math.hypot(ux, uy, uz); ux /= ul; uy /= ul; uz /= ul;
      const vx = ty * uz - tz * uy, vy = tz * ux - tx * uz, vz = tx * uy - ty * ux;
      const r = radii[i];
      for (let j = 0; j <= seg; j++) { const a = j / seg * Math.PI * 2, c = Math.cos(a), s = Math.sin(a), nx = ux * c + vx * s, ny = uy * c + vy * s, nz = uz * c + vz * s; this._v(p[0] + nx * r, p[1] + ny * r, p[2] + nz * r, nx, ny, nz); }
    }
    this._grid(base, pts.length, seg + 1, true);
    return this;
  }
}
function hex3(h) { const n = parseInt(h.slice(1), 16); return [(n >> 16 & 255) / 255, (n >> 8 & 255) / 255, (n & 255) / 255].map(v => Math.pow(v, 2.2)); }
function rgbL(r, g, b) { return [r, g, b].map(v => Math.pow(v, 2.2)); }
