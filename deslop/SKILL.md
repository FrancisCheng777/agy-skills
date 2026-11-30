---
name: deslop
description: >-
  Remove AI-generated slop from code diffs and technical prose. Use after large
  Codex/Claude implementations before merging, when reviewing diffs for bloat,
  or when polishing docs/papers to cut AI phrasing and filler. Trigger on
  "deslop", "unslop", "去 AI 味", or "清理冗余代码". (Prose rules adapted from
  backnotprop/pstack/unslop, MIT.)
---

# Deslop (Code Diffs + Technical Prose)

Apply the matching section depending on whether the target is **code** or
**prose/documentation**. Preserve exact behavior and meaning; cut noise.

## Part 1: Code Deslop (Reviewing Git Diffs / Implementations)

Inspect the target diff (`git diff` or specified files) and flag or remove:

1. **Redundant defensive bloat**: Excessive `try/catch` blocks that swallow
   errors or duplicate checks already guaranteed by types/callers.
2. **Unnecessary abstraction**: Single-use wrapper classes, premature factories,
   unused config flags, or speculative hooks not requested in the spec.
3. **Narrative / restating comments**: Comments that paraphrase the next line
   (`// Increment counter`), section banners (`// === Helpers ===`), or
   "Updated for feature X" changelog comments. Keep only *why* comments for
   non-obvious invariants.
4. **Scope drift & drive-by edits**: Unrelated formatting churn, renamed local
   variables, or refactored neighbors outside `.handoff/plan.md`.
5. **Weak / tautological tests**: Tests that mock away the logic under test or
   only assert `expect(true).toBe(true)` / non-null instead of real behavior.
6. **Style mismatch**: Naming, error-handling, or import conventions that clash
   with the surrounding repository.

Output concrete file:line fixes (or delegate cleanup via `run_codex.sh resume`)
and re-run tests after cleanup.

## Part 2: Prose Unslop (Docs, RFCs, Papers, READMEs)

Scan and rewrite to eliminate AI writing tells:

- Cut AI filler vocabulary: *delve, crucial, pivotal, landscape, tapestry,
  underscore, showcase, testament, vibrant, foster, leverage, utilize, robust*
  (use plain concrete words like *use*, *is*, *has*).
- Cut abstract metaphor nouns (*substrate, flywheel, north star, paradigm,
  ratchet, scaffolding*) where a literal mechanism or number exists.
- Avoid formulaic structures: "not just X, but Y", forced lists of three,
  trailing `-ing` clauses ("highlighting...", "ensuring..."), and vague
  attributions ("experts believe").
- Avoid decorative emojis, chatbot openers/closers, and bold lead-ins that
  merely restate the sentence.
- Prefer active voice, one idea per sentence, and concrete numbers/mechanisms.
