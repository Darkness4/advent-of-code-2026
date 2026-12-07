//! Day 7 — resolve a chain of coordinate instructions to find the SHOVEL.
//!
//! Three instruction kinds:
//!   `X is at 123,456`      — absolute position
//!   `Y is +2,-8 from X`    — offset from another location
//!   `Z is between X and Y` — exact midpoint of two locations
//!
//! Part 1 walks the SHOVEL's chain forward with memoised recursion. Part 2 is
//! harder: X's chain dead-ends on two names no instruction ever defines, so a
//! forward walk cannot reach X. The instructions are nonetheless a linear
//! system — every line is an equation over the coordinates — and X is pinned by
//! the system even though the intermediates are not. Part 2 solves the whole
//! system by exact Gaussian elimination over the rationals and reads off X.

use std::collections::HashMap;
use std::time::Instant;

use aoc2026::inputs;

pub const INPUT: &str = inputs::DAY07;

/// A location as `{x, y}` in signed coordinates (offsets can be negative).
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Coord {
    pub x: isize,
    pub y: isize,
}

/// One parsed instruction line.
enum Rule {
    At(Coord),
    From { offset: Coord, src: String },
    Between { a: String, b: String },
}

/// A location's rule (the coordinate is memoised separately in `resolve`).
struct Node {
    rule: Rule,
}

/// Split `"123,456"` or `"+17,-161"` into a signed coordinate pair.
fn split_coords(s: &str) -> (isize, isize) {
    let mut it = s.split(',');
    let x = it.next().expect("x").parse().expect("x coordinate");
    let y = it.next().expect("y").parse().expect("y coordinate");
    (x, y)
}

/// Parse every instruction line into a name -> rule map. The first line that
/// defines a name wins; later duplicate lines are ignored.
fn parse(data: &str) -> HashMap<String, Node> {
    let mut map: HashMap<String, Node> = HashMap::new();
    for line in data.lines() {
        let (name, rest) = line.split_once(" is ").expect("\" is \" separator");
        let rule = if let Some(coords) = rest.strip_prefix("at ") {
            let (x, y) = split_coords(coords);
            Rule::At(Coord { x, y })
        } else if let Some(mid) = rest.strip_prefix("between ") {
            let (a, b) = mid.split_once(" and ").expect("\" and \" separator");
            Rule::Between { a: a.to_string(), b: b.to_string() }
        } else {
            let (offset, src) = rest.split_once(" from ").expect("\" from \" separator");
            let (dx, dy) = split_coords(offset);
            Rule::From { offset: Coord { x: dx, y: dy }, src: src.to_string() }
        };
        map.entry(name.to_string()).or_insert(Node { rule });
    }
    map
}

/// Resolve `name` to a coordinate, memoising into `memo`. Panics on a dangling
/// reference (a name no instruction ever defines) — part 1's chain is complete.
fn resolve(map: &HashMap<String, Node>, name: &str, memo: &mut HashMap<String, Coord>) -> Coord {
    if let Some(&c) = memo.get(name) {
        return c;
    }
    let node = map.get(name).unwrap_or_else(|| panic!("dangling reference: {name}"));
    let c = match &node.rule {
        Rule::At(c) => *c,
        Rule::From { offset, src } => {
            let base = resolve(map, src, memo);
            Coord { x: base.x + offset.x, y: base.y + offset.y }
        }
        Rule::Between { a, b } => {
            let ca = resolve(map, a, memo);
            let cb = resolve(map, b, memo);
            // div_euclid floors toward -inf, matching Zig's @divFloor for the
            // midpoint of possibly-negative coordinates.
            Coord { x: (ca.x + cb.x).div_euclid(2), y: (ca.y + cb.y).div_euclid(2) }
        }
    };
    memo.insert(name.to_string(), c);
    c
}

/// Part 1 — the coordinate of the SHOVEL.
pub fn day07(data: &str) -> Coord {
    let map = parse(data);
    let mut memo = HashMap::new();
    resolve(&map, "SHOVEL", &mut memo)
}

/// Exact rational n/d, the backbone of the elimination. Every arithmetic op
/// renormalises by the gcd and keeps d > 0, so values never blow up and
/// comparisons are exact. Intermediates stay under 2^21 for this input, so i128
/// is exact with huge headroom.
#[derive(Clone, Copy, Debug)]
struct Rat {
    n: i128,
    d: i128,
}

impl Rat {
    fn new(n: i128, d: i128) -> Rat {
        let mut r = Rat { n, d };
        r.norm();
        r
    }
    fn norm(&mut self) {
        if self.n == 0 {
            self.d = 1;
            return;
        }
        let mut a = self.n.abs();
        let mut b = self.d.abs();
        while b != 0 {
            let t = a % b;
            a = b;
            b = t;
        }
        if a != 1 {
            self.n /= a;
            self.d /= a;
        }
        if self.d < 0 {
            self.d = -self.d;
            self.n = -self.n;
        }
    }
    fn mul(&self, o: &Rat) -> Rat {
        Rat::new(self.n * o.n, self.d * o.d)
    }
    fn sub(&self, o: &Rat) -> Rat {
        Rat::new(self.n * o.d - o.n * self.d, self.d * o.d)
    }
    fn div(&self, o: &Rat) -> Rat {
        Rat::new(self.n * o.d, self.d * o.n)
    }
}

/// One equation: up to 3 variable terms plus a right-hand side per coordinate.
struct Eqn {
    vars: [usize; 3],
    coeffs: [i128; 3],
    nt: usize,
    rx: i128,
    ry: i128,
}

/// Intern `name` into the variable table, returning its index (creating it if
/// new). Computed before the entry() call to avoid the borrow conflict.
fn intern(var_idx: &mut HashMap<String, usize>, name: &str) -> usize {
    let next = var_idx.len();
    *var_idx.entry(name.to_string()).or_insert(next)
}

/// Solve the full instruction system and return the coordinate of `target`.
///
/// Each instruction becomes one equation per coordinate:
///   `at`      A = c       ->  A           = c
///   `from`    Y = X + off ->  Y - X       = off
///   `between` 2Z = X + Y  ->  2Z - X - Y  = 0
/// The dense matrix is ne rows × (nv+2) cols (last two columns are the x and y
/// right-hand sides), reduced to row echelon form by Gauss-Jordan over the
/// rationals; the pivot row for `target` then reads its value straight off.
fn solve_system(data: &str, target: &str) -> Coord {
    let mut var_idx: HashMap<String, usize> = HashMap::new();
    let mut eqs: Vec<Eqn> = Vec::new();
    for line in data.lines() {
        let (name, rest) = line.split_once(" is ").expect("\" is \" separator");
        let self_idx = intern(&mut var_idx, name);
        let mut e = Eqn { vars: [0; 3], coeffs: [0; 3], nt: 0, rx: 0, ry: 0 };
        if let Some(coords) = rest.strip_prefix("at ") {
            let (x, y) = split_coords(coords);
            e.vars[0] = self_idx;
            e.coeffs[0] = 1;
            e.nt = 1;
            e.rx = x as i128;
            e.ry = y as i128;
        } else if let Some(mid) = rest.strip_prefix("between ") {
            let (a, b) = mid.split_once(" and ").expect("\" and \" separator");
            let ai = intern(&mut var_idx, a);
            let bi = intern(&mut var_idx, b);
            e.vars[0] = self_idx;
            e.coeffs[0] = 2;
            e.vars[1] = ai;
            e.coeffs[1] = -1;
            e.vars[2] = bi;
            e.coeffs[2] = -1;
            e.nt = 3;
        } else {
            let (offset, src) = rest.split_once(" from ").expect("\" from \" separator");
            let (dx, dy) = split_coords(offset);
            let si = intern(&mut var_idx, src);
            e.vars[0] = self_idx;
            e.coeffs[0] = 1;
            e.vars[1] = si;
            e.coeffs[1] = -1;
            e.nt = 2;
            e.rx = dx as i128;
            e.ry = dy as i128;
        }
        eqs.push(e);
    }
    let target_idx = intern(&mut var_idx, target);

    let nv = var_idx.len();
    let ne = eqs.len();
    let cols = nv + 2;
    let mut m = vec![Rat { n: 0, d: 1 }; ne * cols];
    for (r, e) in eqs.iter().enumerate() {
        for k in 0..e.nt {
            m[r * cols + e.vars[k]] = Rat::new(e.coeffs[k], 1);
        }
        m[r * cols + nv] = Rat::new(e.rx, 1);
        m[r * cols + nv + 1] = Rat::new(e.ry, 1);
    }

    // Gauss-Jordan to row echelon form. pivot_col[row] records which variable
    // each pivot row isolates, so the target's value can be read back out.
    let mut pivot_col = vec![0usize; ne];
    let mut row = 0;
    let mut col = 0;
    while col < nv && row < ne {
        let pr = (row..ne).find(|&i| m[i * cols + col].n != 0);
        let p = match pr {
            Some(p) => p,
            None => {
                col += 1; // no pivot here: this column is a free variable
                continue;
            }
        };
        if p != row {
            for j in 0..cols {
                m.swap(row * cols + j, p * cols + j);
            }
        }
        let pv = m[row * cols + col];
        for j in 0..cols {
            m[row * cols + j] = m[row * cols + j].div(&pv);
        }
        for i in 0..ne {
            if i == row {
                continue;
            }
            let f = m[i * cols + col];
            if f.n == 0 {
                continue;
            }
            for j in 0..cols {
                let mj = m[i * cols + j];
                m[i * cols + j] = mj.sub(&f.mul(&m[row * cols + j]));
            }
        }
        pivot_col[row] = col;
        row += 1;
        col += 1;
    }

    // Consistency: a zero row with a nonzero right-hand side means no solution.
    for i in row..ne {
        let all_zero = (0..nv).all(|j| m[i * cols + j].n == 0);
        if all_zero && (m[i * cols + nv].n != 0 || m[i * cols + nv + 1].n != 0) {
            panic!("inconsistent system");
        }
    }

    // Read the target: the pivot row whose pivot column is target_idx isolates
    // target == rhs.
    for r in 0..row {
        if pivot_col[r] == target_idx {
            let x = m[r * cols + nv];
            let y = m[r * cols + nv + 1];
            if x.d != 1 || y.d != 1 {
                panic!("non-integral solution");
            }
            return Coord { x: x.n as isize, y: y.n as isize };
        }
    }
    panic!("undetermined target");
}

/// Part 2 — the coordinate of the location named X.
pub fn day07p2(data: &str) -> Coord {
    solve_system(data, "X")
}

/// Run both parts on the puzzle input, print the answers with their wall time.
fn main() {
    let start = Instant::now();
    let result_p1 = day07(INPUT);
    let after_p1 = Instant::now();
    let p1_time = start.elapsed().as_nanos();
    let result_p2 = day07p2(INPUT);
    let p2_time = after_p1.elapsed().as_nanos();
    println!("day07 p1: ({}, {}) in {p1_time}ns", result_p1.x, result_p1.y);
    println!("day07 p2: ({}, {}) in {p2_time}ns", result_p2.x, result_p2.y);
}

#[cfg(test)]
mod tests {
    use super::*;

    const INPUT_TEST: &str = inputs::DAY07_TEST;

    // The example from the puzzle statement: the SHOVEL ends up at 10185,13797.
    #[test]
    fn day07_test() {
        assert_eq!(day07(INPUT_TEST), Coord { x: 10185, y: 13797 });
    }

    // X's parents P and Q are never defined, but X and N are both midpoints of
    // the same pair (P,Q), so the system forces X == N == midpoint(A,B). A
    // forward walk stalls here; Gaussian elimination determines X.
    #[test]
    fn day07p2_test() {
        let synthetic = "A is at 10,20\nB is at 30,40\nN is between A and B\nX is between P and Q\nN is between P and Q\n";
        assert_eq!(day07p2(synthetic), Coord { x: 20, y: 30 });
    }
}