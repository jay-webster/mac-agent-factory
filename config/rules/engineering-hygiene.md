---
trigger: always_on
description: "Standing engineering standards for pragmatic code comments and keeping README.md current."
---

# Global Engineering Hygiene: Comments & README Maintenance

Apply these standards across all repositories whenever writing or modifying code, SQL, tests, or documentation:

## 1. Pragmatic Code Comments
- **Write for software engineers:** Comment *why* when non-obvious — invariants, subtle edge cases, SQL grain or deduplication guarantees, state-machine constraints, concurrency assumptions, and safety gates. Avoid narrating obvious syntax.
- **No personal names or review-history commentary:** Never include specific people's names, PR numbers, review-tool/Bugbot history (e.g., "Bugbot regression"), or non-engineering issue commentary in source code, SQL, or test comments and fixtures. Use neutral fixture identifiers (e.g., `cs.reviewer`, `test.user`).
- **Keep comments timeless:** Describe the invariant or failure mode being prevented (e.g., `# Preserve DISPATCHED state when a later shadow run executes`) rather than who found it or which review flagged it.

## 2. README Freshness
- **Update `README.md` alongside features:** Whenever adding or changing major features, modules, tactics, CLI commands, configuration flags, or architectural milestones, update `README.md` in the same changeset so documentation stays accurate.
- **Keep `README.md` durable:** Document current capabilities and verified commands cleanly without transient PR numbers or personal names.
