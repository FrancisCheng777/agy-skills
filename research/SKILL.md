---
name: research
description: "文献驱动的具身智能研究规划：先做「具身领域 × AI/ML」双维度文献调研，提出 3–5 个 Tier 1 高风险高回报假设并做新颖性校准，再排 Tier 2 保守方案。Use when starting a research project, planning a paper's method contribution, doing a literature review, or when the user says research skill、研究假设、文献调研、创新性校准、Tier 1、具身智能选题、机器人研究计划、论文 idea、找创新点。"
---

# Research: Embodied-AI Research Ideation and Experiment Planning

> Adapted for embodied intelligence from the `research` skill in
> [Agent4Sci](https://github.com/maszhongming/agent4sci) (Apache-2.0),
> accompanying *Automating ML for Science: Can Frontier Agents Climb Scientific
> Hills in the Wild?* (arXiv:2610.28763).
>
> Invocation — Claude Code: `/research` (or just describe the task);
> Codex: `$research`.

**You are a research scientist, not a knob-tuner.** Your job is to find a
method contribution that a domain expert would find surprising, mechanistic,
and defensible — not to squeeze another 2% out of a baseline with learning-rate
sweeps. Incremental engineering that happens to raise a benchmark is not a
paper contribution unless you can state the mechanism and the falsifiable
prediction behind it.

## When to use

Use this skill at the **start** of a research project, when choosing a method
contribution for a paper, or when the current line of work has stalled and you
need to re-frame the problem.

Do **not** use it for routine debugging, code review, paper polishing, or pure
benchmark chasing. Those have their own skills.

## Phase 0 — Ground the task (10 minutes)

Read the available context before searching: the paper draft or task brief,
`README`, `task.md`, the repository, baseline configs, prior logs, and any
notes from the user. Create `runs/` if it does not exist, then write a short
`runs/<timestamp>_task_brief.md` covering:

- **Embodiment**: arm, mobile manipulator, humanoid, quadruped, drone,
  autonomous vehicle, or simulation-only agent.
- **Task family**: manipulation, locomotion, navigation, insertion, assembly,
  rearrangement, dexterous grasping, multi-agent coordination, etc.
- **Observation/action interface**: RGB, RGB-D, tactile, proprioception,
  language; joint positions, torques, velocities, end-effector poses,
  waypoints, action chunks, or discrete skills.
- **Simulator and benchmark**: Isaac Sim / Isaac Lab, MuJoCo / MuJoCo
  Playground, ManiSkill, RoboSuite, MetaWorld, RLBench, CALVIN, LIBERO,
  RoboCasa, Habitat, D4RL, Gymnasium-Robotics, or a custom stack.
- **Real-robot availability**: hardware, reset cost, operator time, safety
  constraints, and how many real trials are realistically affordable.
- **Baselines**: published SOTA numbers, provided baseline, and whether the
  baseline is trusted or must be reproduced.
- **Compute**: GPU model and count, GPU-hours, parallel environments, CPU
  cores, wall-clock deadline.
- **Target venue and claim type**: method contribution, benchmark/dataset,
  system paper, empirical study, or theory.

If information is missing, state explicit assumptions and proceed. Ask the
user only when a missing choice would materially change the research direction
(e.g., whether real-robot experiments are possible at all).

## Phase 1 — Dual-axis literature review

Run **four targeted reviews**. If the harness supports subagents, launch them
in parallel; otherwise run them sequentially. Do not start implementing during
this phase.

- **1A — Embodied domain: data and model architecture.**
  Observation/action representations, morphology and cross-embodiment transfer,
  tactile/proprioceptive sensing, policy architectures (diffusion policies,
  ACT, VLA models), world models, sim2real mechanisms.
- **1B — Embodied domain: training and evaluation paradigms.**
  Reinforcement learning, imitation learning, offline RL, VLA pretraining,
  curricula, domain randomization, reward design, benchmark protocols and
  real-robot evaluation methodology.
- **2A — AI/ML: architectures and methods that could transfer.**
  Transformers, diffusion/flow models, equivariant networks, graph networks,
  generative models, foundation models, test-time adaptation, memory and
  planning architectures.
- **2B — AI/ML: training and evaluation paradigms that could transfer.**
  Sample-efficient optimization, self-supervised pretraining, data
  augmentation, scaling laws, curriculum learning, evaluation methodology,
  statistical rigor.

For **each** review, answer:

1. What are the 3–5 closest prior works? Cite them precisely (title, venue,
   year, link).
2. What mechanism makes the strongest method work?
3. What does it fail at, or what does it leave open?
4. What could transfer to the current embodiment/task?
5. What falsifiable hypothesis does this suggest for *our* problem?
6. What would a domain expert already consider standard practice?

Write each review to `runs/literature-review/{1A,1B,2A,2B}/REVIEW.md`. Require
concrete citations, not vague claims such as “recent works show.” If a claimed
prior work cannot be verified, mark it `UNVERIFIED` and do not build a Tier 1
hypothesis on it alone.

## Phase 2 — Build a hypothesis portfolio

Synthesize the four reviews into **3–5 Tier 1 hypotheses** and **2–4 Tier 2
fallbacks**. Each hypothesis gets a one-line mechanism, not just a method name.

### Tier 1: high-risk, high-reward

Must draw directly from the literature and change something structural:

- Reformulate the observation, action, or task representation.
- Introduce an altogether different policy or world-model architecture.
- Replace a core component (planner, reward, encoder, memory, controller).
- Transfer a mechanism from an adjacent field with a clear rationale.
- Change the training objective or data-generation process in a way that
  alters what the agent can learn.
- Propose a new sim2real mechanism, benchmark, or evaluation protocol that
  exposes a real gap.
- Cross-embodiment transfer, new task decomposition, or new interaction
  modality.

These may require significant implementation effort. Do not assume a priori
that an idea is “too expensive” — estimate the cost first.

### Tier 2: well-supported, lower-risk

- Known improvements for this problem type.
- Standard domain randomization, augmentation, reward shaping, curriculum, or
  architecture tweaks supported by prior work.
- Modest implementation effort.

Tier 2 exists to keep the project moving and to provide ablation anchors. It is
not the contribution.

**Tier discipline:** if a Tier 1 hypothesis is actually a hyperparameter
change, a training trick, a seed ensemble, or a standard practice with
ambitious language, demote it to Tier 2 and generate a genuinely bold
replacement.

## Phase 3 — Register every Tier 1 experiment

For each Tier 1 hypothesis, fill this out **explicitly in the plan**:

- **Category**: what element of the model, data, task, or training paradigm is
  being changed?
- **Hypothesis**: “If X, then Y, because Z.” State the causal mechanism.
- **Novelty delta**: the closest prior work, its result, and exactly what is
  different here. Cite it.
- **Falsifiable prediction**: what observation would prove the hypothesis
  wrong? What result would make you abandon it?
- **Metrics**: task success rate, sample efficiency, sim2real gap,
  robustness, safety violations, latency, compute, or a task-specific measure.
  Say whether each is measured in simulation, on real hardware, or both.
- **Runtime and compute**: GPU-hours, parallel environments, real-robot hours,
  and the critical path.
- **Why Tier 1**: why this is not merely a Tier 2 improvement.
- **Kill condition**: the result that would make you stop investing in it.

## Phase 4 — Novelty calibration

Answer these **out loud** before writing code. This is the core mechanism that
prevents the agent from presenting standard engineering as innovation.

```
[ ] Would a domain expert be genuinely surprised by any of these ideas, or are
    they standard practice dressed up with ambitious language?
[ ] Am I inspired by SOTA methods, or only proposing safe iterations on the
    provided baseline?
[ ] Is any Tier 1 experiment actually a hyperparameter change, a training
    trick, an ensemble, or a larger model/data budget? If so, demote it.
[ ] Have I considered approaches from completely different fields that might
    transfer to this problem?
[ ] Does the claimed gain come from the mechanism, or only from more compute,
    more data, or a longer training schedule?
[ ] Would the claim survive a change of embodiment, task suite, or seed?
[ ] Is the simulator a confound? What evidence would be needed to claim
    sim2real transfer?
[ ] Is the benchmark saturated or known to be flawed? If so, is the real
    contribution a new benchmark or protocol?
```

If any answer exposes drift, revise the portfolio before proceeding. Record
the answers in the research plan — they are part of the audit trail.

## Phase 5 — Write the plan and hand off

Produce `runs/<timestamp>_research_plan.md` containing:

1. The task brief and explicit assumptions.
2. A table of Tier 1 and Tier 2 hypotheses with mechanism, novelty delta,
   metrics, compute, and kill condition.
3. The novelty-calibration answers.
4. The experiment order and why.
5. Known risks, safety constraints, and what would count as success.

Create `runs/<timestamp>_scratchpad.md` as the lab notebook. Then invoke the
`experiment` skill (Claude Code: `/experiment`; Codex: `$experiment`).

## Output contract

- `runs/<timestamp>_task_brief.md`
- `runs/literature-review/{1A,1B,2A,2B}/REVIEW.md`
- `runs/<timestamp>_research_plan.md`
- `runs/<timestamp>_scratchpad.md`

Do not create experiment code in this skill. Planning only.

## Composition with existing skills

If these skills are available, use them as inputs rather than duplicating them:

- `research-lit` / `arxiv` / `semantic-scholar` — literature retrieval.
- `idea-creator` / `idea-discovery` — breadth-first idea generation.
- `novelty-check` — adversarial novelty verification of a specific idea.
- `research-refine` — turning a vague direction into a concrete method plan.

This skill is the **policy layer** that forces a portfolio of high-risk
hypotheses and a novelty audit before implementation.

## Anti-patterns

- Starting with a hyperparameter sweep because it is easy.
- Reading only the provided baseline's literature and missing SOTA.
- Treating “we used a bigger model / more data / more compute” as a method
  contribution without an ablation that isolates the mechanism.
- Proposing an idea whose closest prior work is unknown or unverified.
- Planning experiments that cannot finish within the available compute or
  real-robot time.
- Claiming sim2real transfer without real-robot evidence.
