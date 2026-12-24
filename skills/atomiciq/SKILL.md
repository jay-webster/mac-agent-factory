---
name: atomiciq
description: Query your local AtomicIQ knowledge base on the Apple Silicon host via the `aiq` CLI (/ext/v1 API) for grounded Q&A, passage search, claim validation, symbolic rule evaluation, conflict inspection, and document ingestion. Activate when querying NOLA AI / AtomicIQ, running `aiq`, checking grounded library claims/rules, or indexing workspace docs into AtomicIQ.
---

# AtomicIQ Knowledge Platform (`aiq` CLI)

AtomicIQ runs locally on your Apple Silicon host at `http://127.0.0.1:8880` and is forwarded 1:1 to your laptop at `http://127.0.0.1:8880` via SSH `LocalForward`. All coding agents (Antigravity, Gemini CLI, Claude Code, and host `pi` workers) interact with it through the global `aiq` CLI (`~/.local/bin/aiq`, Python 3.9+ stdlib-only) backed by AtomicIQ's curated `/ext/v1` API.

## Setup (One-Time Scoped API Key)

1. Open AtomicIQ at `http://127.0.0.1:8880` → **Settings → API & Integrations → Create API key**.
2. Choose **Coding Agent (CLI + Skill)** (`library:read`, `ask:query`, `rules:evaluate`), optionally add `ingest:write` if agents will upload documents, and copy the generated token.
3. Save it securely out-of-band (`chmod 600`) to both machines without exposing it in shell history or repos:
   ```bash
   mkdir -p ~/.config/atomiciq && chmod 700 ~/.config/atomiciq
   umask 077 && cat > ~/.config/atomiciq/api_key
   # Paste key, press Enter, then Ctrl-D
   ```
   Or set `ATOMICIQ_API_KEY` (or `ATOMICIQ_API_KEY_FILE` / `ATOMICIQ_BASE_URL` overrides).

## Core `aiq` Commands

Global flags (`--base-url`, `--timeout`, `--dry-run`, `--compact`) work before or after any subcommand.

```bash
# 1. Health & inventory
aiq health --live                     # Unauthenticated liveness check
aiq health                            # Authenticated status, active library, capabilities
aiq libraries                         # List libraries
aiq collections                       # List collections
aiq docs --limit 20                   # List indexed documents (filter with --collection / --search)
aiq passages <doc_id>                 # Inspect extracted passages for a document

# 2. Search & Grounded Ask
aiq search "API rate limit policy" --top-k 5
aiq ask "What are the authentication token rules?" --strictness fail_closed
aiq ask "Summarize database migration rollback requirements" --quotes-only --collection <collection_id>

# 3. Claim Validation & Symbolic Rule Evaluation
aiq validate --file draft.md --rule-enforcement strict
aiq validate --claim "Customers must wait 14 days after onboarding before upgrade."
aiq rules --scenario-file scenario.txt --decision-date 2026-12-22
aiq conflicts --status unresolved

# 4. Document Ingestion & Job Tracking (requires ingest:write scope; author & publication_date required)
aiq ingest-text --title "Architecture Note" --file notes.md --author "Engineering" --publication-date 2026-12-22 --topic spec
aiq ingest-file ./path/to/document.pdf --author "Engineering" --publication-date 2026-12-22
aiq jobs                              # List ingest jobs
aiq jobs --job-id <job_id>            # Check a specific job

# 5. Always-On Workflow Checks (`gate` and idempotent `sync`)
aiq gate --base main                  # Offline-safe conflicts + claim validation check (exits 0 when unreachable)
aiq gate --strict-conflicts --strict-validate  # Fail (exit 1) on unresolved or contradicted claims
aiq gate --no-validate                # Fast conflicts-only check (or set ATOMICIQ_ENABLE_VALIDATE=0)
aiq sync intent.md specs/ --wait      # Hash-cached incremental sync (uses git commit date & replace_doc_id)
aiq sync docs/ --force --wait         # Force re-ingest even when local SHA-256 matches cache
```

## OpenAI-Compatible Endpoint

For chat clients or tools expecting an OpenAI Chat Completions interface, AtomicIQ also exposes:
- `OPENAI_BASE_URL=http://127.0.0.1:8880/openai/v1`
- Model IDs: `atomiciq/all` or `atomiciq/collection:<slug>` (authenticated with the same Bearer token).
