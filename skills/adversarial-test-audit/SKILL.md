---
name: adversarial-test-audit
description: Fresh-context adversarial audit that runs AFTER tests pass to find user-facing bugs, test-scope contraction, and cross-surface drift that all passing tests missed. Activate on bugfixes, scoped patches, matchers/classifiers/parsers, state machines, or pre-PR checks when asked what could still go wrong if every test passes.
---

# Adversarial Test Adequacy Audit (`adversarial-test-audit`)

Defeat **test-scope contraction** (narrowed tests that pass while user behavior or sibling pages remain broken) by attacking the gap between passing tests and real user workflows from a **zero-history perspective**.

## 1. When to Run

Run this audit selectively—never on docs/config-only diffs or cron schedules:
- Bugfixes (especially narrow/scoped fixes where tests were updated alongside the fix)
- Classifiers, matchers, routers, parsers, or formatters
- State machines, permission/feature-flag gates, or multi-surface logic duplicated across pages, views, or modules

## 2. Fresh-Context Isolation (Mandatory)

Do **not** judge test adequacy in the same reasoning thread that wrote the fix—it inherits the exact blind spots of the fix.

1. Gather ONLY concrete file pointers:
   - Target diff (`git diff` or `git diff main...HEAD`)
   - Changed or matching test files
   - Sibling callers, views, or duplicated implementations referencing the changed symbols
2. Spawn a clean, read-only subagent (`research` in Antigravity/Gemini CLI, or a fresh read-only `Agent` in Claude Code) with **zero prior fix rationale** and ask:
   > Assume every existing test in this repo passes. What could still go wrong for a real user if every one of these tests passed?
3. Alternatively (or in addition), run the `$0` local CLI reviewer on the host LLM:
   ```bash
   local-bugbot --base main --check-tests
   # Or run only the adversarial test-adequacy pass:
   local-bugbot --base main --tests-only
   ```

## 3. Four Attack Vectors

Direct the fresh agent to probe specifically for:
1. **Test-Scope Contraction:** Assertions that only test the exact happy-path string/format/branch introduced by the fix while omitting neighboring variants.
2. **Cross-Surface / Split-Brain Drift:** One component/endpoint/page classifies or renders an item accurately while a second caller, fallback branch, or client/server duplicate falls back to `"Other"` / stale behavior.
3. **Boundary, Alias & Malformed Inputs:** Case/whitespace variants, trailing suffixes, partial matches, empty/null collections, or ordering edge cases never tested.
4. **Mocked-Away Reality:** Unit tests stubbing out helpers, schemas, or parsers with idealized fixtures that no longer match production callers.

## 4. Anti-Noise Contract

Require every finding to satisfy ALL three conditions:
- **Concrete counterexample:** Specific input or user flow that fails in practice.
- **Passing-test proof:** Exact file/line explanation of why the current test suite misses it.
- **Maximum 5 findings:** Reject speculative infrastructure what-ifs ("disk full", "network timeout") without concrete repo evidence.

If no concrete counterexamples exist, return: `No concrete test gaps found.`

## 5. Resolution Loop

For each confirmed High/Medium gap:
1. Write a failing regression test first using the concrete counterexample.
2. Fix the underlying gap (shared helper / sibling surface) rather than patching one caller only.
3. Re-run the full verification gate and tests.
