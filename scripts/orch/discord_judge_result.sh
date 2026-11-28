#!/usr/bin/env bash
# Post a judge/run result embed from judge output (never hand-written SCORE).
# Usage:
#   discord_judge_result.sh <kind> --title T --desc D --judge-line 'KEY=VAL …' \
#     [--commit SHA] [--field "Name|Value|inline"]...
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
NOTIFY="${DIR}/discord_notify.js"

kind="${1:-}"; shift || true
[[ -n "${kind}" ]] || { echo "usage: $0 <kind> --title T --desc D --judge-line '…'" >&2; exit 2; }

title="" desc="" judge_line="" commit=""
extra_fields=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --title) title="$2"; shift 2 ;;
    --desc|--description) desc="$2"; shift 2 ;;
    --judge-line) judge_line="$2"; shift 2 ;;
    --commit) commit="$2"; shift 2 ;;
    --field) extra_fields+=("$2"); shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

kv() {
  local key="$1"
  printf '%s' "${judge_line}" | tr ' ' '\n' | awk -F= -v k="$key" '$1==k{print $2; exit}'
}

rt="$(kv ROUNDTRIP)"
# Failed RT or REJECTED: never show SCORE
if [[ "${rt}" == "FAIL" || -z "${rt}" ]]; then
  kind="reject"
  title="${title:-REJECTED · round-trip fail}"
  args=( reject --title "${title}" )
  [[ -n "${desc}" ]] && args+=( --desc "${desc}" )
  [[ -n "${commit}" ]] && args+=( --field "Commit|\`${commit}\`|true" )
  args+=( --field "ROUNDTRIP|FAIL|true" )
  args+=( --field "SCORE|*(omitted — RT fail)*|true" )
  if [[ -n "${judge_line}" ]]; then
    args+=( --field "Judge|${judge_line}|false" )
  fi
  for f in "${extra_fields[@]+"${extra_fields[@]}"}"; do
    args+=( --field "${f}" )
  done
  exec "${NOTIFY}" "${args[@]}"
fi

comp_s="$(kv COMPRESS_SECONDS)"
decomp_s="$(kv DECOMPRESS_SECONDS)"
peak="$(kv PEAK_RSS_MB)"
cpu_c="$(kv CPU_COMPRESS_SECONDS)"
cpu_d="$(kv CPU_DECOMPRESS_SECONDS)"
cpu_t="$(kv CPU_TOTAL_SECONDS)"
wall_t="$(kv WALL_TOTAL_SECONDS)"
ram_h="$(kv RAM_TIME_GB_H)"
score="$(kv SCORE)"
comp_b="$(kv COMPRESSED)"
decomp_b="$(kv DECOMPRESSOR)"
tlim="$(kv TIME_LIMIT)"
ctlim="$(kv COMPRESS_TIME_LIMIT)"
dtlim="$(kv DECOMPRESS_TIME_LIMIT)"
ram_mode="$(kv RAM)"
[[ -z "${ram_mode}" ]] && ram_mode="$(kv RAM_LIMIT)"
ram_label="$(kv RAM_LABEL)"
gb5="$(kv GB5_T)"
gb5src="$(kv GB5_T_SOURCE)"
h_h="$(kv H_HOURS)"
wc_s="$(kv WORKING_CEILING_S)"
orig_h="$(kv ORIG_SHA256)"
rt_h="$(kv ROUNDTRIP_SHA256)"

if [[ -z "${wall_t}" && -n "${comp_s}" && -n "${decomp_s}" ]]; then
  wall_t="$(awk -v c="${comp_s}" -v d="${decomp_s}" 'BEGIN{printf "%.2f", c+d}')"
fi
if [[ -z "${cpu_t}" && -n "${cpu_c}" && -n "${cpu_d}" ]]; then
  cpu_t="$(awk -v c="${cpu_c}" -v d="${cpu_d}" 'BEGIN{printf "%.2f", c+d}')"
fi
if [[ -z "${ram_h}" && -n "${peak}" && -n "${wall_t}" ]]; then
  ram_h="$(awk -v mb="${peak}" -v w="${wall_t}" 'BEGIN{printf "%.4f", (mb/1024.0)*(w/3600.0)}')"
fi

[[ -z "${cpu_c}" ]] && cpu_c="n/a"
[[ -z "${cpu_d}" ]] && cpu_d="n/a"
[[ -z "${cpu_t}" ]] && cpu_t="n/a"
[[ -z "${ram_h}" ]] && ram_h="n/a"
[[ -z "${comp_s}" ]] && comp_s="?"
[[ -z "${decomp_s}" ]] && decomp_s="?"
[[ -z "${wall_t}" ]] && wall_t="?"
[[ -z "${peak}" ]] && peak="?"
[[ -z "${tlim}" ]] && tlim="?"
[[ -z "${ctlim}" ]] && ctlim="?"
[[ -z "${dtlim}" ]] && dtlim="?"
[[ -z "${ram_mode}" ]] && ram_mode="?"
[[ -z "${ram_label}" ]] && ram_label="UNVERIFIED_FOR_10GB"
[[ -z "${gb5}" ]] && gb5="1650"
[[ -z "${gb5src}" ]] && gb5src="assumed"

# Time fail or hard RAM ceiling fail → REJECTED; never post as submittable without ceiling pass
if [[ "${tlim}" == "FAIL" || "${ram_mode}" == "FAIL" ]]; then
  kind="reject"
  title="${title:-REJECTED · limit fail}"
fi

resources=$(printf 'T=%s (%s) H=%sh working=%ss\nwall %ss(%s) + %ss(%s) = %ss\ncpu  %ss + %ss = %ss\npeak RSS %s MB · RAM=%s\n%s\nRAM·time %s GB·h' \
  "${gb5}" "${gb5src}" "${h_h:-?}" "${wc_s:-?}" \
  "${comp_s}" "${ctlim}" "${decomp_s}" "${dtlim}" "${wall_t}" \
  "${cpu_c}" "${cpu_d}" "${cpu_t}" \
  "${peak}" "${ram_mode}" \
  "${ram_label}" \
  "${ram_h}")

args=( "${kind}" )
[[ -n "${title}" ]] && args+=( --title "${title}" )
[[ -n "${desc}" ]] && args+=( --desc "${desc}" )
[[ -n "${commit}" ]] && args+=( --field "Commit|\`${commit}\`|true" )
[[ -n "${comp_b}" ]] && args+=( --field "Archive|${comp_b} B|true" )
[[ -n "${decomp_b}" ]] && args+=( --field "Decomp|${decomp_b} B|true" )
if [[ "${kind}" != "reject" && -n "${score}" ]]; then
  # Never imply submittable without CEILING_TEST_PASS
  if [[ "${ram_label}" == "CEILING_TEST_PASS" ]]; then
    args+=( --field "SCORE|**${score}** · RT ${rt}|true" )
  else
    args+=( --field "SCORE|**${score}** · RT ${rt} · *${ram_label}*|true" )
  fi
elif [[ -n "${score}" ]]; then
  args+=( --field "SCORE|*(rejected)* ${score}|true" )
fi
args+=( --field "Limits|TIME ${tlim} (c ${ctlim}/d ${dtlim}) · RAM ${ram_mode}|true" )
args+=( --field "Label|${ram_label}|true" )
args+=( --field "Resources|${resources}|false" )
if [[ -n "${orig_h}" ]]; then
  args+=( --field "SHA256|orig ${orig_h:0:12}… · rt ${rt_h:0:12}…|false" )
fi
if [[ -n "${judge_line}" ]]; then
  jl="${judge_line}"
  if [[ ${#jl} -gt 900 ]]; then jl="${jl:0:900}…"; fi
  args+=( --field "Judge|${jl}|false" )
fi
for f in "${extra_fields[@]+"${extra_fields[@]}"}"; do
  args+=( --field "${f}" )
done

exec "${NOTIFY}" "${args[@]}"
