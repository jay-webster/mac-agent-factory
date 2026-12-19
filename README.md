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
- **Dynamic Context & Code Graph (Optional `--with-agentalloy`):** Native Apple Silicon Metal setup for [AgentAlloy](https://github.com/nrmeyers/agentalloy) v11 (`:48950–48953`) with macOS open-file limits raised (`ulimit -n 10240`, `SoftResourceLimits.NumberOfFiles = 10240`).
- **Drift Detection (`dev-tools-sync`):** Checks git tool clones, tag-pinned `uv` git tools, PyPI `uv` tools, and global `npm` packages with opt-in upgrades (`--apply` / `--allow-major`) and a zero-latency cached shell login notice.

---

## Quick Start

### 1. Provision the Apple Silicon Host (Mac Mini / Mac Studio)

Prerequisites on macOS: Xcode Command Line Tools (`xcode-select --install`), [Homebrew](https://brew.sh), LM Studio (with your local model downloaded), and SSH Remote Login enabled.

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

Adapt [`config/ssh/config.template`](config/ssh/config.template) into `~/.ssh/config` (replacing `<HOST_HOSTNAME>`, `<YOUR_MAC_USER>`, and `<TAILSCALE_IP>`) to enable persistent SSH multiplexing and automatic local port forwards for `:1234`, `:21434`, and `:48950`.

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

Depending on your workflow, you may also want to install:
- **Context7 docs skill:** `npx ctx7 skills install /upstash/context7 ctx7` (included via `ctx7` npm package on `--role laptop`)
- **Playwright CLI skill:** `playwright-cli install --skills`
- **Code/doc knowledge graph:** `graphifyy` (installed on `--role laptop`)

---

## Upstream Attribution

- [AgentAlloy](https://github.com/nrmeyers/agentalloy) (MIT)
- [Trail of Bits Security Skills](https://github.com/trailofbits/skills) (`differential-review`, `supply-chain-risk-auditor`, `insecure-defaults`)
- [Pi Coding Agent](https://github.com/badlogic/pi-mono)
- [Semgrep](https://github.com/semgrep/semgrep)
- [TypeSafe Jev (`typesafe/jev-1.16`) via OpenRouter Decisions API](https://openrouter.ai)
