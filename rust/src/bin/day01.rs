//! Day 1 — the three most (p1) and least (p2) frequent numbers, multiplied.

use std::collections::BTreeMap;
use std::time::Instant;

use aoc2026::{bench, inputs};

const INPUT: &str = inputs::DAY01;

fn day01(data: &str) -> usize {
    pick(data, false)
}

fn day01p2(data: &str) -> usize {
    pick(data, true)
}

/// Product of the three numbers with the highest (or, with `least`, the lowest)
/// frequency. Ties go to the smallest number, since the BTreeMap is walked in
/// ascending key order and only a strictly better count displaces an entry.
fn pick(data: &str, least: bool) -> usize {
    let mut counts: BTreeMap<u32, usize> = BTreeMap::new();
    for line in data.lines() {
        let n: u32 = line.trim().parse().expect("every line holds one number");
        *counts.entry(n).or_default() += 1;
    }

    let mut ranked: Vec<(u32, usize)> = counts.into_iter().collect();
    ranked.sort_unstable_by(|a, b| {
        if least {
            a.1.cmp(&b.1).then(a.0.cmp(&b.0))
        } else {
            b.1.cmp(&a.1).then(a.0.cmp(&b.0))
        }
    });

    ranked.iter().take(3).map(|&(n, _)| n as usize).product()
}

/// Run both parts on the puzzle input, print the answers with their wall time,
/// then hand each part to the shared benchmark harness.
fn main() {
    let start = Instant::now();
    let result_p1 = day01(INPUT);
    let after_p1 = Instant::now();
    let p1_time = start.elapsed().as_nanos();
    let result_p2 = day01p2(INPUT);
    let p2_time = after_p1.elapsed().as_nanos();
    println!("day01 p1: {result_p1} in {p1_time}ns");
    println!("day01 p2: {result_p2} in {p2_time}ns");
    bench::run("day01 p1", || day01(INPUT));
    bench::run("day01 p2", || day01p2(INPUT));
}

#[cfg(test)]
mod tests {
    use super::*;

    const INPUT_TEST: &str = inputs::DAY01_TEST;

    #[test]
    fn day01_test() {
        assert_eq!(day01(INPUT_TEST), 186276);
    }

    #[test]
    fn day01p2_test() {
        assert_eq!(day01p2(INPUT_TEST), 193050);
    }
}
