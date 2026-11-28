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
var _async, _writerDone, _recoveryRequired, _startedWithoutProgress, _Meta_instances, save_fn, modify_fn, modifyAsync_fn, freshTransferRevision_fn, hasPendingFailureReward_fn, commit_fn, commitAsync_fn, energyState_fn, saveCheckpoint_fn, consumeAsync_fn, completeGameReward_fn, recordWin_fn;
import {
    validOutlineGeometry,
    sameOutlineGeometry,
    outlineGeometryOf
} from "../services/outline-geometry-contract.js";
import {
    validCategoryMatch
} from "./category-match.js";
import {
    Game
} from "./game.js";
import {
    needsCurrentCatalogReset,
    planCurrentCatalogReset,
    validCurrentCatalogRevision,
    validCatalogReset,
    restoreCatalogPreview
} from "../services/storage/current-catalog-contract.js";
import {
    pendingBundledLevelUpdates,
    updatedBundledRound,
    validBundledLevelUpdates,
    emptyBundledLevelHistory,
    planBundledLevelUpdates
} from "../services/storage/bundled-level-update-contract.js";
import {
    validLateLevelSkinRound,
    validLateLevelSkinCohort,
    lateLevelSkinCohort,
    sameLateLevelSkinCohort
} from "../services/late-level-skin-contract.js";
import {
    mergeContentAppend,
    mergeAppendAttribution,
    validAppendAttribution
} from "../services/storage/content-append-contract.js";
import {
    advanceMemoryAlbum,
    albumSnapshot
} from "../services/memory-album.js";
import {
    validMemoryAlbum,
    mergeMemoryAlbum,
    validMemoryPickup
} from "../services/storage/memory-album-contract.js";
import {
    isDeepStrictEqual
} from "../services/storage/deep-equal.js";
import {
    validWeekly,
    mergeWeekly
} from "../services/storage/weekly-contract.js";
import {
    migrateLegacyAchievements,
    bindAchievementPlayer,
    recordAchievementCheckpoint,
    recordAchievementWin
} from "../services/achievements.js";
import {
    validAchievements,
    validAchievementRound,
    upgradeAchievements
} from "../services/storage/achievements-contract.js";
import {
    canReplaceLegacyVc20Board,
    canReplaceVc21TestBoard,
    canRetryLegacyVc20Board,
    isLegacyVc20BundledDecision,
    legacyVc20BundledDecision,
    validDeliveryArt,
    validDeliveryRevision,
    validDeliverySortGroups
} from "../services/level-delivery-contract.js";
import {
    LEVEL_SEQUENCE_VERSION
} from "../services/level-sequence.js";
import {
    STAR_RATING_EXPERIMENT,
    STAR_RATING_PRESET,
    starCountFor
} from "../services/star-rating.js";
import {
    legacyVc20Win
} from "../services/legacy-vc20-win.js";
import {
    legacyVc20RewardDebit,
    legacyVc20RewardRecovery
} from "../services/legacy-vc20-rewards.js";
import {
    advanceLevelBeacons,
    beaconProgress,
    resolveLevelBeaconSource
} from "../services/level-beacons.js";
import {
    GAME_AD_KINDS,
    PREVIEW_AD_KINDS,
    PROP_AD_KINDS,
    getActiveGame,
    planRewardGrant,
    withPaidPropHistory,
    hasPendingFailedGameReward,
    hasPendingGameReward
} from "../services/storage/reward-grant.js";
import {
    projectProgress,
    importTransfer,
    applyOwnerFacts,
    validTransferLedger
} from "../services/storage/progress-transfer-contract.js";
import {
    hasPendingFailedGameReward as hasPendingFailedGameReward2
} from "../services/storage/reward-grant.js";
const META = {
        energyMax: 5,
        energyPerLevel: 1,
        energyRecoverSec: 1800,
        energyPerAd: 1,
        energyRewardWin: 0,
        star3PerItem: 3,
        star2PerItem: 5
    },
    META_SAVE_KEY = "ft.meta",
    REWARD_ENERGY_CAP = 30,
    LIFE_FAIL_COST = "fail_cost";

function isPendingRevival(active) {
    var _a, _b;
    return (active == null ? void 0 : active.lifeRule) === LIFE_FAIL_COST && ["buffer", "clear"].includes(active.pendingApply) && ((_b = (_a = active.stage) == null ? void 0 : _a.game) == null ? void 0 : _b.state) === "fail"
}

function newId(c = globalThis.crypto) {
    if (typeof(c == null ? void 0 : c.randomUUID) == "function") return c.randomUUID();
    const b = c.getRandomValues(new Uint8Array(16));
    b[6] = b[6] & 15 | 64, b[8] = b[8] & 63 | 128;
    const h = [...b].map(x => x.toString(16).padStart(2, "0")).join("");
    return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`
}

function discardFailedGame(state) {
    var _a, _b, _c, _d;
    const active = state == null ? void 0 : state.activeGame;
    if (((_b = (_a = active == null ? void 0 : active.stage) == null ? void 0 : _a.game) == null ? void 0 : _b.state) !== "fail") return state;
    const next = __spreadProps(__spreadValues({}, state), {
        activeGame: null
    });
    if (active.pendingApply) {
        const key = active.pendingSource === "free" ? "toolsFree" : "adCredits";
        next[key] = __spreadProps(__spreadValues({}, state[key]), {
            [active.pendingApply]: ((_d = (_c = state[key]) == null ? void 0 : _c[active.pendingApply]) != null ? _d : 0) + 1
        })
    }
    return next
}

function preserveEagle(state) {
    var _a, _b, _c, _d, _e, _f, _g;
    const game = (_b = (_a = state == null ? void 0 : state.activeGame) == null ? void 0 : _a.stage) == null ? void 0 : _b.game,
        balance = (_g = (_f = (_e = game == null ? void 0 : game.eagleHints) != null ? _e : game ? (_d = game.eagleRemaining) != null ? _d : ((_c = game.eagleUids) == null ? void 0 : _c.length) || void 0 : void 0) != null ? _f : state == null ? void 0 : state.eagleHints) != null ? _g : state == null ? void 0 : state.eagleRemaining;
    return balance === void 0 ? state : __spreadProps(__spreadValues({}, state), {
        eagleHints: balance
    })
}

function persistentState(state, keepPendingReward = false) {
    state = preserveEagle(state);
    const active = state == null ? void 0 : state.activeGame;
    return (active == null ? void 0 : active.lifeRule) === LIFE_FAIL_COST || hasPendingFailedGameReward(active) || keepPendingReward && (active == null ? void 0 : active.pendingApply) ? state : discardFailedGame(state)
}

function storageError(code) {
    return Object.assign(new Error(code), {
        code
    })
}
class Meta {
    constructor(store, levelCount, now = () => Date.now(), cfg = META) {
        __privateAdd(this, _Meta_instances);
        __privateAdd(this, _async);
        __privateAdd(this, _writerDone, null);
        __privateAdd(this, _recoveryRequired, false);
        __privateAdd(this, _startedWithoutProgress);
        var _a, _b, _c, _d, _e, _f, _g, _h, _i, _j, _k, _l, _m, _n;
        this.store = store, __privateSet(this, _async, store.async === true), this.levelCount = levelCount, this.now = now, this.cfg = cfg;
        let s = null,
            raw;
        if (__privateGet(this, _async)) {
            if (raw = store.get(META_SAVE_KEY), __privateSet(this, _startedWithoutProgress, raw == null), raw != null) {
                if (typeof raw != "string") throw new Error("invalid_meta_cache");
                if (s = JSON.parse(raw), !s || typeof s != "object" || Array.isArray(s)) throw new Error("invalid_meta_cache")
            }
        } else try {
            raw = store.get(META_SAVE_KEY), __privateSet(this, _startedWithoutProgress, raw == null), s = JSON.parse(raw || "null")
        } catch {
            s = null
        }
        if (s && Object.hasOwn(s, "memoryAlbum") && !validMemoryAlbum(s.memoryAlbum)) throw storageError("invalid_memory_album");
        if (s && Object.hasOwn(s, "weekly") && !validWeekly(s.weekly)) throw storageError("invalid_weekly");
        if (s && Object.hasOwn(s, "progressTransfer") && !validTransferLedger(s.progressTransfer)) throw storageError("invalid_progress_transfer_receipt");
        if (s && Object.hasOwn(s, "transferOnboardingSkipped") && typeof s.transferOnboardingSkipped != "boolean") throw storageError("invalid_transfer_onboarding");
        if (s && Object.hasOwn(s, "lateLevelSkin") && !validLateLevelSkinCohort(s.lateLevelSkin)) throw storageError("invalid_late_level_skin_cohort");
        if (((_a = s == null ? void 0 : s.activeGame) == null ? void 0 : _a.config) && Object.hasOwn(s.activeGame.config, "lateLevelSkin") && !validLateLevelSkinRound(s.activeGame.config.lateLevelSkin)) throw storageError("invalid_late_level_skin_round");
        if (((_b = s == null ? void 0 : s.activeGame) == null ? void 0 : _b.config) && Object.hasOwn(s.activeGame.config, "levelDelivery") && !validDeliveryRevision(s.activeGame.config.levelDelivery)) throw storageError("invalid_level_delivery");
        if (((_c = s == null ? void 0 : s.activeGame) == null ? void 0 : _c.config) && Object.hasOwn(s.activeGame.config, "deliverySortGroups") && !validDeliverySortGroups(s.activeGame.config.deliverySortGroups)) throw storageError("invalid_delivery_sort_groups");
        if (((_e = (_d = s == null ? void 0 : s.activeGame) == null ? void 0 : _d.stage) == null ? void 0 : _e.game) && Object.hasOwn(s.activeGame.stage.game, "categoryMatch") && !validCategoryMatch(s.activeGame.stage.game.categoryMatch)) throw storageError("unsupported_category_match");
        outlineGeometryOf(s == null ? void 0 : s.activeGame);
        for (const pin of Object.values((_f = s == null ? void 0 : s.levelContentPins) != null ? _f : {})) outlineGeometryOf(pin);
        const outlinePin = (_h = s == null ? void 0 : s.levelContentPins) == null ? void 0 : _h[(_g = s == null ? void 0 : s.activeGame) == null ? void 0 : _g.level];
        if ((s == null ? void 0 : s.activeGame) && outlinePin && !sameOutlineGeometry(outlineGeometryOf(s.activeGame), outlineGeometryOf(outlinePin))) throw storageError("invalid_outline_geometry");
        if (((_i = s == null ? void 0 : s.activeGame) == null ? void 0 : _i.config) && Object.hasOwn(s.activeGame.config, "deliveryArt") && !validDeliveryArt(s.activeGame.config.deliveryArt, s.activeGame.level)) throw storageError("invalid_delivery_art");
        if (s && Object.hasOwn(s, "achievements") && !validAchievements(s.achievements)) throw storageError("invalid_achievements");
        if (((_j = s == null ? void 0 : s.activeGame) == null ? void 0 : _j.achievements) != null && !validAchievementRound(s.activeGame.achievements)) throw storageError("invalid_achievement_round");
        if ((s == null ? void 0 : s.activeGame) && Object.hasOwn(s.activeGame, "failedAdRecovery") && typeof s.activeGame.failedAdRecovery != "boolean") throw storageError("invalid_failed_ad_recovery");
        if ((s == null ? void 0 : s.activeGame) && Object.hasOwn(s.activeGame, "appendAttribution") && !validAppendAttribution(s.activeGame.appendAttribution)) throw storageError("invalid_append_attribution");
        if (((_k = s == null ? void 0 : s.activeGame) == null ? void 0 : _k.stage) && Object.hasOwn(s.activeGame.stage, "memoryPickup") && !validMemoryPickup(s.activeGame.stage.memoryPickup)) throw storageError("invalid_memory_pickup");
        if (s && (Object.hasOwn(s, "currentCatalogRevision") && (!validCurrentCatalogRevision(s.currentCatalogRevision) || !validCatalogReset(s.catalogReset)) || Object.hasOwn(s, "catalogReset") && !Object.hasOwn(s, "currentCatalogRevision"))) throw storageError("unsupported_current_catalog");
        if ((s == null ? void 0 : s.bundledLevelUpdates) !== void 0 && !validBundledLevelUpdates(s.bundledLevelUpdates)) throw storageError("unsupported_bundled_level_updates");
        this.s = (_l = cfg.resetCatalog ? s : persistentState(s, __privateGet(this, _async))) != null ? _l : {
            levelSequence: LEVEL_SEQUENCE_VERSION,
            level: 1,
            maxLevel: 1,
            stars: {},
            best: {},
            energy: cfg.energyMax,
            energyAt: now()
        }, this.s = withPaidPropHistory(this.s), [5, 10, 15].includes((_m = this.s.initialHearts) == null ? void 0 : _m.capacity) && (this.cfg = __spreadProps(__spreadValues({}, cfg), {
            energyMax: this.s.initialHearts.capacity
        }));
        const upgraded = ((_n = this.s.achievements) == null ? void 0 : _n.version) === 1 ? __privateMethod(this, _Meta_instances, modify_fn).call(this, () => __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                achievements: upgradeAchievements(this.s.achievements)
            }), true)) : null,
            settle = () => {
                var _a2, _b2;
                if (cfg.resetCatalog) return null;
                const active = this.activeGame;
                return ((_b2 = (_a2 = active == null ? void 0 : active.stage) == null ? void 0 : _a2.game) == null ? void 0 : _b2.state) === "fail" && !__privateMethod(this, _Meta_instances, hasPendingFailureReward_fn).call(this, active) ? this.settleFailedGame(active.id) : null
            },
            settlement = __privateGet(this, _async) && upgraded !== null ? Promise.resolve(upgraded).then(settle) : settle();
        __privateGet(this, _async) && (this.ready = Promise.resolve(settlement).then(() => {}))
    }
    configureInitialHearts(capacity, fresh, assignment = null) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            if (this.s.initialHearts) return false;
            if (![5, 10, 15].includes(capacity)) throw new Error("invalid_initial_hearts");
            const max = fresh ? capacity : this.cfg.energyMax,
                next = __spreadValues(__spreadProps(__spreadValues({}, this.s), {
                    initialHearts: {
                        capacity: max,
                        assignment: fresh ? assignment : null
                    }
                }), fresh ? {
                    energy: max,
                    energyAt: this.now()
                } : {}),
                applied = () => (this.cfg = __spreadProps(__spreadValues({}, this.cfg), {
                    energyMax: max
                }), fresh),
                saved = __privateMethod(this, _Meta_instances, commit_fn).call(this, next, fresh);
            return __privateGet(this, _async) ? saved.then(applied) : applied()
        })
    }
    get busy() {
        return __privateGet(this, _writerDone) !== null
    }
    whenIdle() {
        var _a;
        return (_a = __privateGet(this, _writerDone)) != null ? _a : Promise.resolve()
    }
    get recoveryRequired() {
        return __privateGet(this, _recoveryRequired)
    }
    hasSkippedTransferOnboarding() {
        return this.s.transferOnboardingSkipped === true
    }
    skipTransferOnboarding() {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => this.hasSkippedTransferOnboarding() ? false : __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
            transferOnboardingSkipped: true
        }), true))
    }
    projectTransfer(sequence, catalogCount) {
        var _a;
        if (this.busy || this.recoveryRequired) throw storageError("storage_busy");
        if (this.s.levelSequence !== sequence || this.levelCount !== catalogCount || ((_a = this.s.contentCatalogCount) != null ? _a : 0) > catalogCount) throw storageError("transfer_incompatible");
        const {
            energy,
            energyAt
        } = __privateMethod(this, _Meta_instances, energyState_fn).call(this);
        return projectProgress(this.s, {
            energy,
            energyAt,
            capacity: this.cfg.energyMax,
            entryCost: this.cfg.energyPerLevel
        })
    }
    freshTransferRevision() {
        return this.busy ? null : __privateMethod(this, _Meta_instances, freshTransferRevision_fn).call(this)
    }
    importProgress(payload, targetCuid, catalogId, {
        expectedFreshRevision
    } = {}) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            if (expectedFreshRevision !== void 0 && (expectedFreshRevision === null || __privateMethod(this, _Meta_instances, freshTransferRevision_fn).call(this) !== expectedFreshRevision)) throw storageError("transfer_target_changed");
            const options = {
                    payload,
                    targetCuid,
                    catalogId,
                    catalogCount: this.levelCount
                },
                rawBefore = __privateGet(this, _async) ? this.store.get(META_SAVE_KEY) : null,
                before = rawBefore === null ? this.s : JSON.parse(rawBefore),
                next = importTransfer(before, options);
            if (next === before) return false;
            if (__privateGet(this, _async)) {
                if (typeof this.store.setWithCommand != "function") throw storageError("transfer_store_unsupported");
                return __privateMethod(this, _Meta_instances, commitAsync_fn).call(this, next, true, true, this.levelCount, raw => this.store.setWithCommand(META_SAVE_KEY, raw, "importTransfer", options)).then(() => (this.cfg = __spreadProps(__spreadValues({}, this.cfg), {
                    energyMax: next.initialHearts.capacity
                }), true))
            }
            return this.store.set(META_SAVE_KEY, JSON.stringify(next), true), this.s = next, this.cfg = __spreadProps(__spreadValues({}, this.cfg), {
                energyMax: next.initialHearts.capacity
            }), true
        })
    }
    initializeAchievements(timezone = "Asia/Shanghai") {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            if (this.s.achievements) return true;
            const achievements = migrateLegacyAchievements(this.s, {
                timezone,
                now: this.now()
            });
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                achievements
            }), true)
        })
    }
    bindAchievementPlayer(playerId) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a, _b, _c, _d;
            const before = (_a = this.s.achievements) != null ? _a : migrateLegacyAchievements(this.s, {
                timezone: "Asia/Shanghai",
                now: this.now()
            });
            let achievements = bindAchievementPlayer(before, playerId, (_c = (_b = this.activeGame) == null ? void 0 : _b.achievements) != null ? _c : null);
            if (playerId && ((_d = this.s.progressTransfer) == null ? void 0 : _d.owners)) {
                const player = applyOwnerFacts(achievements.players[playerId], playerId, this.s.progressTransfer.owners, this.s.progressTransfer.epoch);
                achievements = __spreadProps(__spreadValues({}, achievements), {
                    players: __spreadProps(__spreadValues({}, achievements.players), {
                        [playerId]: player
                    })
                })
            }
            return JSON.stringify(achievements) === JSON.stringify(this.s.achievements) ? true : __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                achievements
            }), true)
        })
    }
    updateContentAppend(update) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            if (typeof update != "function") throw storageError("invalid_content_append_update");
            const input = update(this.s.contentAppend === void 0 ? void 0 : JSON.parse(JSON.stringify(this.s.contentAppend))),
                next = mergeContentAppend(this.s.contentAppend, input);
            return JSON.stringify(next) === JSON.stringify(this.s.contentAppend) ? false : __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                contentAppend: next
            }), true)
        })
    }
    recordContentCatalog(levelCount) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a, _b;
            if (!Number.isSafeInteger(levelCount) || levelCount < 1) throw new Error("invalid_content_level_count");
            const previous = this.s,
                cleared = Object.entries((_a = previous.stars) != null ? _a : {}).reduce((max, [key, stars]) => {
                    const level = Number(key);
                    return Number.isSafeInteger(level) && level >= 1 && stars > 0 ? Math.max(max, level) : max
                }, 0),
                unlocked = Math.min(cleared + 1, levelCount),
                advance = !previous.activeGame && previous.level === cleared && previous.maxLevel === cleared && unlocked > cleared,
                next = __spreadProps(__spreadValues({}, previous), {
                    contentCatalogCount: Math.max((_b = previous.contentCatalogCount) != null ? _b : 0, levelCount),
                    maxLevel: Math.max(previous.maxLevel, unlocked),
                    level: advance ? unlocked : previous.level
                });
            return JSON.stringify(next) === JSON.stringify(previous) ? (this.levelCount = levelCount, false) : __privateMethod(this, _Meta_instances, commit_fn).call(this, next, true, true, levelCount)
        })
    }
    energy() {
        const {
            energy,
            energyAt,
            max,
            nextIn
        } = __privateMethod(this, _Meta_instances, energyState_fn).call(this);
        if (!__privateGet(this, _async)) {
            const recovered = energy > this.s.energy;
            this.s.energy = energy, this.s.energyAt = energyAt, recovered && __privateMethod(this, _Meta_instances, save_fn).call(this)
        }
        return {
            energy,
            max,
            nextIn
        }
    }
    canStart() {
        return this.energy().energy >= this.cfg.energyPerLevel
    }
    isUnlocked(level) {
        return level >= 1 && level <= this.s.maxLevel
    }
    start(level, sessionId = newId(), content = null, config = null, lifeRule = null, contentDecision = null, appendAttribution = void 0, recoveryOptions = void 0) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a, _b, _c, _d, _e, _f;
            const object = value => value !== null && typeof value == "object" && !Array.isArray(value);
            if (object(appendAttribution) && Object.hasOwn(appendAttribution, "failedAdRecovery")) {
                if (recoveryOptions !== void 0 || Object.keys(appendAttribution).some(key => key !== "failedAdRecovery")) throw storageError("invalid_game_start_options");
                recoveryOptions = appendAttribution, appendAttribution = void 0
            }
            if (recoveryOptions !== void 0 && (!object(recoveryOptions) || recoveryOptions.failedAdRecovery !== void 0 && typeof recoveryOptions.failedAdRecovery != "boolean" || ["replaceVc21TestBoard", "replaceLegacyVc20Board"].some(key => recoveryOptions[key] !== void 0 && typeof recoveryOptions[key] != "boolean"))) throw storageError("invalid_failed_ad_recovery");
            if (recoveryOptions && ["append_round", "append_arm"].some(key => Object.hasOwn(recoveryOptions, key)) || (recoveryOptions == null ? void 0 : recoveryOptions.replaceVc21TestBoard) && recoveryOptions.replaceLegacyVc20Board) throw storageError("invalid_game_start_options");
            if (appendAttribution !== void 0 && !validAppendAttribution(appendAttribution)) throw storageError("invalid_append_attribution");
            if (config && Object.hasOwn(config, "deliverySortGroups") && !validDeliverySortGroups(config.deliverySortGroups)) throw storageError("invalid_delivery_sort_groups");
            if (config && Object.hasOwn(config, "deliveryArt") && !validDeliveryArt(config.deliveryArt, level)) throw storageError("invalid_delivery_art");
            const lateSkin = config == null ? void 0 : config.lateLevelSkin;
            if (lateSkin !== void 0 && (!validLateLevelSkinRound(lateSkin) || lateSkin.level !== level)) throw storageError("invalid_late_level_skin_round");
            if (lateSkin && (this.s.lateLevelSkin ? !sameLateLevelSkinCohort(this.s.lateLevelSkin, lateSkin) : level !== 21)) throw storageError("late_level_skin_cohort_changed");
            const failedAdRecovery = (recoveryOptions == null ? void 0 : recoveryOptions.failedAdRecovery) === true;
            if ((_a = this.activeGame) == null ? void 0 : _a.pendingApply) throw storageError("pending_reward_recovery");
            if (!this.isUnlocked(level)) return "locked";
            const retryPin = this.contentPinOf(level),
                levelDelivery = config == null ? void 0 : config.levelDelivery,
                outline = config == null ? void 0 : config.outlineGeometry;
            if (outline !== void 0 && (!validOutlineGeometry(outline) || (content == null ? void 0 : content.id) !== "bundle" || (contentDecision == null ? void 0 : contentDecision.source) !== "builtin" || !validDeliveryRevision(levelDelivery))) throw storageError("invalid_outline_geometry");
            const outlineOwner = retryPin != null ? retryPin : ((_b = this.activeGame) == null ? void 0 : _b.level) === level ? this.activeGame : null;
            if (outlineOwner && !sameOutlineGeometry(outlineGeometryOf(outlineOwner), outline)) throw storageError("invalid_outline_geometry");
            const replaceLegacyRetry = (recoveryOptions == null ? void 0 : recoveryOptions.replaceLegacyVc20Board) === true;
            if (replaceLegacyRetry && (!canRetryLegacyVc20Board(this.activeGame, retryPin, level, levelDelivery) || lateSkin !== void 0 || (content == null ? void 0 : content.id) !== "bundle" || !isLegacyVc20BundledDecision(contentDecision, level, this.activeGame, retryPin))) throw storageError("invalid_level_delivery");
            const {
                energy: beforeEnergy,
                energyAt = this.s.energyAt
            } = __privateGet(this, _async) ? __privateMethod(this, _Meta_instances, energyState_fn).call(this) : this.energy(), previous = this.s, abandoning = ((_e = (_d = (_c = previous.activeGame) == null ? void 0 : _c.stage) == null ? void 0 : _d.game) == null ? void 0 : _e.state) === "fail", lost = abandoning && previous.activeGame.lifeRule === LIFE_FAIL_COST ? Math.min(beforeEnergy, this.cfg.energyPerLevel) : 0, energy = beforeEnergy - lost, base = abandoning ? discardFailedGame(previous) : previous, chargedAt = !__privateGet(this, _async) && beforeEnergy >= this.cfg.energyMax ? this.now() : energyAt;
            if (energy < this.cfg.energyPerLevel) return abandoning ? __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, base), {
                energy,
                energyAt: lost ? chargedAt : energyAt
            }), "energy") : "energy";
            const cost = lifeRule === LIFE_FAIL_COST ? 0 : this.cfg.energyPerLevel,
                replaceRetry = (recoveryOptions == null ? void 0 : recoveryOptions.replaceVc21TestBoard) === true && canReplaceVc21TestBoard(retryPin, levelDelivery) && (content == null ? void 0 : content.id) === "bundle" && JSON.stringify(contentDecision) === JSON.stringify(retryPin.contentDecision);
            if (levelDelivery !== void 0 && !validDeliveryRevision(levelDelivery) || retryPin && retryPin.levelDelivery !== levelDelivery && !replaceRetry && !replaceLegacyRetry) throw storageError("invalid_level_delivery");
            const frozenAppend = retryPin && (appendAttribution !== void 0 || Object.hasOwn(retryPin, "appendAttribution")) ? (_f = retryPin.appendAttribution) != null ? _f : {} : appendAttribution;
            if (frozenAppend !== void 0 && !validAppendAttribution(frozenAppend)) throw storageError("invalid_append_attribution");
            const next = __spreadProps(__spreadValues(__spreadProps(__spreadValues({}, base), {
                energy: energy - cost,
                level
            }), lateSkin && !base.lateLevelSkin ? {
                lateLevelSkin: lateLevelSkinCohort(lateSkin)
            } : {}), {
                energyAt: lost || cost ? chargedAt : energyAt,
                activeGame: __spreadProps(__spreadValues(__spreadValues(__spreadProps(__spreadValues(__spreadValues({
                    version: 1,
                    id: sessionId,
                    level,
                    content: content == null ? null : JSON.parse(JSON.stringify(content))
                }, config == null ? {} : {
                    config: JSON.parse(JSON.stringify(config))
                }), lifeRule ? {
                    lifeRule
                } : {}), {
                    failedAdRecovery: failedAdRecovery === true
                }), contentDecision ? {
                    contentDecision: JSON.parse(JSON.stringify(contentDecision))
                } : {}), frozenAppend === void 0 ? {} : {
                    appendAttribution: JSON.parse(JSON.stringify(frozenAppend))
                }), {
                    stage: null,
                    colors: null,
                    analytics: null,
                    pendingAd: null,
                    pendingApply: null,
                    pendingSource: null,
                    pendingTarget: null
                })
            });
            return contentDecision && (next.levelContentPins = __spreadProps(__spreadValues({}, previous.levelContentPins), {
                [level]: __spreadValues(__spreadValues(__spreadValues(__spreadProps(__spreadValues({}, retryPin), {
                    level,
                    content: next.activeGame.content,
                    contentDecision: next.activeGame.contentDecision
                }), levelDelivery === void 0 ? {} : {
                    levelDelivery
                }), outline === void 0 ? {} : {
                    outlineGeometry: JSON.parse(JSON.stringify(outline))
                }), frozenAppend === void 0 ? {} : {
                    appendAttribution: JSON.parse(JSON.stringify(frozenAppend))
                })
            })), __privateMethod(this, _Meta_instances, commit_fn).call(this, next, "ok")
        })
    }
    get activeGame() {
        return getActiveGame(this.s)
    }
    contentPinOf(level) {
        var _a;
        const pin = (_a = this.s.levelContentPins) == null ? void 0 : _a[level];
        return (pin == null ? void 0 : pin.level) === level && pin.content && pin.contentDecision ? JSON.parse(JSON.stringify(pin)) : null
    }
    settleFailedGame(id, {
        abandonAd = false
    } = {}) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a, _b;
            const active = this.activeGame;
            if (!active || active.id !== id || ((_b = (_a = active.stage) == null ? void 0 : _a.game) == null ? void 0 : _b.state) !== "fail" || active.pendingApply || !abandonAd && (active.lifeRule !== LIFE_FAIL_COST || __privateMethod(this, _Meta_instances, hasPendingFailureReward_fn).call(this, active))) return null;
            const {
                energy,
                energyAt = this.s.energyAt
            } = __privateGet(this, _async) ? __privateMethod(this, _Meta_instances, energyState_fn).call(this) : this.energy(), cost = active.lifeRule === LIFE_FAIL_COST ? Math.min(energy, this.cfg.energyPerLevel) : 0, next = __spreadProps(__spreadValues({}, discardFailedGame(this.s)), {
                energy: energy - cost,
                energyAt: !__privateGet(this, _async) && cost && energy >= this.cfg.energyMax ? this.now() : energyAt
            });
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, next, cost)
        })
    }
    saveActiveGame(checkpoint) {
        return __privateMethod(this, _Meta_instances, saveCheckpoint_fn).call(this, checkpoint)
    }
    async saveInitialAttempt(checkpoint, attemptsRaw) {
        var _a;
        if (!__privateGet(this, _async) || typeof((_a = this.store.initialAttempt) == null ? void 0 : _a.commit) != "function") throw storageError("initial_attempt_storage_unavailable");
        if (typeof attemptsRaw != "string") throw storageError("invalid_attempts_json");
        return __privateMethod(this, _Meta_instances, saveCheckpoint_fn).call(this, checkpoint, attemptsRaw)
    }
    adoptCurrentCatalog(catalog, configForLevel, {
        retiredRelease = ""
    } = {}) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, async () => {
            var _a, _b, _c, _d, _e, _f, _g, _h, _i;
            const restored = restoreCatalogPreview(this.s);
            restored !== this.s && await __privateMethod(this, _Meta_instances, commit_fn).call(this, restored, true, true);
            const resetCatalog = needsCurrentCatalogReset(this.s, catalog);
            if (!resetCatalog && !pendingBundledLevelUpdates(this.s, catalog).length) return this.store.catalogReset && await this.store.catalogReset.reconcile(JSON.stringify(this.s)), false;
            const won = this.activeGame;
            if (((_b = (_a = won == null ? void 0 : won.stage) == null ? void 0 : _a.game) == null ? void 0 : _b.state) === "win" && (resetCatalog || updatedBundledRound(this.s, catalog))) {
                const definition = won.stage.definition;
                if (!definition || definition.level !== won.level) throw storageError("catalog_win_definition_missing");
                const shape = {
                        w: 1,
                        h: 1,
                        poly: [
                            [0, 0],
                            [1, 0],
                            [0, 1]
                        ]
                    },
                    shapes = Object.fromEntries(definition.content.map(pose => [pose.id, shape])),
                    game = Game.restore(definition, shapes, won.stage.game);
                if (game.state !== "win") throw storageError("catalog_win_invalid");
                let previous = preserveEagle(this.s);
                if (GAME_AD_KINDS.includes(won.pendingApply)) {
                    const field = won.pendingSource === "free" ? "toolsFree" : "adCredits";
                    previous = __spreadProps(__spreadValues({}, previous), {
                        [field]: __spreadProps(__spreadValues({}, previous[field]), {
                            [won.pendingApply]: ((_d = (_c = previous[field]) == null ? void 0 : _c[won.pendingApply]) != null ? _d : 0) + 1
                        }),
                        activeGame: __spreadProps(__spreadValues({}, won), {
                            pendingApply: null
                        })
                    })
                }
                const rule = ((_f = (_e = won.config) == null ? void 0 : _e.assignments) == null ? void 0 : _f[STAR_RATING_EXPERIMENT]) === "treatment" ? STAR_RATING_PRESET : "control",
                    photo = won.stage.memoryPickup;
                await __privateMethod(this, _Meta_instances, recordWin_fn).call(this, won.level, game.elapsed, definition.content.length, rule, definition.sourceLevel, (photo == null ? void 0 : photo.phase) === "confirmed" ? {
                    sessionId: (_h = (_g = won.analytics) == null ? void 0 : _g.id) != null ? _h : won.id,
                    confirmedPhoto: photo.id
                } : void 0, previous)
            }
            if (resetCatalog) {
                const active = this.activeGame;
                let target = null;
                if (active) {
                    const level = catalog.levels.find(level2 => level2.level === active.level);
                    if (!level) throw storageError("catalog_reset_level_missing");
                    target = {
                        level: active.level,
                        config: configForLevel(level, (_i = active.config) != null ? _i : {})
                    }
                }
                const next = planCurrentCatalogReset(this.s, {
                    revision: catalog.currentCatalogRevision,
                    levelCount: catalog.levels.length,
                    target,
                    retiredRelease
                });
                this.store.catalogReset ? await __privateMethod(this, _Meta_instances, commitAsync_fn).call(this, next, true, true, this.levelCount, raw => this.store.catalogReset.commit(raw)) : await __privateMethod(this, _Meta_instances, commit_fn).call(this, next, true, true)
            } else this.store.catalogReset && await this.store.catalogReset.reconcile(JSON.stringify(this.s));
            const updates = pendingBundledLevelUpdates(this.s, catalog).map(entry => {
                var _a2, _b2;
                return __spreadProps(__spreadValues({}, entry), {
                    config: configForLevel(catalog.levels.find(level => level.level === entry.level), ((_a2 = this.activeGame) == null ? void 0 : _a2.level) === entry.level ? (_b2 = this.activeGame.config) != null ? _b2 : {} : {})
                })
            });
            return updates.length && await __privateMethod(this, _Meta_instances, commit_fn).call(this, planBundledLevelUpdates(this.s, {
                updates
            }), true, true), true
        })
    }
    restartUnavailableGame(id, config, {
        replaceVc21TestBoard = false,
        replaceLegacyVc20Board = false,
        recoverLegacyReward = false
    } = {}) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a, _b, _c, _d, _e, _f, _g, _h, _i;
            const active = this.activeGame;
            if (!active || active.id !== id || replaceVc21TestBoard && replaceLegacyVc20Board || ((_a = active.config) == null ? void 0 : _a.deliverySortGroups) !== (config == null ? void 0 : config.deliverySortGroups) || ((_b = active.config) == null ? void 0 : _b.deliveryArt) !== (config == null ? void 0 : config.deliveryArt)) return null;
            const retryPin = replaceVc21TestBoard || replaceLegacyVc20Board ? this.contentPinOf(active.level) : null;
            if (replaceVc21TestBoard && (!canReplaceVc21TestBoard(active, config == null ? void 0 : config.levelDelivery) || ((_d = (_c = active.stage) == null ? void 0 : _c.game) == null ? void 0 : _d.state) === "win" || retryPin && (!canReplaceVc21TestBoard(retryPin, config.levelDelivery) || JSON.stringify(retryPin.contentDecision) !== JSON.stringify(active.contentDecision)))) return null;
            const legacyDecision = replaceLegacyVc20Board ? legacyVc20BundledDecision(active.level, active, retryPin) : null,
                rewardRecovery = recoverLegacyReward ? legacyVc20RewardRecovery(active) : null;
            if (recoverLegacyReward && (!replaceLegacyVc20Board || !rewardRecovery) || replaceLegacyVc20Board && (!rewardRecovery && (!canReplaceLegacyVc20Board(active, config == null ? void 0 : config.levelDelivery) || ((_f = (_e = active.stage) == null ? void 0 : _e.game) == null ? void 0 : _f.state) === "fail") || !validDeliveryRevision(config == null ? void 0 : config.levelDelivery) || config.lateLevelSkin !== void 0 || !legacyDecision || retryPin && !canReplaceLegacyVc20Board(retryPin, config.levelDelivery))) return null;
            if (!sameOutlineGeometry(config == null ? void 0 : config.outlineGeometry, outlineGeometryOf(active))) throw storageError("invalid_outline_geometry");
            const previous = rewardRecovery ? preserveEagle(this.s) : this.s,
                next = __spreadProps(__spreadValues({}, active), {
                    config: config == null ? null : JSON.parse(JSON.stringify(config)),
                    stage: null,
                    colors: null,
                    analytics: null,
                    achievements: null,
                    pendingAd: null,
                    pendingApply: null,
                    pendingSource: null,
                    pendingTarget: null,
                    pendingNextBoxPreviewAd: (_g = rewardRecovery == null ? void 0 : rewardRecovery.pendingNextBoxPreviewAd) != null ? _g : null,
                    nextBoxPreviewUnlocked: replaceLegacyVc20Board && active.nextBoxPreviewUnlocked === true
                }),
                value = __spreadProps(__spreadValues({}, previous), {
                    activeGame: next
                });
            if (replaceLegacyVc20Board ? (next.content = {
                    id: "bundle"
                }, next.contentDecision = JSON.parse(JSON.stringify(legacyDecision)), value.levelContentPins = __spreadProps(__spreadValues({}, previous.levelContentPins), {
                    [active.level]: __spreadProps(__spreadValues({}, retryPin), {
                        level: active.level,
                        content: next.content,
                        contentDecision: next.contentDecision,
                        levelDelivery: config.levelDelivery
                    })
                })) : retryPin && (value.levelContentPins = __spreadProps(__spreadValues({}, previous.levelContentPins), {
                    [active.level]: __spreadProps(__spreadValues({}, retryPin), {
                        levelDelivery: config.levelDelivery
                    })
                })), GAME_AD_KINDS.includes(active.pendingApply)) {
                const key = active.pendingSource === "free" ? "toolsFree" : "adCredits";
                value[key] = __spreadProps(__spreadValues({}, previous[key]), {
                    [active.pendingApply]: ((_i = (_h = previous[key]) == null ? void 0 : _h[active.pendingApply]) != null ? _i : 0) + 1
                })
            }
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, value, next)
        })
    }
    beginGameAd(kind, actionId = newId(), target = null, {
        acquireOnly = false
    } = {}) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            const active = this.activeGame,
                preview = PREVIEW_AD_KINDS.includes(kind);
            if (!active || active.pendingApply || !(preview || GAME_AD_KINDS.includes(kind)) || kind === "erase" && !(acquireOnly && target == null) && ((target == null ? void 0 : target.sessionId) !== active.id || !Number.isSafeInteger(target == null ? void 0 : target.uid) || target.uid < 0)) return null;
            const pending = active.pendingNextBoxPreviewAd;
            if (preview && (pending == null ? void 0 : pending.kind) === kind) return {
                session_id: active.id,
                action_id: pending.actionId
            };
            const adState = preview ? {
                    pendingNextBoxPreviewAd: {
                        kind,
                        actionId
                    }
                } : {
                    pendingAd: __spreadValues({
                        kind,
                        actionId,
                        granted: false
                    }, target == null ? {} : {
                        target: JSON.parse(JSON.stringify(target))
                    })
                },
                policy = !preview && typeof active.failedAdRecovery != "boolean" ? {
                    failedAdRecovery: hasPendingGameReward(active)
                } : {};
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                activeGame: __spreadValues(__spreadValues(__spreadValues({}, active), policy), adState)
            }), {
                session_id: active.id,
                action_id: actionId
            })
        })
    }
    detachGameAd(id, actionId) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a;
            const active = this.activeGame;
            return (active == null ? void 0 : active.id) !== id || ((_a = active.pendingAd) == null ? void 0 : _a.actionId) !== actionId || active.pendingApply ? false : __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                activeGame: __spreadProps(__spreadValues({}, active), {
                    pendingAd: null
                })
            }), true)
        })
    }
    addAdEnergy() {
        if (__privateGet(this, _async)) return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            const {
                energy,
                energyAt
            } = __privateMethod(this, _Meta_instances, energyState_fn).call(this), added = Math.min(this.cfg.energyPerAd, Math.max(0, this.cfg.energyMax - energy));
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                energy: energy + added,
                energyAt
            }))
        });
        this.energy(), this.s.energy += Math.min(this.cfg.energyPerAd, Math.max(0, this.cfg.energyMax - this.s.energy)), __privateMethod(this, _Meta_instances, save_fn).call(this)
    }
    grantAdReward(grantId, kind, context = null) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            const {
                status,
                value
            } = planRewardGrant(this.s, {
                grantId,
                kind,
                context
            });
            if (status === "granted" && __privateGet(this, _async) && this.store.rewardGrant) {
                const at = this.now();
                return __privateMethod(this, _Meta_instances, commitAsync_fn).call(this, value, status, true, this.levelCount, raw => this.store.rewardGrant.commit(raw, at, grantId))
            }
            return status === "granted" ? __privateMethod(this, _Meta_instances, commit_fn).call(this, value, status) : status
        })
    }
    ensureToolsFreeOnce() {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => this.s.toolsFreeGranted === true ? false : __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
            toolsFreeGranted: true,
            toolsFree: __spreadProps(__spreadValues({}, this.s.toolsFree), {
                take_out: 1,
                clear: 1,
                eagle_eye: 1,
                erase: 1
            })
        }), true))
    }
    toolFreeCredits(kind) {
        var _a, _b;
        return (_b = (_a = this.s.toolsFree) == null ? void 0 : _a[kind]) != null ? _b : 0
    }
    consumeToolFree(kind, apply, capture, target = null) {
        return this.consumeAdReward(kind, apply, capture, target, true)
    }
    adCredits(kind) {
        var _a, _b;
        return (_b = (_a = this.s.adCredits) == null ? void 0 : _a[kind]) != null ? _b : 0
    }
    hasPermanentNextBoxPreview() {
        return this.s.permanentNextBoxPreview === true
    }
    nextBoxPreviewUnlocked() {
        var _a;
        return this.hasPermanentNextBoxPreview() || ((_a = this.activeGame) == null ? void 0 : _a.nextBoxPreviewUnlocked) === true
    }
    propUsed(kind) {
        var _a;
        return ((_a = this.s.propsUsed) == null ? void 0 : _a[kind]) === true
    }
    paidPropAcquired(kind) {
        var _a;
        return ((_a = this.s.propsPaidAcquired) == null ? void 0 : _a[kind]) === true
    }
    markPropUsed(kind) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            if (!this.propUsed(kind)) return __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                propsUsed: __spreadProps(__spreadValues({}, this.s.propsUsed), {
                    [kind]: true
                })
            }))
        })
    }
    propGuideSeen(kind) {
        var _a;
        return this.propUsed(kind) || ((_a = this.s.propsGuided) == null ? void 0 : _a[kind]) === true
    }
    markPropGuideSeen(kind) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            if (!(!PROP_AD_KINDS.includes(kind) || this.propGuideSeen(kind))) return __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                propsGuided: __spreadProps(__spreadValues({}, this.s.propsGuided), {
                    [kind]: true
                })
            }))
        })
    }
    consumeAdReward(kind, apply = () => true, capture = null, target = null, free = false) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a, _b, _c;
            if ((free ? this.toolFreeCredits(kind) : this.adCredits(kind)) <= 0) return false;
            const before = kind !== "energy" && typeof capture == "function" ? capture() : null,
                active = this.activeGame;
            if ((active == null ? void 0 : active.pendingApply) || kind === "erase" && ((target == null ? void 0 : target.sessionId) !== (active == null ? void 0 : active.id) || !Number.isSafeInteger(target == null ? void 0 : target.uid) || target.uid < 0)) return false;
            const recoverable = (before == null ? void 0 : before.stage) && active && before.id === active.id && before.level === active.level;
            if (__privateGet(this, _async) && kind !== "energy" && !recoverable) return false;
            const previous = this.s,
                balanceKey = free ? "toolsFree" : "adCredits",
                next = __spreadProps(__spreadValues({}, previous), {
                    [balanceKey]: __spreadProps(__spreadValues({}, previous[balanceKey]), {
                        [kind]: ((_b = (_a = previous[balanceKey]) == null ? void 0 : _a[kind]) != null ? _b : 0) - 1
                    })
                });
            if (recoverable && (next.activeGame = __spreadProps(__spreadValues({}, active), {
                    stage: before.stage,
                    colors: before.colors,
                    analytics: before.analytics,
                    content: (_c = active.content) != null ? _c : before.content == null ? null : JSON.parse(JSON.stringify(before.content)),
                    pendingApply: kind,
                    pendingSource: free ? "free" : "credit",
                    pendingTarget: target == null ? null : JSON.parse(JSON.stringify(target))
                })), kind === "energy") {
                const {
                    energy,
                    energyAt
                } = __privateGet(this, _async) ? __privateMethod(this, _Meta_instances, energyState_fn).call(this) : previous;
                next.energy = energy + Math.min(this.cfg.energyPerAd, Math.max(0, this.cfg.energyMax - energy)), next.energyAt = energyAt
            }
            if (__privateGet(this, _async)) return __privateMethod(this, _Meta_instances, consumeAsync_fn).call(this, next, previous, recoverable, apply, capture);
            if (__privateMethod(this, _Meta_instances, commit_fn).call(this, next), apply() === false) {
                const refund = recoverable ? __spreadProps(__spreadValues({}, previous), {
                    activeGame: __spreadProps(__spreadValues({}, previous.activeGame), {
                        pendingAd: null,
                        pendingApply: null,
                        pendingSource: null,
                        pendingTarget: null
                    })
                }) : previous;
                return __privateMethod(this, _Meta_instances, commit_fn).call(this, refund, false)
            }
            return recoverable && this.completeGameReward(capture(), true), true
        })
    }
    completeGameReward(checkpoint, applied) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => __privateMethod(this, _Meta_instances, completeGameReward_fn).call(this, checkpoint, applied))
    }
    starsFor(elapsedSec, itemCount, starRule = "control") {
        return starCountFor(elapsedSec, itemCount, this.cfg, starRule)
    }
    win(level, elapsedSec, itemCount, starRule = "control", sourceLevel, albumContext) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => __privateMethod(this, _Meta_instances, recordWin_fn).call(this, level, elapsedSec, itemCount, starRule, sourceLevel, albumContext))
    }
    settleLegacyVc20Win(id, {
        confirmPhoto = false
    } = {}) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            var _a, _b, _c, _d, _e, _f;
            const active = this.activeGame,
                win = (active == null ? void 0 : active.id) === id ? legacyVc20Win(active) : null;
            if (!win) return null;
            const {
                photo
            } = win, awaitsPhoto = photo && ["available", "preview"].includes(photo.phase);
            if (awaitsPhoto && confirmPhoto !== true) return null;
            const refund = active.pendingApply != null ? legacyVc20RewardDebit(active) : null;
            if (active.pendingApply != null && !refund) return null;
            let previous = preserveEagle(this.s);
            if (refund) {
                const {
                    field,
                    kind
                } = refund;
                previous = __spreadProps(__spreadValues({}, previous), {
                    [field]: __spreadProps(__spreadValues({}, previous[field]), {
                        [kind]: ((_b = (_a = previous[field]) == null ? void 0 : _a[kind]) != null ? _b : 0) + 1
                    }),
                    activeGame: __spreadProps(__spreadValues({}, active), {
                        pendingApply: null
                    })
                })
            }
            const rule = ((_d = (_c = active.config) == null ? void 0 : _c.assignments) == null ? void 0 : _d[STAR_RATING_EXPERIMENT]) === "treatment" ? STAR_RATING_PRESET : "control",
                albumContext = photo ? {
                    sessionId: (_f = (_e = active.analytics) == null ? void 0 : _e.id) != null ? _f : id,
                    confirmedPhoto: photo.phase === "confirmed" || awaitsPhoto && confirmPhoto === true ? photo.id : null
                } : void 0;
            return __privateMethod(this, _Meta_instances, recordWin_fn).call(this, win.level, win.elapsed, win.itemCount, rule, win.sourceLevel, albumContext, previous)
        })
    }
    saveWeekly(weekly) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            const next = mergeWeekly(this.s.weekly, weekly);
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                weekly: next
            }), true)
        })
    }
    grantWeekly(weekly, hearts) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            const next = mergeWeekly(this.s.weekly, weekly),
                {
                    energy,
                    energyAt
                } = __privateGet(this, _async) ? __privateMethod(this, _Meta_instances, energyState_fn).call(this) : (this.energy(), this.s),
                added = Math.min(Math.max(0, hearts | 0), Math.max(0, REWARD_ENERGY_CAP - energy)),
                value = __spreadProps(__spreadValues({}, this.s), {
                    weekly: next,
                    energy: energy + added,
                    energyAt: energy + added >= this.cfg.energyMax ? this.now() : energyAt
                });
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, value, added)
        })
    }
    markMemoryPhotoViewed(id) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            const previous = this.s,
                album = previous.memoryAlbum;
            if (!albumSnapshot(album).photos.some(photo => photo.id === id && !photo.viewed)) return false;
            const memoryAlbum = __spreadProps(__spreadValues({}, album), {
                photos: album.photos.map(photo => photo.id === id ? __spreadProps(__spreadValues({}, photo), {
                    viewed: true
                }) : photo)
            });
            return __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, previous), {
                memoryAlbum
            }), true)
        })
    }
    get pendingLevelBeacons() {
        var _a, _b;
        return (_b = (_a = beaconProgress(this.s)) == null ? void 0 : _a.pending) != null ? _b : {}
    }
    ackLevelBeacon(name, eventId) {
        return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
            const b = beaconProgress(this.s);
            if (!(b == null ? void 0 : b.pending[name]) || b.pending[name].beacon_event_id !== eventId) return false;
            const pending = __spreadValues({}, b.pending);
            return delete pending[name], __privateMethod(this, _Meta_instances, commit_fn).call(this, __spreadProps(__spreadValues({}, this.s), {
                levelBeacons: __spreadProps(__spreadValues({}, b), {
                    pending
                })
            }), true)
        })
    }
    get level() {
        return this.s.level
    }
    get maxLevel() {
        return this.s.maxLevel
    }
    starsOf(level) {
        var _a;
        return (_a = this.s.stars[level]) != null ? _a : 0
    }
    bestOf(level) {
        var _a;
        return (_a = this.s.best[level]) != null ? _a : null
    }
}
_async = new WeakMap;
_writerDone = new WeakMap;
_recoveryRequired = new WeakMap;
_startedWithoutProgress = new WeakMap;
_Meta_instances = new WeakSet;
save_fn = function(critical = true) {
    this.store.set(META_SAVE_KEY, JSON.stringify(persistentState(this.s)), critical)
};
modify_fn = function(action) {
    return __privateGet(this, _async) ? __privateMethod(this, _Meta_instances, modifyAsync_fn).call(this, action) : action()
};
modifyAsync_fn = async function(action) {
    if (__privateGet(this, _writerDone)) throw storageError("storage_busy");
    if (__privateGet(this, _recoveryRequired)) throw storageError("recovery_required");
    let release;
    __privateSet(this, _writerDone, new Promise(resolve => {
        release = resolve
    }));
    try {
        return await action()
    } finally {
        __privateSet(this, _writerDone, null), release()
    }
};
freshTransferRevision_fn = function() {
    var _b, _c;
    const s = this.s,
        _a = s,
        {
            achievements
        } = _a,
        withoutAchievements = __objRest(_a, ["achievements"]);
    if (!__privateGet(this, _startedWithoutProgress) || this.recoveryRequired || s.level !== 1 || s.maxLevel !== 1 || s.energy !== this.cfg.energyMax || !s.stars || !s.best || !s.propsPaidAcquired || Object.keys(s.stars).length || Object.keys(s.best).length || Object.keys(s.propsPaidAcquired).length || Object.hasOwn(s, "contentCatalogCount") && s.contentCatalogCount !== this.levelCount || Object.keys(withoutAchievements).some(key => !["levelSequence", "level", "maxLevel", "stars", "best", "energy", "energyAt", "propsPaidAcquired", "initialHearts", "contentCatalogCount", "currentCatalogRevision", "catalogReset", "bundledLevelUpdates", "levelContentPins"].includes(key)) || Object.keys((_b = s.levelContentPins) != null ? _b : {}).length || s.catalogReset && (s.catalogReset.previousActiveGame !== null || Object.keys(s.catalogReset.previousPins).length) || !emptyBundledLevelHistory(s.bundledLevelUpdates) || Object.hasOwn(s, "achievements") && (!validAchievements(achievements) || !isDeepStrictEqual(achievements, migrateLegacyAchievements(withoutAchievements, {
            timezone: achievements.timezone
        })))) return null;
    const comparable = value => {
            if (__privateGet(this, _async)) return value;
            let result = value.energy === this.cfg.energyMax ? __spreadProps(__spreadValues({}, value), {
                energyAt: 0
            }) : value;
            const stamp = result.androidSave;
            if (!Object.hasOwn(s, "androidSave") && (stamp == null ? void 0 : stamp.scope) === "player" && Number.isSafeInteger(stamp.revision) && stamp.revision > 0 && Object.keys(stamp).length === 2) {
                const _a2 = result,
                    {
                        androidSave
                    } = _a2,
                    progress = __objRest(_a2, ["androidSave"]);
                result = progress
            }
            return result
        },
        state = comparable(s),
        raw = (_c = this.store.get(META_SAVE_KEY)) != null ? _c : null;
    if (raw !== null) try {
        if (!isDeepStrictEqual(state, comparable(withPaidPropHistory(JSON.parse(raw))))) return null
    } catch {
        return null
    }
    return JSON.stringify([state, raw])
};
hasPendingFailureReward_fn = function(active) {
    return hasPendingFailedGameReward(active)
};
commit_fn = function(next, result, critical = true, levelCount = this.levelCount) {
    if (next = preserveEagle(__spreadValues(__spreadValues({}, preserveEagle(this.s)), next)), __privateGet(this, _async)) return __privateMethod(this, _Meta_instances, commitAsync_fn).call(this, next, result, critical, levelCount);
    const previous = this.s,
        previousCount = this.levelCount;
    this.s = next, this.levelCount = levelCount;
    try {
        __privateMethod(this, _Meta_instances, save_fn).call(this, critical)
    } catch (error) {
        throw this.s = previous, this.levelCount = previousCount, error
    }
    return result
};
commitAsync_fn = async function(next, result, critical, levelCount, write) {
    const durable = persistentState(next, true),
        raw = JSON.stringify(durable),
        snapshot = JSON.parse(durable === next ? raw : JSON.stringify(next));
    try {
        write ? await write(raw) : await this.store.set(META_SAVE_KEY, raw, critical)
    } catch (error) {
        throw __privateSet(this, _recoveryRequired, true), error
    }
    return this.s = snapshot, this.levelCount = levelCount, result
};
energyState_fn = function() {
    const {
        energyMax,
        energyRecoverSec
    } = this.cfg;
    let {
        energy,
        energyAt
    } = this.s;
    const t = this.now();
    if (energy >= energyMax) energyAt = t;
    else {
        const gained = Math.floor((t - energyAt) / 1e3 / energyRecoverSec);
        gained > 0 && (energy = Math.min(energyMax, energy + gained), energyAt = energy >= energyMax ? t : energyAt + gained * energyRecoverSec * 1e3)
    }
    const nextIn = energy >= energyMax ? null : Math.ceil(energyRecoverSec - (t - energyAt) / 1e3);
    return {
        energy,
        energyAt,
        max: energyMax,
        nextIn
    }
};
saveCheckpoint_fn = function(checkpoint, attemptsRaw) {
    return __privateMethod(this, _Meta_instances, modify_fn).call(this, () => {
        var _a, _b, _c, _d, _e, _f, _g, _h, _i, _j, _k, _l, _m, _n, _o, _p, _q, _r;
        const active = this.activeGame;
        if (!active || active.pendingApply || (checkpoint == null ? void 0 : checkpoint.id) !== active.id || checkpoint.level !== active.level) return false;
        const initialAttempt = attemptsRaw !== void 0,
            preview = active.pendingNextBoxPreviewAd;
        if (initialAttempt && (active.analytics != null || active.pendingAd != null || preview != null && (!PREVIEW_AD_KINDS.includes(preview.kind) || typeof preview.actionId != "string" || !preview.actionId) || !((_a = checkpoint.stage) == null ? void 0 : _a.game) || ((_b = checkpoint.analytics) == null ? void 0 : _b.level) !== active.level || typeof checkpoint.analytics.id != "string" || !checkpoint.analytics.id || !Number.isSafeInteger(checkpoint.analytics.attempt) || checkpoint.analytics.attempt < 1)) return false;
        const next = __spreadValues({}, active);
        for (const k of ["stage", "colors", "analytics", "config", "achievements"]) Object.hasOwn(checkpoint, k) && (next[k] = checkpoint[k]);
        if (((_c = next.config) == null ? void 0 : _c.levelDelivery) !== ((_d = active.config) == null ? void 0 : _d.levelDelivery)) throw storageError("invalid_level_delivery");
        if (((_e = next.config) == null ? void 0 : _e.deliverySortGroups) !== ((_f = active.config) == null ? void 0 : _f.deliverySortGroups)) throw storageError("invalid_delivery_sort_groups");
        const frozenOutline = outlineGeometryOf(active);
        if (!sameOutlineGeometry((_g = next.config) == null ? void 0 : _g.outlineGeometry, frozenOutline) || next.stage && !sameOutlineGeometry(next.stage.outlineGeometry, frozenOutline)) throw storageError("invalid_outline_geometry");
        if (frozenOutline !== void 0 && (next.config = __spreadProps(__spreadValues({}, next.config), {
                outlineGeometry: frozenOutline
            })), ((_h = next.config) == null ? void 0 : _h.deliveryArt) !== ((_i = active.config) == null ? void 0 : _i.deliveryArt)) throw storageError("invalid_delivery_art");
        active.content == null && checkpoint.content != null && (next.content = JSON.parse(JSON.stringify(checkpoint.content))), active.contentDecision == null && checkpoint.contentDecision != null && (next.contentDecision = JSON.parse(JSON.stringify(checkpoint.contentDecision)));
        const existingPin = this.contentPinOf(active.level);
        let frozenAppend = Object.hasOwn(active, "appendAttribution") ? active.appendAttribution : existingPin == null ? void 0 : existingPin.appendAttribution;
        if (frozenAppend === void 0 && ((_k = (_j = active.analytics) == null ? void 0 : _j.attribution) == null ? void 0 : _k.append_round)) {
            const {
                append_round,
                append_arm
            } = active.analytics.attribution;
            validAppendAttribution({
                append_round,
                append_arm
            }) && (frozenAppend = {
                append_round,
                append_arm
            })
        }
        if (frozenAppend !== void 0 && (next.appendAttribution = JSON.parse(JSON.stringify(frozenAppend))), (_l = next.analytics) == null ? void 0 : _l.attribution) {
            const attribution = __spreadValues({}, next.analytics.attribution);
            delete attribution.append_round, delete attribution.append_arm, (frozenAppend == null ? void 0 : frozenAppend.append_round) && Object.assign(attribution, {
                append_round: frozenAppend.append_round,
                append_arm: frozenAppend.append_arm
            }), next.analytics = __spreadProps(__spreadValues({}, next.analytics), {
                attribution
            })
        }
        if (JSON.stringify(next) === JSON.stringify(active)) return true;
        const previous = this.s,
            value = __spreadProps(__spreadValues({}, previous), {
                activeGame: next
            });
        if (next.achievements && (value.achievements = recordAchievementCheckpoint((_m = previous.achievements) != null ? _m : migrateLegacyAchievements(previous, {
                timezone: "Asia/Shanghai",
                now: this.now()
            }), next.achievements)), next.content && next.contentDecision) {
            const prior = this.contentPinOf(next.level),
                frozen = Object.hasOwn(prior != null ? prior : {}, "appendAttribution") ? prior.appendAttribution : next.appendAttribution;
            value.levelContentPins = __spreadProps(__spreadValues({}, previous.levelContentPins), {
                [next.level]: __spreadValues(__spreadValues(__spreadValues(__spreadProps(__spreadValues({}, prior), {
                    level: next.level,
                    content: next.content,
                    contentDecision: next.contentDecision
                }), ((_n = next.config) == null ? void 0 : _n.levelDelivery) === void 0 ? {} : {
                    levelDelivery: next.config.levelDelivery
                }), frozenOutline === void 0 ? {} : {
                    outlineGeometry: JSON.parse(JSON.stringify(frozenOutline))
                }), frozen === void 0 ? {} : {
                    appendAttribution: mergeAppendAttribution(prior == null ? void 0 : prior.appendAttribution, frozen)
                })
            })
        }
        if (initialAttempt) return __privateMethod(this, _Meta_instances, commitAsync_fn).call(this, value, true, true, this.levelCount, raw => this.store.initialAttempt.commit(raw, attemptsRaw));
        const failed = ((_p = (_o = active.stage) == null ? void 0 : _o.game) == null ? void 0 : _p.state) !== "fail" && ((_r = (_q = next.stage) == null ? void 0 : _q.game) == null ? void 0 : _r.state) === "fail" && (active.lifeRule === LIFE_FAIL_COST || hasPendingGameReward(next));
        return __privateMethod(this, _Meta_instances, commit_fn).call(this, value, true, failed || active.contentDecision == null && next.contentDecision != null)
    })
};
consumeAsync_fn = async function(next, previous, recoverable, apply, capture) {
    await __privateMethod(this, _Meta_instances, commit_fn).call(this, next);
    try {
        const applied = apply();
        if (typeof(applied == null ? void 0 : applied.then) == "function") throw Promise.resolve(applied).catch(() => {}), new Error("async_reward_application");
        if (recoverable) {
            const checkpoint = applied === false ? this.activeGame : capture();
            if (!(checkpoint == null ? void 0 : checkpoint.stage) || !await __privateMethod(this, _Meta_instances, completeGameReward_fn).call(this, checkpoint, applied !== false)) throw new Error("invalid_reward_checkpoint")
        } else applied === false && await __privateMethod(this, _Meta_instances, commit_fn).call(this, previous);
        return applied !== false
    } catch (error) {
        throw __privateSet(this, _recoveryRequired, true), error
    }
};
completeGameReward_fn = function(checkpoint, applied) {
    var _a, _b, _c, _d;
    const active = this.activeGame;
    if (!(active == null ? void 0 : active.pendingApply) || (checkpoint == null ? void 0 : checkpoint.id) !== active.id || checkpoint.level !== active.level || __privateGet(this, _async) && (!checkpoint.stage || typeof applied != "boolean")) return false;
    const previous = this.s,
        next = __spreadProps(__spreadValues({}, previous), {
            activeGame: __spreadProps(__spreadValues(__spreadProps(__spreadValues({}, active), {
                stage: checkpoint.stage,
                colors: checkpoint.colors,
                analytics: checkpoint.analytics,
                content: (_a = active.content) != null ? _a : checkpoint.content == null ? null : JSON.parse(JSON.stringify(checkpoint.content))
            }), checkpoint.achievements ? {
                achievements: checkpoint.achievements
            } : {}), {
                pendingAd: null,
                pendingApply: null,
                pendingSource: null,
                pendingTarget: null
            })
        });
    if (next.activeGame.achievements && (next.achievements = recordAchievementCheckpoint((_b = previous.achievements) != null ? _b : migrateLegacyAchievements(previous, {
            timezone: "Asia/Shanghai",
            now: this.now()
        }), next.activeGame.achievements)), applied)(active.pendingApply === "take_out" || PROP_AD_KINDS.includes(active.pendingApply)) && (next.propsUsed = __spreadProps(__spreadValues({}, previous.propsUsed), {
        [active.pendingApply]: true
    }));
    else {
        const key = active.pendingSource === "free" ? "toolsFree" : "adCredits";
        next[key] = __spreadProps(__spreadValues({}, previous[key]), {
            [active.pendingApply]: ((_d = (_c = previous[key]) == null ? void 0 : _c[active.pendingApply]) != null ? _d : 0) + 1
        })
    }
    return __privateMethod(this, _Meta_instances, commit_fn).call(this, next, true)
};
recordWin_fn = function(level, elapsedSec, itemCount, starRule, sourceLevel, albumContext, previous = this.s) {
    var _a, _b, _c, _d, _e;
    if ((_a = previous.activeGame) == null ? void 0 : _a.pendingApply) throw storageError("pending_reward_recovery");
    const stars = this.starsFor(elapsedSec, itemCount, starRule),
        previousStars = previous.stars[level],
        firstClear = previousStars == null,
        t = Math.ceil(elapsedSec),
        newBest = previous.best[level] == null || t < previous.best[level],
        rule = (_b = this.activeGame) == null ? void 0 : _b.lifeRule,
        improvesStars = firstClear || stars > previousStars,
        experimentReward = rule === "win_plus_2" ? 2 : rule === "win_plus_1" ? 1 : 0,
        winReward = experimentReward || ((_c = this.cfg.energyRewardWin) != null ? _c : 0),
        reward = improvesStars ? winReward : 0,
        {
            energy,
            energyAt = previous.energyAt
        } = __privateGet(this, _async) ? __privateMethod(this, _Meta_instances, energyState_fn).call(this) : reward ? this.energy() : previous,
        added = experimentReward ? reward : Math.min(reward, Math.max(0, this.cfg.energyMax - energy)),
        best = newBest ? t : previous.best[level],
        next = Math.min(level + 1, Math.max(this.levelCount, level)),
        memoryAlbum = albumContext ? mergeMemoryAlbum(previous.memoryAlbum, advanceMemoryAlbum(previous.memoryAlbum, {
            level,
            firstClear,
            sessionId: albumContext.sessionId,
            confirmedPhoto: albumContext.confirmedPhoto,
            now: this.now()
        })) : previous.memoryAlbum,
        levelBeacons = advanceLevelBeacons(previous, resolveLevelBeaconSource(level, sourceLevel), this.now, newId),
        value = __spreadProps(__spreadValues(__spreadProps(__spreadValues(__spreadValues(__spreadValues({}, previous), memoryAlbum ? {
            memoryAlbum
        } : {}), levelBeacons ? {
            levelBeacons
        } : {}), {
            activeGame: null,
            energy: energy + added,
            energyAt
        }), improvesStars ? {
            starsReachedAt: Math.max(Number.isSafeInteger(previous.starsReachedAt) ? previous.starsReachedAt : 0, Math.max(0, Math.floor(this.now())))
        } : {}), {
            stars: __spreadProps(__spreadValues({}, previous.stars), {
                [level]: Math.max(previousStars != null ? previousStars : 0, stars)
            }),
            best: __spreadProps(__spreadValues({}, previous.best), {
                [level]: best
            }),
            maxLevel: Math.max(previous.maxLevel, next),
            level: this.levelCount < ((_d = previous.contentCatalogCount) != null ? _d : this.levelCount) ? Math.max(previous.level, next) : next
        });
    return previous.achievements && ((_e = previous.activeGame) == null ? void 0 : _e.level) === level && previous.activeGame.achievements && (value.achievements = recordAchievementWin(previous.achievements, previous.activeGame.achievements, {
        stars,
        previousStars: null,
        now: this.now()
    })), previous.levelContentPins && (value.levelContentPins = __spreadValues({}, previous.levelContentPins), delete value.levelContentPins[level]), __privateMethod(this, _Meta_instances, commit_fn).call(this, value, __spreadValues(__spreadValues({
        stars,
        best,
        newBest,
        next,
        firstClear
    }, albumContext && memoryAlbum ? {
        memoryAlbum
    } : {}), added > 0 ? {
        energyAdded: added
    } : {}))
};
export {
    LIFE_FAIL_COST,
    META,
    META_SAVE_KEY,
    Meta,
    REWARD_ENERGY_CAP,
    discardFailedGame,
    hasPendingFailedGameReward2 as hasPendingFailedGameReward,
    isPendingRevival,
    newId
};