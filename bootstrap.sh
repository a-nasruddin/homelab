#!/usr/bin/env bash
# Bootstrap a fresh Ubuntu 26.04 install into the homelab.
# Usage (on the mini PC, as your normal user — NOT root):
#   curl -fsSL https://raw.githubusercontent.com/a-nasruddin/homelab/main/bootstrap.sh | bash
#   or, if the repo is already cloned:  ./bootstrap.sh
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/a-nasruddin/homelab.git}"
REPO_DIR="${REPO_DIR:-$HOME/repo/homelab}"

if [[ $EUID -eq 0 ]]; then
  echo "Run as your normal user (the playbook uses sudo when needed)." >&2
  exit 1
fi

echo "==> Installing Ansible + Git"
sudo apt-get update -qq
sudo apt-get install -y -qq git ansible python3-apt python3-debian

if [[ ! -d "$REPO_DIR/.git" ]]; then
  echo "==> Cloning $REPO_URL"
  mkdir -p "$(dirname "$REPO_DIR")"
  git clone "$REPO_URL" "$REPO_DIR"
fi
cd "$REPO_DIR"

echo "==> Installing Ansible collections"
ansible-galaxy collection install -r ansible/requirements.yml

echo "==> Running playbook (you will be asked for your sudo password)"
ansible-playbook ansible/site.yml --ask-become-pass "$@"

echo
echo "==> Done. Manual steps left: see 'After the playbook' in README.md"
echo "    (tailscale up, RDP credentials, claude login, gh auth login)."
echo "    Log out and back in once so the docker group and PATH changes apply."
