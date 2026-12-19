---
name: jev-decisions
description: Use TypeSafe Jev (typesafe/jev-1.16) via OpenRouter's Decisions API (/api/v1/decisions) for fast, low-cost parallel structured decisions (boolean checks, categorical routing, rubric scoring, and guardrails). Activate when building or testing classifiers, content/safety gates, ticket triage, or calling jev-decide / typesafe/jev-1.16.
---

# Jev Decisions (`typesafe/jev-1.16` via OpenRouter)

`jev-1.16` is a System One decision model exposed through OpenRouter's **Decisions API** (`POST https://openrouter.ai/api/v1/decisions`) rather than `/api/v1/chat/completions`. It evaluates a shared `state` against multiple typed questions in parallel and returns calibrated probabilities and discrete judgments. Output tokens are free; billing is input-only (`~$0.042 / 1M` input tokens).

## Prerequisites

Store your OpenRouter key in `~/.config/openrouter/api_key` (`chmod 600`, recommended on the headless host so both interactive SSH and non-interactive/background workers pick it up automatically without sourcing `~/.zshrc`), or set `OPENROUTER_API_KEY` (or `OPENROUTER_API_KEY_FILE` override) in your environment — never commit keys into repos:

```bash
# Recommended on host (avoids shell history and works in non-interactive SSH/workers)
mkdir -p ~/.config/openrouter && chmod 700 ~/.config/openrouter
umask 077 && cat > ~/.config/openrouter/api_key
# Paste your sk-or-v1-... key, press Enter, then Ctrl-D

# Alternative environment variable
export OPENROUTER_API_KEY="sk-or-v1-..."
```

## Global CLI (`jev-decide`)

Installed at `~/.local/bin/jev-decide` (Python 3.9+ stdlib, zero extra dependencies). You can invoke it locally on the host or remotely from your laptop via `ssh agent-host 'jev-decide ...'`:

```bash
# Dry-run payload inspection (works without OPENROUTER_API_KEY)
jev-decide \
  --state "Invoice #9921 arrived damaged; customer asks for a refund immediately." \
  --noul "is_refund=Is the customer asking for a refund?" \
  --choice "urgency=low,medium,high,critical:Classify ticket urgency" \
  --score "sentiment=1,2,3,4,5:Rate sentiment polarity from very negative (1) to very positive (5)" \
  --dry-run

# Remote invocation from laptop (wrap entire remote command in single quotes)
ssh agent-host 'jev-decide \
  --state "Invoice #9921 arrived damaged; customer asks for a refund immediately." \
  --noul "is_refund=Is the customer asking for a refund?" \
  --choice "urgency=low,medium,high,critical:Classify ticket urgency"'

# Live evaluation from file or stdin
cat draft_message.txt | jev-decide \
  --state-file - \
  --noul "makes_guarantee=Does the copy promise guaranteed results?" \
  --noul "has_placeholder=Does the copy contain unrendered placeholders like {{ or [NEEDS INPUT]?"
```

## Question Primitives

- **`noul`**: Yes/no check returning calibrated probability of `yes`. Optional `criteria` object (`{"true": "...", "false": "..."}`).
- **`choice`**: Picks one category from unordered options with per-option probabilities. `criteria` must be a JSON object/record mapping option keys to descriptions (`{"key": "description"}`); CLI `--choice` accepts `opt1,opt2` or `opt1=desc1,opt2=desc2` and builds that object automatically.
- **`score`**: Scores an input along an ordered rubric scale. `criteria` must be an ordered JSON array of 2 to 10 level descriptions.
- Custom schemas (e.g., nested JSON `questions`) can be passed directly via `--questions-json` or `--questions-file`.

## Python Integration Pattern

```python
import os
import urllib.request
import json

payload = {
    "model": "typesafe/jev-1.16",
    "state": text,
    "questions": {
        "needs_escalation": {"type": "noul", "instructions": "Does this require human support escalation?"},
        "topic": {
            "type": "choice",
            "instructions": "Primary topic",
            "criteria": {
                "billing": "Invoices, refunds, charges, or payment failures",
                "auth": "Login, SSO, permissions, or API keys",
                "bug": "Unexpected errors or broken product behavior",
                "other": "Any other customer question",
            },
        },
        "severity": {
            "type": "score",
            "instructions": "Rate customer impact",
            "criteria": ["Low impact", "Moderate impact", "Blocking issue"],
        },
    },
}
req = urllib.request.Request(
    "https://openrouter.ai/api/v1/decisions",
    data=json.dumps(payload).encode("utf-8"),
    headers={
        "Content-Type": "application/json",
        "Authorization": f"Bearer {os.environ['OPENROUTER_API_KEY']}",
    },
)
```
