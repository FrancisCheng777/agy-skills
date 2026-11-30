---
name: research-refine
description: Refine a vague research direction into a problem-anchored, frontier-aware, implementation-ready method plan through evidence gathering, simplicity checks, and independent fresh-context review. Use when the user asks to refine an approach, 打磨 idea, 细化方案, decompose a problem, or turn an idea into a concrete research plan.
---

# Research Refine

Produce a proposal whose method, claims, experiments, and compute plan all trace back to one sharply defined problem.

## Inputs

Use the current user request plus the strongest available local evidence:

- problem statement, prior proposal, or idea report;
- relevant papers and local literature notes;
- existing code, datasets, benchmarks, and experiment results;
- compute, deadline, and implementation constraints;
- target audience or venue when already known.

If the request is underspecified, proceed with explicit assumptions unless a missing choice would materially change the research direction.

## Constants

- **MAX_ROUNDS = 3** — maximum review and revision rounds.
- **TARGET_SCORE = 8/10** — minimum overall reviewer score for convergence.
- **OUTPUT_DIR = `refine-logs/`**
- **STATE_FILE = `refine-logs/REFINE_STATE.json`**
- **COMPLEXITY_BUDGET = one core mechanism plus at most one supporting component**

## State and recovery

At the start, inspect `STATE_FILE` and existing outputs. Resume only when their hashes and recorded phase agree with current inputs; otherwise preserve the old state as evidence and begin a new run.

After each material phase, record:

- run id and phase;
- input paths and hashes;
- current proposal path;
- reviewer agent ids and trace paths;
- score history;
- accepted and rejected changes;
- unresolved blockers;
- next action.

Never infer completion merely because a report file exists.

## Workflow

### 1. Freeze the problem anchor

Write a compact anchor before inventing a method:

1. observed failure or unmet need;
2. affected setting and stakeholders;
3. why existing approaches fail;
4. constraints a viable solution must respect;
5. measurable success condition;
6. evidence that would falsify the direction.

Separate observed facts from hypotheses. If the anchor depends on a current or uncertain literature claim, verify it through current primary sources.

### 2. Ground the frontier

Use local literature first, then the `research-lit` skill or primary-source web search when needed. Build a small comparison table:

| Approach | Mechanism | Assumptions | Strength | Failure relevant to anchor |
|---|---|---|---|---|

Prioritize recent work, strongest baselines, and papers closest to the proposed mechanism. Do not call a direction novel merely because keywords differ.

### 3. Choose the sharpest technical gap

State the gap as a testable mismatch between what the problem needs and what current methods provide. Reject gaps that are:

- only application renaming;
- solved by an obvious baseline;
- dependent on unrealistic information or compute;
- too broad to validate in the available budget;
- supported only by speculative citations.

### 4. Design the minimal method

Start with the simplest mechanism that could close the gap. Specify:

- inputs, outputs, and interfaces;
- the core operation or objective;
- training and inference behavior;
- assumptions and expected failure modes;
- integration with the existing pipeline;
- computational and implementation cost;
- the role of every component.

For each component, ask:

1. Which claim requires it?
2. What simpler alternative was rejected, and why?
3. What ablation would show it is necessary?

Remove components without a claim-level justification.

### 5. Form the claim-driven validation sketch

For each intended claim, define:

| Claim | Comparator | Metric | Dataset/setting | Success threshold | Falsifier |
|---|---|---|---|---|---|

Include:

- strongest and conventional baselines;
- a minimal ablation matrix;
- robustness or failure-case checks;
- seed and uncertainty policy;
- leakage and confound checks;
- compute and wall-clock estimate;
- run order that can kill weak ideas early.

Do not design experiments around figures the paper would like to show.

### 6. Write the initial proposal

Create `refine-logs/INITIAL_PROPOSAL.md` with:

1. problem anchor;
2. technical gap;
3. one-sentence method thesis;
4. contribution focus;
5. method specification and complexity budget;
6. novelty comparison;
7. claim-to-experiment matrix;
8. implementation plan;
9. compute and timeline estimate;
10. failure modes and pivot criteria;
11. open questions.

### 7. Run independent review

Create a fresh reviewer without inherited conversation:

```yaml
spawn_agent:
  task_name: research_refine_review
  fork_turns: "none"
  message: |
    Review only the proposal, cited source paths, and stated constraints using
    the rubric below. Ground every blocking concern in a file or explicit
    uncertainty, and return prioritized minimum fixes.
```

Use this rubric:

- problem importance and precision;
- gap validity and frontier awareness;
- method coherence and simplicity;
- feasibility and integration detail;
- claim-to-experiment alignment;
- novelty risk;
- likely reviewer objections;
- overall score from 1 to 10;
- blocking issues and prioritized fixes.

Require file-grounded evidence and explicit uncertainty. Save the raw response and trace according to [Review Tracing](../shared-references/review-tracing.md).

### 8. Parse and revise

Normalize every reviewer item into:

- severity;
- category;
- evidence;
- proposed change;
- disposition: accept, partially accept, reject, or defer;
- reason;
- affected proposal sections.

Apply fixes in this order:

1. invalid anchor or unsupported gap;
2. infeasible assumptions;
3. missing baselines or falsifiers;
4. overcomplicated mechanism;
5. weak novelty separation;
6. unclear presentation.

After revision, rerun both checks:

- **Anchor check:** every change still solves the frozen problem.
- **Simplicity check:** each remaining component is necessary for a stated claim.

Write `refine-logs/round-N.md` with the revised proposal and resolution ledger.

### 9. Adjudicate disputed feedback

If evidence supports pushing back, write a concise rebuttal after the reviewer completes. Continue that completed or idle reviewer with `followup_task`; do not create a new reviewer merely to seek agreement.

If supplementary evidence becomes available while an agent is still running, deliver it with `send_message`. Use `followup_task` only after the agent has completed or is idle.

Record whether each disputed point was accepted, rejected, or remains unresolved.

### 10. Re-evaluate and stop

Start each new independent scoring round with a fresh `spawn_agent` call and `fork_turns: "none"`. Stop when:

- the overall score reaches `TARGET_SCORE`;
- no blocker remains;
- anchor and simplicity checks pass;
- the validation plan can falsify the main claim;
- or `MAX_ROUNDS` is reached.

At the round limit, do not manufacture convergence. Report the unresolved risks and recommend refine, pivot, or stop.

## Outputs

Create:

- `refine-logs/FINAL_PROPOSAL.md` — authoritative proposal;
- `refine-logs/REVIEW_SUMMARY.md` — score evolution and issue resolution;
- `refine-logs/REFINEMENT_REPORT.md` — inputs, decisions, remaining risks, and next steps;
- `refine-logs/score-history.md` — round scores and verdicts;
- `refine-logs/REFINE_STATE.json` — resumable state;
- reviewer traces under the project trace convention.

The final proposal must contain enough detail for another executor to implement without reconstructing hidden assumptions.

## Handoff

When the proposal is accepted, use the `experiment-plan` skill as the next sequential stage. Pass the final proposal, claim matrix, compute budget, and unresolved risks. Do not depend on a wrapper skill.

Other useful follow-ons are:

- `novelty-check` when novelty remains uncertain;
- `experiment-bridge` after the experiment plan is complete;
- `research-review` for a broader critical assessment.

## Rules

- Keep the problem anchor stable unless evidence proves it wrong.
- Prefer one strong contribution over several weak additions.
- Distinguish novelty, usefulness, and feasibility.
- Cite only sources actually inspected.
- Preserve negative evidence and rejected alternatives.
- Never let reviewer scores override concrete blockers.
- Do not fabricate pilot results, datasets, baselines, or compute access.

Follow [Output Versioning](../shared-references/output-versioning.md), [Output Manifest](../shared-references/output-manifest.md), [Output Language](../shared-references/output-language.md), and [Assurance Contract](../shared-references/assurance-contract.md).
