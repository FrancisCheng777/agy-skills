---
name: prove-it-works
description: >-
  Apply after completing a task or reviewing an executor's output, before
  declaring done. Require falsifiable runtime evidence from the real artifact
  (running the feature, reading actual outputs, inspecting diffs) rather than
  proxies, self-reports, or "it compiles". Use when verifying work or when the
  user says "prove it works" or "验证结果". (Adapted from backnotprop/pstack, MIT.)
---

# Prove It Works

Verify every output by checking the real thing directly: run the feature, read
the actual value, inspect the diff. Proxies (file mtimes, agent self-reports,
cached output, "it compiles") do not count.

When a check fails, suspect the observation method before assuming the system is
fine—and never silence a failure with a weaker assertion.

Script the check when you can. A deterministic script or command that reruns the
comparison beats a one-time look. Keep its output visible to the human, and
commit verification scripts only when the trail must be auditable later.
