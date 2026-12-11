---
name: agy-codex-workflow
description: >-
  Delegate implementation, read-only diagnostics, or plan and diff review
  from Antigravity to Codex or Claude Opus on macOS and Linux. Use for
  "codex workflow", "交给 codex 执行", "agy-codex", "让 opus 审 plan", or
  "让 opus 分析".
---

# AGY + Opus 5.5 + Codex / Claude Workflow

## Division of Labor (Neon / Opus 5.5 / Astra)

Exclude DeepSeek from model routing. Use `$HOME` for machine-local paths.

| Role | Where | Best at | Notes |
| :--- | :--- | :--- | :--- |
| **AGY Gemini 4 Neon** | Antigravity default | Interactive user dialogue, visual/video frame inspection, macro planning | Default **High**; use **xHigh** only for genuinely hard problems |
| **AGY Built-in Opus 5.5** | Antigravity model picker | Non-visual architecture/code sessions, research docs, experiment planning | Uses the separate Claude/GPT AGY quota pool |
| **External JD Opus 5.5** | `--executor claude` / `--executor opus` | Heavy read-only diagnostics & Pre-Sim offloading (`analyze`), cross-family Plan/Diff review, complex cross-module implementation | Via Magpie; Linux resolves `jd-opus/*`, macOS resolves `openox/*` |
| **External Codex** | `--executor codex` (default for `run`) | End-to-end feature implementation, test writing, iterative compile/test fixing, secondary `analyze` runner | Personal **Astra** or Company **JD Sol** |

- Send screenshots and video frames to Neon. Use `analyze` for scripted batch checks.
- **Mandatory Closing Disclosure**: End **every** reply after an execution,
  analysis, or review run with a concise one-line model note, e.g.
  `本次执行模型：codex / <model>`, `本次分析模型：claude / <model>`, or
  `本次评审模型：<model>`.

## Direct Edit vs. Delegation Boundary

- **Antigravity handles directly**: Single-file, deterministic edits under ~30
  lines (e.g., tweaking config/hyperparameters, fixing a 1-line typo/bug, adding
  a log line, minor doc edits), or when the user explicitly says "你直接改就行".
- **Delegate via `agy-codex-workflow` (Default for real coding)**: Anything that
  touches **≥ 2 files**, exceeds **~30 lines**, adds a new feature/module/script,
  refactors logic, writes tests, or requires iterative run-and-debug loops.
- **Offload to `analyze`**: Anything that needs deep repo exploration, repeated
  script execution, or quantitative evidence gathering but **must not modify
  source** (see Phase 0).

## Model & Executor Routing Policy (Version-Agnostic)

Never hardcode model versions (e.g., `6.2`); `run_codex.sh` dynamically picks
the **highest available version** in the appropriate tier from the local Magpie
catalog:

| Project Scope | How Identified | Default Model Policy |
| :--- | :--- | :--- |
| **Personal** (Default) | Anything not marked `jd` | Highest-version personal subscription GPT model (`astra` tier, auto-upgrades with new releases) |
| **Company / JD** (`--scope company`) | Marked `jd` / 京东探索研究院 / 公司项目 | Prefer the highest JD Sol, then another eligible JD Codex model. Never use JD Astra. If none qualifies, use the personal subscription. |

- **Claude Opus discovery is cross-platform**: reads
  `$HOME/.claude/settings.json`, `$HOME/.codex/magpie-*.json`, and
  `$HOME/.config/magpie/providers.json`. Linux resolves `jd-opus/cl-op-*`;
  macOS resolves `openox/claude-opus-*`. `--model <slug>` always overrides.
- `run` defaults to Codex. `analyze` prefers Claude when its CLI and an Opus model are available.

## Core Principles

Use the project root for planning and execution. In phases 0–2, write only
under `.handoff/`. The runner adds it to Git's local exclude file. Read the
Markdown reports and keep raw executor logs out of chat.

## Phase 0 / Parallel Mode: `analyze` (Heavy Diagnostics & Pre-Sim Offloading)

Use `analyze` for pipeline verification, Pre-Sim FK/IK/WujiHand checks, log
inspection, and repository diagnostics.

1. Write `.handoff/analyze-brief.md` using
   [analyze-template.md](./references/analyze-template.md) (objective, scope,
   hypotheses, required evidence, PASS/FAIL deliverable, domain checks).
2. Run:
   ```bash
   # Default executor: JD Opus 5.5 if available, otherwise Codex.
   bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" analyze

   # Explicit executor / model / effort:
   bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
     analyze --executor claude --effort high

   # Inline task without a brief file:
   bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
     analyze "Verify the 5-layer pipeline and report PASS/FAIL with evidence."

   # Attach an existing brief while also giving inline scope:
   bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
     analyze --brief .handoff/analyze-brief.md "Focus on IK convergence only."

   # Follow-up in the SAME analyze session (reuses its own session file):
   bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
     analyze --resume "Now falsify H4 and re-run the batch inspection."
   ```
   - Defaults: brief `.handoff/analyze-brief.md`, report
     `.handoff/analyze-report.md`, raw log `.handoff/analyze-raw.log`.
   - `analyze` keeps **separate** `last_analyze_session_id` /
     `last_analyze_executor` files, so it never clobbers an active coding
     `last_session_id`. Use `--out <path>` to redirect the report.
   - The runner warns when Git status changes outside `.handoff/`, including
     staged and untracked paths. Further edits to an already-dirty file can
     leave its status unchanged.
3. Read the report and verify any speculation before acting on it.

---

## Phase 1: Brainstorm, Distill, and Write the Plan

1. Discuss requirements with the user on Neon. Keep repository reads targeted
   to save Antigravity quota.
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

## Phase 2 (Optional): Single-Round Red-Team Review via Claude Opus

Run when the user asks ("让 Opus 审一下" / "Opus review") or approves a review
for complex architecture / large refactors.

1. Run the review script (1 round only):
   ```bash
   python3 "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/opus_review.py" \
     --plan .handoff/plan.md \
     --out .handoff/opus-review.md
   ```
   - The reviewer uses the configured endpoint and Opus model. Adaptive
     thinking defaults to high effort and `--max-tokens` to 16384.
     Repeat `--context path/to/key_file` for interfaces needed to review the plan.
2. Read `.handoff/opus-review.md`, filter out over-engineering, and present
   actionable P0/P1 findings to the user.
3. Update `.handoff/plan.md` after user approval.

---

## Phase 3: Execute with Codex CLI (or Claude CLI)

`run` archives the selected plan under `.handoff/history/` before execution.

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
- **Execute with Claude Code CLI (JD Opus 5.5 / OpenOx Opus)**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    run --executor claude --effort high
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
  - Use `resume` for same-task fixes. Write a new plan when the goal or scope changes.
- **Zero-context independent code review (recommended for large diffs)**:
  ```bash
  # Via Codex independent review:
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    review --scope personal
  # Or cross-family review via Claude Opus (Magpie; includes untracked files):
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    review --executor opus
  ```
  - Opus review adds untracked text files to the tracked diff, up to 100 KiB per
    file and 200000 bytes total for additions. Skipped paths and reasons go to stderr.
- **Effort pass-through** (`--effort low|medium|high|xhigh|max`):
  ```bash
  # Claude CLI: appended as --effort <level>
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    run --executor claude --effort xhigh
  # Codex CLI receives a TOML string, e.g. -c 'model_reasoning_effort="high"'
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    run --scope personal --effort high
  ```
- **Inspect resolved models on current machine**:
  ```bash
  bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" \
    models
  ```
  - Shows `claude_model` plus `claude_candidates` (Linux `jd-opus/*`, macOS
    `openox/*`), and personal/company candidates.

---

## Phase 4: Lightweight Verification, Large-Change Alert & Closure

After execution finishes:
1. Read `.handoff/codex-report.md` (or `.handoff/analyze-report.md`).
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
   - Saved `session_id` (emergency manual takeover: `codex resume <id>` or
     `claude --resume <id>`); for analysis use the separate analyze session
   - **One-line model disclosure**: `本次执行模型：<executor> / <model>`
6. If revisions are requested, use `run_codex.sh resume "<instructions>"` for
   same-task fixes, or update `.handoff/plan.md` and run `run` for a new scope.
