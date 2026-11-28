# PROMETHEUS Phase 2 — LIMITS UPDATE (addendum)

This addendum **replaces every hardware ceiling** previously stated for Phase 2
(the "4 hours", "20 hours CPU total", and "9 GB peak RSS" figures, and the
"memory is the scarce resource" paragraph). Everything else in the Phase 2 /
orchestrator briefs still applies.

## 1. TIME CEILING (per direction)

Official rule: compressor and decompressor must **each** run in under
`70_000 / T` hours, where `T` is the machine's **Geekbench 5 single-core**
score. Directions are **not** added together.

- Stay single-threaded unless the operator says otherwise.
- Measure `T` on this host (AMD Ryzen 5 5600X) with Geekbench 5 (legacy).
  Record measured `T` in `STATUS.md`.
- Until measured: **`T = 1650` (assumed)** — published average, not a measurement.
  → hard limit **H ≈ 42.42 h/dir**; working ceiling **0.8×H ≈ 33.94 h/dir**.
- `H = 70000 / T` hours per direction.
- Working ceiling = `0.8 × H` (margin because GB5 is a rough proxy).
- Time = wall-clock on an otherwise idle machine.
- A candidate whose compress **or** decompress wall exceeds the working ceiling
  **cannot** become the best checkpoint.

## 2. RAM POLICY

**Default (development): no hard RAM cap.**

- Use as much memory as the machine has, leaving OS/agent headroom.
- Do **not** reject or shrink a design because it exceeds 10 GB.
- Always record peak RSS and which structures account for it
  (hash tables, mixer weights, model state).
- Never let a run swap or get OOM-killed. If expected need exceeds physical RAM,
  stop and report to the operator instead of starting.

**10 GB ceiling test:** only when the operator explicitly says so.

- Enforce hard 10 GB (cgroup / ulimit). RAM verdict is a real gate then.
- Official: 10 GB RAM, 100 GB temp disk. Spilling to disk is allowed but costs
  time (counts against the time ceiling).

**Labelling**

- No passed 10 GB ceiling test → **`UNVERIFIED FOR 10 GB`**.
- Peak RSS > 10 GB → **`OVER 10 GB: NOT SUBMITTABLE AS-IS`** plus estimated
  cost (bytes or seconds) to get under 10 GB.
- Never call an unverified result submittable or a record candidate.

## 3. JUDGE OUTPUT

Every run prints:

- `T` used (measured or assumed), `H`, working ceiling
- compress time + decompress time, each `PASS`/`FAIL` vs working ceiling
- peak RSS + RAM mode: `RAM=NO_CAP` (default) or `RAM=PASS`/`RAM=FAIL` (ceiling-test)
- `UNVERIFIED FOR 10 GB` or `NOT SUBMITTABLE AS-IS` where applicable

Discord uses the same fields. Never post a result as submittable without a
passed 10 GB ceiling test.

## 4. WORK PROGRAM EFFECT

- **Time** is the main budget. Memory is not a development constraint; final
  submission must fit 10 GB — keep a memory-reduction path in view.
- Budget rule (bytes saved per added CPU-hour / per added GB) still applies:
  per-CPU-hour is the gate; per-GB is informational.
- Run a 10 GB ceiling test on the best checkpoint when the operator asks, and
  before any result is called final.

## Env knobs (`judge.sh`)

| Env | Meaning |
|--|--|
| `PROMETHEUS_GB5_T` | Override T (default: `STATUS`/assumed 1650) |
| `PROMETHEUS_TIME_MARGIN` | Fraction of H for working ceiling (default `0.8`) |
| `PROMETHEUS_RAM_CEILING_TEST=1` | Enable hard 10 GB gate |
| `PROMETHEUS_RAM_LIMIT_MB` | Ceiling-test limit (default 10240) |
