const CATEGORY_MATCH_CAPABILITY = "roomsort-category-match-v1";

function validCategoryMatch(value) {
    if (!value || typeof value != "object" || Array.isArray(value) || value.version !== 1 || !Array.isArray(value.aliases) || !value.aliases.length || value.aliases.length > 512) return false;
    const sources = new Set;
    for (const pair of value.aliases) {
        if (!Array.isArray(pair) || pair.length !== 2 || !pair.every(n => Number.isSafeInteger(n) && n > 0) || pair[0] === pair[1] || sources.has(pair[0])) return false;
        sources.add(pair[0])
    }
    return value.aliases.some(([, target]) => sources.has(target)) ? false : !Object.hasOwn(value, "legacy") || !!value.legacy && typeof value.legacy == "object" && !Array.isArray(value.legacy) && !Object.hasOwn(value.legacy, "categoryMatch")
}

function categoryType(type, match) {
    var _a, _b;
    return (_b = (_a = match == null ? void 0 : match.aliases.find(([source]) => source === type)) == null ? void 0 : _a[1]) != null ? _b : type
}
export {
    CATEGORY_MATCH_CAPABILITY,
    categoryType,
    validCategoryMatch
};