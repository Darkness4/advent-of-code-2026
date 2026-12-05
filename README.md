# Advent of code 2026 in Zig

## Run

```shell
zig build <dayX>
# zig build day01
```

## Run with docker

```shell
zig() {
  docker run --ulimit=host --rm -it -v $(pwd):/work -w /work ghcr.io/darkness4/aoc-2026:base "$@"
}
zig build <dayX>
```

## Benchmark results

Times in microseconds (µs) / milliseconds (ms), measured on 2026-12-05 with `zig build all` (default Debug optimize mode, avg±stddev over `runs` iterations, 2s deadline, min 4 runs).

| Day   | Part | Runs  | Avg ± SD        | Min      | Max       | p75      | p99      | p995     |
| ----- | ---- | ----- | --------------- | -------- | --------- | -------- | -------- | -------- |
| day01 | p1   | 5960  | 329.2 ± 10.4 µs | 317.3 µs | 589.5 µs  | 329.7 µs | 366.7 µs | 387.4 µs |
| day01 | p2   | 6828  | 292.5 ± 12.8 µs | 279.8 µs | 426.6 µs  | 291.0 µs | 344.3 µs | 352.8 µs |
| day02 | p1   | 54392 | 28.4 ± 1.7 µs   | 27.5 µs  | 84.3 µs   | 28.2 µs  | 35.2 µs  | 41.2 µs  |
| day02 | p2   | 62774 | 30.0 ± 2.6 µs   | 28.7 µs  | 80.9 µs   | 29.6 µs  | 45.8 µs  | 47.4 µs  |
| day03 | p1   | 400   | 5.00 ± 0.09 ms  | 4.87 ms  | 5.69 ms   | 5.04 ms  | 5.33 ms  | 5.39 ms  |
| day03 | p2   | 8     | 242.8 ± 1.7 ms  | 241.2 ms | 246.6 ms  | 242.9 ms | 246.6 ms | 246.6 ms |
| day04 | p1   | 2586  | 741.2 ± 27.7 µs | 710.0 µs | 1082.1 µs | 752.1 µs | 829.7 µs | 850.6 µs |
| day04 | p2   | 5283  | 338.7 ± 16.1 µs | 315.4 µs | 434.0 µs  | 339.9 µs | 394.4 µs | 400.4 µs |

## Compatibility

Tested on `0.17.1`.
