---
name: context-compressor
description: Create a continuation-ready handoff when the user requests a project summary, task or thread handoff, or HANDOFF.md checkpoint. Preserve decisions, current state, changed files, validation, blockers, and next steps; do not trigger for automatic context compaction or routine progress updates.
---

# Context Compressor

Produce a handoff another Codex task can continue without replaying the conversation.

## Capture

- Current goal in one sentence.
- Latest known state, with superseded conclusions omitted or marked stale.
- Decisions and constraints that still govern the work.
- Exact paths for files, artifacts, datasets, and outputs that matter.
- Material edits already made.
- Validation commands and their observed outcomes.
- Remaining work, blockers, assumptions, and unresolved risks.
- Actions the next task should not repeat.

## Omit

- Pleasantries and narration.
- Raw logs except the decisive error or result.
- Abandoned investigation branches.
- Repeated rationale after a decision is settled.
- Background theory that does not affect the next action.

## Output Shape

Use only the sections that add value, normally in this order:

1. Current goal
2. Current status
3. Key decisions
4. Files and artifacts
5. Validation
6. Open issues
7. Next steps

Keep sections terse and distinguish completed work from planned work. Mark assumptions explicitly.

When project instructions require a HANDOFF.md update, edit that file with the same structure. Otherwise return the summary in the conversation unless the user requested a file. Do not write to global memory or other projects without explicit instruction.
