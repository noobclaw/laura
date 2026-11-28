const ORDER_SLOTS = 3,
    ORDER_OPEN = 2,
    BUFFER_SLOTS = 7,
    BUFFER_OPEN = 5,
    COVER_CONTACT_MIN = .01,
    COVER_BLOCK_MIN = .045,
    COVER_EXACT_LIMIT = 2,
    HINT_IDLE_SECONDS = 15,
    HINT_TIMES = 3,
    CLEAR_COUNT = 3,
    EAGLE_MAX = 5,
    typeOf = id => parseInt(id.split("-")[0], 10),
    sortTypeOf = pose => {
        var _a;
        return (_a = pose.sortType) != null ? _a : typeOf(pose.id)
    };
export {
    BUFFER_OPEN,
    BUFFER_SLOTS,
    CLEAR_COUNT,
    COVER_BLOCK_MIN,
    COVER_CONTACT_MIN,
    COVER_EXACT_LIMIT,
    EAGLE_MAX,
    HINT_IDLE_SECONDS,
    HINT_TIMES,
    ORDER_OPEN,
    ORDER_SLOTS,
    sortTypeOf,
    typeOf
};