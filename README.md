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

Times in microseconds (µs) / milliseconds (ms), measured on 2026-12-05 with `zig build all` in ReleaseFast (`.fast`) optimize mode, avg±stddev over `runs` iterations (2s deadline, min 4, max 1M runs). Note: day02 p1 runs faster than the timestamp resolution, so its numbers are at the noise floor.

| Day   | Part | Runs    | Avg ± SD         | Min      | Max       | p75      | p99      | p995     |
| ----- | ---- | ------- | ---------------- | -------- | --------- | -------- | -------- | -------- |
| day01 | p1   | 85236   | 23.0 ± 3.2 µs    | 21.9 µs  | 100.1 µs  | 22.7 µs  | 40.1 µs  | 52.2 µs  |
| day01 | p2   | 91315   | 19.6 ± 2.9 µs    | 19.1 µs  | 192.3 µs  | 19.3 µs  | 25.8 µs  | 46.9 µs  |
| day02 | p1   | 1000000 | 0.015 ± 0.016 µs | 0.010 µs | 8.5 µs    | 0.020 µs | 0.021 µs | 0.021 µs |
| day02 | p2   | 903342  | 1.32 ± 0.90 µs   | 1.11 µs  | 89.0 µs   | 1.31 µs  | 1.37 µs  | 1.69 µs  |
| day03 | p1   | 3034    | 637.9 ± 25.4 µs  | 610.4 µs | 783.6 µs  | 651.7 µs | 723.5 µs | 734.9 µs |
| day03 | p2   | 100     | 19.74 ± 0.76 ms  | 18.52 ms | 21.63 ms  | 20.19 ms | 21.03 ms | 21.63 ms |
| day04 | p1   | 23064   | 35.0 ± 0.9 µs    | 34.4 µs  | 69.3 µs   | 34.9 µs  | 38.8 µs  | 39.1 µs  |
| day04 | p2   | 13697   | 45.8 ± 11.9 µs   | 39.2 µs  | 192.4 µs  | 53.2 µs  | 103.1 µs | 117.0 µs |

## Compatibility

Tested on `0.17.1`.
