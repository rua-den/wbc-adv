// Source-owned compatibility shim for the exactly audited Emscripten GL
// handle tables. Existing generated wrappers are transformed to call these
// methods rather than bracket indexing. IDs remain globally monotonic.
class WbcSparseGLTable {
    constructor() {
        this.length = 0;
        this.entries = new Map();
        // Half-open initialized-index ranges. Normally exactly one range;
        // unusual out-of-order writes preserve actual array holes.
        this.ranges = [];
        // Preserve non-index numeric property behavior on invalid names.
        this.extra = new Map();
    }

    static index(key) {
        const n = typeof key === "number" ? key : Number(key);
        return Number.isInteger(n) && n >= 0 && n < 4294967295 &&
            (typeof key === "number" || String(n) === key) ? n : -1;
    }

    cover(start, end) {
        if (start >= end) return;
        const ranges = this.ranges;
        const last = ranges[ranges.length - 1];
        if (!last || start > last[1]) {
            ranges.push([start, end]);
            return;
        }
        if (start >= last[0]) {
            last[1] = Math.max(last[1], end);
            return;
        }
        // Only needed for an explicit out-of-order write into an old hole.
        let at = 0;
        while (at < ranges.length && ranges[at][1] < start) at++;
        let stop = at;
        while (stop < ranges.length && ranges[stop][0] <= end) {
            start = Math.min(start, ranges[stop][0]);
            end = Math.max(end, ranges[stop][1]);
            stop++;
        }
        ranges.splice(at, stop - at, [start, end]);
    }

    covered(index) {
        for (let i = this.ranges.length - 1; i >= 0; --i) {
            const range = this.ranges[i];
            if (index >= range[1]) return false;
            if (index >= range[0]) return true;
        }
        return false;
    }

    // Equivalent to the generated allocator's null-fill [length, stop).
    // No per-index work or storage.
    reserve(stop) {
        if (stop > this.length) {
            this.cover(this.length, stop);
            this.length = stop;
        }
    }

    get(key) {
        const index = WbcSparseGLTable.index(key);
        if (index < 0) return this.extra.get(String(key));
        const live = this.entries.get(index);
        if (live !== undefined || this.entries.has(index)) return live;
        return this.covered(index) ? null : undefined;
    }

    set(key, value) {
        const index = WbcSparseGLTable.index(key);
        if (index < 0) {
            this.extra.set(String(key), value);
            return value;
        }
        if (index >= this.length) {
            this.cover(index, index + 1);
            this.length = index + 1;
        } else if (!this.covered(index)) {
            this.cover(index, index + 1);
        }
        // Null is represented by coverage, not a per-name tombstone.
        if (value === null) this.entries.delete(index);
        else this.entries.set(index, value);
        return value;
    }

    remove(key) {
        return this.set(key, null);
    }
}
