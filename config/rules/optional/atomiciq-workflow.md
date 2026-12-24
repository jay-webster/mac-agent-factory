# Global AtomicIQ Knowledge Workflow

AtomicIQ runs locally on your Apple Silicon host (`http://127.0.0.1:8880`, tunneled 1:1 on the laptop) and is accessed through the `aiq` CLI. Treat it as an offline-safe engineering layer: if the host is unreachable, continue cleanly without blocking work.

1. **Ground Policy & Spec Edits (`aiq search`):** Before modifying policy-governed logic, specs, playbooks, or external-facing copy in repos whose docs are indexed in AtomicIQ, run `aiq search "<topic>" --top-k 5` (when reachable) to pull exact cited passages and table rules into context.
2. **Pre-PR Contradiction & Claim Gate (`aiq gate`):** Before pushing commits or opening a PR that modifies specs, playbooks, or policy docs, run `aiq gate --base main`. It checks unresolved AtomicIQ contradictions and runs claim validation on changed Markdown files by default (pass `--no-validate` for conflicts-only, or `--strict-validate` to fail on contradictions), and skips cleanly (`exit 0`) when AtomicIQ is unreachable.
3. **Keep Constitutional Docs Fresh (`aiq sync`):** After adding or materially updating constitutional specs or playbooks (for example `intent.md`, `specs/`, or `docs/`), run `aiq sync <paths> --wait` so AtomicIQ updates changed files in place (`replace_doc_id`) without creating duplicate documents.
