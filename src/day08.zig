//! Advent of Code 2026 — day 8: word pass.
//!
//! The seed is extended by a string algorithm: step N takes the N letters
//! starting at the Nth letter (1-indexed) of the current string and appends
//! them reversed. The password is the slice of the final string at
//! [start-1 .. start-1+len).
//!
//! Each step adds N letters, so after k steps the length is seed.len + k(k+1)/2.
//! For the real input (start 1268, len 16) that is k = 50 steps and a final
//! string of 1283 letters — trivially small, so everything lives in a stack
//! buffer and no allocator is touched.

const std = @import("std");

const input = std.mem.trim(u8, @embedFile("day08.txt"), "\n");

const max_seed = 256;
const max_len = 8192; // seed + enough steps to cover any plausible start/len

/// Parsed puzzle parameters.
const Params = struct {
    seed: [max_seed]u8 = undefined,
    seed_len: usize = 0,
    start: usize = 0, // 1-indexed position of the password's first letter
    len: usize = 0, // password length
};

/// Parse "Seed: <letters>\nPassword start: <n>\nPassword length: <n>".
fn parse(data: []const u8) !Params {
    var p: Params = .{};
    var idx: usize = 0;
    const fields = [_]struct { label: []const u8, is_num: bool }{
        .{ .label = "Seed: ", .is_num = false },
        .{ .label = "Password start: ", .is_num = true },
        .{ .label = "Password length: ", .is_num = true },
    };
    for (fields) |f| {
        if (!std.mem.startsWith(u8, data[idx..], f.label)) return error.BadInput;
        idx += f.label.len;
        if (f.is_num) {
            var v: usize = 0;
            var digits: usize = 0;
            while (idx < data.len and data[idx] >= '0' and data[idx] <= '9') : (idx += 1) {
                v = v * 10 + (data[idx] - '0');
                digits += 1;
            }
            if (digits == 0) return error.BadInput;
            if (std.mem.eql(u8, f.label, "Password start: ")) p.start = v else p.len = v;
        } else {
            while (idx < data.len and std.ascii.isAlphabetic(data[idx])) : (idx += 1) {
                p.seed[p.seed_len] = data[idx];
                p.seed_len += 1;
            }
        }
        while (idx < data.len and data[idx] != '\n') idx += 1; // skip to next line
        if (idx < data.len) idx += 1;
    }
    if (p.seed_len == 0) return error.BadInput;
    return p;
}

/// Extend the seed until the string is at least `need` letters long, then
/// return the password slice. Step N copies s[N-1 .. 2N-1] reversed to the end.
fn extendAndExtract(buf: []u8, p: Params, need: usize) []const u8 {
    @memcpy(buf[0..p.seed_len], p.seed[0..p.seed_len]);
    var len = p.seed_len;
    var n: usize = 1;
    while (len < need) : (n += 1) {
        // Copy the N letters starting at position N (1-indexed), reversed:
        // source indices 2n-2 down to n-1.
        var k: usize = 0;
        while (k < n) : (k += 1) {
            buf[len + k] = buf[2 * n - 2 - k];
        }
        len += n;
    }
    return buf[p.start - 1 .. p.start - 1 + p.len];
}

/// Part 1 — the pass password word.
pub fn day08(allocator: std.mem.Allocator, data: []const u8) ![]const u8 {
    const p = try parse(data);
    const need = p.start - 1 + p.len;
    if (need > max_len) return error.StringTooLong;
    var buf: [max_len]u8 = undefined;
    // The slice points into `buf`, which dies with this frame — copy out.
    const out = try allocator.dupe(u8, extendAndExtract(&buf, p, need));
    return out;
}

/// Part 2 — the pass password word with 100000000000000 added to the start.
///
/// The start is ~10^14, so the full string (same size) cannot be built. But a
/// single letter can be located directly: step k appends block k covering
/// positions sl+(k-1)k/2+1 .. sl+k(k+1)/2 (sl = seed length), and block k is
/// the reverse of source positions k-1 .. 2k-2 (0-indexed). So the letter at
/// position p maps back to source position 2k-2-j, which is < 2k — roughly the
/// square root of p. Recursing shrinks the position by a square root each
/// level, so a ~10^14 position resolves in ~6 levels, bottoming out inside
/// the seed itself.
pub fn day08p2(allocator: std.mem.Allocator, data: []const u8) ![]const u8 {
    const p = try parse(data);
    const start = p.start + 100_000_000_000_000;
    const out = try allocator.alloc(u8, p.len);
    for (0..p.len) |i| {
        out[i] = letterAt(p.seed[0..p.seed_len], start + i);
    }
    return out;
}

/// The letter at 1-indexed position `pos` of the extended string.
pub fn letterAt(seed: []const u8, pos: u64) u8 {
    const sl: u64 = seed.len;
    std.debug.assert(pos > sl);
    const d = pos - sl;
    // Smallest k with sl + k(k+1)/2 >= pos: solve the quadratic, then nudge.
    var k = (1 + @as(u64, @intFromFloat(@sqrt(@as(f64, @floatFromInt(1 + 8 * d))))) ) / 2;
    while (sl + k * (k + 1) / 2 < pos) k += 1;
    while (k > 1 and sl + (k - 1) * k / 2 >= pos) k -= 1;
    const prev = sl + (k - 1) * k / 2; // length before block k
    const j = pos - prev - 1; // 0-indexed offset inside block k
    const src = 2 * k - 2 - j; // 0-indexed source position, < 2k
    if (src < sl) return seed[src];
    return letterAt(seed, src + 1);
}

/// Run the puzzle input and print the answer with its wall time.
/// Static memory pool for the timed region: no heap calls inside it. The only
/// allocations are the two answer strings (≤ max_len bytes each), so 64 KiB is
/// generous. File-scope because a large local would risk the stack.

var pool: [64 * 1024]u8 = undefined;

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    const start = std.Io.Timestamp.now(io, .awake);
    const result = try day08(allocator, input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const result_p2 = try day08p2(allocator, input);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    std.debug.print("day08 p1: {s} in {}ns\n", .{ result, start.durationTo(after_p1).nanoseconds });
    std.debug.print("day08 p2: {s} in {}ns\n", .{ result_p2, after_p1.durationTo(after_p2).nanoseconds });
}

// The example from the puzzle statement: seed abcde, start 60, length 8.
test "day08" {
    const synthetic =
        \\Seed: abcde
        \\Password start: 60
        \\Password length: 8
    ;
    const result = try day08(std.heap.page_allocator, synthetic);
    try std.testing.expectEqualStrings("dceacbed", result);
}

// The part 2 example from the puzzle statement: start 60 + 10^14, length 8.
test "day08p2" {
    const synthetic =
        \\Seed: abcde
        \\Password start: 60
        \\Password length: 8
    ;
    const result = try day08p2(std.heap.page_allocator, synthetic);
    try std.testing.expectEqualStrings("edebcaac", result);
}
