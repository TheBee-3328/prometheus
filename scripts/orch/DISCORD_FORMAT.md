# PROMETHEUS Discord status embeds

Webhook URL: `discord_webhook.url` (this directory, mode 600 — never commit).

Send via: `./discord_notify.js <kind> [json-fields…]`  
or: `./discord_notify.js --raw-json '{"embeds":[…]}'`  
Judge result helper: `./discord_judge_result.sh <kind> --title T --desc D --judge-line '…' [--extra-field …]`

## Kinds & colors

| kind | color | when |
|------|-------|------|
| `online` | `#3498db` blue | orch start / monitoring resume |
| `keep` | `#2ecc71` green | enwik8 KEEP (SCORE beat or equal+cleaner) |
| `reject` | `#e67e22` orange | lane REJECT / THROW after finish |
| `throw` | `#f1c40f` gold | early THROW / abort |
| `enwik8` | `#1abc9c` teal | enwik8 judge line / status |
| `enwik9` | `#9b59b6` violet | full enwik9 judge status (**required** resources) |
| `progress` | `#95a5a6` gray | in-flight note (optional) |

## Embed shape (always one embed)

```json
{
  "username": "PROMETHEUS",
  "embeds": [{
    "title": "<short title>",
    "description": "<1–3 lines; markdown OK>",
    "color": <int>,
    "fields": [ /* see conventions */ ],
    "footer": { "text": "PROMETHEUS orch" },
    "timestamp": "<ISO-8601>"
  }]
}
```

## Field conventions

- **Best enwik8** — locked main SCORE when relevant.
- **Judge** — full `judge.sh` summary line in a code block (always for keep/reject/enwik8/enwik9).
- **Δ** — bytes vs baseline or prior best; negative = smaller = better.
- **Next** — one short line of what orch will do next.
- **Resources (compliance)** — **required on every judge/run result** (enwik9 mandatory; enwik8 too when available):

  | Sub-field | Source | Notes |
  |-----------|--------|-------|
  | Wall compress / decompress | `COMPRESS_SECONDS` / `DECOMPRESS_SECONDS` | GNU `%e` |
  | Wall total | `WALL_TOTAL_SECONDS` | sum |
  | CPU compress / decompress | `CPU_*_SECONDS` | `%U+%S` (single-core equiv) |
  | CPU total | `CPU_TOTAL_SECONDS` | sum |
  | Peak RSS | `PEAK_RSS_MB` | max of compress/decomp; Hutter ≤ **10240** MB (10 GB) |
  | RAM·time | `RAM_TIME_GB_H` | `peak_RSS_GB × wall_total_hours` proxy |

  Discord field name: **Resources**. Value example:
  ```
  wall 430.9s + 403.6s = 834.5s
  cpu  428.1s + 401.2s = 829.3s
  peak RSS 3658 MB (≤10240)
  RAM·time 0.847 GB·h
  ```

- Keep ≤8 fields when possible; Resources may replace separate time/RSS fields.

## Hutter compliance (enwik9)

From `SPEC.md`: peak RAM ≤ 10 GB; no GPU; runtime vs Geekbench `T` (`< 70000/T` hours).  
Orch posts Resources on every enwik9 result so operator can compute compliance. Host Geekbench T is unmeasured — note `T=?` in description until measured.

## Examples

```bash
# Judge result (preferred)
./discord_judge_result.sh enwik9 \
  --title "enwik9 judge · main B5" \
  --desc "Operator-requested; T=Geekbench5 unmeasured." \
  --judge-line 'ROUNDTRIP=OK … SCORE=… PEAK_RSS_MB=… CPU_TOTAL_SECONDS=… RAM_TIME_GB_H=…'

# KEEP with resources
./discord_judge_result.sh keep \
  --title "KEEP · B5-PROSE" \
  --desc "Merged to main." \
  --judge-line 'ROUNDTRIP=OK COMPRESSED=20681576 … SCORE=20769768 COMPRESS_SECONDS=430.91 …'
```

## Phase 2 result posts

- Always via `discord_judge_result.sh` from a judge line (never hand-typed SCORE).
- Include commit, dataset, RT, archive, decomp, SCORE (omit if RT fail), times, peak RSS, TIME_LIMIT, RAM_LIMIT.
- RT fail or limit fail → kind `reject`, no trusted SCORE.
- `discord_notify.js` unescapes literal `\n` in field values.
