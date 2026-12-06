//! Day 4 — the shortest period of each line (p1), and of the whole input with
//! newlines removed (p2). '?' is a wildcard that never conflicts.

use std::time::Instant;

use aoc2026::{bench, inputs};

const INPUT: &str = inputs::DAY04;

fn day04(data: &str) -> usize {
    // Per-line: shortest period; accumulate over all lines.
    data.lines()
        .filter(|line| !line.is_empty())
        .map(|line| period(line.as_bytes()))
        .sum()
}

/// One big line: newlines removed.
fn day04p2(data: &str) -> usize {
    period(data.replace('\n', "").as_bytes())
}

/// Smallest period `len` such that every fixed char at index i forces the same
/// char at i+len, i+2*len, ... ('?' is a wildcard and never conflicts).
fn period(line: &[u8]) -> usize {
    (1..=line.len())
        .find(|&len| {
            line.iter().enumerate().all(|(i, &c)| {
                c == b'?'
                    || (i + len..line.len())
                        .step_by(len)
                        .all(|j| line[j] == b'?' || line[j] == c)
            })
        })
        .unwrap_or(line.len())
}

/// Run both parts on the puzzle input, print the answers with their wall time,
/// then hand each part to the shared benchmark harness.
fn main() {
    let start = Instant::now();
    let result_p1 = day04(INPUT);
    let after_p1 = Instant::now();
    let p1_time = start.elapsed().as_nanos();
    let result_p2 = day04p2(INPUT);
    let p2_time = after_p1.elapsed().as_nanos();
    println!("day04 p1: {result_p1} in {p1_time}ns");
    println!("day04 p2: {result_p2} in {p2_time}ns");
    bench::run("day04 p1", || day04(INPUT));
    bench::run("day04 p2", || day04p2(INPUT));
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn day04_test() {
        assert_eq!(day04("rgbrgbrgbr"), 3);
        assert_eq!(day04("?rv"), 2);
        assert_eq!(day04("o??v???y"), 5);
        assert_eq!(day04("??bg?v??"), 4);
        assert_eq!(day04("??b?????"), 1);
        assert_eq!(day04("???"), 1);
    }

    #[test]
    fn day04p2_test() {
        assert_eq!(
            day04p2("rro???g?g?????r???????g???yy?v?o???vb?g???y??v?or????r?o????????r??v?r"),
            16
        );
    }
}
