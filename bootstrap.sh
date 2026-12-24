#!/usr/bin/env bash
set -euo pipefail

# Idempotent bootstrap for the hybrid MacBook (laptop) + Apple Silicon Mac Mini/Studio (host) factory.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROLE=""
DRY_RUN=0
SKIP_BREW=0
WITH_AGENTALLOY=0
WITH_SPECKIT=0
WITH_ATOMICIQ=0
FORCE_CONFIGS=0

usage() {
  cat <<'EOF'
Usage: ./bootstrap.sh --role <host|laptop> [options]

Options:
  --role <host|laptop>  Machine role to provision (required).
  --dry-run             Print planned actions without modifying the system.
  --skip-brew           Skip Homebrew Brewfile installation.
  --with-agentalloy     Install AgentAlloy v11.2.1 (native Apple Silicon Metal, ulimit -n 10240).
  --with-speckit        Install GitHub Spec Kit (`specify-cli`) for Spec-Driven Development.
  --with-atomiciq       Install optional NOLA AI AtomicIQ CLI (`aiq`), skill, rule, and host headless wrapper.
  --force-configs       Overwrite existing ~/.claude/settings.json if present.
  -h, --help            Show this help message.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --role) ROLE="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --skip-brew) SKIP_BREW=1; shift ;;
    --with-agentalloy) WITH_AGENTALLOY=1; shift ;;
    --with-speckit) WITH_SPECKIT=1; shift ;;
    --with-atomiciq) WITH_ATOMICIQ=1; shift ;;
    --force-configs) FORCE_CONFIGS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage; exit 2 ;;
  esac
done

if [[ "$ROLE" != "host" && "$ROLE" != "laptop" ]]; then
  echo "error: --role must be 'host' or 'laptop'." >&2
  usage
  exit 2
fi

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

copy_config() {
  local src="$1"
  local dst="$2"
  if [[ -f "$dst" && "$FORCE_CONFIGS" -eq 0 ]]; then
    echo "[keep] $dst already exists (pass --force-configs to overwrite)"
    return 0
  fi
  run mkdir -p "$(dirname "$dst")"
  run cp "$src" "$dst"
}

clone_or_pull() {
  local url="$1"
  local dest="$2"
  shift 2
  local extra_args=("$@")
  if [[ -d "$dest/.git" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[dry-run] git -C $dest pull --ff-only origin main"
    elif [[ -z "$(git -C "$dest" status --porcelain)" ]]; then
      git -C "$dest" pull --ff-only origin main || true
    else
      echo "[skip] $dest has local changes; leaving untouched"
    fi
  else
    run mkdir -p "$(dirname "$dest")"
    run git clone ${extra_args[@]+"${extra_args[@]}"} "$url" "$dest"
  fi
}

echo "==> Bootstrapping mac-agent-factory (role=$ROLE, dry_run=$DRY_RUN)"

# 1. Core directories & secure secret directories
run mkdir -p \
  "$HOME/.local/bin" \
  "$HOME/.config/dev-tools" \
  "$HOME/.config/secrets" \
  "$HOME/.config/openrouter" \
  "$HOME/.agents/skills" \
  "$HOME/.gemini/config/skills" \
  "$HOME/.gemini/config/rules" \
  "$HOME/.claude/skills" \
  "$HOME/.cache/dev-tools-sync"
run chmod 700 "$HOME/.config/secrets" "$HOME/.config/openrouter"

# 2. Homebrew packages
if [[ "$SKIP_BREW" -eq 0 ]]; then
  BREWFILE="$SCRIPT_DIR/brew/Brewfile.$ROLE"
  if command -v brew >/dev/null 2>&1 && [[ -f "$BREWFILE" ]]; then
    echo "==> Installing Homebrew packages from $BREWFILE"
    run brew bundle --file="$BREWFILE"
  else
    echo "[warn] brew not found or $BREWFILE missing; skipping Brewfile"
  fi
fi

# 3. Global scripts in ~/.local/bin
echo "==> Installing CLI scripts into ~/.local/bin"
for script in dev-tools-sync jev-decide local-bugbot claude-guardrail-hook audit-agent-skills; do
  run cp "$SCRIPT_DIR/bin/$script" "$HOME/.local/bin/$script"
  run chmod 755 "$HOME/.local/bin/$script"
done
if [[ "$ROLE" == "host" ]]; then
  run cp "$SCRIPT_DIR/bin/lms-keepwarm.sh" "$HOME/.local/bin/lms-keepwarm.sh"
  run chmod 755 "$HOME/.local/bin/lms-keepwarm.sh"
fi

# 4. dev-tools-sync manifest
echo "==> Installing dev-tools-sync manifest ($ROLE)"
run cp "$SCRIPT_DIR/config/dev-tools/manifest.$ROLE.json" "$HOME/.config/dev-tools/manifest.json"

# 5. Trail of Bits skills checkout
TOB_DIR="$HOME/.local/share/trailofbits-skills"
echo "==> Syncing Trail of Bits defensive skills"
clone_or_pull "https://github.com/trailofbits/skills.git" "$TOB_DIR" --depth 1

# 6. uv CLI tools
if command -v uv >/dev/null 2>&1 || [[ "$DRY_RUN" -eq 1 ]]; then
  echo "==> Installing uv tools"
  run uv tool install --python 3.12 semgrep
  if [[ "$ROLE" == "host" ]]; then
    run uv tool install pyright
  else
    run uv tool install graphifyy
    run uv tool install pyrefly
  fi
  if [[ "$WITH_SPECKIT" -eq 1 ]]; then
    run uv tool install specify-cli --from git+https://github.com/github/spec-kit.git
  fi
else
  echo "[warn] uv not found; skipping uv tool installs"
fi

# 7. Global npm CLI tools
if command -v npm >/dev/null 2>&1 || [[ "$DRY_RUN" -eq 1 ]]; then
  echo "==> Installing global npm CLIs"
  if [[ "$ROLE" == "host" ]]; then
    run npm install -g @anthropic-ai/claude-code @earendil-works/pi-coding-agent @google/gemini-cli
  else
    run npm install -g @anthropic-ai/claude-code @playwright/cli ctx7
  fi
else
  echo "[warn] npm not found; skipping global npm installs"
fi

# 8. Rules & harness configs
echo "==> Installing engineering rules and harness configs"
for rule in "$SCRIPT_DIR"/config/rules/*.md; do
  run cp "$rule" "$HOME/.gemini/config/rules/"
done
copy_config "$SCRIPT_DIR/config/claude/settings.$ROLE.json" "$HOME/.claude/settings.json"

if [[ "$ROLE" == "host" ]]; then
  run mkdir -p "$HOME/.pi/agent"
  run cp "$SCRIPT_DIR/config/pi/config.json" "$HOME/.pi/config.json"
  run cp "$SCRIPT_DIR/config/pi/settings.json" "$HOME/.pi/agent/settings.json"
  run cp "$SCRIPT_DIR/config/pi/models.json" "$HOME/.pi/agent/models.json"
fi

# 9. Skills & Gemini/Claude symlinks
echo "==> Wiring skills into Gemini and Claude Code"
for skill in jev-decisions insecure-defaults simplify adversarial-test-audit; do
  run mkdir -p "$HOME/.agents/skills/$skill"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] rsync -a $SCRIPT_DIR/skills/$skill/ $HOME/.agents/skills/$skill/"
  else
    rsync -a "$SCRIPT_DIR/skills/$skill/" "$HOME/.agents/skills/$skill/"
  fi
done
run ln -sfn "$TOB_DIR/plugins/insecure-defaults/references" "$HOME/.agents/skills/insecure-defaults/references"
run ln -sfn "$TOB_DIR/plugins/differential-review/skills/differential-review" "$HOME/.agents/skills/differential-review"
run ln -sfn "$TOB_DIR/plugins/supply-chain-risk-auditor/skills/supply-chain-risk-auditor" "$HOME/.agents/skills/supply-chain-risk-auditor"

for skill in jev-decisions insecure-defaults differential-review supply-chain-risk-auditor adversarial-test-audit; do
  run ln -sfn "$HOME/.agents/skills/$skill" "$HOME/.gemini/config/skills/$skill"
  run ln -sfn "$HOME/.agents/skills/$skill" "$HOME/.claude/skills/$skill"
done
# Wire simplify only for Gemini/Antigravity so Claude Code's native built-in /simplify is not shadowed.
run ln -sfn "$HOME/.agents/skills/simplify" "$HOME/.gemini/config/skills/simplify"

# 10. Host LaunchAgents
if [[ "$ROLE" == "host" ]]; then
  echo "==> Rendering and loading LaunchAgents"
  run mkdir -p "$HOME/Library/LaunchAgents"
  UID_NUM="$(id -u)"
  for tmpl in "$SCRIPT_DIR"/launchagents/*.plist.tmpl; do
    plist_name="$(basename "$tmpl" .tmpl)"
    dest_plist="$HOME/Library/LaunchAgents/$plist_name"
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[dry-run] render $tmpl -> $dest_plist (plutil -lint + launchctl bootstrap gui/$UID_NUM)"
    else
      sed "s|__HOME__|$HOME|g" "$tmpl" > "$dest_plist"
      plutil -lint "$dest_plist"
      launchctl bootout "gui/$UID_NUM" "$dest_plist" 2>/dev/null || true
      launchctl bootstrap "gui/$UID_NUM" "$dest_plist"
    fi
  done
fi

# 11. Optional AgentAlloy v11.2.1 native Apple Silicon setup
if [[ "$WITH_AGENTALLOY" -eq 1 ]]; then
  echo "==> Installing AgentAlloy v11.2.1 (native Apple Silicon Metal)"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] uv tool install --force git+https://github.com/nrmeyers/agentalloy.git@v11.2.1"
    echo "[dry-run] ulimit -n 10240 && agentalloy setup -n --deployment native --hardware apple-silicon --mode persistent --modules both --packs all --harness claude-code"
  else
    uv tool install --force "git+https://github.com/nrmeyers/agentalloy.git@v11.2.1"
    agentalloy preflight
    (
      ulimit -n 10240
      agentalloy setup -n --deployment native --hardware apple-silicon --mode persistent --modules both --packs all --harness claude-code
    )
    python3 - <<'PY'
import plistlib, subprocess
from pathlib import Path

plist_path = Path.home() / "Library" / "LaunchAgents" / "ai.agentalloy.plist"
if plist_path.is_file():
    data = plistlib.loads(plist_path.read_bytes())
    limits = dict(data.get("SoftResourceLimits") or {})
    if int(limits.get("NumberOfFiles", 0)) < 10240:
        limits["NumberOfFiles"] = 10240
        data["SoftResourceLimits"] = limits
        plist_path.write_bytes(plistlib.dumps(data))
        subprocess.run(["plutil", "-lint", str(plist_path)], check=True)
        uid = subprocess.check_output(["id", "-u"], text=True).strip()
        subprocess.run(["launchctl", "bootout", f"gui/{uid}", str(plist_path)], check=False)
        subprocess.run(["launchctl", "bootstrap", f"gui/{uid}", str(plist_path)], check=True)
PY
  fi
fi

# 12. Optional NOLA AI AtomicIQ integration (CLI, skill, rule, host headless daemon)
if [[ "$WITH_ATOMICIQ" -eq 1 ]]; then
  echo "==> Installing optional NOLA AI AtomicIQ integration ($ROLE)"
  run mkdir -p "$HOME/.config/atomiciq" "$HOME/.agents/skills/atomiciq"
  run chmod 700 "$HOME/.config/atomiciq"
  run cp "$SCRIPT_DIR/bin/aiq" "$HOME/.local/bin/aiq"
  run chmod 755 "$HOME/.local/bin/aiq"
  run cp "$SCRIPT_DIR/config/rules/optional/atomiciq-workflow.md" "$HOME/.gemini/config/rules/atomiciq-workflow.md"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] rsync -a $SCRIPT_DIR/skills/atomiciq/ $HOME/.agents/skills/atomiciq/"
  else
    rsync -a "$SCRIPT_DIR/skills/atomiciq/" "$HOME/.agents/skills/atomiciq/"
  fi
  run ln -sfn "$HOME/.agents/skills/atomiciq" "$HOME/.gemini/config/skills/atomiciq"
  run ln -sfn "$HOME/.agents/skills/atomiciq" "$HOME/.claude/skills/atomiciq"

  if [[ "$ROLE" == "host" ]]; then
    run cp "$SCRIPT_DIR/bin/atomiciq-headless.sh" "$HOME/.local/bin/atomiciq-headless.sh"
    run chmod 755 "$HOME/.local/bin/atomiciq-headless.sh"
    run mkdir -p "$HOME/Library/LaunchAgents"
    UID_NUM="$(id -u)"
    atomiciq_tmpl="$SCRIPT_DIR/launchagents/optional/com.agentfactory.atomiciq.plist.tmpl"
    atomiciq_plist="$HOME/Library/LaunchAgents/com.agentfactory.atomiciq.plist"
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "[dry-run] render $atomiciq_tmpl -> $atomiciq_plist (plutil -lint + launchctl bootstrap gui/$UID_NUM)"
    else
      sed "s|__HOME__|$HOME|g" "$atomiciq_tmpl" > "$atomiciq_plist"
      plutil -lint "$atomiciq_plist"
      launchctl bootout "gui/$UID_NUM" "$atomiciq_plist" 2>/dev/null || true
      launchctl bootstrap "gui/$UID_NUM" "$atomiciq_plist"
    fi
  fi
fi

echo "==> Setup complete ($ROLE)."
echo "Next steps:"
echo "  1. On the host, copy shell/zshrc.host.example snippet into ~/.zshrc and populate ~/.config/secrets/env (chmod 600)."
echo "  2. If using jev-decide, place your OpenRouter key in ~/.config/openrouter/api_key (chmod 600)."
if [[ "$WITH_ATOMICIQ" -eq 1 ]]; then
  echo "  3. On your laptop, adapt config/ssh/config.template into ~/.ssh/config (uncomment the port 8880 LocalForward for AtomicIQ)."
  echo "  4. Install AtomicIQ locally on the host and save a scoped API key in ~/.config/atomiciq/api_key (chmod 600)."
else
  echo "  3. On your laptop, adapt config/ssh/config.template into ~/.ssh/config."
fi
