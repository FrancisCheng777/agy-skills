# Analysis Brief Template (`.handoff/analyze-brief.md`)

Write a self-contained brief for `run_codex.sh analyze`. The executor starts
without the planning conversation.

```markdown
# Analysis Brief: <short imperative title>

## 1. Objective & Decision
- State the question, the decision it informs, and the PASS/FAIL criterion.

## 2. Scope & Read-Only Contract
- Workspace root: `<exact path>`
- Source/data paths in scope: `<exact paths or globs>`
- Explicitly out of scope: `<paths / layers / datasets to ignore>`
- Keep all writes under `.handoff/`. Put diagnostic scripts in `.handoff/diag_*.py`.
  Describe proposed fixes in the report.

## 3. System Under Test
- Entry points / scripts / CLIs to run (exact commands).
- Build/run environment (Python version, package manager, environment variable names only).
- Relevant config files and where they are loaded.

## 4. Hypotheses to Falsify
Give each hypothesis a test and a predicted observation.
1. H1: <claim> — test: `<command or inspection>` — expected if true: <observable>
2. H2: <claim> — test: `<command or inspection>` — expected if true: <observable>
3. H3: <claim> — test: `<command or inspection>` — expected if true: <observable>

## 5. Required Evidence
- [ ] Full command output (no silent field truncation; show exact values).
- [ ] Quantitative table(s): metric | value | source file / script / command.
- [ ] `file:line` references for every non-trivial claim about code.
- [ ] Log / video / data inspection results (frame ids, timestamps, batch ids).
- [ ] Exit codes for every executed command.

## 6. Domain Checks (delete if not robotics / embodied AI)
- **5-layer pipeline audit**: perception → prediction → planning → control → actuation;
  confirm each layer's input/output contract and where it breaks.
- **Pre-Sim kinematics**:
  - Forward kinematics (FK): end-effector pose vs expected, per joint chain.
  - Inverse kinematics (IK): convergence, joint-limit violations, singularity hits.
  - WujiHand / dexterous hand: DOF mapping, fingertip positions, grasp closure.
- **Data quality**: missing frames, timestamp drift, action/observation alignment,
  duplicate or corrupted episodes; report exact episode/batch ids.
- **Log/video batch inspection**: list each inspected file and its verdict.

## 7. Deliverable Format (mandatory)
The analyzer must return Markdown with exactly these sections:
1. **Executive Verdict** — `PASS` or `FAIL`, one sentence why.
2. **Verified Facts & Quantitative Tables** — exact file/script/command evidence.
3. **Hypotheses Falsified vs Confirmed** — H1..Hn with verdict + evidence.
4. **Unverified Speculations** — open questions and missing evidence.
5. **Recommended Next Actions** — ordered, each with the command or file to touch.

Report missing tools and failed commands as blockers.
```
