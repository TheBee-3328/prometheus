# JUDGE — evaluation harness

Phase 0 harness for PROMETHEUS. Measures the internal SCORE from `SPEC.md` without changing that contract.

**Limits:** `PROMETHEUS_PHASE2_LIMITS.md` (time = main budget; default RAM = no cap).

## Nix

This project is Nix-only for authoritative builds.

```bash
nix develop -c ./judge_selftest.sh
nix develop -c ./judge.sh enwik8 .
nix develop -c ./judge.sh enwik9 .
```

**`judge.sh` / `judge_selftest.sh` nix policy:** Prefer running already inside `nix develop` (or via `nix develop -c …`). If `cargo` / `rustc` / `strip` / `cmp` / GNU `time` are missing from `PATH`, the script **re-execs** itself with `nix develop <repo> -c "$0" …` (guarded by `PROMETHEUS_NIX_REEXEC=1` to avoid loops). Do not use host `~/.cargo` as authoritative.

**Path spaces:** If the repo lives under a directory name with spaces, `mkShell` may set `NIX_LDFLAGS=-rpath $PWD/outputs/out/lib` which breaks `ld`. The flake `shellHook` and judge scripts clear `NIX_LDFLAGS` when it contains spaces.

Flake tools: `rustc`, `cargo`, `rustfmt`, `clippy`, `binutils` (strip), `coreutils`, `diffutils` (cmp), `time`, `gawk`, `gnused`, `gnugrep`, `findutils`, `bash`, `git`.

## CLI under test

Built from the Cargo workspace at repo root:

- `prometheus-compress <input> <output>`
- `prometheus-decompress <input> <output>`

Release profile (`Cargo.toml`): `opt-level = "z"`, `lto = true`, `codegen-units = 1`, `panic = "abort"`, `strip = "symbols"`. Judge also runs `strip` on the release binaries before measuring size.

## Usage

```bash
./judge.sh [enwik8|enwik9] [workspace=.]
```

- Dataset file must exist at repo root (`enwik8` / `enwik9`; gitignored).
- `workspace` is the Cargo workspace root (default `.`).
- Work dir: `judge_work/` (gitignored).

## Output

**Success** — one summary line (includes SCORE):

```
ROUNDTRIP=OK COMPRESSED=<bytes> DECOMPRESSOR=<bytes> SCORE=<sum>
COMPRESS_SECONDS=<n> DECOMPRESS_SECONDS=<n> PEAK_RSS_MB=<n> CPU_* WALL_TOTAL_SECONDS=<n> RAM_TIME_GB_H=<n>
GB5_T=<n> GB5_T_SOURCE=assumed|measured|env H_HOURS=<n> WORKING_CEILING_S=<n>
COMPRESS_TIME_LIMIT=PASS|FAIL DECOMPRESS_TIME_LIMIT=PASS|FAIL TIME_LIMIT=PASS|FAIL
RAM=NO_CAP|PASS|FAIL RAM_LABEL=UNVERIFIED_FOR_10GB|OVER_10GB_NOT_SUBMITTABLE_AS_IS|CEILING_TEST_PASS
ORIG_SHA256=<hex> ROUNDTRIP_SHA256=<hex> ARCHIVE_SHA256=<hex>
```

**Failure** — exactly:

```
ROUNDTRIP=FAIL
```

(no `SCORE=` field). Exit status non-zero.

Also writes `judge_work/resources.json` and `judge_work/<dataset>.hashes.txt`.

| Field | Meaning |
|---|---|
| `ROUNDTRIP` | `OK` iff decompress succeeds, `cmp` + SHA256 match original; compress×2 archive hash match; decompress×2 under clean `env -i` |
| `COMPRESSED` / `DECOMPRESSOR` / `SCORE` | Only on success. `SCORE = COMPRESSED + DECOMPRESSOR` (+ aux) |
| `COMPRESS_SECONDS` / `DECOMPRESS_SECONDS` | Wall seconds (GNU `%e`), each judged alone |
| `PEAK_RSS_MB` | Max peak RSS (always recorded) |
| `GB5_T` / `H_HOURS` / `WORKING_CEILING_S` | Single-core Geekbench 5 T; hard limit H=70000/T h; working=0.8×H |
| `COMPRESS_TIME_LIMIT` / `DECOMPRESS_TIME_LIMIT` | Per-direction PASS/FAIL vs working ceiling |
| `TIME_LIMIT` | PASS iff both directions PASS |
| `RAM` | `NO_CAP` (default) or `PASS`/`FAIL` when `PROMETHEUS_RAM_CEILING_TEST=1` |
| `RAM_LABEL` | Submission hygiene label (see limits addendum) |
| `ORIG_SHA256` / `ROUNDTRIP_SHA256` / `ARCHIVE_SHA256` | Hashes for audit |

Exit `0` when `ROUNDTRIP=OK` **and** time working ceilings PASS, **and** (if ceiling-test mode) `RAM=PASS`. Default mode does **not** fail on RSS.

**Env:**

| Var | Default | Role |
|--|--|--|
| `PROMETHEUS_GB5_T` | from `.prometheus_gb5_t` or **1650 assumed** | Override T |
| `PROMETHEUS_TIME_MARGIN` | `0.8` | Fraction of H for working ceiling |
| `PROMETHEUS_WALL_LIMIT_SECONDS` | derived | Rare absolute override |
| `PROMETHEUS_RAM_CEILING_TEST` | unset/`0` | `1` → hard 10 GB gate |
| `PROMETHEUS_RAM_LIMIT_MB` | `10240` | Ceiling-test limit |

Judge always `unset CARGO_TARGET_DIR` so a poisoned worktree target cannot supply a stale binary.

## DECOMPRESSOR byte accounting

1. Size of stripped `target/release/prometheus-decompress`.
2. Plus each path listed in optional `judge_aux.txt` at the workspace root (one relative or absolute path per line; `#` comments allowed). Those files are weights/dictionaries/etc. that decompress opens at runtime.
3. Phase 0 store baseline has **no** aux files (`DECOMPRESSOR` = exe only).

Compressor size is **not** part of SCORE (dev convenience; official Hutter `S` differs — see `SPEC.md`).

## Hard rules checked

- Decompressor must reconstruct from the **archive alone** (never opens the original dataset).
- Corrupt archive must not silently round-trip (`judge_selftest.sh`).
- Determinism: two compresses of the same input → identical archives; two decompresses of the same archive → identical outputs.

## Phase 0 baseline

Store / copy-through format `PRM0`:

| Offset | Field |
|---|---|
| 0..3 | magic `PRM0` |
| 4..11 | `u64` LE uncompressed length |
| 12.. | raw payload |

No model. Phase 1 replaces the payload encoding; CLI and judge stay fixed.

## Self-test

```bash
nix develop -c ./judge_selftest.sh
```

Expects `SELFTEST PASS`. Verifies happy-path round-trip, that a corrupted archive fails, and compress/decompress determinism on a tiny fixture.
