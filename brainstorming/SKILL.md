---
name: brainstorming
description: Explore materially ambiguous product, feature, workflow, or architecture choices before implementation. Use when important goals, constraints, user experience, scope, or trade-offs remain undecided; do not use for explicit low-risk edits or when the user has already supplied an approved design.
---

# Brainstorming

Resolve only the uncertainty that could materially change the implementation.

## Workflow

1. Inspect the relevant project context before proposing a direction.
2. List the decisions that remain genuinely open. If none remain, proceed with the requested work.
3. Ask the smallest useful set of questions. Group closely related questions when that is faster for the user.
4. Offer two or three approaches only when they represent meaningful alternatives. Include trade-offs and lead with a recommendation.
5. State the resulting design at a level proportional to the task. Cover interfaces, data flow, failure behavior, and validation only where they matter.
6. Record durable decisions in the requested spec or plan when the task warrants one. Use native Plan mode or update_plan for multi-step execution tracking.

## Decision Rules

- Treat explicit requirements as decisions, not invitations to reopen them.
- Ask before making a choice that changes product behavior, public interfaces, security posture, data ownership, or substantial scope.
- Make reversible, low-risk implementation choices with best judgment and mention them briefly.
- Follow existing project conventions unless the task explicitly changes them.
- Separate must-have behavior from optional polish.
- Stop exploring when additional discussion would not change the design.

## Visual Decisions

Use a visual tool only when a mockup, layout comparison, or diagram materially improves the decision. Do not require a separate browser offer or pause merely because the work involves a UI.

## Exit

Once the material decisions are resolved, continue directly with implementation or the requested planning artifact. Do not require a design document, git commit, or extra approval gate unless the user or project instructions require one.
