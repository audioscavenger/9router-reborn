#!/usr/bin/env bash
# Copyright (c) 2021-2026 community-scripts ORG
# Author: audioscavenger (fork of MickLesk/CanbiZ 9router)
# License: MIT | https://github.com/community-scripts/ProxmoxVE/raw/main/LICENSE
# Source: https://github.com/audioscavenger/9router-reborn  (fork of decolua/9router)
#
# Forked from community-scripts/ProxmoxVE ct/9router.sh + install/9router-install.sh.
# Pulls prebuilt binaries/packages from audioscavenger/9router-reborn instead of decolua/9router.
#
# Requirements (choose ONE):
#   A) npm package: publish the CLI to npm under a name you own (e.g. `audioscavenger-9router`),
#      because the plain `9router` name belongs to upstream decolua. Set NPM_PACKAGE below.
#   B) GitHub Release tarball: add a release workflow to this repo that builds the CLI
#      tarball (`npm run cli:pack`) and uploads it as a Release asset named
#      `9router-<version>.tgz`. Set RELEASE_URL below.
#
# Runs inside a Proxmox LXC container (debian 13 by default) or standalone on any systemd host.

set -euo pipefail

APP="9Router"
APP_DIR="/usr/lib/node_modules/${APP}"
DATA_DIR="/opt/${APP,,}_data"
SERVICE="/etc/systemd/system/${APP,,}.service"
PORT="${PORT:-20128}"

# --- source: this fork's GitHub Releases (prebuilt by GitHub, never local) -----
# GitHub repo to pull releases from (NOT upstream decolua/9router)
FORK_REPO="${FORK_REPO:-audioscavenger/9router-reborn}"
# Optional: pin a release tag. Empty = resolve latest release via GitHub API.
RELEASE_TAG="${RELEASE_TAG:-}"
# Optional: npm package name you publish under (plain `9router` is upstream's name).
# Only used when RELEASE_URL is explicitly set to an npm-style install.
NPM_PACKAGE="${NPM_PACKAGE:-audioscavenger-9router}"
# ------------------------------------------------------------------------------

msg_info() { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
msg_ok()   { printf '\033[1;32m[OK]\033[0m  %s\n' "$*"; }
msg_error(){ printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; }

have_cmd() { command -v "$1" >/dev/null 2>&1; }

stop_service() { systemctl stop "${APP,,}" 2>/dev/null || true; }
start_service() {
  systemctl enable -q --now "${APP,,}" 2>/dev/null || true
}

random_password() { openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 24; }

write_env() {
  mkdir -p "$DATA_DIR"
  cat > "$DATA_DIR/.env" <<EOF
DATA_DIR=$DATA_DIR
PORT=$PORT
HOSTNAME=0.0.0.0
NODE_ENV=production
NEXT_TELEMETRY_DISABLED=1
BASE_URL=http://localhost:$PORT
INITIAL_PASSWORD=$(random_password)
JWT_SECRET=$(openssl rand -hex 32)
API_KEY_SECRET=$(openssl rand -hex 32)
MACHINE_ID_SALT=$(openssl rand -hex 16)
EOF
  chmod 600 "$DATA_DIR/.env"
}

write_service() {
  cat > "$SERVICE" <<EOF
[Unit]
Description=9Router
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=$APP_DIR/app
EnvironmentFile=$DATA_DIR/.env
ExecStart=/usr/bin/node $APP_DIR/app/custom-server.js
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
}

install_from_npm() {
  if ! have_cmd npm; then
    msg_error "npm is required for npm install. Install Node.js >=20 first."
    exit 1
  fi
  msg_info "Stopping $APP"
  stop_service
  msg_info "Installing $APP from npm ($NPM_PACKAGE@latest)"
  npm install -g --ignore-scripts "$NPM_PACKAGE@latest"
  msg_ok "Installed $APP from npm"
}

install_from_release() {
  if ! have_cmd curl && ! have_cmd wget; then
    msg_error "curl or wget required for GitHub Release download."
    exit 1
  fi
  if ! have_cmd jq; then
    msg_error "jq required to resolve latest release. Install jq."
    exit 1
  fi

  msg_info "Stopping $APP"
  stop_service

  # Resolve release tag: explicit RELEASE_TAG or latest from this fork's GitHub API.
  local tag="$RELEASE_TAG"
  if [[ -z "$tag" ]]; then
    tag=$(curl -fsSL "https://api.github.com/repos/${FORK_REPO}/releases/latest" | jq -r .tag_name)
    if [[ -z "$tag" || "$tag" == "null" ]]; then
      msg_error "No release found at ${FORK_REPO}. Set RELEASE_TAG or publish a v* tag."
      exit 1
    fi
  fi
  local version="${tag#v}"
  local url="https://github.com/${FORK_REPO}/releases/download/${tag}/9router-${version}.tgz"

  local tmp
  tmp=$(mktemp -d)
  msg_info "Downloading 9Router ${version} from ${FORK_REPO}"
  if have_cmd curl; then curl -fsSL "$url" -o "$tmp/9router.tgz"; else wget -qO "$tmp/9router.tgz" "$url"; fi

  msg_info "Installing $APP from release tarball"
  mkdir -p "$APP_DIR"
  tar -xzf "$tmp/9router.tgz" -C "$tmp"
  # npm pack output is `package/` at root of tarball
  rm -rf "$APP_DIR"
  mv "$tmp/package" "$APP_DIR"
  rm -rf "$tmp"
  msg_ok "Installed $APP ${version} from ${FORK_REPO}"
}

main() {
  if [[ -d "$APP_DIR" ]]; then
    msg_error "$APP already installed at $APP_DIR. Remove it first or use an update flow."
    exit 1
  fi

  # Default: pull prebuilt release tarball from this fork's GitHub Releases.
  # Set INSTALL_SOURCE=npm to install from your own published npm package instead.
  if [[ "${INSTALL_SOURCE:-release}" == "npm" ]]; then
    install_from_npm
  else
    install_from_release
  fi

  write_env
  write_service
  start_service

  msg_ok "Installed $APP successfully!"
  echo
  echo "  Dashboard : http://$(hostname -I 2>/dev/null | awk '{print $1}'):$PORT/dashboard"
  echo "  Password  : INITIAL_PASSWORD in $DATA_DIR/.env"
  echo "  Logs      : journalctl -u ${APP,,} -f"
}

main "$@"
