# mac-agent-factory

A reproducible, secret-free template for standing up a **hybrid MacBook + Apple Silicon Mac Mini/Studio local-first AI coding factory** at zero marginal token cost for local models, paired with lightweight cloud routing and automated security tooling.

```
┌──────────────────────────────────┐        SSH ControlMaster + Tunnels        ┌──────────────────────────────────────────┐
│  Control Plane (MacBook)         │ ────────────────────────────────────────► │  Execution Plane (Mac Mini / Mac Studio) │
│                                  │   :1234  LM Studio (Qwen4-35B-A3B MLX)    │                                          │
│  • Claude Code / Gemini CLI      │  :21434  Ollama (:11434)                  │  • pi autonomous coding agents           │
│  • Semgrep + Trail of Bits       │  :48950  AgentAlloy v11 (Metal/OverGraph) │  • Qwen4-35B-A3B / Qwen3.8 / Gemma4      │
│  • graphify / pyrefly / ctx7     │                                           │  • jev-decide (OpenRouter Decisions API) │
│  • Playwright CLI                │                                           │  • Daily dev-tools-sync LaunchAgent      │
└──────────────────────────────────┘                                           └──────────────────────────────────────────┘
```

---

## Stack Overview

- **Local Reasoning & Coding (`pi` + LM Studio + Ollama):** Configured in [`config/pi/models.json`](config/pi/models.json) with `qwen/qwen4-35b-a3b` (MLX 4-bit, 65k context), `qwen3.8-27b`, and `gemma-4-31b-it-qat` on port `1234`, plus Ollama fallbacks on `11434`, kept warm by [`bin/lms-keepwarm.sh`](bin/lms-keepwarm.sh) and `com.agentfactory.lms-server`.
- **Fast Structured Decisions (`jev-decide`):** Zero-dependency Python 3.9+ CLI ([`bin/jev-decide`](bin/jev-decide)) for TypeSafe `typesafe/jev-1.16` via OpenRouter's `/api/v1/decisions` API (`noul`, `choice`, `score`), reading `~/.config/openrouter/api_key` cleanly in non-interactive SSH shells and background workers.
- **Security Scanning & Defensive Skills:** `semgrep` (`uv tool`, Python 3.12) plus lazy-loaded skills for [`differential-review`](https://github.com/trailofbits/skills), [`supply-chain-risk-auditor`](https://github.com/trailofbits/skills), and [`insecure-defaults`](skills/insecure-defaults/SKILL.md).
- **Deterministic Agent Guardrails ([`bin/claude-guardrail-hook`](bin/claude-guardrail-hook) + Claude `permissions.deny`):** Fail-closed `PreToolUse` hook and read-deny rules protecting `.env*`, `~/.config/secrets/**`, `~/.config/openrouter/api_key`, and private SSH keys (`id_ed25519`, `id_rsa`), while blocking destructive shell/git commands (`rm -rf /`, `git push --force`, `git reset --hard`, `curl | sh`).
- **Read-Only Skill & Hook Auditor ([`bin/audit-agent-skills`](bin/audit-agent-skills)):** Audits installed skills, rules, hooks, and MCP configs read-only for hidden Unicode/Trojan Source chars, prompt injections, piped shell execution, credential harvesting, and embedded secrets.
- **Engineering & Debugging Rules ([`config/rules/`](config/rules/)) + Diff Simplifier & Adversarial QA ([`skills/simplify/SKILL.md`](skills/simplify/SKILL.md), [`skills/adversarial-test-audit/SKILL.md`](skills/adversarial-test-audit/SKILL.md)):** Global [`engineering-hygiene.md`](config/rules/engineering-hygiene.md) (including the automated **Tests → Simplify → `local-bugbot`** pre-PR order and selective post-green `adversarial-test-audit` check), [`karpathy-guidelines.md`](config/rules/karpathy-guidelines.md) (Decision Ladder, Root-Cause Iron Law, Bug-to-Test First, Three-Strike anti-thrashing rule), the diff-scoped `simplify` skill wired for Gemini/Antigravity alongside Claude Code's native `/simplify`, and the fresh-context `adversarial-test-audit` skill wired for Gemini/Antigravity and Claude Code.
- **Local PR & Diff Reviewer ([`bin/local-bugbot`](bin/local-bugbot)):** Zero-dependency open-source bug reviewer combining deterministic `semgrep` scans with `qwen/qwen4-35b-a3b` on LM Studio (`:1234`)—reviews local branches (`--base main`), staged changes (`--staged`), GitHub PRs (`--pr <num> --post`), or fresh-context test adequacy (`--check-tests` / `--tests-only`) at `$0` cost.
- **Dynamic Context & Code Graph (Optional `--with-agentalloy`):** Native Apple Silicon Metal setup for [AgentAlloy](https://github.com/nrmeyers/agentalloy) v11 (`:48950–48953`) with macOS open-file limits raised (`ulimit -n 10240`, `SoftResourceLimits.NumberOfFiles = 10240`).
- **Drift Detection (`dev-tools-sync`):** Checks git tool clones, tag-pinned `uv` git tools, PyPI `uv` tools, and global `npm` packages with opt-in upgrades (`--apply` / `--allow-major`) and a zero-latency cached shell login notice.

---

## Prerequisites & Machine Prep

### 1. Hardware & Always-On Power (Host)
- **Apple Silicon Unified Memory:** 48–64 GB+ recommended for running `qwen/qwen4-35b-a3b` MLX at 65k context alongside AgentAlloy embeddings/reranking; 24–32 GB works well with smaller models or tighter context (`LMS_CTX=32768`).
- **Keep the Host Awake:** On the Mac Mini / Mac Studio, open **System Settings → Energy** (or **Displays / Lock Screen**) and enable **Prevent automatic sleeping when the display is off** and **Wake for network access**, or enforce via CLI:
  ```bash
  sudo pmset -a sleep 0 disksleep 0 womp 1
  ```

### 2. Base macOS Tooling (Both Macs)
Install Xcode Command Line Tools and [Homebrew](https://brew.sh) on both machines:
```bash
xcode-select --install
```

### 3. SSH Setup (Key-Based Auth & Persistent Tunneling)
1. **Enable Remote Login on the host:** **System Settings → General → Sharing → Remote Login** (allow your user).
2. **Generate and install an Ed25519 key from your laptop:**
   ```bash
   ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519
   ssh-copy-id -i ~/.ssh/id_ed25519.pub <YOUR_MAC_USER>@<HOST_HOSTNAME>.local
   ssh-add --apple-use-keychain ~/.ssh/id_ed25519
   ```
3. **Configure SSH multiplexing & tunnels:** Copy [`config/ssh/config.template`](config/ssh/config.template) into `~/.ssh/config` on your laptop, replace `<HOST_HOSTNAME>`, `<YOUR_MAC_USER>`, and `<TAILSCALE_IP>`, and test:
   ```bash
   ssh agent-host true
   ```

### 4. Tailscale (Optional — Remote / Travel Access)
1. Install [Tailscale](https://tailscale.com) on both the laptop and host and sign into the same tailnet.
2. On the host, print its Tailscale IPv4 address:
   ```bash
   tailscale ip -4
   ```
3. Paste that `100.x.y.z` address into `Host agent-host-tailscale` inside your laptop's `~/.ssh/config`. You can now use `ssh agent-host-tailscale` from anywhere off your LAN.

### 5. LM Studio & Ollama Models (Host)
1. Install [LM Studio](https://lmstudio.ai) on the host, open it once, and enable the `lms` CLI (`~/.lmstudio/bin`) from **Settings → Developer**.
2. Download `qwen/qwen4-35b-a3b` (MLX 4-bit) — or customize `LMS_MODEL` / `LMS_CTX` in [`bin/lms-keepwarm.sh`](bin/lms-keepwarm.sh).
3. *(Optional)* Pull Ollama fallback models after `./bootstrap.sh --role host` installs Ollama:
   ```bash
   ollama pull qwen3:latest
   ollama pull gemma4:latest
   ```

### 6. Optional Accounts & API Keys
- **OpenRouter (for `jev-decide`):** Create a key at [openrouter.ai/keys](https://openrouter.ai/keys) and store it on the host at `~/.config/openrouter/api_key` (`chmod 600`).
- **Claude Code / Gemini CLI:** Authenticate interactively via `claude` / `gemini` logins, or store `ANTHROPIC_API_KEY` / `GEMINI_API_KEY` in `~/.config/secrets/env` (`chmod 600`).

---

## Quick Start

### 1. Provision the Apple Silicon Host (Mac Mini / Mac Studio)

```bash
git clone https://github.com/jay-webster/mac-agent-factory.git ~/Documents/mac-agent-factory
cd ~/Documents/mac-agent-factory

# Preview first
./bootstrap.sh --role host --dry-run

# Provision host stack (Brewfile, pi, semgrep, jev-decide, dev-tools-sync, skills, LaunchAgents)
./bootstrap.sh --role host

# Optional: also install and index AgentAlloy v11 (native Apple Silicon Metal)
./bootstrap.sh --role host --with-agentalloy
```

Then finish the two host-only manual steps:
1. Append the snippet from [`shell/zshrc.host.example`](shell/zshrc.host.example) to `~/.zshrc`.
2. Store API keys outside Git with `0600` permissions:
   ```bash
   cp shell/secrets.env.example ~/.config/secrets/env && chmod 600 ~/.config/secrets/env
   # Edit ~/.config/secrets/env with your own keys

   umask 077 && cat > ~/.config/openrouter/api_key
   # Paste your sk-or-v1-... OpenRouter key, press Enter, then Ctrl-D
   ```

### 2. Provision Your Laptop (Control Plane)

```bash
git clone https://github.com/jay-webster/mac-agent-factory.git ~/Documents/mac-agent-factory
cd ~/Documents/mac-agent-factory

./bootstrap.sh --role laptop --dry-run
./bootstrap.sh --role laptop
```

### 3. Verify Your Setup

Run these from your **laptop** once both machines are provisioned and `ssh agent-host` is connected:

```bash
# Verify forwarded host endpoints
curl -fsS http://127.0.0.1:1234/v1/models
curl -fsS http://127.0.0.1:48950/health   # if --with-agentalloy was run

# Verify CLI tooling, security scanner, local reviewer, and remote Jev wrapper
dev-tools-sync --check
semgrep --version
audit-agent-skills
echo '{"tool_name":"Bash","tool_input":{"command":"git status"}}' | claude-guardrail-hook
local-bugbot --base main --dry-run
ssh agent-host 'jev-decide --state "test" --noul "ok=Is this a test?" --dry-run'

# Run local-bugbot against staged changes, a branch diff, adversarial test adequacy, or post to a GitHub PR
local-bugbot --staged
local-bugbot --base main
local-bugbot --base main --check-tests
local-bugbot --base main --tests-only
local-bugbot --pr 12 --post
```

---

## Layering Private / Team Tools (`manifest.local.json`)

This template intentionally contains only public tools. To track private company or team git repositories alongside `dev-tools-sync` without modifying tracked files, copy [`config/dev-tools/manifest.local.json.example`](config/dev-tools/manifest.local.json.example) to `~/.config/dev-tools/manifest.local.json`:

```bash
cp config/dev-tools/manifest.local.json.example ~/.config/dev-tools/manifest.local.json
dev-tools-sync --check
```

`dev-tools-sync` automatically merges `manifest.local.json` into `~/.config/dev-tools/manifest.json`.

---

## Optional Ecosystem Extras

### Open-Source Spec-Driven Development (SDD)
- **GitHub Spec Kit (`specify-cli`):** Structured SDD slash commands (`/speckit.constitution`, `/speckit.specify`, `/speckit.plan`, `/speckit.tasks`, `/speckit.implement`) across Claude Code, Gemini CLI, and Copilot. Install directly via `uv` or pass `--with-speckit` to `./bootstrap.sh`:
  ```bash
  uv tool install specify-cli --from git+https://github.com/github/spec-kit.git
  ```
- **OpenSpec (`@fission-ai/openspec`):** Lightweight, low-ceremony incremental change specs for existing repositories:
  ```bash
  npm install -g @fission-ai/openspec@latest
  ```
- **Automated Rule Verification:** Pair either SDD spec workflow with `semgrep` for deterministic checks and `jev-decide --noul` (or local LM Studio on `:1234`) for automated diff-level rule checks.

### Automated GitHub PR Review Bot (External Action)
If you want an external GitHub Actions bot that posts inline PR comments automatically on every push instead of running `local-bugbot` on demand:
- **Qodo Merge / PR-Agent OSS (`qodo-ai/pr-agent`):** Mature open-source PR reviewer powered by LiteLLM, supporting local Ollama/OpenAI-compatible models via self-hosted runners or standard cloud API keys in GitHub Actions.

### Context, Browser & Code Graph Tools
- **Context7 docs skill:** `npx ctx7 skills install /upstash/context7 ctx7` (included via `ctx7` npm package on `--role laptop`)
- **Playwright CLI skill:** `playwright-cli install --skills`
- **Code/doc knowledge graph:** `graphifyy` (installed on `--role laptop`)

### Local Grounded Knowledge Base (`--with-atomiciq`, Optional)
NOLA AI **AtomicIQ** runs optionally as an experimental, offline-safe local knowledge base on your Apple Silicon host (`http://127.0.0.1:8880`, tunneled via SSH `LocalForward` when uncommented in `config/ssh/config.template`). Default `./bootstrap.sh` runs leave AtomicIQ uninstalled.
- Enable during provisioning with `./bootstrap.sh --role <host|laptop> --with-atomiciq` to install:
  - `~/.local/bin/aiq` CLI (`/ext/v1` search, grounded `ask`, claim `validate`, symbolic `rules`, `conflicts`, idempotent `sync`, and offline-safe pre-PR `gate`)
  - [`skills/atomiciq/SKILL.md`](skills/atomiciq/SKILL.md) and optional workflow rule [`config/rules/optional/atomiciq-workflow.md`](config/rules/optional/atomiciq-workflow.md)
  - On `--role host`: `~/.local/bin/atomiciq-headless.sh` and `com.agentfactory.atomiciq` LaunchAgent to keep the headless AtomicIQ daemon healthy (`8880`) without leaving a desktop window open
- Requires installing the AtomicIQ macOS app separately on the host and saving a scoped API key in `~/.config/atomiciq/api_key` (`chmod 600`).

---

## Upstream Attribution

- [AgentAlloy](https://github.com/nrmeyers/agentalloy) (MIT)
- [GitHub Spec Kit](https://github.com/github/spec-kit)
- [OpenSpec](https://github.com/Fission-AI/OpenSpec)
- [Qodo Merge / PR-Agent OSS](https://github.com/qodo-ai/pr-agent)
- [Trail of Bits Security Skills](https://github.com/trailofbits/skills) (`differential-review`, `supply-chain-risk-auditor`, `insecure-defaults`)
- [Pi Coding Agent](https://github.com/badlogic/pi-mono)
- [Semgrep](https://github.com/semgrep/semgrep)
- [TypeSafe Jev (`typesafe/jev-1.16`) via OpenRouter Decisions API](https://openrouter.ai)
- [NOLA AI AtomicIQ](https://nola-ai.com/) (optional `--with-atomiciq`)
