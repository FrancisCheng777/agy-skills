#!/usr/bin/env python3
"""Review a plan or Git diff in one round with Claude Opus."""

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


def _clean_slug(value: object) -> str:
    return re.sub(r"\[[^\]]+\]$", "", str(value)).strip()


def _is_opus(slug: str) -> bool:
    low = slug.lower()
    return ("opus" in low or "cl-op" in low) and "deepseek" not in low


def version_key(slug: str) -> tuple:
    nums = [int(n) for n in re.findall(r"\d+", slug)]
    low = slug.lower()
    tier = 2 if "jd-opus" in low else (1 if "openox" in low else 0)
    no_prefix_bonus = 1 if "/" not in slug else 0
    return (tuple(nums), tier, no_prefix_bonus, slug)


def read_catalog(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def model_slugs(items):
    if not isinstance(items, list):
        return
    for item in items:
        value = (item.get("slug") or item.get("id")) if isinstance(item, dict) else item
        if isinstance(value, str) and value.strip():
            yield _clean_slug(value)


def magpie_catalog():
    home = Path.home()
    codex_home = Path(os.environ.get("CODEX_HOME") or home / ".codex")
    for name in ("magpie-desktop-models.json", "magpie-models.json"):
        catalog = read_catalog(codex_home / name)
        yield from model_slugs(catalog.get("models") if isinstance(catalog, dict) else catalog)
    data = read_catalog(home / ".config" / "magpie" / "providers.json")
    providers = data.get("providers") if isinstance(data, dict) else None
    for provider in providers or ():
        if isinstance(provider, dict):
            prefix = (provider.get("id") or "").strip()
            for slug in model_slugs(provider.get("models")):
                yield f"{prefix}/{slug}" if prefix and not slug.startswith(prefix + "/") else slug


def claude_settings(catalog):
    data = read_catalog(Path.home() / ".claude" / "settings.json")
    data = data if isinstance(data, dict) else {}
    env = data.get("env") if isinstance(data.get("env"), dict) else {}
    default = _clean_slug(env.get("ANTHROPIC_DEFAULT_OPUS_MODEL") or "")
    picker = data.get("modelPicker")
    options = picker.get("options") if isinstance(picker, dict) else []
    slugs = [default, *catalog]
    for option in options or ():
        if isinstance(option, dict):
            slugs.append(_clean_slug(option.get("model") or ""))
    candidates = sorted({slug for slug in slugs if _is_opus(slug)})
    preferred = [slug for slug in candidates if any(tag in slug.lower() for tag in ("jd-opus", "openox"))]
    model = default if _is_opus(default) else max(preferred or candidates, key=version_key, default="")
    return env, model, candidates


def read_text_limited(path: Path, max_chars: int) -> str:
    content = path.read_text(encoding="utf-8", errors="replace")
    if len(content) > max_chars:
        return content[:max_chars] + f"\n\n... [truncated {len(content) - max_chars} chars]"
    return content


def main() -> int:
    local_env = load_local_env(Path.home() / ".gemini" / "config" / "agy-codex.env")
    settings, magpie_opus, _ = claude_settings(magpie_catalog())

    default_url = (
        os.environ.get("ANTHROPIC_BASE_URL")
        or local_env.get("ANTHROPIC_BASE_URL")
        or settings.get("ANTHROPIC_BASE_URL")
        or "https://api.anthropic.com"
    ).strip()
    default_token = (
        os.environ.get("ANTHROPIC_API_KEY")
        or os.environ.get("ANTHROPIC_AUTH_TOKEN")
        or local_env.get("ANTHROPIC_API_KEY")
        or local_env.get("ANTHROPIC_AUTH_TOKEN")
        or settings.get("ANTHROPIC_AUTH_TOKEN")
        or settings.get("ANTHROPIC_API_KEY")
        or ""
    ).strip()
    default_model = (
        os.environ.get("OPUS_MODEL")
        or local_env.get("OPUS_MODEL")
        or magpie_opus
        or "jd-opus/cl-op-5-5-a"
    ).strip()

    parser = argparse.ArgumentParser(description="Single-round Claude Opus plan or diff reviewer")
    parser.add_argument("--plan", default=".handoff/plan.md", help="Path to plan markdown file")
    parser.add_argument("--diff", default="", help="Optional git diff file path to trigger Independent Diff Review mode")
    parser.add_argument("--context", action="append", default=[], help="Optional key source file(s) for context")
    parser.add_argument("--out", default=".handoff/opus-review.md", help="Output markdown path")
    parser.add_argument("--model", default=default_model, help="Claude model ID")
    parser.add_argument("--base-url", default=default_url, help="Anthropic-compatible base URL")
    parser.add_argument("--max-tokens", type=int, default=16384, help="Max output tokens (includes adaptive thinking budget)")
    parser.add_argument("--effort", default="high", choices=["low", "medium", "high", "max"], help="Adaptive thinking effort level")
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
        "thinking": {"type": "adaptive"},
        "output_config": {"effort": args.effort},
    }

    headers = {
        "Content-Type": "application/json",
        "x-api-key": default_token,
        "Authorization": f"Bearer {default_token}",
        "anthropic-version": "2023-06-01",
    }

    def post_messages(req_payload: dict) -> dict:
        req = urllib.request.Request(
            url,
            data=json.dumps(req_payload).encode("utf-8"),
            headers=headers,
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=180) as resp:
            return json.loads(resp.read().decode("utf-8"))

    try:
        for attempt in range(2):
            try:
                body = post_messages(payload)
                break
            except urllib.error.HTTPError as exc:
                err_body = exc.read().decode("utf-8", errors="replace")
                if attempt == 0 and exc.code == 400 and re.search(r"thinking|output_config|adaptive", err_body, re.I):
                    del payload["thinking"], payload["output_config"]
                    continue
                print(f"ERROR: API HTTP {exc.code} from {url} (model={args.model}): {err_body}", file=sys.stderr)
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
    stop_reason = body.get("stop_reason", "")
    if stop_reason == "max_tokens":
        print(f"WARNING: Response hit max_tokens={args.max_tokens}; consider raising --max-tokens.", file=sys.stderr)
    if not review_text:
        print(f"ERROR: Empty response from {url}. stop_reason={stop_reason} Raw keys: {list(body.keys())}", file=sys.stderr)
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
