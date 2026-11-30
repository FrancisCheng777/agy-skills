# Handoff Plan Template (`.handoff/plan.md`)

Use this structure when distilling brainstorming into `.handoff/plan.md`. Keep it
concrete, self-contained, and free of conversational chatter.

```markdown
# Task: <Short imperative title>

## 1. Goal
- What problem this solves and the expected end-state behavior.

## 2. Non-Goals (Out of Scope)
- Explicitly list rejected alternatives or adjacent refactors Codex MUST NOT touch.

## 3. Codebase Context & Key Files
- `path/to/file_a`: <role / key symbol / interface>
- `path/to/file_b`: <role / where integration hooks in>

## 4. Implementation Plan
1. **<Step 1>**: <Exact files, types/signatures, and behavior>
2. **<Step 2>**: <Exact files, logic, and edge-case handling>
3. **<Step 3>**: <Tests to add or update>

## 5. Edge Cases & Constraints
- <Constraint 1: e.g., backward compatibility, no new dependencies, performance limit>
- <Edge case 1: e.g., empty input, timeout, retry idempotency>

## 6. Acceptance Criteria & Verification Commands
- [ ] `<exact test command>` passes
- [ ] `<exact lint/typecheck/build command>` passes
- [ ] <Behavioral check>

## 7. Execution Reporting Instructions for Codex
When finished, end with a concise summary containing:
1. Files modified/created (and why)
2. Verification commands run and their exact pass/fail outcome
3. Any deviations, assumptions, or remaining risks
```
