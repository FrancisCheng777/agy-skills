---
name: sharpen
description: >-
  Deepen an already clear task without expanding its scope, add expert steps,
  raw source materials, methods, and independent verification criteria, then
  rewrite the prompt/spec without executing it. Use after brainstorming or
  reframe, before writing `.handoff/plan.md`, or when the user says "sharpen".
  (Adapted from backnotprop/pstack, MIT.)
---

# Sharpen

Produce a deeper version of the task, not a bigger one. Do NOT start
implementing the task. Before rewriting the prompt/spec, do four things:

1. Say what a top professional in this field would do here that the user is not
   asking for.
2. Name the rawest material they would start from instead of what has already
   been digested.
3. Name the specific methods and tools they would use.
4. Say what—other than the agent or the user—would independently show the result
   is right.

Then rewrite the prompt/spec to ask for exactly that.

Have the rewritten prompt ask the agent to prototype any choice an experiment
can settle and recommend an option based on what it observed. Leave product or
preference choices that no experiment can settle for the user to make.
