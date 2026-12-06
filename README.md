# Advent of code 2026

Two implementations of the same puzzles: the original Zig one in `src/`, and a
Rust one in `rust/` that reads the very same input files.

## Run

```shell
zig build <dayX>
# zig build day01
```

## Run the Rust port

```shell
cd rust
cargo run --release --bin day01
cargo test --release
```

The Rust crate has **no third-party dependencies** — benchmarking and inputs
are all hand-rolled on `std`, so there is no supply-chain surface to audit.
Each day is a library module in `rust/src/` (`day01.rs`…`day06.rs`) and a thin
binary wrapper in `rust/src/bin/`, the shared pieces live in `rust/src/`
(`bench`, `inputs`), and the inputs are pulled in with `include_str!` from
`src/*.txt` so the two implementations can never drift apart.

## Benchmark all days

Both implementations have a dedicated benchmark binary that runs all benchmarks
in one place, with flags to select a specific day or part:

```shell
# Zig: benchmark all 12 benchmarks
zig build bench_all
./zig-out/bin/bench_all

# Zig: benchmark only day06
./zig-out/bin/bench_all --day 6

# Zig: benchmark only day06 part 1
./zig-out/bin/bench_all --day 6 --part 1

# Rust: benchmark all 12 benchmarks
cd rust
cargo build --release
target/release/bench_all

# Rust: benchmark only day06
target/release/bench_all --day 6

# Rust: benchmark only day06 part 1
target/release/bench_all --day 6 --part 1
```

The benchmark binaries emit one JSON object per benchmark on stdout (machine-readable)
and the human-readable summary on stderr. This lets `tools/collect.py` gather
results without parsing the prose line.

## Run with docker

```shell
zig() {
  docker run --ulimit=host --rm -it -v $(pwd):/work -w /work ghcr.io/darkness4/aoc-2026:base "$@"
}
zig build <dayX>
```

## Benchmark results

### Zig

| Day   | Part | Runs    | Avg ± SD         | Min      | Max      | p75      | p99      | p995     |
| ----- | ---- | ------- | ---------------- | -------- | -------- | -------- | -------- | -------- |
| day01 | p1   | 85236   | 23.0 ± 3.2 µs    | 21.9 µs  | 100.1 µs | 22.7 µs  | 40.1 µs  | 52.2 µs  |
| day01 | p2   | 91315   | 19.6 ± 2.9 µs    | 19.1 µs  | 192.3 µs | 19.3 µs  | 25.8 µs  | 46.9 µs  |
| day02 | p1   | 1000000 | 0.015 ± 0.016 µs | 0.010 µs | 8.5 µs   | 0.020 µs | 0.021 µs | 0.021 µs |
| day02 | p2   | 903342  | 1.32 ± 0.90 µs   | 1.11 µs  | 89.0 µs  | 1.31 µs  | 1.37 µs  | 1.69 µs  |
| day03 | p1   | 3034    | 637.9 ± 25.4 µs  | 610.4 µs | 783.6 µs | 651.7 µs | 723.5 µs | 734.9 µs |
| day03 | p2   | 100     | 19.74 ± 0.76 ms  | 18.52 ms | 21.63 ms | 20.19 ms | 21.03 ms | 21.63 ms |
| day04 | p1   | 23064   | 35.0 ± 0.9 µs    | 34.4 µs  | 69.3 µs  | 34.9 µs  | 38.8 µs  | 39.1 µs  |
| day04 | p2   | 13697   | 45.8 ± 11.9 µs   | 39.2 µs  | 192.4 µs | 53.2 µs  | 103.1 µs | 117.0 µs |
| day05 | p1   | 454752  | 3.69 ± 1.38 µs   | 3.56 µs  | 921.1 µs | 3.69 µs  | 4.40 µs  | 5.33 µs  |
| day05 | p2   | 5407    | 351.4 ± 4.3 µs   | 344.0 µs | 463.2 µs | 353.3 µs | 361.9 µs | 365.5 µs |
| day06 | p1   | 31620   | 29.7 ± 2.4 µs    | 28.8 µs  | 196.0 µs | 29.4 µs  | 39.0 µs  | 45.2 µs  |
| day06 | p2   | 36169   | 20.4 ± 2.1 µs    | 19.7 µs  | 208.8 µs | 20.1 µs  | 30.8 µs  | 33.2 µs  |

### Rust

Single run per day on the same machine, release profile
(`opt-level = 3`, `lto = "fat"`, `codegen-units = 1`).

| Day   | Part | Runs    | Avg ± SD        | Min      | Max      | p75      | p99      | p995     |
| ----- | ---- | ------- | --------------- | -------- | -------- | -------- | -------- | -------- |
| day01 | p1   | 38307   | 38.0 ± 3.0 µs   | 36.6 µs  | 131.1 µs | 37.6 µs  | 51.8 µs  | 61.9 µs  |
| day01 | p2   | 46947   | 38.1 ± 2.3 µs   | 37.0 µs  | 120.4 µs | 37.8 µs  | 47.4 µs  | 51.3 µs  |
| day02 | p1   | 1000000 | 0.62 ± 0.18 µs  | 0.56 µs  | 77.8 µs  | 0.62 µs  | 1.01 µs  | 1.12 µs  |
| day02 | p2   | 1000000 | 1.22 ± 0.33 µs  | 1.09 µs  | 77.7 µs  | 1.21 µs  | 1.60 µs  | 1.72 µs  |
| day03 | p1   | 2718    | 690.7 ± 23.0 µs | 667.8 µs | 976.4 µs | 691.5 µs | 814.0 µs | 847.4 µs |
| day03 | p2   | 90      | 22.27 ± 0.75 ms | 18.88 ms | 22.98 ms | 22.51 ms | 22.98 ms | 22.98 ms |
| day04 | p1   | 15926   | 49.6 ± 4.1 µs   | 46.5 µs  | 159.6 µs | 49.2 µs  | 63.7 µs  | 70.3 µs  |
| day04 | p2   | 16697   | 53.5 ± 2.3 µs   | 52.3 µs  | 112.4 µs | 53.2 µs  | 61.4 µs  | 71.2 µs  |
| day05 | p1   | 345363  | 3.55 ± 0.35 µs  | 3.28 µs  | 34.3 µs  | 3.55 µs  | 5.43 µs  | 5.81 µs  |
| day05 | p2   | 2472    | 777.5 ± 25.3 µs | 751.2 µs | 1.27 ms  | 777.5 µs | 882.5 µs | 929.8 µs |
| day06 | p1   | 11720   | 109.4 ± 12.1 µs | 97.6 µs  | 272.0 µs | 109.0 µs | 163.6 µs | 185.8 µs |
| day06 | p2   | 18486   | 87.2 ± 9.9 µs   | 80.2 µs  | 235.2 µs | 86.4 µs  | 141.1 µs | 153.1 µs |

## Compatibility

Zig: tested on `0.17.1`.

Rust: tested on `1.99.1` (edition 2021).