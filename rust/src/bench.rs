//! Benchmark harness, the Rust twin of `src/bench.zig`.
//!
//! Same method: one calibration run sets the sample count so the whole run fills
//! a ~2s budget, then avg±stddev, min, max, p75, p99 and p995 are printed in
//! nanoseconds. Keeping the formula and the output line identical means the
//! Zig and Rust tables in README.md stay comparable.
//!
//! Stream contract (matches the Zig harness): the human prose line goes to
//! stderr, one machine-readable JSON object per benchmark goes to stdout, so
//! `tools/plot.py` can collect results without parsing sentences.

use std::hint::black_box;
use std::time::{Duration, Instant};

pub const DEADLINE: Duration = Duration::from_secs(2);
const MIN_RUNS: usize = 4;
// Cap: at ~20ns/run the raw formula would ask for 100M samples (800MB).
const MAX_RUNS: usize = 1_000_000;

/// Runs `f` repeatedly to fill a ~deadline budget, then prints
/// avg±stddev, min, max, p75, p99, p995 in nanoseconds.
///
/// `f` is called with its result pushed through [`black_box`] so the optimiser
/// cannot elide the work being measured.
pub fn run<F, R>(name: &str, mut f: F)
where
    F: FnMut() -> R,
{
    // Dummy run: its duration calibrates the run count.
    let t0 = Instant::now();
    black_box(f());
    let first_ns = t0.elapsed().as_nanos() as i64;

    let mut runs = MIN_RUNS;
    if first_ns > 0 {
        let scaled = (DEADLINE.as_nanos() as i64) / first_ns;
        runs = scaled.clamp(MIN_RUNS as i64, MAX_RUNS as i64) as usize;
    }

    // One allocation for the samples, made before the timed loop starts.
    let mut samples: Vec<i64> = Vec::with_capacity(runs);
    for _ in 0..runs {
        let t = Instant::now();
        black_box(f());
        samples.push(t.elapsed().as_nanos() as i64);
    }
    samples.sort_unstable();

    let sum: i64 = samples.iter().sum();
    let avg = sum as f64 / runs as f64;
    let m2: f64 = samples
        .iter()
        .map(|&s| {
            let d = s as f64 - avg;
            d * d
        })
        .sum();
    let stddev = (m2 / runs as f64).sqrt();

    eprintln!(
        "bench {name}: {runs} runs, avg {avg:.0}±{stddev:.0}ns, min {}ns, max {}ns, p75 {}ns, p99 {}ns, p995 {}ns",
        samples[0],
        samples[runs - 1],
        pct(&samples, 0.75),
        pct(&samples, 0.99),
        pct(&samples, 0.995),
    );

    // Machine-readable twin of the line above, same shape as the Zig harness.
    println!(
        "{{\"lang\":\"rust\",\"bench\":\"{name}\",\"runs\":{runs},\"avg_ns\":{avg:.0},\"stddev_ns\":{stddev:.0},\"min_ns\":{},\"max_ns\":{},\"p75_ns\":{},\"p99_ns\":{},\"p995_ns\":{}}}",
        samples[0],
        samples[runs - 1],
        pct(&samples, 0.75),
        pct(&samples, 0.99),
        pct(&samples, 0.995),
    );
}

fn pct(sorted: &[i64], p: f64) -> i64 {
    let rank = (((p * sorted.len() as f64).ceil()) as usize).max(1);
    sorted[rank - 1]
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bench_pct() {
        let s = [10, 20, 30, 40];
        assert_eq!(pct(&s, 0.75), 30);
        assert_eq!(pct(&s, 0.99), 40);
        assert_eq!(pct(&s, 1.0), 40);
    }

    #[test]
    fn run_prints_and_calls() {
        // Smoke test: the harness must not panic on a trivial closure.
        let mut calls = 0;
        run("test", || {
            calls += 1;
            calls
        });
        assert!(calls > 1);
    }
}
