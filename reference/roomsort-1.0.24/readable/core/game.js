var __defProp = Object.defineProperty;
var __defProps = Object.defineProperties;
var __getOwnPropDescs = Object.getOwnPropertyDescriptors;
var __getOwnPropSymbols = Object.getOwnPropertySymbols;
var __hasOwnProp = Object.prototype.hasOwnProperty;
var __propIsEnum = Object.prototype.propertyIsEnumerable;
var __typeError = msg => {
    throw TypeError(msg)
};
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
var __spreadProps = (a, b) => __defProps(a, __getOwnPropDescs(b));
var __objRest = (source, exclude) => {
    var target = {};
    for (var prop in source)
        if (__hasOwnProp.call(source, prop) && exclude.indexOf(prop) < 0) target[prop] = source[prop];
    if (source != null && __getOwnPropSymbols)
        for (var prop of __getOwnPropSymbols(source)) {
            if (exclude.indexOf(prop) < 0 && __propIsEnum.call(source, prop)) target[prop] = source[prop]
        }
    return target
};
var __accessCheck = (obj, member, msg) => member.has(obj) || __typeError("Cannot " + msg);
var __privateGet = (obj, member, getter) => (__accessCheck(obj, member, "read from private field"), getter ? getter.call(obj) : member.get(obj));
var __privateAdd = (obj, member, value) => member.has(obj) ? __typeError("Cannot add the same private member more than once") : member instanceof WeakSet ? member.add(obj) : member.set(obj, value);
var __privateSet = (obj, member, value, setter) => (__accessCheck(obj, member, "write to private field"), setter ? setter.call(obj, value) : member.set(obj, value), value);
var __privateMethod = (obj, member, method) => (__accessCheck(obj, member, "access private method"), method);
var _categoryMatch, _eagleTracked, _bufferFailure, _bufferFailureTracked, _Game_instances, emit_fn, topFree_fn, nearestFree_fn, dropEagle_fn, pruneEagle_fn, returnToRoom_fn, forgetUndo_fn, coverCandidates_fn, _allItems, _signature, _reachableHints, _combinedBufferPicks, controlHint_fn, reachableHint_fn, clearHint_fn, orderFor_fn, assign_fn, complete_fn, pullFromBuffer_fn, hasDirectMove_fn, checkBuffer_fn, win_fn, fail_fn;
import * as G from "./geometry.js";
import * as R from "./rules.js";
import {
    categoryType,
    validCategoryMatch
} from "./category-match.js";
import {
    bufferFailureRule,
    validBufferFailure
} from "./buffer-failure.js";
const levelStamp = level => {
    let h = 2166136261;
    const text = JSON.stringify([level.order, level.content]);
    for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 16777619);
    return h >>> 0
};
const _Game = class _Game {
    constructor(level, shapes, {
        hintStrategy = "control",
        autoHintEnabled = true,
        combinedBufferPicks = false,
        orderCapacity = R.ORDER_SLOTS,
        bufferFailure = "control",
        categoryMatch
    } = {}) {
        __privateAdd(this, _Game_instances);
        __privateAdd(this, _categoryMatch);
        __privateAdd(this, _eagleTracked, false);
        __privateAdd(this, _bufferFailure);
        __privateAdd(this, _bufferFailureTracked, false);
        __privateAdd(this, _allItems, null);
        __privateAdd(this, _signature, null);
        __privateAdd(this, _reachableHints);
        __privateAdd(this, _combinedBufferPicks);
        if (categoryMatch !== void 0 && !validCategoryMatch(categoryMatch)) throw Object.assign(new Error("unsupported_category_match"), {
            code: "unsupported_category_match"
        });
        if (__privateSet(this, _categoryMatch, categoryMatch === void 0 ? void 0 : JSON.parse(JSON.stringify(categoryMatch))), ![3, 4].includes(orderCapacity)) throw new Error("invalid_order_capacity");
        if (this.orderCapacity = orderCapacity, !validBufferFailure(bufferFailure)) throw new Error("invalid_buffer_failure");
        __privateSet(this, _bufferFailure, bufferFailure), __privateSet(this, _bufferFailureTracked, bufferFailure !== "control");
        const bufferRule = bufferFailureRule(bufferFailure);
        __privateSet(this, _reachableHints, hintStrategy === "treatment"), __privateSet(this, _combinedBufferPicks, combinedBufferPicks), __privateSet(this, _signature, levelStamp(level)), this.state = "playing", this.elapsed = 0, this.events = [], this.items = level.content.map((c, uid) => {
            const s = shapes[c.id];
            if (!s) throw new Error(`缺款式形状 ${c.id}`);
            return {
                uid,
                id: c.id,
                type: categoryType(R.sortTypeOf(c), __privateGet(this, _categoryMatch)),
                x: c.x,
                y: c.y,
                scaleX: c.scaleX,
                scaleY: c.scaleY,
                angle: c.angle,
                poly: G.prepareCachedShape(s, c),
                aabb: G.transformedAabb(s.w, s.h, c)
            }
        }), __privateSet(this, _allItems, this.items.slice()), this.queue = level.order.map((o, i) => ({
            type: categoryType(o.type, __privateGet(this, _categoryMatch)),
            total: o.count,
            index: i + 1
        })), this.erasePrepaid = {}, this.next = 0, this.orders = Array.from({
            length: this.orderCapacity
        }, (_, i) => ({
            open: i < R.ORDER_OPEN,
            type: -1,
            total: 0,
            count: 0,
            index: 0
        }));
        for (const slot of this.orders) slot.open && this.next < this.queue.length && __privateMethod(this, _Game_instances, assign_fn).call(this, slot, false);
        this.buffer = Array.from({
            length: bufferRule.totalSlots
        }, (_, i) => ({
            open: i < bufferRule.baseSlots,
            item: null
        })), this.warned = false, this.autoHintEnabled = autoHintEnabled, this.hintsLeft = R.HINT_TIMES, this.hintPaused = false, this.hintIdle = 0, this.hintUid = null, this.bufferArrivalKnown = true, this.bufferArrival = [], this.undoStack = [], this.eagleRemaining = 0, this.eagleUids = []
    }
    snapshot() {
        return __spreadProps(__spreadValues(__spreadValues(__spreadValues(__spreadProps(__spreadValues(__spreadValues(__spreadValues(__spreadProps(__spreadValues({
            version: 2
        }, this.orderCapacity === 4 ? {
            orderCapacity: 4
        } : {}), {
            signature: __privateGet(this, _signature),
            state: this.state,
            elapsed: this.elapsed
        }), __privateGet(this, _categoryMatch) === void 0 ? {} : {
            categoryMatch: JSON.parse(JSON.stringify(__privateGet(this, _categoryMatch)))
        }), __privateGet(this, _bufferFailureTracked) ? {
            bufferFailure: __privateGet(this, _bufferFailure)
        } : {}), this.eraseTracked ? {
            erasePrepaid: __spreadValues({}, this.erasePrepaid)
        } : {}), {
            remaining: this.items.map(it => it.uid),
            next: this.next,
            orders: this.orders.map(o => __spreadValues({}, o)),
            buffer: this.buffer.map(s => {
                var _a, _b;
                return {
                    open: s.open,
                    uid: (_b = (_a = s.item) == null ? void 0 : _a.uid) != null ? _b : null
                }
            }),
            warned: this.warned,
            hintsLeft: this.hintsLeft,
            hintIdle: this.hintIdle,
            hintUid: this.hintUid
        }), this.bufferArrivalKnown ? {
            bufferArrival: this.bufferArrival.filter(uid => this.buffer.some(s => {
                var _a;
                return ((_a = s.item) == null ? void 0 : _a.uid) === uid
            }))
        } : {}), __privateGet(this, _eagleTracked) || this.eagleRemaining > 0 ? {
            eagleRemaining: this.eagleRemaining
        } : {}), this.eagleHints !== void 0 ? {
            eagleHints: this.eagleHints
        } : {}), {
            undoStack: [...this.undoStack],
            eagleUids: [...this.eagleUids]
        })
    }
    static restore(level, shapes, saved, options) {
        var _a, _b, _c, _d, _e, _f, _g, _h;
        if ((options == null ? void 0 : options.categoryMatch) !== void 0 && !validCategoryMatch(options.categoryMatch)) throw Object.assign(new Error("unsupported_category_match"), {
            code: "unsupported_category_match"
        });
        const hasCategoryMatch = saved != null && Object.hasOwn(saved, "categoryMatch");
        if (hasCategoryMatch && !validCategoryMatch(saved.categoryMatch)) throw Object.assign(new Error("unsupported_category_match"), {
            code: "unsupported_category_match"
        });
        if (!hasCategoryMatch && (options == null ? void 0 : options.categoryMatch) !== void 0) {
            const original = _Game.restore(level, shapes, saved, __spreadProps(__spreadValues({}, options), {
                    categoryMatch: void 0
                })),
                match = __spreadProps(__spreadValues({}, options.categoryMatch), {
                    legacy: JSON.parse(JSON.stringify(saved))
                }),
                checkpoint = __spreadProps(__spreadValues(__spreadValues({}, saved), original.snapshot()), {
                    categoryMatch: match,
                    orders: original.orders.map(order => __spreadProps(__spreadValues({}, order), {
                        type: categoryType(order.type, match)
                    }))
                });
            return _Game.restore(level, shapes, checkpoint, options)
        }
        const hasBufferRule = saved != null && Object.hasOwn(saved, "bufferFailure");
        if (hasBufferRule && !validBufferFailure(saved.bufferFailure)) throw Object.assign(new Error("invalid_game_checkpoint:buffer_failure"), {
            code: "unsupported_buffer_failure"
        });
        const bufferFailure = hasBufferRule ? saved.bufferFailure : "control",
            bufferRule = bufferFailureRule(bufferFailure),
            orderCapacity = saved && Object.hasOwn(saved, "orderCapacity") ? saved.orderCapacity : 3,
            g = new _Game(level, shapes, __spreadProps(__spreadValues({}, options), {
                categoryMatch: hasCategoryMatch ? saved.categoryMatch : void 0,
                orderCapacity,
                bufferFailure
            })),
            validUid = uid => Number.isInteger(uid) && uid >= 0 && uid < __privateGet(g, _allItems).length,
            check = (ok, what) => {
                if (!ok) throw new Error(`invalid_game_checkpoint:${what}`)
            };
        check(((saved == null ? void 0 : saved.version) === 1 || (saved == null ? void 0 : saved.version) === 2) && saved.signature === __privateGet(g, _signature), "version"), check(["playing", "fail", "win"].includes(saved.state) && Number.isFinite(saved.elapsed) && saved.elapsed >= 0, "state"), check(Array.isArray(saved.remaining) && saved.remaining.every((uid, i) => validUid(uid) && (i === 0 || uid > saved.remaining[i - 1])), "remaining"), check(Number.isInteger(saved.next) && saved.next >= 0 && saved.next <= g.queue.length, "next"), check(Array.isArray(saved.orders) && saved.orders.length === g.orderCapacity, "orders");
        const activeOrders = new Set;
        for (const [i, o] of saved.orders.entries())
            if (check(o && typeof o.open == "boolean" && (i >= R.ORDER_OPEN || o.open) && (!o.open || i === 0 || saved.orders[i - 1].open), "order_slot"), check(Number.isInteger(o.count) && o.count >= 0 && Number.isInteger(o.total) && o.count <= o.total, "order_count"), o.type === -1) check(o.total === 0 && o.count === 0 && o.index === 0, "order_empty");
            else {
                const q = g.queue[o.index - 1];
                check(o.open && q && q.type === o.type && q.total === o.total && o.count < o.total && o.index <= saved.next && !activeOrders.has(o.index), "order_active"), activeOrders.add(o.index)
            } check(Array.isArray(saved.buffer) && saved.buffer.length === bufferRule.totalSlots, "buffer");
        const occupied = new Set(saved.remaining);
        for (const [i, s] of saved.buffer.entries()) check(s && typeof s.open == "boolean" && (i >= bufferRule.baseSlots || s.open), "buffer_slot"), check(s.uid === null || s.open && validUid(s.uid) && !occupied.has(s.uid), "buffer_item"), s.uid !== null && occupied.add(s.uid);
        const prepaid = (_a = saved.erasePrepaid) != null ? _a : {};
        check(prepaid && typeof prepaid == "object" && !Array.isArray(prepaid), "erase_prepaid");
        for (const [index, n] of Object.entries(prepaid)) {
            const q = g.queue[Number(index) - 1];
            check(String(Number(index)) === index && q && q.index > saved.next && Number.isSafeInteger(n) && n > 0 && n <= q.total, "erase_prepaid")
        }
        const initial = new Map,
            left = new Map,
            consumed = new Map,
            add = (m, type, n = 1) => {
                var _a2;
                return m.set(type, ((_a2 = m.get(type)) != null ? _a2 : 0) + n)
            };
        for (const it of __privateGet(g, _allItems)) add(initial, it.type);
        for (const uid of occupied) add(left, __privateGet(g, _allItems)[uid].type);
        for (const q of g.queue.slice(0, saved.next)) {
            const active = saved.orders.find(o => o.index === q.index);
            add(consumed, q.type, active ? active.count : q.total)
        }
        for (const [index, n] of Object.entries(prepaid)) add(consumed, g.queue[Number(index) - 1].type, n);
        for (const type of new Set([...initial.keys(), ...consumed.keys()])) check(((_b = initial.get(type)) != null ? _b : 0) === ((_c = left.get(type)) != null ? _c : 0) + ((_d = consumed.get(type)) != null ? _d : 0), "type_count");
        const finished = saved.next === g.queue.length && saved.orders.every(o => o.type === -1);
        check(saved.state === "win" === finished, "win"), check(typeof saved.warned == "boolean" && Number.isInteger(saved.hintsLeft) && saved.hintsLeft >= 0 && saved.hintsLeft <= R.HINT_TIMES, "warned_hints"), check(Number.isFinite(saved.hintIdle) && saved.hintIdle >= 0 && (saved.hintUid === null || saved.remaining.includes(saved.hintUid)), "hint");
        const inBuffer = new Set(saved.buffer.filter(s => s.uid !== null).map(s => s.uid)),
            undoStack = saved.version === 2 ? saved.undoStack : [],
            eagleUids = saved.version === 2 ? saved.eagleUids : [];
        check(Array.isArray(undoStack) && new Set(undoStack).size === undoStack.length && undoStack.every(uid => inBuffer.has(uid)), "undo"), check(Array.isArray(eagleUids) && eagleUids.length <= R.EAGLE_MAX && new Set(eagleUids).size === eagleUids.length && eagleUids.every(uid => saved.remaining.includes(uid)), "eagle");
        const eagleRemaining = Object.hasOwn(saved, "eagleRemaining") ? saved.eagleRemaining : eagleUids.length;
        check(Number.isSafeInteger(eagleRemaining) && eagleRemaining >= 0 && (saved.eagleHints !== void 0 || eagleRemaining >= eagleUids.length) && eagleRemaining <= R.EAGLE_MAX, "eagle_remaining");
        const bufferArrival = (_e = saved.bufferArrival) != null ? _e : [...inBuffer];
        return check(Array.isArray(bufferArrival) && new Set(bufferArrival).size === bufferArrival.length && bufferArrival.length === inBuffer.size && bufferArrival.every(uid => inBuffer.has(uid)), "buffer_arrival"), Object.assign(g, {
            eraseTracked: Object.hasOwn(saved, "erasePrepaid"),
            erasePrepaid: __spreadValues({}, prepaid),
            bufferArrivalKnown: Array.isArray(saved.bufferArrival),
            bufferArrival: [...bufferArrival],
            state: saved.state,
            elapsed: saved.elapsed,
            next: saved.next,
            warned: saved.warned,
            hintsLeft: saved.hintsLeft,
            hintIdle: saved.hintIdle,
            hintUid: saved.hintUid,
            eagleRemaining,
            undoStack: [...undoStack],
            eagleUids: [...eagleUids],
            items: saved.remaining.map(uid => __privateGet(g, _allItems)[uid]),
            orders: saved.orders.map(o => __spreadValues({}, o)),
            buffer: saved.buffer.map(s => ({
                open: s.open,
                item: s.uid === null ? null : {
                    uid: s.uid,
                    id: __privateGet(g, _allItems)[s.uid].id,
                    type: __privateGet(g, _allItems)[s.uid].type
                }
            }))
        }), __privateGet(g, _reachableHints) && g.hintUid !== null && (g.hintUid = (_h = (_g = __privateMethod(_f = g, _Game_instances, reachableHint_fn).call(_f)) == null ? void 0 : _g.uid) != null ? _h : null), __privateSet(g, _eagleTracked, Object.hasOwn(saved, "eagleRemaining") || eagleRemaining > 0), saved.eagleHints !== void 0 ? (check(Number.isSafeInteger(saved.eagleHints) && saved.eagleHints >= 0 && saved.eagleHints <= 5 && eagleUids.length <= 1, "eagle_hints"), g.eagleHints = saved.eagleHints) : ((saved.eagleRemaining !== void 0 || eagleRemaining > 0) && (g.eagleHints = eagleRemaining), g.eagleUids = []), g.eagleRemaining = 0, __privateSet(g, _eagleTracked, false), __privateSet(g, _bufferFailureTracked, hasBufferRule), g.events = [], g
    }
    get signature() {
        return __privateGet(this, _signature)
    }
    get categoryMatch() {
        if (!__privateGet(this, _categoryMatch)) return;
        const _a = __privateGet(this, _categoryMatch),
            {
                legacy
            } = _a,
            rules = __objRest(_a, ["legacy"]);
        return JSON.parse(JSON.stringify(rules))
    }
    get bufferFailure() {
        return __privateGet(this, _bufferFailure)
    }
    drain() {
        const e = this.events;
        return this.events = [], e
    }
    tapAt(x, y, slop = 0, blankPolicy = "control") {
        const uid = this.pickAt(x, y, slop, this.isCovered, blankPolicy);
        return this.noteTap(x, y, uid), uid != null && this.tapItem(uid), uid
    }
    noteTap(x, y, uid) {
        var _a, _b;
        this.observer && this.state === "playing" && this.observer({
            t: "tap",
            x,
            y,
            uid,
            type: uid == null ? null : (_b = (_a = __privateGet(this, _allItems)[uid]) == null ? void 0 : _a.type) != null ? _b : null
        })
    }
    tapAtWithAssist(x, y, slop, assist, onDifference) {
        const items = this.items,
            itemCount = items.length,
            nextOrder = this.next,
            sameRoom = () => this.items === items && items.length === itemCount,
            memo = new Map,
            covered = i => {
                if (!sameRoom()) return this.isCovered(i);
                const cached = memo.get(i);
                if (cached !== void 0) return cached;
                const result = this.isCovered(i);
                return memo.set(i, result), result
            },
            assisted = this.pickAt(x, y, slop, covered),
            exact = this.pickAt(x, y);
        if (assisted !== exact && (onDifference(), !sameRoom() || this.next !== nextOrder || this.state !== "playing")) return this.tapAt(x, y, assist ? slop : 0);
        const uid = assist ? assisted : exact;
        return this.noteTap(x, y, uid), uid != null && this.tapItem(uid, covered), uid
    }
    tapAtWithBlankAssist(x, y, slop, policy, onDifference) {
        if (this.state !== "playing") return null;
        if (this.pickAt(x, y) !== null || !(slop > 0)) return this.tapAt(x, y, slop);
        const items = this.items,
            count = items.length,
            orders = JSON.stringify(this.orders),
            sameRoom = () => this.items === items && this.items.length === count,
            memo = new Map,
            covered = i => sameRoom() ? (memo.has(i) || memo.set(i, this.isCovered(i)), memo.get(i)) : this.isCovered(i),
            nearest = this.pickAt(x, y, slop, covered),
            preferred = this.pickAt(x, y, slop, covered, "prefer_order");
        if (nearest !== preferred && onDifference(), this.items !== items || this.items.length !== count || JSON.stringify(this.orders) !== orders || this.state !== "playing") return this.tapAt(x, y, slop, policy);
        const uid = policy === "prefer_order" ? preferred : nearest;
        return this.noteTap(x, y, uid), uid != null && this.tapItem(uid, covered), uid
    }
    pickAt(x, y, slop = 0, covered = this.isCovered, blankPolicy = "control") {
        if (this.state !== "playing") return null;
        const p = [x, y];
        let idx = -1;
        for (let i = this.items.length - 1; i >= 0; i--)
            if (G.pointInPolygon(p, this.items[i].poly)) {
                idx = i;
                break
            } if (slop > 0 && idx < 0 && blankPolicy === "prefer_order") {
            const order = __privateMethod(this, _Game_instances, nearestFree_fn).call(this, p, slop, covered, true);
            if (order >= 0) return this.items[order].uid
        }
        if (slop > 0 && idx >= 0 && __privateMethod(this, _Game_instances, orderFor_fn).call(this, this.items[idx].type) >= 0 && covered.call(this, idx)) {
            const top = __privateMethod(this, _Game_instances, topFree_fn).call(this, p, slop, covered);
            top >= 0 && __privateMethod(this, _Game_instances, orderFor_fn).call(this, this.items[top].type) >= 0 && (idx = top)
        } else if (slop > 0 && (idx < 0 || covered.call(this, idx))) {
            const near = __privateMethod(this, _Game_instances, nearestFree_fn).call(this, p, slop, covered);
            near >= 0 && (idx = near)
        }
        return idx < 0 ? null : this.items[idx].uid
    }
    tapItem(uid, covered) {
        if (this.state !== "playing") return;
        let idx = this.items.findIndex(it2 => it2.uid === uid);
        if (idx < 0) return;
        const it = this.items[idx];
        if (__privateMethod(this, _Game_instances, clearHint_fn).call(this), covered && (this.state !== "playing" || (this.items[idx] !== it && (idx = this.items.indexOf(it)), idx < 0))) return;
        if (covered ? covered(idx) : this.isCovered(idx)) {
            __privateMethod(this, _Game_instances, emit_fn).call(this, {
                t: "blocked",
                uid
            });
            return
        }
        const slot = __privateMethod(this, _Game_instances, orderFor_fn).call(this, it.type);
        if (slot >= 0) {
            this.items.splice(idx, 1), this.eagleRemaining > 0 && this.eagleUids.includes(uid) && this.eagleRemaining--, __privateMethod(this, _Game_instances, dropEagle_fn).call(this, uid), this.undoStack = [];
            const o = this.orders[slot];
            o.count++, __privateMethod(this, _Game_instances, emit_fn).call(this, {
                t: "toOrder",
                uid,
                slot,
                count: o.count
            }), o.count === o.total && __privateMethod(this, _Game_instances, complete_fn).call(this, slot), this.settleCategoryMatches(), __privateMethod(this, _Game_instances, checkBuffer_fn).call(this, slot), __privateMethod(this, _Game_instances, pruneEagle_fn).call(this);
            return
        }
        const avoidable = this.observer && !__privateGet(this, _combinedBufferPicks) ? __privateMethod(this, _Game_instances, hasDirectMove_fn).call(this) : void 0,
            b = this.buffer.findIndex(s => s.open && !s.item);
        if (b < 0) {
            __privateMethod(this, _Game_instances, fail_fn).call(this, null, uid, avoidable);
            return
        }
        this.items.splice(idx, 1), this.eagleRemaining > 0 && this.eagleUids.includes(uid) && this.eagleRemaining--, __privateMethod(this, _Game_instances, dropEagle_fn).call(this, uid), this.buffer[b].item = {
            uid,
            id: it.id,
            type: it.type
        }, this.bufferArrivalKnown || (this.bufferArrivalKnown = this.buffer.filter(s => s.item).length === 1), this.bufferArrival = this.bufferArrival.filter(id => id !== uid && this.buffer.some(s => {
            var _a;
            return ((_a = s.item) == null ? void 0 : _a.uid) === id
        })), this.bufferArrival.push(uid), this.undoStack.push(uid), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "toBuffer",
            uid,
            slot: b
        }, avoidable), this.settleCategoryMatches(), __privateMethod(this, _Game_instances, checkBuffer_fn).call(this), this.refreshEagle()
    }
    tick(dt) {
        this.state === "playing" && (this.elapsed += dt, this.autoHintEnabled && this.hintsLeft > 0 && this.hintUid === null && !this.hintPaused && this.eagleUids.length === 0 && (this.hintIdle += dt, this.hintIdle >= R.HINT_IDLE_SECONDS && (this.hintIdle = 0, this.hintsLeft--, this.showHint())))
    }
    get visibleOrderCount() {
        return this.orderCapacity === 4 && this.orders[2].open ? 4 : 3
    }
    canUnlockOrderSlot(target = null) {
        const i = this.orders.findIndex(o => !o.open);
        return this.state === "playing" && i >= 0 && i < this.visibleOrderCount && (target === null || Number.isInteger(target == null ? void 0 : target.slot) && target.slot === i) && (i !== 3 || this.next < this.queue.length)
    }
    unlockOrderSlot(target = null) {
        if (!this.canUnlockOrderSlot(target)) return false;
        const i = this.orders.findIndex(o => !o.open);
        return this.orders[i].open = true, __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "orderUnlock",
            slot: i
        }), this.next < this.queue.length && (__privateMethod(this, _Game_instances, assign_fn).call(this, this.orders[i]), __privateMethod(this, _Game_instances, pullFromBuffer_fn).call(this, i)), __privateMethod(this, _Game_instances, checkBuffer_fn).call(this), this.refreshEagle(), true
    }
    unlockBufferSlot() {
        if (this.state !== "playing" && this.state !== "fail") return false;
        const i = this.buffer.findIndex(s => !s.open);
        if (i < 0) return false;
        this.buffer[i].open = true;
        const revived = this.state === "fail";
        return this.state = "playing", __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "bufferUnlock",
            slot: i,
            revived
        }), this.refreshEagle(), true
    }
    canRevive() {
        return this.state === "fail" && this.buffer.some(s => !s.open)
    }
    takeOutTarget() {
        let best = -1;
        return this.orders.forEach((o, i) => {
            o.open && o.type !== -1 && o.count < o.total && (best < 0 || o.count > this.orders[best].count) && (best = i)
        }), best
    }
    canTakeOut(slot, order = null) {
        const o = this.orders[slot];
        return !!o && o.open && o.type !== -1 && o.count < o.total && (order == null || o.index === order)
    }
    takeOutTargetOf(slot) {
        return this.canTakeOut(slot) ? {
            slot,
            order: this.orders[slot].index
        } : null
    }
    takeOut(target = null) {
        if (this.state !== "playing") return false;
        const s = target && this.canTakeOut(target.slot, target.order) ? target.slot : this.takeOutTarget();
        if (s < 0) return false;
        const slot = this.orders[s];
        let moved = 0;
        for (let i = this.items.length - 1; i >= 0 && slot.count < slot.total; i--) {
            const it = this.items[i];
            it.type === slot.type && (it.uid === this.hintUid && __privateMethod(this, _Game_instances, clearHint_fn).call(this), this.items.splice(i, 1), __privateMethod(this, _Game_instances, dropEagle_fn).call(this, it.uid), slot.count++, moved++, __privateMethod(this, _Game_instances, emit_fn).call(this, {
                t: "toOrder",
                uid: it.uid,
                slot: s,
                count: slot.count,
                skill: true
            }))
        }
        return moved === 0 ? false : (slot.count === slot.total && __privateMethod(this, _Game_instances, complete_fn).call(this, s), __privateMethod(this, _Game_instances, checkBuffer_fn).call(this, s), __privateMethod(this, _Game_instances, pruneEagle_fn).call(this), true)
    }
    canErase(uid) {
        return this.state === "playing" && this.items.some(item => item.uid === uid)
    }
    erasePickAt(x, y) {
        for (let i = this.items.length - 1; i >= 0; i--)
            if (G.distToPolygon([x, y], this.items[i].poly) === 0) return this.items[i].uid;
        return null
    }
    eraseItem(uid) {
        var _a;
        if (!this.canErase(uid)) return false;
        const i = this.items.findIndex(item2 => item2.uid === uid),
            item = this.items[i],
            slot = __privateMethod(this, _Game_instances, orderFor_fn).call(this, item.type),
            future = slot < 0 ? this.queue.slice(this.next).find(q => {
                var _a2;
                return q.type === item.type && ((_a2 = this.erasePrepaid[q.index]) != null ? _a2 : 0) < q.total
            }) : null;
        if (slot < 0 && !future) return false;
        if (this.items.splice(i, 1), this.eraseTracked = true, __privateMethod(this, _Game_instances, clearHint_fn).call(this), __privateMethod(this, _Game_instances, dropEagle_fn).call(this, uid), this.undoStack = [], __privateMethod(this, _Game_instances, emit_fn).call(this, {
                t: "erase",
                uid
            }), slot >= 0) {
            const order = this.orders[slot];
            order.count++, __privateMethod(this, _Game_instances, emit_fn).call(this, {
                t: "eraseOrder",
                slot,
                count: order.count
            }), order.count === order.total && __privateMethod(this, _Game_instances, complete_fn).call(this, slot), __privateMethod(this, _Game_instances, checkBuffer_fn).call(this, slot)
        } else this.erasePrepaid[future.index] = ((_a = this.erasePrepaid[future.index]) != null ? _a : 0) + 1;
        return __privateMethod(this, _Game_instances, pruneEagle_fn).call(this), true
    }
    canUndo() {
        return this.state === "playing" && this.undoStack.length > 0
    }
    undo() {
        if (!this.canUndo()) return false;
        const uid = this.undoStack.at(-1),
            from = this.buffer.findIndex(s => {
                var _a;
                return ((_a = s.item) == null ? void 0 : _a.uid) === uid
            });
        return from < 0 ? false : (this.undoStack.pop(), this.buffer[from].item = null, __privateMethod(this, _Game_instances, returnToRoom_fn).call(this, uid), __privateMethod(this, _Game_instances, clearHint_fn).call(this), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "undo",
            uid,
            from
        }), true)
    }
    canClear() {
        return (this.state === "playing" || this.state === "fail") && this.buffer.some(s => s.item)
    }
    recentBufferedItems(n = 3) {
        if (!this.bufferArrivalKnown || !Number.isInteger(n) || n < 1) return [];
        const occupied = this.buffer.filter(s => s.item).map(s => s.item.uid),
            arrival = this.bufferArrival.filter(uid => occupied.includes(uid));
        return [...occupied.filter(uid => !arrival.includes(uid)), ...arrival].slice(-n).reverse()
    }
    returnBufferedItems(uids) {
        if (!this.canClear() || !Array.isArray(uids) || !uids.length || new Set(uids).size !== uids.length || !uids.every(uid => this.buffer.some(s => {
                var _a;
                return ((_a = s.item) == null ? void 0 : _a.uid) === uid
            }))) return false;
        const revived = this.state === "fail",
            moves = [];
        for (const uid of uids) {
            const from = this.buffer.findIndex(s => {
                var _a;
                return ((_a = s.item) == null ? void 0 : _a.uid) === uid
            });
            this.buffer[from].item = null, __privateMethod(this, _Game_instances, forgetUndo_fn).call(this, uid), __privateMethod(this, _Game_instances, returnToRoom_fn).call(this, uid), moves.push({
                uid,
                from
            })
        }
        return this.state = "playing", __privateMethod(this, _Game_instances, clearHint_fn).call(this), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "clear",
            moves,
            revived
        }), this.refreshEagle(), true
    }
    clearBuffer(n = R.CLEAR_COUNT) {
        if (!this.canClear()) return false;
        const moves = [];
        for (let b = 0; b < this.buffer.length && moves.length < n; b++) {
            const it = this.buffer[b].item;
            it && (this.buffer[b].item = null, __privateMethod(this, _Game_instances, forgetUndo_fn).call(this, it.uid), __privateMethod(this, _Game_instances, returnToRoom_fn).call(this, it.uid), moves.push({
                uid: it.uid,
                from: b
            }))
        }
        const revived = this.state === "fail";
        return this.state = "playing", __privateMethod(this, _Game_instances, clearHint_fn).call(this), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "clear",
            moves,
            revived
        }), this.refreshEagle(), true
    }
    eagleCandidates(view = null) {
        var _a, _b;
        if (this.state !== "playing") return [];
        const need = new Map;
        for (const o of this.orders) o.open && o.type !== -1 && o.count < o.total && need.set(o.type, ((_a = need.get(o.type)) != null ? _a : 0) + o.total - o.count);
        const inView = it => !!view && it.aabb.maxX >= view.minX && it.aabb.minX <= view.maxX && it.aabb.maxY >= view.minY && it.aabb.minY <= view.maxY,
            free = [];
        for (let i = this.items.length - 1; i >= 0; i--) {
            const it = this.items[i];
            ((_b = need.get(it.type)) != null ? _b : 0) > 0 && !this.isCovered(i) && free.push(it)
        }
        free.sort((a, b) => Number(inView(b)) - Number(inView(a)));
        const pick = [];
        for (const it of free) {
            if (pick.length >= R.EAGLE_MAX) break;
            need.get(it.type) <= 0 || (need.set(it.type, need.get(it.type) - 1), pick.push(it.uid))
        }
        return pick
    }
    grantEagleHints() {
        var _a;
        return this.state !== "playing" || ((_a = this.eagleHints) != null ? _a : this.eagleRemaining) > 0 || this.eagleUids.length ? false : (this.eagleHints = 3, __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "eagleBalance"
        }), true)
    }
    activateEagleHint(view = null) {
        if (this.state !== "playing") return "unavailable";
        if (this.refreshEagle(view), this.eagleUids.length) return __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "eagleFocus",
            uids: [...this.eagleUids]
        }), "refocus";
        const uid = this.eagleCandidates(view)[0];
        return uid === void 0 ? "unavailable" : this.eagleHints > 0 ? (this.eagleHints--, this.eagleUids = [uid], __privateMethod(this, _Game_instances, clearHint_fn).call(this), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "eagleOn",
            uids: [uid]
        }), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "eagleFocus",
            uids: [uid]
        }), "activated") : "empty"
    }
    eagleEye(view = null) {
        return this.state !== "playing" || this.eagleRemaining > 0 ? false : (__privateSet(this, _eagleTracked, true), this.eagleRemaining = R.EAGLE_MAX, this.refreshEagle(view, true), true)
    }
    refreshEagle(view = null, scan = false) {
        if (this.eagleHints !== void 0) {
            if (!this.eagleUids.length) return false;
            for (const uid of [...this.eagleUids]) {
                const index = this.items.findIndex(it => it.uid === uid),
                    item = this.items[index];
                this.state === "playing" && item && !this.isCovered(index) && this.orders.some(o => o.open && o.type === item.type && o.count < o.total) || __privateMethod(this, _Game_instances, dropEagle_fn).call(this, uid)
            }
            return this.eagleUids.length > 0
        }
        this.eagleRemaining > 0 && __privateSet(this, _eagleTracked, true);
        const uids = this.eagleRemaining > 0 ? this.eagleCandidates(view).slice(0, this.eagleRemaining) : [];
        for (const uid of [...this.eagleUids]) uids.includes(uid) || __privateMethod(this, _Game_instances, dropEagle_fn).call(this, uid);
        const added = uids.filter(uid => !this.eagleUids.includes(uid));
        return this.eagleUids = uids, uids.length && __privateMethod(this, _Game_instances, clearHint_fn).call(this), added.length && __privateMethod(this, _Game_instances, emit_fn).call(this, __spreadValues({
            t: "eagleOn",
            uids: [...uids]
        }, scan ? {
            scan: true
        } : {})), uids.length > 0
    }
    refocusEagle(view = null) {
        return this.eagleHints !== void 0 ? this.refreshEagle(view) ? (__privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "eagleFocus",
            uids: [...this.eagleUids]
        }), true) : false : this.eagleRemaining ? (this.refreshEagle(view), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "eagleFocus",
            uids: [...this.eagleUids]
        }), true) : false
    }
    isCovered(idx) {
        const me = this.items[idx],
            covers = __privateMethod(this, _Game_instances, coverCandidates_fn).call(this, me).filter(o => this.items.includes(o)).map(o => o.poly);
        return covers.length > 0 && G.unionOverlapRatio(me.poly, covers, R.COVER_EXACT_LIMIT) >= R.COVER_BLOCK_MIN
    }
    showHint() {
        var _a;
        __privateMethod(this, _Game_instances, clearHint_fn).call(this, false), (_a = this.onHintSelection) == null ? void 0 : _a.call(this);
        const pick = __privateGet(this, _reachableHints) ? __privateMethod(this, _Game_instances, reachableHint_fn).call(this) : __privateMethod(this, _Game_instances, controlHint_fn).call(this);
        pick && (this.hintUid = pick.uid, __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "hint",
            uid: pick.uid
        }))
    }
    settleCategoryMatches() {
        if (!__privateGet(this, _categoryMatch) || this.state !== "playing") return false;
        const before = this.buffer.filter(slot => slot.item).length;
        for (const slot of this.buffer) {
            if (!slot.item) continue;
            const order = __privateMethod(this, _Game_instances, orderFor_fn).call(this, slot.item.type);
            order >= 0 && __privateMethod(this, _Game_instances, pullFromBuffer_fn).call(this, order)
        }
        return this.buffer.filter(slot => slot.item).length !== before
    }
};
_categoryMatch = new WeakMap;
_eagleTracked = new WeakMap;
_bufferFailure = new WeakMap;
_bufferFailureTracked = new WeakMap;
_Game_instances = new WeakSet;
emit_fn = function(ev, avoidable) {
    var _a;
    this.events.push(ev), (_a = this.observer) == null ? void 0 : _a.call(this, ev, avoidable)
};
topFree_fn = function(p, slop, covered) {
    for (let i = this.items.length - 1; i >= 0; i--) {
        const {
            aabb: b,
            poly
        } = this.items[i];
        if (!(p[0] < b.minX - slop || p[0] > b.maxX + slop || p[1] < b.minY - slop || p[1] > b.maxY + slop) && G.distToPolygon(p, poly) <= slop && !covered.call(this, i)) return i
    }
    return -1
};
nearestFree_fn = function(p, slop, covered, orderOnly = false) {
    var _a, _b;
    const near = [];
    for (let i = 0; i < this.items.length; i++) {
        const {
            aabb: b,
            poly
        } = this.items[i];
        if (p[0] < b.minX - slop || p[0] > b.maxX + slop || p[1] < b.minY - slop || p[1] > b.maxY + slop) continue;
        const d = G.distToPolygon(p, poly);
        d <= slop && near.push({
            i,
            d
        })
    }
    return near.sort((a, b) => a.d - b.d || b.i - a.i), (_b = (_a = near.find(({
        i
    }) => (!orderOnly || __privateMethod(this, _Game_instances, orderFor_fn).call(this, this.items[i].type) >= 0) && !covered.call(this, i))) == null ? void 0 : _a.i) != null ? _b : -1
};
dropEagle_fn = function(uid) {
    const i = this.eagleUids.indexOf(uid);
    i < 0 || (this.eagleUids.splice(i, 1), __privateMethod(this, _Game_instances, emit_fn).call(this, {
        t: "eagleOff",
        uid
    }))
};
pruneEagle_fn = function() {
    this.refreshEagle()
};
returnToRoom_fn = function(uid) {
    const i = this.items.findIndex(o => o.uid > uid);
    this.items.splice(i < 0 ? this.items.length : i, 0, __privateGet(this, _allItems)[uid])
};
forgetUndo_fn = function(uid) {
    const i = this.undoStack.indexOf(uid);
    i >= 0 && this.undoStack.splice(i, 1)
};
coverCandidates_fn = function(me) {
    return me.coverCandidates || (me.coverCandidates = __privateGet(this, _allItems).slice(me.uid + 1).filter(o => G.aabbIntersects(me.aabb, o.aabb) && G.polygonsTouch(me.poly, o.poly) && G.overlapRatio(me.poly, o.poly) >= R.COVER_CONTACT_MIN)), me.coverCandidates
};
_allItems = new WeakMap;
_signature = new WeakMap;
_reachableHints = new WeakMap;
_combinedBufferPicks = new WeakMap;
controlHint_fn = function() {
    let pick = null;
    const wanted = this.orders.filter(o => o.type !== -1 && o.count < o.total).map(o => o.type);
    outer: for (const type of wanted)
        for (let i = this.items.length - 1; i >= 0; i--)
            if (this.items[i].type === type && (pick === null && (pick = this.items[i]), !this.isCovered(i))) {
                pick = this.items[i];
                break outer
            }
    return pick
};
reachableHint_fn = function() {
    if (this.state !== "playing") return null;
    const wanted = this.orders.filter(o => o.open && o.type !== -1 && o.count < o.total).map(o => o.type),
        candidates = [];
    for (const type of wanted)
        for (let i = this.items.length - 1; i >= 0; i--)
            if (this.items[i].type === type) {
                if (!this.isCovered(i)) return this.items[i];
                candidates.push(this.items[i])
            } const freeSlots = this.buffer.filter(s => s.open && !s.item).length;
    if (!freeSlots || !candidates.length) return null;
    const remaining = new Set(this.items);
    let pick = null,
        bestCount = freeSlots + 1;
    for (const target of candidates) {
        const blockers = new Set,
            pending = [target];
        for (; pending.length && blockers.size < bestCount;)
            for (const cover of __privateMethod(this, _Game_instances, coverCandidates_fn).call(this, pending.pop()))
                if (!(!remaining.has(cover) || blockers.has(cover)) && (blockers.add(cover), pending.push(cover), blockers.size >= bestCount)) break;
        blockers.size < bestCount && (pick = target, bestCount = blockers.size)
    }
    return pick
};
clearHint_fn = function(resetIdle = true) {
    resetIdle && (this.hintIdle = 0), this.hintUid !== null && (__privateMethod(this, _Game_instances, emit_fn).call(this, {
        t: "hintOff",
        uid: this.hintUid
    }), this.hintUid = null)
};
orderFor_fn = function(type) {
    let best = -1;
    return this.orders.forEach((o, i) => {
        o.open && o.type === type && o.count < o.total && (best < 0 || o.count > this.orders[best].count) && (best = i)
    }), best
};
assign_fn = function(slot, announce = true) {
    var _a;
    const q = this.queue[this.next++];
    Object.assign(slot, {
        type: q.type,
        total: q.total,
        count: (_a = this.erasePrepaid[q.index]) != null ? _a : 0,
        index: q.index
    }), delete this.erasePrepaid[q.index], announce && __privateMethod(this, _Game_instances, emit_fn).call(this, {
        t: "orderNew",
        slot: this.orders.indexOf(slot),
        order: {
            type: q.type,
            total: q.total,
            count: slot.count,
            index: q.index
        }
    }), slot.count === slot.total && __privateMethod(this, _Game_instances, complete_fn).call(this, this.orders.indexOf(slot))
};
complete_fn = function(slotIdx) {
    const slot = this.orders[slotIdx];
    if (__privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "orderDone",
            slot: slotIdx
        }), this.next >= this.queue.length) {
        Object.assign(slot, {
            type: -1,
            total: 0,
            count: 0,
            index: 0
        }), __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "orderEmpty",
            slot: slotIdx
        }), this.orders.every(o => o.type === -1) && __privateMethod(this, _Game_instances, win_fn).call(this);
        return
    }
    __privateMethod(this, _Game_instances, assign_fn).call(this, slot), __privateMethod(this, _Game_instances, pullFromBuffer_fn).call(this, slotIdx)
};
pullFromBuffer_fn = function(slotIdx) {
    const slot = this.orders[slotIdx];
    if (slot.type !== -1) {
        for (let b = 0; b < this.buffer.length; b++) {
            const it = this.buffer[b].item;
            !it || it.type !== slot.type || slot.count >= slot.total || (this.buffer[b].item = null, __privateMethod(this, _Game_instances, forgetUndo_fn).call(this, it.uid), slot.count++, __privateMethod(this, _Game_instances, emit_fn).call(this, {
                t: "bufferToOrder",
                uid: it.uid,
                from: b,
                slot: slotIdx,
                count: slot.count
            }))
        }
        slot.count === slot.total && __privateMethod(this, _Game_instances, complete_fn).call(this, slotIdx)
    }
};
hasDirectMove_fn = function() {
    return this.items.some((it, i) => __privateMethod(this, _Game_instances, orderFor_fn).call(this, it.type) >= 0 && !this.isCovered(i))
};
checkBuffer_fn = function(orderSlot = null) {
    if (this.state !== "playing") return;
    const open = this.buffer.filter(s => s.open).length,
        used = this.buffer.filter(s => s.item).length;
    if (!this.warned && used === open - 1) {
        this.warned = true, __privateMethod(this, _Game_instances, emit_fn).call(this, {
            t: "bufferWarn",
            slot: this.buffer.findIndex(s => s.open && !s.item)
        });
        return
    }
    used >= open && (bufferFailureRule(__privateGet(this, _bufferFailure)).failWhenFull || !__privateMethod(this, _Game_instances, hasDirectMove_fn).call(this)) && __privateMethod(this, _Game_instances, fail_fn).call(this, orderSlot, null, void 0, __privateGet(this, _bufferFailure) === "deadlock_notice")
};
win_fn = function() {
    this.state = "win", __privateMethod(this, _Game_instances, clearHint_fn).call(this), __privateMethod(this, _Game_instances, emit_fn).call(this, {
        t: "win",
        elapsed: this.elapsed
    })
};
fail_fn = function(orderSlot = null, rejectedUid = null, avoidable, deadlockNotice = false) {
    this.state = "fail", __privateMethod(this, _Game_instances, clearHint_fn).call(this), __privateMethod(this, _Game_instances, emit_fn).call(this, __spreadValues(__spreadValues(__spreadValues({
        t: "fail"
    }, deadlockNotice ? {
        deadlockNotice: true
    } : {}), orderSlot === null ? {} : {
        orderSlot
    }), rejectedUid === null ? {} : {
        rejectedUid
    }), avoidable)
};
let Game = _Game;
export {
    Game,
    levelStamp
};