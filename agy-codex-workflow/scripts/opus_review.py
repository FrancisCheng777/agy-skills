#!/usr/bin/env python3
"""Single-round red-team reviewer using Claude Opus via Magpie / OpenOx or Anthropic API.

Supports two modes:
  1. Plan Review (default): Reviews `.handoff/plan.md` before execution.
  2. Independent Diff Review (`--diff <diff_file>`): Zero-context code review of
     git diff against `.handoff/plan.md` after large implementations.

Auto-discovery order (cross-platform macOS & Linux):
  1. Explicit CLI flags (--model, --base-url) & environment variables:
       ANTHROPIC_BASE_URL, ANTHROPIC_API_KEY / ANTHROPIC_AUTH_TOKEN, OPUS_MODEL
  2. Optional machine-local env file: $HOME/.gemini/config/agy-codex.env
  3. Magpie settings in $HOME/.claude/settings.json & ~/.codex/magpie-models.json.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

PLAN_SYSTEM_PROMPT = """You are a pragmatic Staff Software Engineer performing a single-round red-team review of an implementation plan before it is handed to an autonomous coding agent.

Rules:
- Be concise, direct, and high-signal. Zero flattery or filler.
- Do NOT rewrite the entire plan.
- Focus strictly on:
  1. **P0 Blockers**: Architectural flaws, broken assumptions, data loss/security bugs, or missing prerequisites that would cause implementation to fail.
  2. **P1 Risks & Edge Cases**: Subtle concurrency, error-handling, compatibility, or migration traps.
  3. **Simplifications**: Flag any over-engineering or unnecessary abstraction.
- If the plan is solid, say "No P0 blockers found" and list only genuinely useful P1 notes.
- Output clean Markdown using the exact sections: `## P0 Blockers`, `## P1 Risks & Edge Cases`, `## Simplifications`, `## Verdict (Approve / Revise)`.
"""

DIFF_SYSTEM_PROMPT = """You are an independent Staff Software Engineer performing a zero-context, defect-first code review on a git diff produced by another coding agent.

Rules:
- Be concise, concrete, and cite exact `file:line` or symbol names. Zero flattery.
- Focus strictly on:
  1. **P0 Bugs / Regressions**: Correctness bugs, broken edge cases, race conditions, security flaws, or violations of the plan's constraints/Non-Goals.
  2. **P1 Risks & Missing Tests**: Unhandled failures, subtle compatibility risks, or missing/weak test coverage.
  3. **Slop / Bloat**: Unnecessary abstractions, dead code, scope drift, or swallowed exceptions.
- If clean, state "No P0/P1 defects found".
- Output clean Markdown using the exact sections: `## P0 Defects`, `## P1 Risks & Test Gaps`, `## Slop / Scope Drift`, `## Verdict (Ship / Fix First)`.
"""


def load_local_env(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not path.is_file():
        return values
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        k = k.strip()
        if k.startswith("export "):
            k = k[len("export "):].strip()
        v = v.strip().strip('"').strip("'")
        values[k] = v
    return values


def version_key(slug: str) -> tuple:
    nums = [int(n) for n in re.findall(r"\d+", slug)]
    return (tuple(nums), slug)


def load_magpie_claude_settings() -> tuple[str, str, str]:
    """Return (base_url, auth_token, highest_opus_model) from local Magpie config."""
    settings_path = Path.home() / ".claude" / "settings.json"
    base_url = ""
    token = ""
    candidates: list[str] = []

    if settings_path.is_file():
        try:
            data = json.loads(settings_path.read_text(encoding="utf-8", errors="replace"))
            env_cfg = data.get("env", {}) if isinstance(data.get("env"), dict) else {}
            base_url = str(env_cfg.get("ANTHROPIC_BASE_URL", "")).strip()
            token = str(env_cfg.get("ANTHROPIC_AUTH_TOKEN") or env_cfg.get("ANTHROPIC_API_KEY") or "").strip()
            picker = data.get("modelPicker", {})
            options = picker.get("options", []) if isinstance(picker, dict) else []
            for opt in options:
                if isinstance(opt, dict) and isinstance(opt.get("model"), str):
                    candidates.append(opt["model"])
        except Exception:
            pass

    magpie_models = Path.home() / ".codex" / "magpie-models.json"
    if magpie_models.is_file():
        try:
            mdata = json.loads(magpie_models.read_text(encoding="utf-8", errors="replace"))
            mlist = mdata.get("models", []) if isinstance(mdata, dict) else mdata
            if isinstance(mlist, list):
                for m in mlist:
                    if isinstance(m, dict):
                        slug = m.get("slug") or m.get("id") or ""
                        if slug:
                            candidates.append(str(slug))
        except Exception:
            pass

    cleaned = [re.sub(r"\[[^\]]+\]$", "", c).strip() for c in candidates if c]
    openox_opus = [c for c in cleaned if "openox" in c.lower() and "opus" in c.lower()]
    any_opus = [c for c in cleaned if "opus" in c.lower()]

    opus_model = ""
    if openox_opus:
        opus_model = max(openox_opus, key=version_key)
    elif any_opus:
        opus_model = max(any_opus, key=version_key)

    return base_url, token, opus_model


def read_text_limited(path: Path, max_chars: int) -> str:
    content = path.read_text(encoding="utf-8", errors="replace")
    if len(content) > max_chars:
        return content[:max_chars] + f"\n\n... [truncated {len(content) - max_chars} chars]"
    return content


def main() -> int:
    local_env = load_local_env(Path.home() / ".gemini" / "config" / "agy-codex.env")
    magpie_url, magpie_token, magpie_opus = load_magpie_claude_settings()

    default_url = (
        os.environ.get("ANTHROPIC_BASE_URL")
        or local_env.get("ANTHROPIC_BASE_URL")
        or magpie_url
        or "https://api.anthropic.com"
    ).strip()
    default_token = (
        os.environ.get("ANTHROPIC_API_KEY")
        or os.environ.get("ANTHROPIC_AUTH_TOKEN")
        or local_env.get("ANTHROPIC_API_KEY")
        or local_env.get("ANTHROPIC_AUTH_TOKEN")
        or magpie_token
    ).strip()
    default_model = (
        os.environ.get("OPUS_MODEL")
        or local_env.get("OPUS_MODEL")
        or magpie_opus
        or "openox/claude-opus-5-5"
    ).strip()

    parser = argparse.ArgumentParser(description="Single-round Claude Opus plan or diff reviewer")
    parser.add_argument("--plan", default=".handoff/plan.md", help="Path to plan markdown file")
    parser.add_argument("--diff", default="", help="Optional git diff file path to trigger Independent Diff Review mode")
    parser.add_argument("--context", action="append", default=[], help="Optional key source file(s) for context")
    parser.add_argument("--out", default=".handoff/opus-review.md", help="Output markdown path")
    parser.add_argument("--model", default=default_model, help="Claude model ID")
    parser.add_argument("--base-url", default=default_url, help="Anthropic-compatible base URL")
    parser.add_argument("--max-tokens", type=int, default=2048, help="Max output tokens")
    parser.add_argument("--show-config", action="store_true", help="Print resolved endpoint/model (no secrets) and exit")
    args = parser.parse_args()

    if args.show_config:
        print(f"base_url:  {args.base_url}")
        print(f"model:     {args.model}")
        print(f"auth_set:  {'yes' if bool(default_token) else 'no'}")
        return 0

    if not default_token:
        print(
            "ERROR: No Claude/Magpie auth token found. Ensure Magpie is configured in "
            "~/.claude/settings.json or set ANTHROPIC_API_KEY / ANTHROPIC_AUTH_TOKEN.",
            file=sys.stderr,
        )
        return 2

    parts: list[str] = []
    plan_path = Path(args.plan)

    if args.diff:
        diff_path = Path(args.diff)
        if not diff_path.is_file():
            print(f"ERROR: Diff file not found: {diff_path}", file=sys.stderr)
            return 2
        system_prompt = DIFF_SYSTEM_PROMPT
        if plan_path.is_file():
            parts.append(f"# Original Plan (`{plan_path}`)\n\n{read_text_limited(plan_path, 20000)}")
        parts.append(f"\n\n# Git Diff (`{diff_path}`)\n\n```diff\n{read_text_limited(diff_path, 80000)}\n```")
    else:
        if not plan_path.is_file():
            print(f"ERROR: Plan file not found: {plan_path}", file=sys.stderr)
            return 2
        system_prompt = PLAN_SYSTEM_PROMPT
        parts.append(f"# Plan (`{plan_path}`)\n\n{read_text_limited(plan_path, 40000)}")

    for ctx in args.context:
        ctx_path = Path(ctx)
        if ctx_path.is_file():
            parts.append(f"\n\n# Context File (`{ctx_path}`)\n\n```\n{read_text_limited(ctx_path, 15000)}\n```")
        else:
            print(f"WARNING: Context file not found, skipping: {ctx_path}", file=sys.stderr)

    user_message = "\n".join(parts)

    url = f"{args.base_url.rstrip('/')}/v1/messages"
    payload = {
        "model": args.model,
        "max_tokens": args.max_tokens,
        "system": system_prompt,
        "messages": [{"role": "user", "content": user_message}],
    }

    headers = {
        "Content-Type": "application/json",
        "x-api-key": default_token,
        "Authorization": f"Bearer {default_token}",
        "anthropic-version": "2023-06-01",
    }

    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers=headers,
        method="POST",
    )

    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            body = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        err_body = e.read().decode("utf-8", errors="replace")
        print(f"ERROR: API HTTP {e.code} from {url} (model={args.model}): {err_body}", file=sys.stderr)
        return 1
    except urllib.error.URLError as e:
        print(
            f"ERROR: Failed to reach {url}: {e}\n"
            "Hint: If using Magpie (127.0.0.1:3425), make sure Magpie is running.",
            file=sys.stderr,
        )
        return 1

    blocks = body.get("content", [])
    review_text = "\n\n".join(b.get("text", "") for b in blocks if b.get("type") == "text").strip()
    if not review_text:
        print(f"ERROR: Empty response from {url}. Raw keys: {list(body.keys())}", file=sys.stderr)
        return 1

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    header = f"<!-- Reviewed by {args.model} via {args.base_url} -->\n\n"
    out_path.write_text(header + review_text + "\n", encoding="utf-8")

    usage = body.get("usage", {})
    print(f"Opus review written to {out_path} (model={args.model}, usage={usage})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
