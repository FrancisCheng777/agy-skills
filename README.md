# agy-skills

Cross-platform (macOS + Linux) Antigravity global skills collection featuring **`agy-codex-workflow`** (Antigravity Planner + optional Claude Opus Red-Team Reviewer via Magpie/OpenOx + Codex / Claude CLI Executor) alongside curated planning, verification, and embodied-AI research skills.

## Quick Setup (macOS / Linux)

```bash
mkdir -p "$HOME/.gemini/config"
git clone https://github.com/FrancisCheng777/agy-skills.git "$HOME/.gemini/config/skills"
cp "$HOME/.gemini/config/skills/agy-codex-workflow/references/GEMINI.md" "$HOME/.gemini/GEMINI.md"
```

Verify local CLI & Magpie auto-detection:

```bash
which codex && codex --version
bash "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/run_codex.sh" models
python3 "$HOME/.gemini/config/skills/agy-codex-workflow/scripts/opus_review.py" --show-config
```

> **Note**: Keep any machine-local overrides out of this repo in `$HOME/.gemini/config/agy-codex.env`.

## Included Skills (17)

### Core Multi-Agent Execution Workflow
- **`agy-codex-workflow`**: Antigravity (Planner & Verifier) + optional single-round Claude Opus red-team plan review + Codex/Claude CLI execution (`run`, `resume`, `review`, `models`) with version-agnostic Personal vs Company (`jd` `sol`) routing.

### Brainstorming, Planning & Verification
- **`reframe`** *(adapted from `backnotprop/pstack`, MIT)*: Teach 8–12 expert domain terms and rewrite vague problem descriptions before planning.
- **`sharpen`** *(adapted from `backnotprop/pstack`, MIT)*: Deepen a clear task without expanding scope; add expert steps and independent verification criteria.
- **`brainstorming`**: Explore ambiguous product, feature, or architecture choices before implementation.
- **`doc-coauthoring`**: Collaborative drafting for RFCs, PRDs, and technical specs.
- **`planning-with-files`**: Manus-style file-based planning (`task_plan.md`, `findings.md`, `progress.md`) for long multi-session tasks.
- **`mermaid-diagram`**: Generate and syntax-verify Mermaid diagrams.
- **`systematic-debugging`**: Root-cause diagnosis before applying fixes.
- **`prove-it-works`** *(adapted from `backnotprop/pstack`, MIT)*: Require falsifiable runtime evidence before declaring done.
- **`deslop`** *(prose rules adapted from `backnotprop/pstack/unslop`, MIT)*: Strip AI bloat from code diffs and technical prose.
- **`context-compressor`**: Produce clean `HANDOFF.md` checkpoints when rotating to fresh sessions.

### Embodied AI & Research Planning
- **`research`**: Literature-driven embodied AI research planning with Tier 1 high-risk/high-reward hypotheses.
- **`idea-discovery-robot`**: Benchmark-grounded, simulation-first robotics idea discovery.
- **`research-refine`**: Refine a rough research direction into an implementation-ready method plan.
- **`experiment-plan`**: Claim-driven experiment roadmap, ablation matrix, and evaluation protocol.
- **`novelty-check`**: Verify research novelty against closest prior work.
- **`alphaxiv`**: Fast structured arXiv paper breakdown.
