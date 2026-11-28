var __defProp = Object.defineProperty;
var __getOwnPropSymbols = Object.getOwnPropertySymbols;
var __hasOwnProp = Object.prototype.hasOwnProperty;
var __propIsEnum = Object.prototype.propertyIsEnumerable;
var __defNormalProp = (obj, key, value) => key in obj ? __defProp(obj, key, {
    enumerable: true,
    configurable: true,
    writable: true,
    value
}) : obj[key] = value;
var __spreadValues = (a, b) => {
    for (var prop in b || (b = {}))
        if (__hasOwnProp.call(b, prop)) __defNormalProp(a, prop, b[prop]);
    if (__getOwnPropSymbols)
        for (var prop of __getOwnPropSymbols(b)) {
            if (__propIsEnum.call(b, prop)) __defNormalProp(a, prop, b[prop])
        }
    return a
};
const EPS = 1e-4,
    decodedMasks = new WeakMap,
    maskedPolygons = new WeakMap,
    preparedPolygons = new WeakMap;

function preparePolygonVersion(poly) {
    const coordinates = new Float64Array(poly.length * 2),
        points = poly.slice();
    for (let i = 0; i < poly.length; i++) coordinates[i * 2] = poly[i][0], coordinates[i * 2 + 1] = poly[i][1];
    const version = {
        coordinates,
        points
    };
    return preparedPolygons.set(poly, version), version
}

function preparedVersion(poly) {
    const version = preparedPolygons.get(poly);
    if (!version) return null;
    if (version.points.length !== poly.length) return preparePolygonVersion(poly);
    for (let i = 0; i < poly.length; i++)
        if (version.points[i] !== poly[i] || !Object.is(version.coordinates[i * 2], poly[i][0]) || !Object.is(version.coordinates[i * 2 + 1], poly[i][1])) return preparePolygonVersion(poly);
    return version
}

function decodeMask(mask) {
    let decoded = decodedMasks.get(mask);
    if (decoded) return decoded;
    if (!mask || !Number.isInteger(mask.w) || !Number.isInteger(mask.h) || mask.w <= 0 || mask.h <= 0 || mask.w * mask.h > 1e6 || typeof mask.packed != "string") throw new Error("invalid_alpha_mask");
    let raw;
    try {
        raw = atob(mask.packed)
    } catch {
        throw new Error("invalid_alpha_mask")
    }
    if (raw.length !== Math.ceil(mask.w * mask.h / 8)) throw new Error("invalid_alpha_mask");
    const bits = Uint8Array.from(raw, c => c.charCodeAt(0)),
        cells = [],
        runs = [];
    for (let y = 0; y < mask.h; y++) {
        let start = -1;
        for (let x = 0; x <= mask.w; x++) {
            const i = y * mask.w + x;
            x < mask.w && bits[i >> 3] >> (i & 7) & 1 ? (cells.push(x, y), start < 0 && (start = x)) : start >= 0 && (runs.push(start, x, y), start = -1)
        }
    }
    return decoded = {
        w: mask.w,
        h: mask.h,
        bits,
        cells,
        runs
    }, decodedMasks.set(mask, decoded), decoded
}

function transformShape(shape, t) {
    const poly = transformPoly(shape.poly, t);
    if (!shape.alphaMask) return poly;
    if (![shape.w, shape.h].every(v => Number.isFinite(v) && v > 0) || ![t.x, t.y, t.angle, t.scaleX, t.scaleY].every(Number.isFinite) || t.scaleX === 0 || t.scaleY === 0) throw new Error("invalid_alpha_transform");
    const mask = decodeMask(shape.alphaMask),
        r = t.angle * Math.PI / 180,
        c = Math.cos(r),
        s = Math.sin(r),
        w = shape.w * t.scaleX,
        h = shape.h * t.scaleY,
        points = new Float64Array(mask.cells.length);
    for (let i = 0; i < points.length; i += 2) {
        const x = ((mask.cells[i] + .5) / mask.w - .5) * w,
            y = (.5 - (mask.cells[i + 1] + .5) / mask.h) * h;
        points[i] = x * c - y * s + t.x, points[i + 1] = x * s + y * c + t.y
    }
    return maskedPolygons.set(poly, {
        mask,
        c,
        s,
        w,
        h,
        x: t.x,
        y: t.y,
        points,
        coverage: new WeakMap
    }), poly
}

function prepareCachedShape(shape, t) {
    const poly = transformShape(shape, t);
    return preparePolygonVersion(poly), poly
}

function maskContains(x, y, m) {
    const dx = x - m.x,
        dy = y - m.y,
        px = Math.floor(((dx * m.c + dy * m.s) / m.w + .5) * m.mask.w),
        py = Math.floor((.5 - (-dx * m.s + dy * m.c) / m.h) * m.mask.h);
    if (px < 0 || py < 0 || px >= m.mask.w || py >= m.mask.h) return false;
    const i = py * m.mask.w + px;
    return (m.mask.bits[i >> 3] >> (i & 7) & 1) === 1
}

function maskDistance([x, y], m) {
    const dx = x - m.x,
        dy = y - m.y,
        px = (dx * m.c + dy * m.s) * Math.sign(m.w),
        py = (-dx * m.s + dy * m.c) * Math.sign(m.h),
        w = Math.abs(m.w),
        h = Math.abs(m.h),
        {
            runs
        } = m.mask;
    let best = 1 / 0;
    for (let i = 0; i < runs.length; i += 3) {
        const left = (runs[i] / m.mask.w - .5) * w,
            right = (runs[i + 1] / m.mask.w - .5) * w,
            top = (.5 - runs[i + 2] / m.mask.h) * h,
            bottom = top - h / m.mask.h;
        best = Math.min(best, Math.hypot(Math.max(left - px, 0, px - right), Math.max(bottom - py, 0, py - top)))
    }
    return best
}

function maskOverlap(target, covers) {
    const m = maskedPolygons.get(target),
        count = m.points.length / 2;
    if (!count || !covers.length) return 0;
    const union = new Uint32Array(Math.ceil(count / 32));
    for (const cover of covers) {
        let hit = m.coverage.get(cover);
        if (!hit) {
            hit = new Uint32Array(union.length);
            const other = maskedPolygons.get(cover);
            for (let i = 0; i < count; i++) {
                const x = m.points[i * 2],
                    y = m.points[i * 2 + 1];
                (other ? maskContains(x, y, other) : pointInPolygon([x, y], cover)) && (hit[i >> 5] |= 1 << (i & 31))
            }
            m.coverage.set(cover, hit)
        }
        for (let i = 0; i < union.length; i++) union[i] |= hit[i]
    }
    let covered = 0;
    for (let v of union) v -= v >>> 1 & 1431655765, v = (v & 858993459) + (v >>> 2 & 858993459), covered += (v + (v >>> 4) & 252645135) * 16843009 >>> 24;
    return covered / count
}

function transformPoly(poly, t) {
    const r = t.angle * Math.PI / 180,
        c = Math.cos(r),
        s = Math.sin(r);
    return poly.map(([x, y]) => {
        const sx = x * t.scaleX,
            sy = y * t.scaleY;
        return [sx * c - sy * s + t.x, sx * s + sy * c + t.y]
    })
}

function transformedAabb(w, h, t) {
    const pts = transformPoly([
        [-w / 2, -h / 2],
        [w / 2, -h / 2],
        [w / 2, h / 2],
        [-w / 2, h / 2]
    ], t);
    return bounds(pts)
}

function bounds(pts) {
    const prepared = preparedVersion(pts);
    if (prepared == null ? void 0 : prepared.bounds) return __spreadValues({}, prepared.bounds);
    let minX = 1 / 0,
        minY = 1 / 0,
        maxX = -1 / 0,
        maxY = -1 / 0;
    for (const [x, y] of pts) x < minX && (minX = x), x > maxX && (maxX = x), y < minY && (minY = y), y > maxY && (maxY = y);
    const result = {
        minX,
        minY,
        maxX,
        maxY
    };
    return prepared && (prepared.bounds = __spreadValues({}, result)), result
}

function aabbIntersects(a, b) {
    return !(a.maxX < b.minX || b.maxX < a.minX || a.maxY < b.minY || b.maxY < a.minY)
}
const cross = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]),
    samePoint = (a, b) => Math.abs(a[0] - b[0]) <= 1e-4 && Math.abs(a[1] - b[1]) <= 1e-4;

function signedArea(p) {
    let s = 0;
    for (let i = 0; i < p.length; i++) {
        const a = p[i],
            b = p[(i + 1) % p.length];
        s += a[0] * b[1] - b[0] * a[1]
    }
    return s / 2
}
const area = p => {
    var _a;
    const prepared = preparedVersion(p);
    return prepared ? (_a = prepared.area) != null ? _a : prepared.area = Math.abs(signedArea(p)) : Math.abs(signedArea(p))
};

function onSegment(p, a, b) {
    return Math.abs(cross(a, b, p)) <= 1e-4 && p[0] >= Math.min(a[0], b[0]) - 1e-4 && p[0] <= Math.max(a[0], b[0]) + 1e-4 && p[1] >= Math.min(a[1], b[1]) - 1e-4 && p[1] <= Math.max(a[1], b[1]) + 1e-4
}

function pointInPolygon(p, poly) {
    const mask = maskedPolygons.get(poly);
    if (mask) return maskContains(p[0], p[1], mask);
    let inside = false;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
        const a = poly[j],
            b = poly[i];
        if (onSegment(p, a, b)) return true;
        a[1] > p[1] != b[1] > p[1] && p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0] && (inside = !inside)
    }
    return inside
}

function distToPolygon(p, poly) {
    if (pointInPolygon(p, poly)) return 0;
    const mask = maskedPolygons.get(poly);
    if (mask) return maskDistance(p, mask);
    let best = 1 / 0;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
        const a = poly[j],
            b = poly[i],
            dx = b[0] - a[0],
            dy = b[1] - a[1],
            len2 = dx * dx + dy * dy,
            t = len2 > 0 ? Math.max(0, Math.min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / len2)) : 0;
        best = Math.min(best, Math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy))
    }
    return best
}

function segmentsIntersect(a, b, c, d) {
    const d1 = cross(a, b, c),
        d2 = cross(a, b, d),
        d3 = cross(c, d, a),
        d4 = cross(c, d, b);
    return (d1 > 1e-4 && d2 < -1e-4 || d1 < -1e-4 && d2 > 1e-4) && (d3 > 1e-4 && d4 < -1e-4 || d3 < -1e-4 && d4 > 1e-4) ? true : Math.abs(d1) <= 1e-4 && onSegment(c, a, b) || Math.abs(d2) <= 1e-4 && onSegment(d, a, b) || Math.abs(d3) <= 1e-4 && onSegment(a, c, d) || Math.abs(d4) <= 1e-4 && onSegment(b, c, d)
}

function polygonsTouch(p, q) {
    if (maskedPolygons.has(p) || maskedPolygons.has(q)) return aabbIntersects(bounds(p), bounds(q));
    for (let i = 0; i < p.length; i++) {
        const a = p[i],
            b = p[(i + 1) % p.length];
        for (let j = 0; j < q.length; j++)
            if (segmentsIntersect(a, b, q[j], q[(j + 1) % q.length])) return true
    }
    return pointInPolygon(p[0], q) || pointInPolygon(q[0], p)
}

function normalize(poly) {
    if (poly.length < 3) return [];
    const n = [];
    for (const p of poly)(n.length === 0 || !samePoint(n[n.length - 1], p)) && n.push(p);
    if (n.length >= 2 && samePoint(n[0], n[n.length - 1]) && n.pop(), n.length < 3) return [];
    let changed = true;
    for (; changed && n.length > 3;) {
        changed = false;
        for (let i = 0; i < n.length; i++) {
            const a = n[(i - 1 + n.length) % n.length],
                b = n[i],
                c = n[(i + 1) % n.length];
            if (samePoint(a, b) || samePoint(b, c) || Math.abs(cross(a, b, c)) <= 1e-4 && onSegment(b, a, c)) {
                n.splice(i, 1), changed = true;
                break
            }
        }
    }
    return n.length >= 3 ? n : []
}

function pointInTriangle(p, a, b, c) {
    const d1 = cross(a, b, p),
        d2 = cross(b, c, p),
        d3 = cross(c, a, p),
        neg = d1 < -1e-4 || d2 < -1e-4 || d3 < -1e-4,
        pos = d1 > 1e-4 || d2 > 1e-4 || d3 > 1e-4;
    return !(neg && pos)
}

function triangulate(poly) {
    const p = normalize(poly);
    if (p.length < 3) return [];
    if (p.length === 3) return [p];
    const sa = signedArea(p);
    if (Math.abs(sa) <= 1e-4) return [];
    const ccw = sa > 0,
        idx = p.map((_, i) => i),
        tris = [];
    let guard = 0;
    const limit = p.length * p.length;
    for (; idx.length > 3 && guard < limit;) {
        let cut = false;
        for (let i = 0; i < idx.length; i++) {
            const ia = idx[(i - 1 + idx.length) % idx.length],
                ib = idx[i],
                ic = idx[(i + 1) % idx.length],
                a = p[ia],
                b = p[ib],
                c = p[ic],
                cr = cross(a, b, c);
            if (ccw ? cr <= 1e-4 : cr >= -1e-4) continue;
            let blocked = false;
            for (const k of idx)
                if (k !== ia && k !== ib && k !== ic && pointInTriangle(p[k], a, b, c)) {
                    blocked = true;
                    break
                } if (!blocked) {
                tris.push([a, b, c]), idx.splice(i, 1), cut = true;
                break
            }
        }
        if (!cut) return [];
        guard++
    }
    return idx.length === 3 && tris.push([p[idx[0]], p[idx[1]], p[idx[2]]]), tris
}

function lineIntersection(a, b, c, d) {
    const den = (a[0] - b[0]) * (c[1] - d[1]) - (a[1] - b[1]) * (c[0] - d[0]);
    if (Math.abs(den) <= 1e-4) return [b[0], b[1]];
    const u = a[0] * b[1] - a[1] * b[0],
        v = c[0] * d[1] - c[1] * d[0];
    return [(u * (c[0] - d[0]) - (a[0] - b[0]) * v) / den, (u * (c[1] - d[1]) - (a[1] - b[1]) * v) / den]
}

function clip(subject, clipPoly) {
    if (subject.length < 3 || clipPoly.length < 3) return [];
    const sa = signedArea(clipPoly);
    if (Math.abs(sa) <= 1e-4) return [];
    const ccw = sa > 0,
        inside = (p, a, b) => ccw ? cross(a, b, p) >= -1e-4 : cross(a, b, p) <= 1e-4;
    let out = subject.slice();
    for (let i = 0; i < clipPoly.length; i++) {
        const a = clipPoly[i],
            b = clipPoly[(i + 1) % clipPoly.length],
            input = out;
        if (out = [], input.length === 0) break;
        let prev = input[input.length - 1],
            prevIn = inside(prev, a, b);
        for (const cur of input) {
            const curIn = inside(cur, a, b);
            curIn ? (prevIn || out.push(lineIntersection(prev, cur, a, b)), out.push(cur)) : prevIn && out.push(lineIntersection(prev, cur, a, b)), prev = cur, prevIn = curIn
        }
    }
    return out
}

function trianglesForIntersection(poly) {
    const prepared = preparedVersion(poly);
    if (prepared == null ? void 0 : prepared.intersectionTriangles) return prepared.intersectionTriangles;
    const normalized = normalize(poly),
        result = {
            included: normalized.length >= 3,
            triangles: normalized.length >= 3 ? triangulate(normalized) : []
        };
    return prepared && (prepared.intersectionTriangles = result), result
}

function intersectionCache(polys) {
    var _a, _b;
    if (polys.length < 2 || polys.length > 3) return null;
    const versions = polys.map(preparedVersion);
    if (versions.some(version => version === null)) return null;
    const owner = versions[0];
    (_a = owner.intersections) != null ? _a : owner.intersections = new WeakMap;
    let entry = owner.intersections.get(versions[1]);
    if (entry || (entry = {
            ready: false
        }, owner.intersections.set(versions[1], entry)), polys.length === 2) return entry;
    (_b = entry.third) != null ? _b : entry.third = new WeakMap;
    let triple = entry.third.get(versions[2]);
    return triple || (triple = {
        ready: false
    }, entry.third.set(versions[2], triple)), triple
}

function computeIntersectionArea(polys) {
    const tris = polys.map(trianglesForIntersection).filter(p => p.included).map(p => p.triangles);
    if (tris.length === 0 || tris.some(t => t.length === 0)) return null;
    let pieces = tris[0].map(t => t.slice());
    for (let i = 1; i < tris.length; i++) {
        const next = [];
        for (const piece of pieces)
            for (const tri of tris[i]) {
                const c = clip(piece, tri);
                if (c.length >= 3) {
                    const n = normalize(c);
                    n.length >= 3 && next.push(n)
                }
            }
        if (pieces = next, pieces.length === 0) return 0
    }
    let s = 0;
    for (const p of pieces) s += area(p);
    return s
}

function intersectionArea(polys) {
    if (polys.some(p => maskedPolygons.has(p))) return null;
    const cached = intersectionCache(polys);
    if (cached == null ? void 0 : cached.ready) return cached.value;
    const value = computeIntersectionArea(polys);
    return cached && (cached.value = value, cached.ready = true), value
}

function sampledOverlap(target, covers, grid = 64) {
    if (target.length < 3 || covers.length === 0) return 0;
    const b = bounds(target),
        w = b.maxX - b.minX,
        h = b.maxY - b.minY;
    if (area(target) <= 1e-4 || w <= 1e-4 || h <= 1e-4) return 0;
    const n = Math.max(8, Math.floor(grid));
    let total = 0,
        hit = 0;
    for (let i = 0; i < n; i++)
        for (let j = 0; j < n; j++) {
            const p = [b.minX + (i + .5) * w / n, b.minY + (j + .5) * h / n];
            pointInPolygon(p, target) && (total++, covers.some(c => pointInPolygon(p, c)) && hit++)
        }
    return total <= 0 ? 0 : hit / total
}

function overlapRatio(p, q) {
    if (maskedPolygons.has(p)) return maskOverlap(p, [q]);
    if (maskedPolygons.has(q)) return sampledOverlap(p, [q]);
    const a = area(p);
    if (a <= 1e-4) return 0;
    const s = intersectionArea([p, q]);
    return s !== null ? Math.max(0, Math.min(1, s / a)) : sampledOverlap(p, [q])
}

function unionOverlapRatio(target, covers, exactLimit = 2) {
    if (covers.length === 0) return 0;
    if (maskedPolygons.has(target)) return maskOverlap(target, covers);
    if (covers.some(p => maskedPolygons.has(p))) return sampledOverlap(target, covers);
    const a = area(target);
    if (a <= 1e-4) return 0;
    if (covers.length <= exactLimit) {
        let s = 0,
            ok = true;
        for (let mask = 1; mask < 1 << covers.length && ok; mask++) {
            const set = [target];
            let bits = 0;
            for (let k = 0; k < covers.length; k++) mask & 1 << k && (set.push(covers[k]), bits++);
            const v = intersectionArea(set);
            v === null ? ok = false : s += (bits % 2 ? 1 : -1) * v
        }
        if (ok) return Math.max(0, Math.min(1, Math.max(0, s) / a))
    }
    return sampledOverlap(target, covers)
}
export {
    EPS,
    aabbIntersects,
    area,
    bounds,
    distToPolygon,
    intersectionArea,
    overlapRatio,
    pointInPolygon,
    polygonsTouch,
    prepareCachedShape,
    sampledOverlap,
    signedArea,
    transformPoly,
    transformShape,
    transformedAabb,
    triangulate,
    unionOverlapRatio
};