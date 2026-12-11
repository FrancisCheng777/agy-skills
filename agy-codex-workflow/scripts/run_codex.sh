#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HANDOFF_DIR=".handoff"
MODE="${1:-run}"
shift || true

die() { echo "ERROR: $1" >&2; exit "${2:-2}"; }

LOCAL_ENV_FILE="${HOME}/.gemini/config/agy-codex.env"
if [[ -f "${LOCAL_ENV_FILE}" ]]; then
  while IFS= read -r line || [[ -n "${line}" ]]; do
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z "${line}" || "${line}" == \#* || "${line}" != *=* ]] && continue
    key="${line%%=*}"
    key="${key#export }"
    key="${key// /}"
    [[ "${key}" =~ ^[a-zA-Z_][a-zA-Z_0-9]*$ ]] || continue
    val="${line#*=}"
    val="${val#\"}"
    val="${val%\"}"
    val="${val#\'}"
    val="${val%\'}"
    [[ -n "${!key:-}" ]] || export "${key}=${val}"
  done < "${LOCAL_ENV_FILE}"
fi

SCOPE=""
EXECUTOR=""
TARGET_MODEL="${CODEX_MODEL:-}"
PLAN_PATH="${HANDOFF_DIR}/plan.md"
BASE_BRANCH=""
EFFORT=""
BRIEF_PATH=""
OUT_PATH=""
ANALYZE_RESUME=0
POSITIONAL=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --scope|--executor|--model|-m|--plan|--base|--effort|--brief|--out)
      [[ -n "${2:-}" && "$2" != --* ]] || die "$1 requires a value."
      case "$1" in
        --scope) SCOPE="$2" ;;
        --executor) EXECUTOR="$2" ;;
        --model|-m) TARGET_MODEL="$2" ;;
        --plan) PLAN_PATH="$2" ;;
        --base) BASE_BRANCH="$2" ;;
        --effort) EFFORT="$2" ;;
        --brief) BRIEF_PATH="$2" ;;
        --out) OUT_PATH="$2" ;;
      esac
      shift 2 ;;
    --resume)
      [[ "${MODE}" == analyze ]] || die "--resume is only valid with analyze."
      ANALYZE_RESUME=1
      shift ;;
    --*) die "Unknown option '$1'." ;;
    *) POSITIONAL+=("$1"); shift ;;
  esac
done

case "${MODE}" in
  run|resume|review|analyze|models) ;;
  *) die "Unknown mode '${MODE}'. Use run, resume, review, analyze, or models." ;;
esac
case "${EFFORT}" in
  ""|low|medium|high|xhigh|max) ;;
  *) die "Invalid --effort '${EFFORT}'. Use low|medium|high|xhigh|max." ;;
esac

resolve_model() {
  python3 -IB - "${SCRIPT_DIR}" "$1" <<'PY'
import os
import sys

sys.path.insert(0, sys.argv[1])
from opus_review import claude_settings, magpie_catalog, version_key

catalog = list(dict.fromkeys(magpie_catalog()))
_, discovered, opus = claude_settings(catalog)
override = os.environ.get("OPUS_MODEL", "").strip()
if override and "deepseek" not in override.lower():
    discovered = override
claude = discovered or "jd-opus/cl-op-5-5-a"
excluded = ("deepseek", "claude", "opus", "sonnet", "haiku", "cl-op", "cl-sn", "cl-hk", "anthropic")
codex = [slug for slug in catalog if not any(tag in slug.lower() for tag in excluded)]
jd = [slug for slug in codex if "jd" in slug.lower()]
astra = [slug for slug in codex if "astra" in slug.lower()]
personal_astra = [slug for slug in astra if slug not in jd]
personal_gpt = [slug for slug in codex if slug not in jd and "gpt" in slug.lower() and "reserve" not in slug.lower()]
personal = os.environ.get("CODEX_PERSONAL_MODEL") or max(personal_astra or personal_gpt, key=version_key, default="gpt-6.2-astra")
jd_allowed = [slug for slug in jd if slug not in astra and "-as-" not in slug.lower()]
sol = [slug for slug in jd_allowed if "sol" in slug.lower()]
company = os.environ.get("CODEX_JD_MODEL") or max(sol or jd_allowed, key=version_key, default="")
scope = os.environ.get("DEFAULT_SCOPE", "").strip().lower()
scope = "company" if scope == "company" else "personal"

action = sys.argv[2]
if action == "info":
    print(f"os:               {os.uname().sysname}")
    print(f"default_scope:    {scope}")
    print(f"personal_model:   {personal}")
    print(f"company_jd_model: {company or '(not found on this machine -> falls back to personal)'}")
    print(f"claude_model:     {claude}")
    print(f"claude_candidates: {opus}")
    print(f"jd_candidates:    {jd}")
    print(f"astra_candidates: {astra}")
else:
    print({"personal": personal, "company": company, "claude": claude,
           "claude_discovered": discovered, "default_scope": scope}[action])
PY
}

if [[ "${MODE}" == models ]]; then
  resolve_model info
  exit
fi

mkdir -p "${HANDOFF_DIR}"
IN_GIT=0
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  IN_GIT=1
  EXCLUDE_FILE="$(git rev-parse --git-common-dir)/info/exclude"
  mkdir -p "$(dirname "${EXCLUDE_FILE}")"
  grep -qxF ".handoff/" "${EXCLUDE_FILE}" 2>/dev/null || echo ".handoff/" >> "${EXCLUDE_FILE}"
fi

RAW_LOG="${HANDOFF_DIR}/codex-raw.log"
REPORT_FILE="${HANDOFF_DIR}/codex-report.md"
SESSION_FILE="${HANDOFF_DIR}/last_session_id"
EXECUTOR_FILE="${HANDOFF_DIR}/last_executor"
if [[ "${MODE}" == analyze ]]; then
  RAW_LOG="${HANDOFF_DIR}/analyze-raw.log"
  REPORT_FILE="${OUT_PATH:-${HANDOFF_DIR}/analyze-report.md}"
  SESSION_FILE="${HANDOFF_DIR}/last_analyze_session_id"
  EXECUTOR_FILE="${HANDOFF_DIR}/last_analyze_executor"
fi

CLAUDE_BIN="${CLAUDE_BIN:-$(command -v claude || true)}"
SID=""
if [[ "${MODE}" == resume || "${ANALYZE_RESUME}" == 1 ]]; then
  [[ -s "${SESSION_FILE}" ]] || die "No saved session ID at ${SESSION_FILE}."
  SID="$(cat "${SESSION_FILE}")"
  if [[ -z "${EXECUTOR}" && -s "${EXECUTOR_FILE}" ]]; then
    EXECUTOR="$(cat "${EXECUTOR_FILE}")"
  fi
fi
if [[ -z "${EXECUTOR}" && "${MODE}" == analyze && -x "${CLAUDE_BIN}" ]]; then
  [[ -z "$(resolve_model claude_discovered)" ]] || EXECUTOR=claude
fi
EXECUTOR="${EXECUTOR:-codex}"
case "${MODE}/${EXECUTOR}" in
  analyze/opus) EXECUTOR=claude ;;
  review/opus|*/claude|*/codex) ;;
  *) die "Unknown executor '${EXECUTOR}' for ${MODE}." ;;
esac
SCOPE="${SCOPE:-$(resolve_model default_scope)}"
case "${SCOPE}" in personal|company) ;; *) die "Unknown scope '${SCOPE}'." ;; esac
FALLBACK_NOTE=""
if [[ -z "${TARGET_MODEL}" ]]; then
  if [[ "${EXECUTOR}" == codex ]]; then
    TARGET_MODEL="$(resolve_model "${SCOPE}")"
    if [[ -z "${TARGET_MODEL}" ]]; then
      TARGET_MODEL="$(resolve_model personal)"
      FALLBACK_NOTE=" (no JD model found on this machine; fell back to personal subscription)"
    fi
  else
    TARGET_MODEL="$(resolve_model claude)"
  fi
fi

if [[ "${EXECUTOR}" == codex ]]; then
  CODEX_BIN="${CODEX_BIN:-$(command -v codex || true)}"
  [[ -x "${CODEX_BIN}" ]] || die "'codex' CLI not found on PATH." 127
  CODEX_FLAGS=(-m "${TARGET_MODEL}")
  [[ -z "${EFFORT}" ]] || CODEX_FLAGS+=(-c "model_reasoning_effort=\"${EFFORT}\"")
fi

append_untracked() {
  local file size reason rc total=0
  while IFS= read -r -d '' file; do
    reason=""
    if [[ -L "${file}" || ! -f "${file}" || ! -r "${file}" ]]; then
      reason="not a readable regular file"
    else
      size="$(wc -c < "${file}" || true)"
      if [[ ! "${size}" =~ ^[[:space:]]*[0-9]+[[:space:]]*$ ]]; then
        reason="size unavailable"
      elif (( size > 102400 )); then
        reason="over 100 KiB"
      elif ! cmp -s "./${file}" <(LC_ALL=C tr -d '\000' < "${file}"); then
        reason="binary"
      elif (( total + size > 200000 )); then
        reason="200000-byte total cap"
      else
        rc=0
        git diff --no-ext-diff --no-index -- /dev/null "./${file}" || rc=$?
        (( rc <= 1 )) || return "${rc}"
        total=$((total + size))
      fi
    fi
    [[ -z "${reason}" ]] || printf 'skipped_untracked: %s (%s)\n' "${file}" "${reason}" >&2
  done
}

if [[ "${MODE}" == review ]]; then
  REPORT_FILE="${HANDOFF_DIR}/independent-review.md"
  RAW_LOG="${HANDOFF_DIR}/independent-review-raw.log"
  if [[ "${EXECUTOR}" != codex ]]; then
    DIFF_FILE="${HANDOFF_DIR}/review-diff.patch"
    if [[ -z "${BASE_BRANCH}" ]] && ! git rev-parse --verify HEAD >/dev/null 2>&1; then
      BASE_BRANCH="$(git hash-object -t tree /dev/null)"
    fi
    git diff "${BASE_BRANCH:-HEAD}" -- > "${DIFF_FILE}"
    git ls-files --others --exclude-standard -z | append_untracked >> "${DIFF_FILE}"
    if [[ ! -s "${DIFF_FILE}" ]]; then
      echo "No diff found to review."
      exit 0
    fi
    CMD=(python3 "${SCRIPT_DIR}/opus_review.py" --plan "${PLAN_PATH}" --diff "${DIFF_FILE}"
         --model "${TARGET_MODEL}" --max-tokens 16384 --out "${REPORT_FILE}")
    [[ -z "${EFFORT}" ]] || CMD+=(--effort "${EFFORT/xhigh/high}")
    "${CMD[@]}"
    echo "=== Independent Review Complete ==="
    echo "reviewed_by: opus / ${TARGET_MODEL}"
    echo "report:      ${REPORT_FILE}"
    exit 0
  fi
  CMD=("${CODEX_BIN}" exec review "${CODEX_FLAGS[@]}" --ephemeral --json -o "${REPORT_FILE}")
  if [[ -n "${BASE_BRANCH}" ]]; then
    CMD+=(--base "${BASE_BRANCH}")
  else
    CMD+=(--uncommitted)
  fi
  [[ -z "${POSITIONAL[0]:-}" ]] || CMD+=("${POSITIONAL[0]}")
  rm -f "${REPORT_FILE}"
  EXIT_CODE=0
  "${CMD[@]}" > "${RAW_LOG}" 2>&1 || EXIT_CODE=$?
  [[ -s "${REPORT_FILE}" ]] || tail -n 80 "${RAW_LOG}" > "${REPORT_FILE}"
  echo "=== Independent Review Complete ==="
  echo "reviewed_by: codex-review / ${TARGET_MODEL}${FALLBACK_NOTE}"
  echo "exit_code:   ${EXIT_CODE}"
  echo "report:      ${REPORT_FILE}"
  echo "raw_log:     ${RAW_LOG}"
  exit "${EXIT_CODE}"
fi

extract_claude_result() {
  python3 - "${RAW_LOG}" "${REPORT_FILE}" <<'PY'
import json
import sys
from itertools import chain
from pathlib import Path

text = Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace")
# Headless Claude can prefix the result with stderr warnings.
lines = (line[line.index("{"):] for line in reversed(text.splitlines()) if "{" in line)
for candidate in chain((text,), lines):
    try:
        obj = json.loads(candidate)
    except ValueError:
        continue
    if isinstance(obj, dict) and isinstance(obj.get("result"), str) and obj["result"].strip():
        Path(sys.argv[2]).write_text(obj["result"].strip() + "\n", encoding="utf-8")
        sid = obj.get("session_id")
        if isinstance(sid, str):
            print(sid.strip())
        break
PY
}

session_id() {
  local parsed
  if [[ "${EXECUTOR}" == claude ]]; then
    parsed="$(extract_claude_result)" || return 1
    if [[ -n "${parsed}" ]]; then
      printf '%s\n' "${parsed}"
      return
    fi
  fi
  local uuid='[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
  grep -oiE "(session[_ ]id|thread[_ ]id)[\": =]+${uuid}" "${RAW_LOG}" |
    tail -n 1 | grep -oiE "${uuid}" || true
}

analysis_status() {
  git -c status.renames=false status --porcelain=v1 --untracked-files=all -- ':(exclude,top).handoff'
}

case "${MODE}" in
  run)
    PLAN_PATH="${POSITIONAL[0]:-${PLAN_PATH}}"
    [[ -f "${PLAN_PATH}" ]] || die "Plan file not found: ${PLAN_PATH}"
    mkdir -p "${HANDOFF_DIR}/history"
    ARCHIVE="${HANDOFF_DIR}/history/plan-$(date +%Y%m%d-%H%M%S)"
    [[ ! -e "${ARCHIVE}.md" ]] || ARCHIVE="${ARCHIVE}-$$"
    cp "${PLAN_PATH}" "${ARCHIVE}.md"
    echo "archived_plan: ${ARCHIVE}.md"
    PROMPT="Read ${PLAN_PATH} and implement it in this workspace. Respect all Non-Goals and Constraints. Run the plan's acceptance commands. Summarize changed files, verification results, deviations, and open risks in Markdown."
    ;;
  resume)
    [[ -n "${POSITIONAL[0]:-}" ]] || die "resume requires follow-up instructions."
    PROMPT="${POSITIONAL[0]} End with a concise markdown summary of changes and verification results."
    ;;
  analyze)
    PROMPT="${POSITIONAL[*]-}"
    if [[ "${ANALYZE_RESUME}" == 1 ]]; then
      [[ -n "${PROMPT}" ]] || die "analyze --resume requires follow-up instructions."
      PROMPT="Continue the same read-only analysis session. ${PROMPT}"
    elif [[ -z "${PROMPT}" || -n "${BRIEF_PATH}" ]]; then
      BRIEF_PATH="${BRIEF_PATH:-${HANDOFF_DIR}/analyze-brief.md}"
      [[ -f "${BRIEF_PATH}" ]] || die "Analysis brief not found: ${BRIEF_PATH}"
      PROMPT="Read and follow ${BRIEF_PATH}. ${PROMPT}"
    fi
    PROMPT="${PROMPT}

Keep all writes under .handoff/. Put diagnostic scripts in .handoff/diag_*.py.
Run the real commands and inspect complete outputs. Explain any deliberate truncation.
Return Markdown with these sections:
1. Executive Verdict (PASS/FAIL)
2. Verified Facts & Quantitative Tables (cite file, script, or command evidence)
3. Hypotheses Falsified vs Confirmed
4. Unverified Speculations
5. Recommended Next Actions"
    ;;
esac

if [[ "${EXECUTOR}" == claude ]]; then
  [[ -x "${CLAUDE_BIN}" ]] || die "'claude' CLI not found on PATH." 127
  CMD=("${CLAUDE_BIN}" -p --model "${TARGET_MODEL}" --permission-mode "${CLAUDE_PERMISSION_MODE:-bypassPermissions}" --output-format json)
  [[ -z "${EFFORT}" ]] || CMD+=(--effort "${EFFORT}")
  [[ -z "${SID}" ]] || CMD+=(--resume "${SID}")
else
  EXEC_HELP="$("${CODEX_BIN}" exec --help 2>&1 || true)"
  CMD=("${CODEX_BIN}" exec)
  if [[ -n "${SID}" ]]; then
    CMD+=(resume)
  else
    CMD+=(-s "${CODEX_SANDBOX:-workspace-write}")
    [[ "${EXEC_HELP}" != *--full-auto* ]] || CMD+=(--full-auto)
  fi
  [[ "${EXEC_HELP}" != *--json* ]] || CMD+=(--json)
  if [[ "${EXEC_HELP}" == *--output-last-message* || "${EXEC_HELP}" == *' -o'* ]]; then
    CMD+=(-o "${REPORT_FILE}")
  fi
  CMD+=("${CODEX_FLAGS[@]}")
  if [[ -n "${CODEX_EXTRA_ARGS:-}" ]]; then
    read -r -a extra_args <<< "${CODEX_EXTRA_ARGS}"
    CMD+=("${extra_args[@]}")
  fi
  [[ -z "${SID}" ]] || CMD+=("${SID}")
fi
CMD+=("${PROMPT}")

if [[ "${MODE}" == analyze && "${IN_GIT}" == 1 ]]; then
  BEFORE="$(analysis_status)"
fi
rm -f "${REPORT_FILE}"
EXIT_CODE=0
"${CMD[@]}" > "${RAW_LOG}" 2>&1 || EXIT_CODE=$?
RESULT_SESSION="$(session_id)"
SID="${RESULT_SESSION:-${SID}}"
if [[ -n "${SID}" ]]; then
  printf '%s\n' "${SID}" > "${SESSION_FILE}"
else
  rm -f "${SESSION_FILE}"
fi
echo "${EXECUTOR}" > "${EXECUTOR_FILE}"

TITLE="Handoff Execution"
LABEL="executed_by"
TAIL_LINES=80
if [[ "${MODE}" == analyze ]]; then
  TITLE="Analysis"
  LABEL="analyzed_by"
  TAIL_LINES=100
fi
if [[ ! -s "${REPORT_FILE}" ]]; then
  {
    printf '# %s (Fallback Tail)\n\nLast %s lines of `%s`:\n\n```text\n' "${TITLE}" "${TAIL_LINES}" "${RAW_LOG}"
    tail -n "${TAIL_LINES}" "${RAW_LOG}"
    echo '```'
  } > "${REPORT_FILE}"
fi
if [[ "${MODE}" == analyze && "${IN_GIT}" == 1 ]]; then
  AFTER="$(analysis_status)"
  if [[ "${BEFORE}" != "${AFTER}" ]]; then
    echo "WARNING: analyze changed workspace status outside .handoff/ (read-only violation):" >&2
    diff <(printf '%s\n' "${BEFORE}") <(printf '%s\n' "${AFTER}") >&2 || [[ $? == 1 ]]
  fi
fi
echo "=== ${TITLE} Complete ==="
echo "${LABEL}: ${EXECUTOR} / ${TARGET_MODEL}${FALLBACK_NOTE}"
echo "scope:       ${SCOPE}"
echo "exit_code:   ${EXIT_CODE}"
echo "report:      ${REPORT_FILE}"
echo "raw_log:     ${RAW_LOG}"
if [[ -n "${SID}" ]]; then
  echo "session:     ${SID}"
  if [[ "${EXECUTOR}" == claude ]]; then
    echo "takeover:    claude --resume ${SID}"
  else
    echo "takeover:    codex resume ${SID}"
  fi
fi
exit "${EXIT_CODE}"
