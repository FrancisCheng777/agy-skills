#!/usr/bin/env bash
set -euo pipefail

# Cross-platform (macOS + Linux) runner for handing off .handoff/plan.md to
# OpenAI Codex CLI (default) or Claude Code CLI (via Magpie/OpenOx), plus
# zero-context independent code review (`review`).
#
# Model routing policy (version-agnostic):
#   - Default scope is `personal` (safest default unless explicitly marked `jd`).
#   - `personal`: highest-version personal subscription GPT model (`astra` tier).
#   - `company`:  highest-version `jd` `sol`-tier model (never `jd` `astra`).
#                 If no `jd` model exists on this machine, auto-falls back to
#                 the personal subscription highest model.
#   - `--executor claude`: runs `claude -p` using the highest OpenOx Claude Opus.
#   - `review`: runs zero-context independent code review via `codex exec review`
#               (default) or `--executor opus` (cross-family Opus diff review).
#
# Usage:
#   run_codex.sh run [--scope personal|company] [--executor codex|claude] [--model <slug>] [--plan <path>]
#   run_codex.sh resume [--executor codex|claude] [--model <slug>] "<follow-up instructions>"
#   run_codex.sh review [--scope personal|company] [--executor codex|opus] [--model <slug>] [--base <branch>]
#   run_codex.sh models
#
# Optional machine-local config (do NOT commit to public Git):
#   $HOME/.gemini/config/agy-codex.env

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HANDOFF_DIR=".handoff"
RAW_LOG="${HANDOFF_DIR}/codex-raw.log"
REPORT_FILE="${HANDOFF_DIR}/codex-report.md"
REVIEW_REPORT="${HANDOFF_DIR}/independent-review.md"
REVIEW_RAW_LOG="${HANDOFF_DIR}/independent-review-raw.log"
SESSION_FILE="${HANDOFF_DIR}/last_session_id"
EXECUTOR_FILE="${HANDOFF_DIR}/last_executor"

# Load optional machine-local env file (never overwrite explicit env vars)
LOCAL_ENV_FILE="${HOME}/.gemini/config/agy-codex.env"
if [[ -f "${LOCAL_ENV_FILE}" ]]; then
  while IFS= read -r line || [[ -n "${line}" ]]; do
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z "${line}" || "${line}" == \#* || "${line}" != *=* ]] && continue
    key="${line%%=*}"
    key="${key#export }"
    key="${key// /}"
    val="${line#*=}"
    val="${val#\"}"
    val="${val%\"}"
    val="${val#\'}"
    val="${val%\'}"
    if [[ -z "${!key:-}" ]]; then
      export "${key}=${val}"
    fi
  done < "${LOCAL_ENV_FILE}"
fi

MODE="${1:-run}"
shift || true

# Version-agnostic model resolver reading local Magpie catalogs
resolve_models_py() {
  python3 - "$1" <<'PY'
import json, os, re, sys
from pathlib import Path

action = sys.argv[1]
codex_home = Path(os.environ.get("CODEX_HOME", str(Path.home() / ".codex")))
catalog_files = [
    codex_home / "magpie-desktop-models.json",
    codex_home / "magpie-models.json",
]

slugs = []
seen = set()
for fp in catalog_files:
    if not fp.is_file():
        continue
    try:
        data = json.loads(fp.read_text(encoding="utf-8", errors="replace"))
        items = data.get("models", []) if isinstance(data, dict) else data
        if isinstance(items, list):
            for item in items:
                s = item.get("slug") or item.get("id") if isinstance(item, dict) else str(item)
                if s and s not in seen:
                    seen.add(s)
                    slugs.append(str(s))
    except Exception:
        pass

claude_slugs = []
claude_settings = Path.home() / ".claude" / "settings.json"
if claude_settings.is_file():
    try:
        cdata = json.loads(claude_settings.read_text(encoding="utf-8", errors="replace"))
        for opt in cdata.get("modelPicker", {}).get("options", []):
            if isinstance(opt, dict) and isinstance(opt.get("model"), str):
                claude_slugs.append(re.sub(r"\[[^\]]+\]$", "", opt["model"]).strip())
    except Exception:
        pass

def version_key(slug: str) -> tuple:
    nums = [int(n) for n in re.findall(r"\d+", slug)]
    no_prefix_bonus = 1 if "/" not in slug else 0
    return (tuple(nums), no_prefix_bonus, slug)

def pick_highest(candidates: list[str]) -> str:
    if not candidates:
        return ""
    return max(candidates, key=version_key)

def find_personal_best() -> str:
    env_p = os.environ.get("CODEX_PERSONAL_MODEL", "").strip()
    if env_p:
        return env_p
    astra = [s for s in slugs if "astra" in s.lower() and "jd" not in s.lower()]
    if astra:
        return pick_highest(astra)
    gpts = [s for s in slugs if "gpt" in s.lower() and "jd" not in s.lower() and "reserve" not in s.lower()]
    if gpts:
        return pick_highest(gpts)
    return "gpt-6.2-astra"

def find_company_jd_sol() -> str:
    env_jd = os.environ.get("CODEX_JD_MODEL", "").strip()
    if env_jd:
        return env_jd
    jd_sol = [
        s for s in slugs
        if "jd" in s.lower() and "sol" in s.lower() and "astra" not in s.lower()
    ]
    if jd_sol:
        return pick_highest(jd_sol)
    jd_non_astra = [
        s for s in slugs
        if "jd" in s.lower() and "astra" not in s.lower()
    ]
    if jd_non_astra:
        return pick_highest(jd_non_astra)
    return ""

def find_claude_opus() -> str:
    env_c = os.environ.get("OPUS_MODEL", "").strip()
    if env_c:
        return env_c
    all_c = list(dict.fromkeys(claude_slugs + slugs))
    openox_opus = [s for s in all_c if "openox" in s.lower() and "opus" in s.lower()]
    if openox_opus:
        return pick_highest(openox_opus)
    any_opus = [s for s in all_c if "opus" in s.lower()]
    if any_opus:
        return pick_highest(any_opus)
    return "openox/claude-opus-5-5"

personal_model = find_personal_best()
jd_model = find_company_jd_sol()
claude_model = find_claude_opus()

default_scope = os.environ.get("DEFAULT_SCOPE", "personal").strip().lower()
if default_scope not in ("personal", "company"):
    default_scope = "personal"

if action == "info":
    print(f"os:               {os.uname().sysname}")
    print(f"default_scope:    {default_scope}")
    print(f"personal_model:   {personal_model}")
    print(f"company_jd_model: {jd_model or '(not found on this machine -> falls back to personal)'}")
    print(f"claude_model:     {claude_model}")
    print(f"jd_candidates:    {[s for s in slugs if 'jd' in s.lower()]}")
    print(f"astra_candidates: {[s for s in slugs if 'astra' in s.lower()]}")
elif action == "personal":
    print(personal_model)
elif action == "company":
    print(jd_model)
elif action == "claude":
    print(claude_model)
elif action == "default_scope":
    print(default_scope)
PY
}

if [[ "${MODE}" == "models" ]]; then
  resolve_models_py info
  exit 0
fi

# Ensure .handoff directory exists and is locally git-excluded (without dirtying .gitignore)
mkdir -p "${HANDOFF_DIR}"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  GIT_COMMON_DIR="$(git rev-parse --git-common-dir)"
  EXCLUDE_FILE="${GIT_COMMON_DIR}/info/exclude"
  mkdir -p "$(dirname "${EXCLUDE_FILE}")"
  if [[ ! -f "${EXCLUDE_FILE}" ]] || ! grep -qxF ".handoff/" "${EXCLUDE_FILE}"; then
    echo ".handoff/" >> "${EXCLUDE_FILE}"
  fi
fi

# Parse optional flags
SCOPE=""
EXECUTOR=""
MODEL_OVERRIDE="${CODEX_MODEL:-}"
PLAN_PATH="${HANDOFF_DIR}/plan.md"
BASE_BRANCH=""
POSITIONAL=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --scope)
      SCOPE="${2:-}"
      shift 2
      ;;
    --executor)
      EXECUTOR="${2:-}"
      shift 2
      ;;
    --model|-m)
      MODEL_OVERRIDE="${2:-}"
      shift 2
      ;;
    --plan)
      PLAN_PATH="${2:-}"
      shift 2
      ;;
    --base)
      BASE_BRANCH="${2:-}"
      shift 2
      ;;
    *)
      POSITIONAL+=("$1")
      shift
      ;;
  esac
done

if [[ -z "${EXECUTOR}" ]]; then
  if [[ "${MODE}" == "resume" && -s "${EXECUTOR_FILE}" ]]; then
    EXECUTOR="$(cat "${EXECUTOR_FILE}")"
  else
    EXECUTOR="codex"
  fi
fi

if [[ -z "${SCOPE}" ]]; then
  SCOPE="$(resolve_models_py default_scope)"
fi

TARGET_MODEL="${MODEL_OVERRIDE}"
FALLBACK_NOTE=""
if [[ -z "${TARGET_MODEL}" ]]; then
  if [[ "${EXECUTOR}" == "claude" || "${EXECUTOR}" == "opus" ]]; then
    TARGET_MODEL="$(resolve_models_py claude)"
  elif [[ "${SCOPE}" == "company" ]]; then
    TARGET_MODEL="$(resolve_models_py company)"
    if [[ -z "${TARGET_MODEL}" ]]; then
      TARGET_MODEL="$(resolve_models_py personal)"
      FALLBACK_NOTE=" (no JD model found on this machine; fell back to personal subscription)"
    fi
  else
    TARGET_MODEL="$(resolve_models_py personal)"
  fi
fi

# --- Zero-context independent review mode (`review`) ---
if [[ "${MODE}" == "review" ]]; then
  if [[ "${EXECUTOR}" == "opus" || "${EXECUTOR}" == "claude" ]]; then
    DIFF_FILE="${HANDOFF_DIR}/review-diff.patch"
    if [[ -n "${BASE_BRANCH}" ]]; then
      git diff "${BASE_BRANCH}" > "${DIFF_FILE}"
    else
      git diff HEAD > "${DIFF_FILE}"
    fi
    if [[ ! -s "${DIFF_FILE}" ]]; then
      echo "No diff found to review."
      exit 0
    fi
    python3 "${SCRIPT_DIR}/opus_review.py" \
      --plan "${PLAN_PATH}" \
      --diff "${DIFF_FILE}" \
      --model "${TARGET_MODEL}" \
      --out "${REVIEW_REPORT}"
    echo "=== Independent Review Complete ==="
    echo "reviewed_by: opus / ${TARGET_MODEL}"
    echo "report:      ${REVIEW_REPORT}"
    exit 0
  fi

  CODEX_BIN="${CODEX_BIN:-$(command -v codex || true)}"
  if [[ -z "${CODEX_BIN}" || ! -x "${CODEX_BIN}" ]]; then
    echo "ERROR: 'codex' CLI not found on PATH." >&2
    exit 127
  fi

  rm -f "${REVIEW_REPORT}"
  CMD=("${CODEX_BIN}" exec review)
  if [[ -n "${BASE_BRANCH}" ]]; then
    CMD+=("--base" "${BASE_BRANCH}")
  else
    CMD+=("--uncommitted")
  fi
  if [[ -n "${TARGET_MODEL}" ]]; then
    CMD+=("-m" "${TARGET_MODEL}")
  fi
  CMD+=("--ephemeral" "--json" "-o" "${REVIEW_REPORT}")
  if [[ ${#POSITIONAL[@]} -gt 0 ]]; then
    CMD+=("${POSITIONAL[0]}")
  fi

  set +e
  "${CMD[@]}" > "${REVIEW_RAW_LOG}" 2>&1
  EXIT_CODE=$?
  set -e

  if [[ ! -s "${REVIEW_REPORT}" ]]; then
    tail -n 80 "${REVIEW_RAW_LOG}" > "${REVIEW_REPORT}"
  fi
  echo "=== Independent Review Complete ==="
  echo "reviewed_by: codex-review / ${TARGET_MODEL}${FALLBACK_NOTE}"
  echo "exit_code:   ${EXIT_CODE}"
  echo "report:      ${REVIEW_REPORT}"
  echo "raw_log:     ${REVIEW_RAW_LOG}"
  exit "${EXIT_CODE}"
fi

extract_session_id() {
  local log_file="$1"
  grep -oiE '(session[_ ]id|thread[_ ]id)[": =]+[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' "${log_file}" \
    | tail -n 1 \
    | grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' || true
}

finalize_outputs() {
  local exit_code="$1"
  local sid
  sid="$(extract_session_id "${RAW_LOG}")"
  if [[ -n "${sid}" ]]; then
    echo "${sid}" > "${SESSION_FILE}"
  fi
  echo "${EXECUTOR}" > "${EXECUTOR_FILE}"

  if [[ ! -s "${REPORT_FILE}" ]]; then
    {
      echo "# Execution Summary (Fallback Tail)"
      echo ""
      echo "> Note: Structured report file was empty; showing the last 80 lines of \`${RAW_LOG}\`."
      echo ""
      echo '```text'
      tail -n 80 "${RAW_LOG}"
      echo '```'
    } > "${REPORT_FILE}"
  fi

  echo "=== Handoff Execution Complete ==="
  echo "executed_by: ${EXECUTOR} / ${TARGET_MODEL}${FALLBACK_NOTE}"
  echo "scope:       ${SCOPE}"
  echo "exit_code:   ${exit_code}"
  echo "report:      ${REPORT_FILE}"
  echo "raw_log:     ${RAW_LOG}"
  if [[ -s "${SESSION_FILE}" ]]; then
    local saved_sid
    saved_sid="$(cat "${SESSION_FILE}")"
    echo "session:     ${saved_sid}"
    if [[ "${EXECUTOR}" == "claude" ]]; then
      echo "takeover:    claude --resume ${saved_sid}"
    else
      echo "takeover:    codex resume ${saved_sid}"
    fi
  fi
  return "${exit_code}"
}

# --- Claude Code CLI execution path (via Magpie/OpenOx) ---
if [[ "${EXECUTOR}" == "claude" ]]; then
  CLAUDE_BIN="${CLAUDE_BIN:-$(command -v claude || true)}"
  if [[ -z "${CLAUDE_BIN}" || ! -x "${CLAUDE_BIN}" ]]; then
    echo "ERROR: 'claude' CLI not found on PATH." >&2
    exit 127
  fi

  rm -f "${REPORT_FILE}"
  case "${MODE}" in
    run)
      if [[ ${#POSITIONAL[@]} -gt 0 ]]; then
        PLAN_PATH="${POSITIONAL[0]}"
      fi
      if [[ ! -f "${PLAN_PATH}" ]]; then
        echo "ERROR: Plan file not found: ${PLAN_PATH}" >&2
        exit 2
      fi
      PROMPT="Read ${PLAN_PATH} carefully and implement it completely in this workspace. Respect all Non-Goals and Constraints. Run the acceptance/verification commands listed in the plan. End with a concise markdown summary of: (1) files modified/created, (2) verification command outcomes, and (3) any deviations or open risks."
      CMD=("${CLAUDE_BIN}" -p --model "${TARGET_MODEL}" --permission-mode acceptEdits --output-format json "${PROMPT}")
      ;;
    resume)
      FOLLOWUP="${POSITIONAL[0]:-}"
      if [[ -z "${FOLLOWUP}" ]]; then
        echo "ERROR: Usage: run_codex.sh resume --executor claude \"<follow-up instructions>\"" >&2
        exit 2
      fi
      if [[ ! -s "${SESSION_FILE}" ]]; then
        echo "ERROR: No saved session ID at ${SESSION_FILE}." >&2
        exit 2
      fi
      SID="$(cat "${SESSION_FILE}")"
      CMD=("${CLAUDE_BIN}" -p --resume "${SID}" --model "${TARGET_MODEL}" --permission-mode acceptEdits --output-format json "${FOLLOWUP} End with a concise markdown summary of changes and verification results.")
      ;;
    *)
      echo "ERROR: Unknown mode '${MODE}'. Use 'run', 'resume', 'review', or 'models'." >&2
      exit 2
      ;;
  esac

  set +e
  "${CMD[@]}" > "${RAW_LOG}" 2>&1
  EXIT_CODE=$?
  set -e

  python3 - "${RAW_LOG}" "${REPORT_FILE}" <<'PY' || true
import json, sys
from pathlib import Path
raw = Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace").strip()
out = Path(sys.argv[2])
try:
    obj = json.loads(raw)
    result = obj.get("result")
    if isinstance(result, str) and result.strip():
        out.write_text(result.strip() + "\n", encoding="utf-8")
except Exception:
    pass
PY
  finalize_outputs "${EXIT_CODE}"
  exit $?
fi

# --- OpenAI Codex CLI execution path (default) ---
CODEX_BIN="${CODEX_BIN:-$(command -v codex || true)}"
if [[ -z "${CODEX_BIN}" || ! -x "${CODEX_BIN}" ]]; then
  echo "ERROR: 'codex' CLI not found on PATH." >&2
  echo "Fix: run 'npm install -g @openai/codex@latest' (or set CODEX_BIN=/path/to/codex)." >&2
  exit 127
fi

SANDBOX="${CODEX_SANDBOX:-workspace-write}"
EXTRA_FLAGS=()
if [[ -n "${TARGET_MODEL}" ]]; then
  EXTRA_FLAGS+=("-m" "${TARGET_MODEL}")
fi
if [[ -n "${CODEX_EXTRA_ARGS:-}" ]]; then
  # shellcheck disable=SC2206
  EXTRA_FLAGS+=(${CODEX_EXTRA_ARGS})
fi

SUPPORTS_OUTPUT_FLAG=0
if "${CODEX_BIN}" exec --help 2>&1 | grep -qE -- '(-o|--output-last-message)'; then
  SUPPORTS_OUTPUT_FLAG=1
fi
SUPPORTS_JSON_FLAG=0
if "${CODEX_BIN}" exec --help 2>&1 | grep -qE -- '--json'; then
  SUPPORTS_JSON_FLAG=1
fi
SUPPORTS_FULL_AUTO=0
if "${CODEX_BIN}" exec --help 2>&1 | grep -qE -- '--full-auto'; then
  SUPPORTS_FULL_AUTO=1
fi

case "${MODE}" in
  run)
    if [[ ${#POSITIONAL[@]} -gt 0 ]]; then
      PLAN_PATH="${POSITIONAL[0]}"
    fi
    if [[ ! -f "${PLAN_PATH}" ]]; then
      echo "ERROR: Plan file not found: ${PLAN_PATH}" >&2
      exit 2
    fi

    PROMPT="Read ${PLAN_PATH} carefully and implement it completely in this workspace. Respect all Non-Goals and Constraints. Run the acceptance/verification commands listed in the plan. End with a concise markdown summary of: (1) files modified/created, (2) verification command outcomes, and (3) any deviations or open risks."

    rm -f "${REPORT_FILE}"
    CMD=("${CODEX_BIN}" exec -s "${SANDBOX}")
    if [[ "${SUPPORTS_FULL_AUTO}" -eq 1 ]]; then
      CMD+=("--full-auto")
    fi
    if [[ "${SUPPORTS_JSON_FLAG}" -eq 1 ]]; then
      CMD+=("--json")
    fi
    if [[ "${SUPPORTS_OUTPUT_FLAG}" -eq 1 ]]; then
      CMD+=("-o" "${REPORT_FILE}")
    fi
    if [[ ${#EXTRA_FLAGS[@]} -gt 0 ]]; then
      CMD+=("${EXTRA_FLAGS[@]}")
    fi
    CMD+=("${PROMPT}")

    set +e
    "${CMD[@]}" > "${RAW_LOG}" 2>&1
    EXIT_CODE=$?
    set -e
    finalize_outputs "${EXIT_CODE}"
    ;;

  resume)
    FOLLOWUP="${POSITIONAL[0]:-}"
    if [[ -z "${FOLLOWUP}" ]]; then
      echo "ERROR: Usage: run_codex.sh resume [--model <slug>] \"<follow-up instructions>\"" >&2
      exit 2
    fi
    if [[ ! -s "${SESSION_FILE}" ]]; then
      echo "ERROR: No saved session ID at ${SESSION_FILE}. Run 'run_codex.sh run' first." >&2
      exit 2
    fi
    SID="$(cat "${SESSION_FILE}")"

    rm -f "${REPORT_FILE}"
    CMD=("${CODEX_BIN}" exec resume)
    if [[ "${SUPPORTS_JSON_FLAG}" -eq 1 ]]; then
      CMD+=("--json")
    fi
    if [[ "${SUPPORTS_OUTPUT_FLAG}" -eq 1 ]]; then
      CMD+=("-o" "${REPORT_FILE}")
    fi
    if [[ ${#EXTRA_FLAGS[@]} -gt 0 ]]; then
      CMD+=("${EXTRA_FLAGS[@]}")
    fi
    CMD+=("${SID}" "${FOLLOWUP} End with a concise markdown summary of changes and verification results.")

    set +e
    "${CMD[@]}" > "${RAW_LOG}" 2>&1
    EXIT_CODE=$?
    set -e
    finalize_outputs "${EXIT_CODE}"
    ;;

  *)
    echo "ERROR: Unknown mode '${MODE}'. Use 'run', 'resume', 'review', or 'models'." >&2
    exit 2
    ;;
esac
