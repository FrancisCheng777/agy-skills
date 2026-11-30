---
name: systematic-debugging
description: Diagnose failing tests, flaky behavior, performance regressions, integration failures, or unexpected runtime outcomes before implementing a fix. Use when the cause is unknown, evidence crosses component boundaries, or prior fixes failed; do not trigger for a known mechanical edit whose cause and remedy are already established.
---

# Systematic Debugging

Find the earliest verified cause before changing production behavior.

## 1. Establish the Failure

- Capture the exact command, input, environment, and observed output.
- Reproduce with the smallest reliable case. If it is intermittent, record frequency and conditions instead of treating one pass as resolution.
- Read the complete error and the relevant call path.
- Inspect recent diffs, configuration changes, dependency changes, and environment differences.
- Separate the expected behavior from assumptions about how the implementation works.

If the issue cannot be reproduced, improve observability or collect more evidence before proposing a causal fix.

## 2. Localize the Boundary

Trace the failing value or state backward to where it first diverges. At each component boundary, record what enters, what leaves, and which invariant should hold. For distributed or layered systems, instrument boundaries once and use the result to choose the next component; do not patch every layer at once.

Read root-cause-tracing.md when the failure is far downstream from its source. Read condition-based-waiting.md for timing-sensitive or flaky tests.

## 3. Compare and Hypothesize

- Find a nearby working example or earlier known-good state.
- List concrete differences without dismissing small ones.
- State one falsifiable hypothesis: cause X explains evidence Y and predicts observation Z.
- Run the smallest experiment that can disprove it.
- Change one variable at a time and record the result.

If the experiment fails, return to the evidence and form a new hypothesis. After several unsuccessful hypotheses, reassess the system boundary, reproduction, and assumptions before attempting another fix.

## 4. Fix the Cause

Add a regression test or deterministic reproduction when it is meaningful and feasible. Implement the smallest change that addresses the confirmed cause. Avoid unrelated refactors until behavior is stable.

Then run:

1. the focused reproduction or test
2. the relevant component suite
3. broader checks proportional to the affected surface

Inspect the actual output and confirm that no new failure replaced the original one.

Use defense-in-depth.md only after the root cause is known and multiple validation layers would prevent recurrence.

## Reporting

Report the root cause, decisive evidence, change made, verification performed, and any remaining uncertainty. If evidence is insufficient, say what is known and what observation is still needed instead of presenting a guess as a diagnosis.
