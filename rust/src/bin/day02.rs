//! Day 2 — the colour cycle `roygbv`: p1 counts the steps to spell the input,
//! p2 spells the input sorted into the legend's reverse order.

use std::time::Instant;

use aoc2026::{bench, inputs};

const INPUT: &str = inputs::DAY02;

/// The colour cycle; its length is the modulus for p1.
const PATTERN: &[u8] = b"roygbv";

fn day02(data: &str) -> usize {
    let bytes = data.as_bytes();
    let mut steps = 0;
    let mut cursor = 0;
    for &c in bytes {
        let target = PATTERN
            .iter()
            .position(|&p| p == c)
            .expect("every byte is a colour of the legend");
        let dist = (target + PATTERN.len() - cursor) % PATTERN.len();
        steps += if dist == 0 { PATTERN.len() } else { dist };
        cursor = target;
    }
    steps
}

/// Re-sort the input into the legend's reverse order (`rvbgyo`) and re-run p1
/// on it; that is what the second half of the puzzle asks for.
fn day02p2(data: &str) -> usize {
    let bytes = data.as_bytes();
    let mut counts = [0usize; 256];
    for &c in bytes {
        counts[c as usize] += 1;
    }

    let mut sorted = Vec::with_capacity(bytes.len());
    for &c in b"rvbgyo" {
        sorted.extend(std::iter::repeat(c).take(counts[c as usize]));
    }

    day02(std::str::from_utf8(&sorted).expect("sorted bytes are ascii"))
}

/// Run both parts on the puzzle input, print the answers with their wall time,
/// then hand each part to the shared benchmark harness.
fn main() {
    // The input file ends with a newline, which is not part of the puzzle.
    let input = INPUT.trim_end_matches('\n');

    let start = Instant::now();
    let result_p1 = day02(input);
    let after_p1 = Instant::now();
    let p1_time = start.elapsed().as_nanos();
    let result_p2 = day02p2(input);
    let p2_time = after_p1.elapsed().as_nanos();
    println!("day02 p1: {result_p1} in {p1_time}ns");
    println!("day02 p2: {result_p2} in {p2_time}ns");
    bench::run("day02 p1", || day02(input));
    bench::run("day02 p2", || day02p2(input));
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn day02_test() {
        assert_eq!(day02("obbvb"), 16);
        assert_eq!(day02("roygbv"), 11);
        assert_eq!(day02("vbgyor"), 30);
        assert_eq!(day02("vvvvvv"), 35);
    }

    #[test]
    fn day02p2_test() {
        assert_eq!(day02p2("rybryb"), 32);
        assert_eq!(day02p2("vrvbvg"), 33);
        assert_eq!(day02p2("groovyyoyo"), 55);
        assert_eq!(day02p2("roygbvroygbvroygbv"), 103);
    }
}
