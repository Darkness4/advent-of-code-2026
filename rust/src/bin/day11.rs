//! Day 11 — sprawling warehouse.
//!
//! The logistics software is a single-accumulator program: `acc = acc + X`
//! or `acc = X - acc`, each optionally guarded by `if acc < Y` / `if acc > Y`.
//! Part one: start at item 2026, run the program top to bottom, report the
//! final accumulator.

use std::time::Instant;

use aoc2026::inputs;

pub const INPUT: &str = inputs::DAY11;

struct Inst {
    x: i64,
    sub: bool, // true: acc = x - acc; false: acc = acc + x
    cond: bool,
    gt: bool, // guard kind: true `acc > y`, false `acc < y`
    y: i64,
}

fn parse(line: &str) -> Inst {
    let body = &line["acc = ".len()..];
    let mut inst = Inst { x: 0, sub: false, cond: false, gt: false, y: 0 };
    let b = match body.find(" if ") {
        Some(i) => {
            inst.cond = true;
            let c = &body[i + 4..];
            inst.gt = c.as_bytes()[4] == b'>';
            inst.y = c[5..].trim().parse().unwrap();
            &body[..i]
        }
        None => body,
    };
    if let Some(x) = b.strip_prefix("acc + ") {
        inst.x = x.parse().unwrap();
    } else {
        inst.sub = true;
        inst.x = b[..b.len() - " - acc".len()].parse().unwrap();
    }
    inst
}

pub fn day11(input: &str) -> i64 {
    let mut acc: i64 = 2026;
    for line in input.lines() {
        if line.is_empty() {
            continue;
        }
        let inst = parse(line);
        if inst.cond {
            let ok = if inst.gt { acc > inst.y } else { acc < inst.y };
            if !ok {
                continue;
            }
        }
        acc = if inst.sub { inst.x - acc } else { acc + inst.x };
    }
    acc
}

// ---- Part two: range propagation ----
//
// The program maps an accumulator range to one or two ranges (splitting at the
// guard boundary); propagate a weighted range set forward and merge overlaps,
// then sum the weights of ranges still containing 2026.

#[derive(Clone, Copy)]
struct Range {
    lo: i128,
    hi: i128,
    w: i128,
}

#[derive(Clone, Copy, PartialEq)]
enum Guard {
    None,
    Lt,
    Gt,
}

struct P2Inst {
    sub: bool,
    guard: Guard,
    val: i128,
    comp: i128,
}

fn apply_op(sub: bool, r: Range, v: i128) -> Range {
    if sub {
        Range { lo: v - r.hi, hi: v - r.lo, w: r.w }
    } else {
        Range { lo: r.lo + v, hi: r.hi + v, w: r.w }
    }
}

/// Map one range through one instruction: one range when the guard is uniform
/// over it, otherwise two (split at the guard boundary).
fn single_step(inst: &P2Inst, r: Range, out: &mut [Range; 2]) -> usize {
    match inst.guard {
        Guard::None => {
            out[0] = apply_op(inst.sub, r, inst.val);
            1
        }
        Guard::Lt => {
            if r.hi < inst.comp {
                out[0] = apply_op(inst.sub, r, inst.val);
                1
            } else if r.lo >= inst.comp {
                out[0] = r;
                1
            } else {
                let below = Range { lo: r.lo, hi: inst.comp - 1, w: r.w };
                out[0] = apply_op(inst.sub, below, inst.val);
                out[1] = Range { lo: inst.comp, hi: r.hi, w: r.w };
                2
            }
        }
        Guard::Gt => {
            if r.hi <= inst.comp {
                out[0] = r;
                1
            } else if r.lo >= inst.comp {
                out[0] = apply_op(inst.sub, r, inst.val);
                1
            } else {
                out[0] = Range { lo: r.lo, hi: inst.comp, w: r.w };
                let above = Range { lo: inst.comp + 1, hi: r.hi, w: r.w };
                out[1] = apply_op(inst.sub, above, inst.val);
                2
            }
        }
    }
}

/// Sort by (lo, hi, w) and sweep, summing weights where ranges overlap.
fn merge_ranges(src: &mut Vec<Range>) -> Vec<Range> {
    src.sort_by(|a, b| (a.lo, a.hi, a.w).cmp(&(b.lo, b.hi, b.w)));
    let mut merged: Vec<Range> = Vec::with_capacity(src.len());
    let mut active = src[0];
    let mut i = 1;
    while i < src.len() {
        let next = src[i];
        if next.lo > active.hi {
            merged.push(active);
            active = next;
            i += 1;
            continue;
        }
        if active.lo < next.lo {
            merged.push(Range { lo: active.lo, hi: next.lo - 1, w: active.w });
            active.lo = next.lo;
            continue;
        }
        if active.hi == next.hi {
            active.w += next.w;
            i += 1;
            continue;
        }
        if next.hi < active.hi {
            merged.push(Range { lo: next.lo, hi: next.hi, w: next.w + active.w });
            active.lo = next.hi + 1;
            i += 1;
            continue;
        }
        let end = Range { lo: active.hi + 1, hi: next.hi, w: next.w };
        active.w += next.w;
        merged.push(active);
        active = end;
        i += 1;
    }
    merged.push(active);
    merged
}

fn parse_p2(line: &str) -> P2Inst {
    let i = parse(line);
    P2Inst {
        sub: i.sub,
        guard: if !i.cond { Guard::None } else if i.gt { Guard::Gt } else { Guard::Lt },
        val: i.x as i128,
        comp: i.y as i128,
    }
}

pub fn day11p2(input: &str) -> i128 {
    let insts: Vec<P2Inst> = input.lines().filter(|l| !l.is_empty()).map(parse_p2).collect();
    let mut accs = vec![Range { lo: -(1i128 << 48), hi: 1i128 << 48, w: 1 }];
    let mut buf = [Range { lo: 0, hi: 0, w: 0 }; 2];
    for inst in &insts {
        let mut next = Vec::with_capacity(accs.len() * 2);
        for r in &accs {
            let n = single_step(inst, *r, &mut buf);
            next.extend_from_slice(&buf[..n]);
        }
        accs = merge_ranges(&mut next);
    }
    accs.iter().filter(|r| r.lo <= 2026 && 2026 <= r.hi).map(|r| r.w).sum()
}

fn main() {
    let start = Instant::now();
    let result = day11(INPUT);
    let after_p1 = Instant::now();
    let result_p2 = day11p2(INPUT);
    println!("day11 p1: {result} in {}ns", start.elapsed().as_nanos());
    println!("day11 p2: {result_p2} in {}ns", after_p1.elapsed().as_nanos());
}

#[cfg(test)]
mod tests {
    use super::*;

    // The example from the puzzle statement: item 2026 lands on 3545.
    const EXAMPLE: &str = "\
acc = acc + 48 if acc < 460
acc = 1538 - acc
acc = 2109 - acc if acc > 1055
acc = acc + 513
acc = acc + -8 if acc > 1554
acc = 3937 - acc
acc = 4773 - acc if acc > 2385
acc = acc + 1 if acc > 2380
acc = 4765 - acc if acc < 2382
acc = acc + -1 if acc < 2384
acc = 4769 - acc if acc < 2385
acc = acc + -359
";

    #[test]
    fn example() {
        assert_eq!(day11(EXAMPLE), 3545);
        assert_eq!(day11p2(EXAMPLE), 40);
    }
}