const BUFFER_FAILURE_CAPABILITY = "roomsort-buffer-failure-v1",
    rules = Object.freeze({
        control: Object.freeze({
            baseSlots: 5,
            totalSlots: 7,
            failWhenFull: false
        }),
        deadlock_notice: Object.freeze({
            baseSlots: 5,
            totalSlots: 7,
            failWhenFull: false
        }),
        full_fail: Object.freeze({
            baseSlots: 5,
            totalSlots: 7,
            failWhenFull: true
        }),
        full_fail_plus_one: Object.freeze({
            baseSlots: 6,
            totalSlots: 8,
            failWhenFull: true
        })
    }),
    validBufferFailure = value => typeof value == "string" && Object.hasOwn(rules, value),
    bufferFailureRule = (value = "control") => validBufferFailure(value) ? rules[value] : null;
export {
    BUFFER_FAILURE_CAPABILITY,
    bufferFailureRule,
    validBufferFailure
};