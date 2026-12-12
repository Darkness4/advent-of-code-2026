//! Shared number scanning for the day solvers.

/// signed scans an optionally signed integer (`-91`, `+17`, `123`), advancing
/// idx past it; returns zero when there are no digits (well-formed input).
pub fn signed(comptime T: type, data: []const u8, idx: *usize) T {
    var neg = false;
    if (idx.* < data.len and data[idx.*] == '-') {
        neg = true;
        idx.* += 1;
    } else if (idx.* < data.len and data[idx.*] == '+') {
        idx.* += 1;
    }
    const v = number(T, data, idx) orelse 0;
    return if (neg) -v else v;
}

/// number scans a number in a string. Much more efficient than std.fmt.parseInt
/// since we ignore '-' and other characters that could define a number (like hex, etc...).
/// A very naive implementation, yet the fastest for Advent of Code.
/// Sign handling lives in [signed].
pub fn number(comptime T: type, data: []const u8, idx: *usize) ?T {
    if (idx.* >= data.len) return null;
    var char = data[idx.*];
    if (char < '0' or char > '9') return null;
    // Peel the first digit so the loop body has no optional branch.
    var v: T = char - '0';
    while (true) {
        idx.* += 1;
        if (idx.* >= data.len) return v;
        char = data[idx.*];
        if (char < '0' or char > '9') return v;
        v = v * 10 + (char - '0');
    }
}