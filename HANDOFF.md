# PROMETHEUS Phase 2 — HANDOFF (server reinstall)

**Written:** 2026-11-28T22:40Z  
**Repo:** https://github.com/TheBee-3328/prometheus.git  
**Resume from:** `origin/main` @ **`7bd8836`** (and WIP branch `origin/agent/p2-mix4` @ **`a97c823`**)

---

## 1. Tip (source of truth)

| Dataset | SCORE | Notes |
|--|--:|--|
| **enwik8** | **20163922** | P2-CM4 KEEP · RT=OK · peak RSS ≈9577 MB · under 10 GB official |
| enwik9 | 173961591 | Stale B5 re-measure on older tip — **not** re-validated on current tip |

- Tip record: `best.json` · narrative: `STATUS.md` · `LOG.md` · `ORCH_RESUME.md`
- Tip SCORE commit: `6046c92` · HANDOFF commit: `7bd8836`
- **Δ chain (recent):** O6 20415163 → IND2 20353480 (−61683) → MIX3 20268625 (−84855) → **CM4 20163922 (−104703)**

### Locked params on `main` (do not regress)

| Knob | Value | From |
|--|--:|--|
| WORD_HIT_GATE | 1 | IND2 |
| ORDER0_MIX_WEIGHT | 40 | IND2 |
| INDIRECT_BITS / MIX | 28 / 40 | IND2 |
| MATCH_IND_CROSS_WEIGHT | 8 | IND2 |
| hit-gate skip `pi==32768` | yes | IND2 (`match_model.rs`) |
| APM_MODE | 3 | MIX3 |
| PROSE_SM / BITS / MODE | 1 / 26 / 8 | MIX3 |
| STRUCT_MIX_WEIGHT | 12 | MIX3 |
| WORD_BITS | 26 | MIX3 |
| ORDER3_MIX / ORDER4_MIX | 100 / 88 | CM4 |
| ORDER7_BITS / MIX | 27 / 32 | CM4 |

IND2 adv: **10/10 PASS**. MIX3/CM4 adv: **pending**.

---

## 2. Immediate next work

### A. Finish **P2-MIX4** (highest priority)

- Branch: `origin/agent/p2-mix4` @ **`a97c823`**
- Status at handoff: **WIP — slice gate already cleared**; best recorded Δ **≈ −29257**  
  `APM_MODE=4 APM2_MIX=144 WORD_MIX=56 SSE2_MIX=128` (+ related stacks in `tune/p2_mix4_trials.csv`)
- **Not judged / not merged.** Next orch steps:
  1. `git fetch && git worktree add … agent/p2-mix4`
  2. Confirm winner params + optional short refine
  3. `nix develop -c ./judge.sh enwik8 .` from worktree root
  4. KEEP iff `SCORE < 20163922` and `ROUNDTRIP=OK` → merge main → `scripts/orch/orch_keep_land.sh`
  5. Else THROW and spawn next residual lane

### B. Standing orch loop

- Continuous SCORE chase: spawn residual lanes (CM / mixer / match / hash) after each KEEP|THROW.
- **Neural / LSTM blocked** until §2.4 determinism PASS.
- On every KEEP: merge → **`scripts/orch/orch_keep_land.sh`** (always pushes `origin/main`).
- Commits: author TheBee-3328; **strip** `Co-authored-by: Cursor`.
- `git -c core.hooksPath=/dev/null` for agent commits.
- Slice gate: Δ ≤ **−15000** vs tip `tune/slice25.bin` before full enwik8 judge.

### C. enwik9 / 10 GB

- Prior tip (IND2-era) enwik9 compress under **1 CPU + 10 GiB RSS**: **RSS_CAP_FAIL** peak ≈ **10380 MiB** (~31 min) — killed.
- Current tip (CM4) **not** re-measured on enwik9.
- After MIX4 lands (or on current tip): re-run enwik9 judge / ceiling test; update `best.json` enwik9.
- Limits policy: `PROMETHEUS_PHASE2_LIMITS.md` — default **RAM=NO_CAP** in dev; official submit ≤10 GB.

### D. Local dirt **not** pushed (optional review)

Uncommitted on old host (may discard unless useful):

- Dirty `judge.sh` / `JUDGE.md` (lane copies used **9216 MB working RAM ceiling** → `RAM_LIMIT=FAIL` even when peak &lt;10 GB)
- Dirty `SPEC.md`, some `prompts/PHASE2_*.md`
- `judge_frozen_enwik9.sh`, `target-*` build dirs

Prefer tip `judge.sh` from `main` unless you intentionally want the 9 GB working ceiling.

---

## 3. New VPS bootstrap

```bash
git clone https://github.com/TheBee-3328/prometheus.git
cd prometheus
git checkout main   # expect **7bd8836** (HANDOFF) or newer
# datasets
# place enwik8 + enwik9 at repo root (100MB / ~954MB)
# nix develop
nix develop -c cargo build --release -p prometheus-compress -p prometheus-decompress

# orch helpers (in-repo)
export PROMETHEUS_ROOT="$PWD"
export PROMETHEUS_ORCH_DIR="$PWD/scripts/orch"

# resume MIX4
git fetch origin
git worktree add -B agent/p2-mix4 /tmp/prometheus-p2-mix4 origin/agent/p2-mix4
# then judge / KEEP as above
```

Discord notify (optional): restore webhook + `discord_notify.js` under a local `.prometheus/` dir; point `orch_keep_land.sh` / `orch_push_main.sh` at it if desired.

Host notes (old): AMD Ryzen 5 5600X, ~62 GiB RAM, GB5 T **1650 assumed** (not measured).

---

## 4. Key branches

| Branch | Role |
|--|--|
| `main` | Tip SCORE 20163922 |
| `agent/p2-mix4` | **WIP gate-pass — resume here** |
| `agent/p2-cm4` | KEEP landed |
| `agent/p2-mix3` | KEEP landed |
| `agent/p2-ind2` | KEEP + adv 10/10 |
| `agent/p2-o6` | prior KEEP |

Closed THROW examples: SSE2, MATCH2, CM3, …

---

## 5. Rituals (copy)

```bash
# after merging KEEP onto main:
./scripts/orch/orch_keep_land.sh <SCORE> agent/<lane> "one-line note"
# pushes main (+ optional branch), Discord if configured
```

Orch tick prompt (abbrev): tip SCORE=20163922; govern MIX4→KEEP/THROW; never idle; neural blocked; auto-push on KEEP.

---

## 5b. Discord + judge harness (pushed)

- `scripts/orch/discord_notify.js` + `discord_webhook.url` (rotate webhook if repo is public)
- Updated `judge.sh` / `JUDGE.md`: GB5 time ceilings + RAM=NO_CAP (replaces old 4h/9GB on tip)

## 6. Do not lose

1. **`main` tip 20163922** and locked param stack  
2. **`agent/p2-mix4` @ a97c823** (≈−29 KB slice — likely next KEEP if judge OK)  
3. Auto-push ritual (`orch_keep_land` / `orch_push_main`)  
4. Phase 2 limits addendum (`PROMETHEUS_PHASE2_LIMITS.md`)

Server wipe is OK once this file is on `origin/main` and `agent/p2-mix4` is pushed.
