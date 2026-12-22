#!/usr/bin/env bash
# Installs everything AgentPMOWorkflow needs and runs no check. The dev
# container, Claude Code cloud (CLOUD-SETUP.md and .claude/settings.json),
# Google Antigravity Remote Agents (.agents/environment.json), and Codex Cloud
# all run it, so it is safe to run again.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
export DEBIAN_FRONTEND=noninteractive

NODE_VERSION=22.24.0
export PATH="/opt/dotnet:$PATH"

as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }

persist_env() {
  local name="$1" value="$2" profile="/etc/profile.d/agentpmo-env.sh" line hook rc
  export "$name=$value"
  [ -z "${CLAUDE_ENV_FILE:-}" ] || printf 'export %s=%q\n' "$name" "$value" >> "$CLAUDE_ENV_FILE"
  [ -f "$profile" ] || printf '#!/usr/bin/env bash\n' | as_root tee "$profile" >/dev/null
  as_root chmod 0644 "$profile"
  line="$(printf 'export %s=%q' "$name" "$value")"
  grep -Fqx "$line" "$profile" || printf '%s\n' "$line" | as_root tee -a "$profile" >/dev/null
  hook="[ -f $profile ] && . $profile"
  for rc in "$HOME/.bashrc" "$HOME/.profile"; do
    if [ ! -f "$rc" ] || ! grep -Fqx "$hook" "$rc"; then
      { printf '%s\n' "$hook"; if [ -f "$rc" ]; then cat "$rc"; fi; } > "$rc.tmp" && mv "$rc.tmp" "$rc"
    fi
  done
  if ! grep -Fqx "$name=$value" /etc/environment 2>/dev/null; then
    as_root sed -i "/^${name}=/d" /etc/environment 2>/dev/null || true
    printf '%s=%s\n' "$name" "$value" | as_root tee -a /etc/environment >/dev/null
  fi
}

install_node() {
  local arch=x64 tmp
  if command -v node >/dev/null; then
    case "$(node --version)" in v20.* | v22.* | v24.*) return ;; esac
  fi
  [ "$(uname -m)" = x86_64 ] || arch=arm64
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${arch}.tar.xz" -o "$tmp/node.tar.xz"
  as_root tar -xJf "$tmp/node.tar.xz" -C /usr/local --strip-components=1 --no-same-owner
  rm -rf "$tmp"
}

install_dotnet() {
  if dotnet --list-sdks 2>/dev/null | grep -q '^8\.0\.'; then return; fi
  local tmp
  tmp="$(mktemp -d)"
  curl -fsSL --retry 3 https://builds.dotnet.microsoft.com/dotnet/scripts/v1/dotnet-install.sh -o "$tmp/dotnet-install.sh"
  as_root bash "$tmp/dotnet-install.sh" --channel 8.0 --install-dir /opt/dotnet --no-path >/dev/null
  rm -rf "$tmp"
  persist_env DOTNET_ROOT /opt/dotnet
}

install_dashboard_deps() {
  local stamp="dashboard/node_modules/.setup-lock.sha256" current
  current="$(sha256sum dashboard/package-lock.json | awk '{print $1}')"
  if [ ! -f "$stamp" ] || [ "$(cat "$stamp")" != "$current" ]; then
    (cd dashboard && npm ci)
    printf '%s\n' "$current" > "$stamp"
  fi
}

install_playwright() {
  local cache_dir="${PLAYWRIGHT_BROWSERS_PATH:-$HOME/.cache/ms-playwright}"
  if [ -d "$cache_dir" ] && find "$cache_dir" -maxdepth 2 -name 'chromium-*' | grep -q .; then
    return
  fi
  (cd dashboard && npx playwright install chromium --with-deps)
}

if [ "$(uname -s)" = Linux ]; then
  if ! command -v make >/dev/null || ! command -v curl >/dev/null || ! command -v xz >/dev/null; then
    as_root apt-get update
    as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
      -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold \
      ca-certificates curl git libicu-dev make xz-utils
  fi
  install_node & pid_node=$!
  install_dotnet & pid_dotnet=$!
  failed=0
  wait "$pid_node" || failed=1
  wait "$pid_dotnet" || failed=1
  [ "$failed" = 0 ] || exit 1
fi

install_dashboard_deps
if [ "$(uname -s)" = Linux ]; then
  install_playwright
fi

for tool in dotnet node npm npx; do
  command -v "$tool" >/dev/null || continue
  target="$(command -v "$tool")"
  [ "$target" = "/usr/local/bin/$tool" ] && continue
  as_root ln -sf "$target" "/usr/local/bin/$tool"
done
