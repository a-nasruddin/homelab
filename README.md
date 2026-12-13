# homelab

My AI + DevOps + cloud lab on a mini PC (Intel i5-8th gen, 16 GB RAM, 256 GB NVMe, Ubuntu 26.04 LTS),
fully defined in code. A fresh OS install becomes a working lab with one command.

## What gets installed
| Role | What it does |
|---|---|
| `base` | Updates, base packages, hostname, timezone, no-sleep, zram swap, unattended upgrades, folders, git identity, healthchecks.io heartbeat |
| `hardening` | SSH keys, sshd keys-only (with a lock-out guard), ufw default-deny + LAN SSH + Tailscale |
| `tailscale` | Tailscale from the official repo |
| `docker` | Docker Engine (official repo), log rotation, docker group, weekly prune |
| `devtools` | mise + kubectl, helm, k9s, k3d, kind, terraform, tflint, trivy, gh, argocd, kustomize, yq, sops, uv, python, node, go; pipx tools; Claude Code |
| `ai` | Ollama (localhost only) + small models |
| `remote_desktop` | GNOME Remote Desktop (RDP) + firewall rule for Tailscale only |
| `verify` | Prints the version of every tool |

## Rebuild from a fresh Ubuntu install
```bash
# 1. on the mini PC, as your normal user
sudo apt update && sudo apt install -y git
git clone https://github.com/<you>/homelab.git ~/repo/homelab
cd ~/repo/homelab
# 2. edit ansible/group_vars/all.yml (lan_cidr, ssh_public_keys, git name/email, healthcheck_url)
# 3. run
./bootstrap.sh
```
Useful commands: `make check` (dry run with diff), `make all`, `make docker` (one role), `make verify`, `make cluster`.

## After the playbook (manual on purpose: logins and passwords)
1. Log out and back in (docker group + PATH).
2. `sudo tailscale up` → disable key expiry for `minipc` in the Tailscale admin console.
3. RDP credentials: Settings → System → Remote Desktop → Remote Login.
4. `claude` → sign in with the personal account. `gh auth login`.
5. API keys go in `~/.config/lab/secrets.env` (chmod 600), never in this repo.

## Secrets
Nothing secret is committed. Kubernetes secrets use SOPS + age; `pre-commit` runs gitleaks on every commit.
