---
trigger: always_on
description: "Standing engineering standards for pragmatic code comments, README freshness, and automated pre-PR simplification."
---

# Global Engineering Hygiene: Comments, README & Pre-PR Simplification

Apply these standards across all repositories whenever writing or modifying code, SQL, tests, or documentation:

## 1. Pragmatic Code Comments
- **Write for software engineers:** Comment *why* when non-obvious — invariants, subtle edge cases, SQL grain or deduplication guarantees, state-machine constraints, concurrency assumptions, and safety gates. Avoid narrating obvious syntax.
- **No personal names or review-history commentary:** Never include specific people's names, PR numbers, review-tool/Bugbot history (e.g., "Bugbot regression"), or non-engineering issue commentary in source code, SQL, or test comments and fixtures. Use neutral fixture identifiers (e.g., `cs.reviewer`, `test.user`).
- **Keep comments timeless:** Describe the invariant or failure mode being prevented (e.g., `# Preserve DISPATCHED state when a later shadow run executes`) rather than who found it or which review flagged it.

## 2. README Freshness
- **Update `README.md` alongside features:** Whenever adding or changing major features, modules, tactics, CLI commands, configuration flags, or architectural milestones, update `README.md` in the same changeset so documentation stays accurate.
- **Keep `README.md` durable:** Document current capabilities and verified commands cleanly without transient PR numbers or personal names.

## 3. Automated Pre-PR Simplification & Gate Order
Before pushing a PR-ready branch or opening a pull request, follow the **Tests → Simplify → Bugbot** order so `local-bugbot` only runs once on the final code:
1. Confirm the repository's tests/linters pass cleanly (for example `./scripts/check.sh`, `pytest`, or `npm test`).
2. Whenever the diff changes **`>= 40` lines of source code** (skip docs-only/config-only diffs and smaller `< 40`-line surgical edits unless explicitly requested), automatically run a diff-scoped `simplify` pass (`~/.agents/skills/simplify/SKILL.md` in Antigravity/Gemini, or `/simplify` in Claude Code) before final review.
3. If `simplify` edited code, re-run the test/lint suite, then run `local-bugbot --base main` once as the final pre-PR gate. If `local-bugbot` flags defects, fix them and re-run verification + `local-bugbot` until clean.
4. For bugfixes, narrow/scoped patches, matchers/parsers/classifiers, or logic shared across multiple views or modules, also run a fresh-context `adversarial-test-audit` pass (via `~/.agents/skills/adversarial-test-audit/SKILL.md` or `local-bugbot --base main --check-tests`) after tests pass to surface concrete user scenarios that still fail when all tests pass (skip for docs/config-only diffs).
