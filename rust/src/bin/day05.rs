//! Day 5 — a pocket calculator driven by bracketed tokens (`[9]`, `[*9]`,
//! `[/2]`, `[1->9]`, `[oct]`, `[bksp]`); p1 sums the values reachable with at
//! most three presses, p2 the whole four-digit state space.

use std::collections::{HashSet, VecDeque};
use std::time::Instant;

use aoc2026::{bench, inputs};

const INPUT: &str = inputs::DAY05;

#[derive(Clone, Copy, PartialEq, Eq)]
enum Op {
    /// Append a digit.
    App(u8),
    Mul(u64),
    Div(u64),
    /// Replace every `from` digit by `to`.
    Repl {
        from: u8,
        to: u8,
    },
    /// Read the display back as octal.
    Oct,
    Bksp,
}

/// Parse the bracketed tokens of `data`, separated by spaces, tabs and newlines.
fn parse_ops(data: &str) -> Vec<Op> {
    data.split(|c: char| c == ' ' || c == '\t' || c == '\n')
        .filter(|t| !t.is_empty())
        .map(parse_op)
        .collect()
}

fn parse_op(token: &str) -> Op {
    // Strip the surrounding brackets: "[9]" -> "9".
    let body = token
        .strip_prefix('[')
        .and_then(|b| b.strip_suffix(']'))
        .expect("every token is bracketed");

    match body {
        "oct" => Op::Oct,
        "bksp" => Op::Bksp,
        _ => {
            let mut chars = body.chars();
            match (chars.next(), chars.as_str()) {
                (Some('*'), rest) => Op::Mul(rest.parse().expect("multiplier")),
                (Some('/'), rest) => Op::Div(rest.parse().expect("divisor")),
                _ => {
                    if let Some(i) = body.find('-') {
                        // "a->b": the digit after the '>' is the replacement.
                        Op::Repl {
                            from: body.as_bytes()[0],
                            to: body.as_bytes()[i + 2],
                        }
                    } else {
                        Op::App(body.parse().expect("a digit"))
                    }
                }
            }
        }
    }
}

/// Decimal digit string with every `from` digit replaced by `to`.
fn repl(v: u64, from: u8, to: u8) -> u64 {
    v.to_string()
        .chars()
        .map(|c| if c as u8 == from { to as char } else { c })
        .collect::<String>()
        .parse()
        .expect("digits only")
}

/// Digits of the octal representation of `v`, read back as decimal.
fn oct_readback(v: u64) -> u64 {
    format!("{:o}", v).parse().expect("digits only")
}

/// One press of the calculator.
fn apply(v: u64, op: Op) -> u64 {
    match op {
        Op::App(d) => {
            if v == 0 {
                u64::from(d)
            } else {
                v * 10 + u64::from(d)
            }
        }
        Op::Mul(m) => v.wrapping_mul(m),
        Op::Div(d) => {
            if d == 0 {
                v
            } else {
                v / d
            }
        }
        Op::Repl { from, to } => repl(v, from, to),
        Op::Oct => oct_readback(v),
        Op::Bksp => {
            if v < 10 {
                0
            } else {
                v / 10
            }
        }
    }
}

/// Sum of every value reachable with at most three presses: a breadth-first
/// search over the reachable set, three rounds deep.
fn day05(data: &str) -> usize {
    let ops = parse_ops(data);
    let mut seen = HashSet::new();
    let mut frontier = vec![0u64];
    seen.insert(0);

    for _ in 0..3 {
        let mut next = Vec::new();
        for &v in &frontier {
            for &op in &ops {
                let nv = apply(v, op);
                if seen.insert(nv) {
                    next.push(nv);
                }
            }
        }
        frontier = next;
        if frontier.is_empty() {
            break;
        }
    }

    seen.iter().map(|&v| v as usize).sum()
}

/// p2: the display is clamped to four digits, so the state space is 0..=9999.
fn day05p2(data: &str) -> usize {
    let ops = parse_ops(data);
    let mut seen = vec![false; 10_000];
    let mut queue = VecDeque::new();
    seen[0] = true;
    queue.push_back(0u16);

    while let Some(v) = queue.pop_front() {
        for &op in &ops {
            let nv = apply(u64::from(v), op);
            if nv > 9999 || seen[nv as usize] {
                continue; // a press that overflows the display does nothing
            }
            seen[nv as usize] = true;
            queue.push_back(nv as u16);
        }
    }

    (0..10_000).filter(|&v| seen[v]).sum()
}

/// Run both parts on the puzzle input, print the answers with their wall time,
/// then hand each part to the shared benchmark harness.
fn main() {
    let start = Instant::now();
    let result_p1 = day05(INPUT);
    let after_p1 = Instant::now();
    let p1_time = start.elapsed().as_nanos();
    let result_p2 = day05p2(INPUT);
    let p2_time = after_p1.elapsed().as_nanos();
    println!("day05 p1: {result_p1} in {p1_time}ns");
    println!("day05 p2: {result_p2} in {p2_time}ns");
    bench::run("day05 p1", || day05(INPUT));
    bench::run("day05 p2", || day05p2(INPUT));
}

#[cfg(test)]
mod tests {
    use super::*;

    const INPUT_TEST: &str = "[9] [*9] [/2] [1->9] [oct] [bksp]";

    #[test]
    fn day05_test() {
        assert_eq!(day05(INPUT_TEST), 4268);
    }

    #[test]
    fn day05p2_test() {
        assert_eq!(day05p2(INPUT_TEST), 35332647);
    }
}
