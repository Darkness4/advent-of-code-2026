//! Day 8 — word pass.
//!
//! The seed is extended by a string algorithm: step N takes the N letters
//! starting at the Nth letter (1-indexed) of the current string and appends
//! them reversed. The password is the slice of the final string at
//! `[start-1 .. start-1+len)`.
//!
//! Each step adds N letters, so after k steps the length is seed.len + k(k+1)/2.
//! For the real input (start 1268, len 16) that is 50 steps and a final string
//! of 1283 letters — trivially small, so a single `Vec` buffer does all the work.

use std::time::Instant;

use aoc2026::inputs;

pub const INPUT: &str = inputs::DAY08;

/// Parsed puzzle parameters.
struct Params {
    seed: String,
    start: usize, // 1-indexed position of the password's first letter
    len: usize,   // password length
}

/// Parse "Seed: <letters>\nPassword start: <n>\nPassword length: <n>".
fn parse(data: &str) -> Params {
    let mut it = data.lines();
    let seed = it
        .next()
        .and_then(|l| l.strip_prefix("Seed: "))
        .expect("Seed line")
        .trim()
        .to_string();
    let start = it
        .next()
        .and_then(|l| l.strip_prefix("Password start: "))
        .expect("start line")
        .trim()
        .parse()
        .expect("start number");
    let len = it
        .next()
        .and_then(|l| l.strip_prefix("Password length: "))
        .expect("length line")
        .trim()
        .parse()
        .expect("length number");
    Params { seed, start, len }
}

/// Extend the seed until the string is at least `need` letters long, then
/// return the password slice. Step N copies `s[N-1 .. 2N-1]` reversed to the end.
fn extend_and_extract(data: &str, need: usize) -> String {
    let p = parse(data);
    let mut buf: Vec<u8> = p.seed.into_bytes();
    let mut n: usize = 1;
    while buf.len() < need {
        // Copy the N letters starting at position N (1-indexed), reversed:
        // source indices 2n-2 down to n-1.
        let start = 2 * n - 2;
        for k in 0..n {
            buf.push(buf[start - k]);
        }
        n += 1;
    }
    String::from_utf8(buf[p.start - 1..p.start - 1 + p.len].to_vec()).expect("ascii letters")
}

/// Part 1 — the pass password word.
pub fn day08(data: &str) -> String {
    let p = parse(data);
    extend_and_extract(data, p.start - 1 + p.len)
}

/// Part 2 — the pass password word with 100000000000000 added to the start.
///
/// The start is ~10^14, so the full string cannot be built. But a single
/// letter can be located directly: step k appends block k covering positions
/// sl+(k-1)k/2+1 .. sl+k(k+1)/2 (sl = seed length), and block k is the reverse
/// of source positions k-1 .. 2k-2 (0-indexed). So the letter at position p
/// maps back to source position 2k-2-j, which is < 2k — roughly the square
/// root of p. Recursing shrinks the position by a square root each level, so a
/// ~10^14 position resolves in ~6 levels, bottoming out inside the seed.
pub fn day08p2(data: &str) -> String {
    let p = parse(data);
    let start = p.start as u64 + 100_000_000_000_000;
    let mut out: Vec<u8> = Vec::with_capacity(p.len);
    for pos in start..start + p.len as u64 {
        out.push(letter_at(p.seed.as_bytes(), pos));
    }
    String::from_utf8(out).expect("ascii letters")
}

/// The letter at 1-indexed position `pos` of the extended string.
fn letter_at(seed: &[u8], pos: u64) -> u8 {
    let sl = seed.len() as u64;
    assert!(pos > sl);
    let d = pos - sl;
    // Smallest k with sl + k(k+1)/2 >= pos: solve the quadratic, then nudge.
    let mut k = (1 + ((1 + 8 * d) as f64).sqrt() as u64) / 2;
    while sl + k * (k + 1) / 2 < pos {
        k += 1;
    }
    while k > 1 && sl + (k - 1) * k / 2 >= pos {
        k -= 1;
    }
    let prev = sl + (k - 1) * k / 2; // length before block k
    let j = pos - prev - 1; // 0-indexed offset inside block k
    let src = 2 * k - 2 - j; // 0-indexed source position, < 2k
    if src < sl {
        seed[src as usize]
    } else {
        letter_at(seed, src + 1)
    }
}

/// Run the puzzle input and print the answers with their wall time.
fn main() {
    let start = Instant::now();
    let result_p1 = day08(INPUT);
    let after_p1 = Instant::now();
    let result_p2 = day08p2(INPUT);
    println!("day08 p1: {result_p1} in {}ns", start.elapsed().as_nanos());
    println!("day08 p2: {result_p2} in {}ns", after_p1.elapsed().as_nanos());
}

#[cfg(test)]
mod tests {
    use super::*;

    // The example from the puzzle statement: seed abcde, start 60, length 8.
    #[test]
    fn day08_test() {
        let synthetic = "Seed: abcde\nPassword start: 60\nPassword length: 8\n";
        assert_eq!(day08(synthetic), "dceacbed");
    }

    // The part 2 example from the puzzle statement: start 60 + 10^14, length 8.
    #[test]
    fn day08p2_test() {
        let synthetic = "Seed: abcde\nPassword start: 60\nPassword length: 8\n";
        assert_eq!(day08p2(synthetic), "edebcaac");
    }
}
