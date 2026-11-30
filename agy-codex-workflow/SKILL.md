---
name: agy-codex-workflow
description: >-
  Cross-platform (macOS + Linux) Agent-to-Agent Planner-Reviewer-Executor coding
  workflow where Antigravity (AGY) handles brainstorming, architecture planning,
  and diff verification, Claude Opus (via Magpie / OpenOx) optionally performs a
  single-round red-team plan review, and Codex CLI (or Claude Code CLI when
  better suited) executes implementation with version-agnostic Personal vs
  Company/JD model routing and session resume support. Use this skill when
  delegating implementation beyond trivial single-file edits, asking for Opus
  plan review, or mentioning "codex workflow", "交给 codex 执行", "agy-codex",
  or "让 opus 审 plan".
---

# AGY + Optional Opus (Magpie/OpenOx) + Codex / Claude Workflow

Agent-to-Agent (model-agnostic) workflow portable across **macOS** and **Linux**.
Always use `$HOME` paths—never hardcode `/Users/...` or `/home/...`.

## Direct Edit vs. Delegation Boundary

- **Antigravity handles directly**: Single-file, deterministic edits under ~30
  lines (e.g., tweaking config/hyperparameters, fixing a 1-line typo/bug, adding
  a log line, minor doc edits), or when the user explicitly says "你直接改就行".
- **Delegate via `agy-codex-workflow` (Default for real coding)**: Anything that
  touches **≥ 2 files**, exceeds **~30 lines**, adds a new feature/module/script,
  refactors logic, writes tests, or requires iterative run-and-debug loops.

## Model & Executor Routing Policy (Version-Agnostic)

Never hardcode model versions (e.g., `6.2`); `run_codex.sh` dynamically picks
the **highest available version** in the appropriate tier from the local Magpie
catalog:

| Project Scope | How Identified | Default Model Policy |
| :--- | :--- | :--- |
| **Personal** (Default) | Anything not marked `jd` | Highest-version personal subscription GPT model (`astra` tier, auto-upgrades with new releases) |
| **Company / JD** (`--scope company`) | User marks project with `jd` / 京东探索研究院 / 公司项目 | Highest-version **`jd` `sol`-tier** model (**never** use `astra` on JD API). If no `jd` model exists on the current machine, automatically fall back to the personal subscription model. |

- **Flexible Executor**: Default to Codex (`--executor codex`). If AGY judges a
  task is much better suited to Claude (or GPT underperforms on it), AGY may
  run `--executor claude` (using Magpie/OpenOx Claude Opus/Sonnet) or follow the
  user's explicit `--model <slug>`.
- **Mandatory Closing Disclosure**: At the end of **every** reply after an
  execution or review run, include a concise one-line note stating the exact
  executor and model used (e.g., `本次执行模型：codex / <model>` 或
  `本次评审模型：<model>`).

## Core Principles

1. **Read-Only Planning**: During Phase 1 and Phase 2, explore only relevant
   files and write only to `.handoff/`. Do not edit project source files when
   delegating.
2. **Context Hygiene**: Never dump raw executor logs into this chat.
   `run_codex.sh` captures verbose logs to `.handoff/codex-raw.log` and writes a
   clean summary to `.handoff/codex-report.md`.
3. **Same Directory, Zero Git Pollution**: Planning (read-only) and execution
   (write) run sequentially in the same workspace. `run_codex.sh` automatically
   adds `.handoff/` to `.git/info/exclude` without modifying `.gitignore`.

---

## Phase 1: Brainstorm, Distill, and Write the Plan

1. Discuss requirements with the user. Keep repository reads targeted to save
   Antigravity quota.
   - Tip: For fuzzy ideas, pair with `brainstorming`, `reframe` → `sharpen`, and
     Antigravity's built-in `/grill-me`.
2. Distill agreed decisions into `.handoff/plan.md` using
   [plan-template.md](./references/plan-template.md):
   - Strip brainstorming chatter and rejected paths (record brief **Non-Goals**
     instead).
   - Include exact file paths, constraints, and runnable verification commands.
3. Present a concise summary of `.handoff/plan.md` (with planned scope/model)
   and **wait for user confirmation** before Phase 2 or Phase 3.

---

## Phase 2 (Optional): Single-Round Red-Team Review via Claude Opus (Magpie / OpenOx)

Run when the user asks ("让 Opus 审一下" / "Opus review") or approves a review
for complex architecture / large refactors.

1. Run the review script (1 round only):
   ```bash
   python3 "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/opus_review.py" \
     --plan .handoff/plan.md \
     --out .handoff/opus-review.md
   ```
   - Automatically discovers Magpie (`http://127.0.0.1:3425`), auth token, and
     the highest OpenOx Claude Opus model from `$HOME/.claude/settings.json` /
     `$HOME/.codex/magpie-models.json` (or env vars).
   - Pass `--context path/to/key_file` (repeatable) only for critical interfaces.
2. Read `.handoff/opus-review.md`, filter out over-engineering, and present
   actionable P0/P1 findings to the user.
3. Update `.handoff/plan.md` after user approval.

---

## Phase 3: Execute with Codex CLI (or Claude CLI)

Run from the project root:

- **Personal project (default — highest personal `astra`)**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    run --scope personal
  ```
- **Company / `jd` project (highest `jd` `sol`, auto-fallback if absent)**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    run --scope company
  ```
- **Execute with Claude Code CLI via Magpie/OpenOx (when Claude fits better)**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    run --executor claude
  ```
- **Explicit model override**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    run --model <exact-model-slug>
  ```
- **Follow-up revision (reuses last Codex or Claude session memory)**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    resume "Fix the edge case in parser.py and re-run pytest."
  ```
- **Zero-context independent code review (recommended for large diffs)**:
  ```bash
  # Via Codex independent review:
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    review --scope personal
  # Or cross-family review via Claude Opus (Magpie/OpenOx):
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    review --executor opus
  ```
- **Inspect resolved models on current machine**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    models
  ```

---

## Phase 4: Lightweight Verification, Large-Change Alert & Closure

After execution finishes:
1. Read `.handoff/codex-report.md`.
2. Run:
   ```bash
   git status --short && git diff --stat
   ```
3. Inspect targeted diffs (`git diff -- <file>`) only for core logic or flagged
   areas, and apply `prove-it-works` principles (verify real runtime/test
   outputs, not just agent self-reports).
4. **Proactive Large-Change Prompt (Mandatory)**:
   Check the diff size from `git diff --stat`. If **>= 8 files changed OR >= 300
   total lines changed (insertions + deletions)** OR the diff modifies core
   architecture / auth / schema / concurrency / training loops, **explicitly
   prompt the user** before closing:
   > 本次改动较大（约 X 个文件 / Y 行变更），建议跑一次零记忆独立审查（`run_codex.sh review` 或 `--executor opus` 跨模型审查），或用 `deslop` 清理冗余代码。需要现在跑吗？
5. Report back to the user in Antigravity with:
   - Summary of changes & verification results (pass/fail)
   - Any deviations from `.handoff/plan.md`
   - Saved `session_id` (emergency manual takeover: `codex resume <id>` or `claude --resume <id>`)
   - **One-line model disclosure**: `本次执行模型：<executor> / <model>`
6. If revisions are requested, update `.handoff/plan.md` to keep Antigravity as
   single source of truth and run `run_codex.sh resume "<instructions>"`.
