---
name: simplify
description: Diff-scoped post-green refactoring and cleanup pass for Antigravity and Gemini CLI (equivalent to Claude Code's /simplify). Reviews recent changes across Code Reuse, Code Quality & Clarity, and Efficiency, applies behavior-preserving simplifications, and re-runs tests. Activate when asked to simplify a diff, clean up or polish changes before a PR, or run a /simplify pass.
---

# Post-Green Diff Simplifier (`simplify`)

Run a focused, behavior-preserving simplification pass on recently changed code—never an open-ended whole-repo rewrite.

## 1. Precondition Gate

1. Confirm existing checks/tests are **already green** (or have the user's explicit go-ahead) before refactoring. Never run a simplification pass while still diagnosing a failing test or bug.
2. Determine the exact target diff:
   - Uncommitted working tree changes: `git diff` (and `git diff --cached`)
   - Current branch diff: `git diff <base>...HEAD` (default `<base>` = `main`)
   - Or explicit files/commits if specified by the user.
3. Measure changed lines (`git diff --stat ...`). **Touch only files in that diff** unless consolidating with a shared helper clearly named in the same repository.

## 2. Three Review Angles

- For **small diffs (`< 200` changed lines):** evaluate all three angles directly in a single pass.
- For **larger diffs (`>= 200` changed lines):** spawn up to 3 parallel read-only `research` subagents—one per angle—covering the diff and its immediate callers/helpers:

1. **Code Reuse:**
   - Spot duplicated blocks within the diff or reimplementations of existing repo helpers, base classes, or language standard library utilities (apply the Karpathy Decision Ladder).
   - Extract shared parameterized helpers or lookup tables only where clear duplication exists (avoid speculative abstractions for one-off code).
2. **Code Quality & Clarity:**
   - Flatten deep nesting with early returns.
   - Remove dead branches, leftover debug scaffolding, redundant temporary variables, and newly orphaned imports/functions created by the change.
   - Verify compliance with repo `AGENTS.md`, design specs, and global `engineering-hygiene.md` standards (concise *why* comments, no personal names or review-history chatter).
3. **Efficiency:**
   - Eliminate redundant file reads/I/O, repeated parsing or O(N²) lookups inside hot loops, and unnecessary intermediate copies—without sacrificing clarity for premature micro-optimizations.

## 3. Apply & Verify Loop

1. Apply only **behavior-preserving** simplifications: never change public APIs, CLI flags, schemas, exit codes, or observable outputs unless explicitly asked.
2. Re-run the repository's verification gate (for example `./scripts/check.sh`, `uv run pytest`, `npm test`, or `python3 -m py_compile`) and confirm every check passes after the final edit.
3. Report concisely:
   - Exact simplifications applied (with clickable `file://` links).
   - Post-refactor verification commands and observed pass results.
   - Any notable out-of-scope improvements spotted (listed without editing unrelated files).
