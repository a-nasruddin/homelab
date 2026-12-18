# homelab

[![ci](https://github.com/a-nasruddin/homelab/actions/workflows/ci.yml/badge.svg)](https://github.com/a-nasruddin/homelab/actions/workflows/ci.yml)

My AI + DevOps + cloud lab on a mini PC, **fully defined in code**. A fresh Ubuntu install becomes a
working lab with one command, and every change goes through Git.

**Hardware:** Intel Core i5 8th gen · 16 GB RAM · 256 GB NVMe · Ubuntu Desktop 26.04 LTS · runs 24/7

## Architecture

```mermaid
flowchart LR
    laptop["Windows laptop<br/>SSH · VS Code · RDP"] -- Tailscale --> host
    phone["Phone<br/>Tailscale + RDP"] -- Tailscale --> host
    subgraph host["minipc (Ubuntu 26.04)"]
        direction TB
        base["ufw · sshd keys-only · GNOME RDP<br/>Docker · Ollama · Claude Code"]
        subgraph k3d["k3d cluster: lab"]
            argocd["ArgoCD"] --> mon["Prometheus · Grafana · Loki"]
            argocd --> chaos["Chaos Mesh"]
            argocd --> agents["AI agents · MCP servers"]
        end
    end
    github[("GitHub<br/>this repo")] -- GitOps sync --> argocd
    github -- "ansible (bootstrap.sh)" --> base
    host -- "Terraform (WIF, no keys)" --> gcp["GCP<br/>Cloud Run · short-lived GKE"]
```

## What's in here

| Path | What |
|---|---|
| `ansible/` | Host configuration: one role per concern, feature switches in `group_vars/all.yml` |
| `cluster/` | k3d cluster definition |
| `gitops/` | Everything ArgoCD syncs into the cluster |
| `chaos-experiments/` | Chaos Mesh experiments, applied on purpose (never synced) |
| `scripts/` | `lab-verify.sh`: end-to-end PASS/FAIL checks |
| `docs/adr/` | Architecture decisions and why |
| `docs/runbooks/` | How to diagnose and fix each failure scenario |
| `docs/incidents/` | Postmortems from weekly break-fix labs |
| `.github/workflows/` | CI: gitleaks, yamllint, syntax check, ansible-lint (production profile) |

### Ansible roles
| Role | What it does |
|---|---|
| `base` | Updates, base packages, hostname, timezone, no-sleep, zram swap, unattended upgrades, git identity, healthchecks.io heartbeat |
| `hardening` | SSH keys, sshd keys-only (with a lock-out guard), ufw default-deny + LAN SSH + Tailscale |
| `tailscale` | Tailscale from the official repo |
| `docker` | Docker Engine (official repo), log rotation, docker group, weekly prune |
| `devtools` | mise + kubectl, helm, k9s, k3d, kind, terraform, tflint, trivy, gh, argocd, kustomize, yq, sops, uv, python, node, go; pipx tools; Claude Code |
| `ai` | Ollama (localhost only) + small models |
| `remote_desktop` | GNOME Remote Desktop (RDP) + firewall rule for Tailscale only |
| `verify` | Prints the version of every tool |

## Rebuild from a fresh Ubuntu install

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/a-nasruddin/homelab.git ~/repo/homelab
cd ~/repo/homelab
# edit ansible/group_vars/all.yml (lan_cidr, ssh_public_keys, git name/email, healthcheck_url)
./bootstrap.sh
```

Then the steps that are manual on purpose (logins and passwords): log out/in once, `sudo tailscale up`,
RDP credentials in Settings → Remote Desktop → Remote Login, `claude` and `gh auth login`.

## Everyday commands

| Command | Does |
|---|---|
| `make check` | Dry run with diff: what would change |
| `make all` | Apply the whole machine config (idempotent) |
| `make <role>` | Apply one role: `base`, `security`, `tailscale`, `docker`, `devtools`, `ai`, `rdp` |
| `make verify` | Print tool versions |
| `make idempotency` | Apply twice and show the second run's recap (should be `changed=0`) |
| `make lint` | ansible-lint + all pre-commit hooks |
| `make hooks` | Install the git pre-commit hooks (once per clone) |
| `make cluster` / `make cluster-down` | Create / delete the k3d cluster |
| `make lab-up` | Cluster + ArgoCD + secrets + all apps (safe to re-run) |
| `make lab-status` / `make lab-verify` | App sync/health, then end-to-end PASS/FAIL checks |
| `make chaos-test` | Kill a podinfo pod with Chaos Mesh and check it's replaced |

## The platform (k3d + GitOps)

Everything in the cluster is declared in [`gitops/`](gitops/) and synced by ArgoCD (app-of-apps, [ADR 0004](docs/adr/0004-gitops-bootstrap-and-secrets.md)).

| App | Chart | What it does | URL (via SSH tunnel to port 8080) |
|---|---|---|---|
| ArgoCD | argo-cd 10.20.12 | GitOps controller | http://argocd.localhost:8080 |
| monitoring | kube-prometheus-stack 96.3.0 | Prometheus (3d retention), Alertmanager, Grafana | http://grafana.localhost:8080 |
| loki + alloy | loki 7.7.0, alloy 1.17.0 | Logs from every pod, queryable in Grafana | (in Grafana → Explore → Loki) |
| chaos-mesh | chaos-mesh 2.8.10 | Failure injection for break-fix labs | port-forward 2333 |
| cert-manager | cert-manager v1.22.0 | Issues the Chaos Mesh webhook certificates ([ADR 0005](docs/adr/0005-cert-manager-for-webhook-certs.md)) | (none) |
| podinfo | podinfo 7.0.0 | Demo service with metrics and "break me" endpoints | http://podinfo.localhost:8080 |

**Verified 2026-12-19** on the mini PC:
- `make lab-verify`: `== Summary: 14 passed, 0 failed`
- GitOps change (podinfo 2 → 3 replicas, push + refresh → 3/3 ready): 46 s
- Self-heal (`kubectl scale --replicas=1` → ArgoCD back to 2/2): ≤ 10 s (polled every 10 s)
- Rebuild drill (`make cluster-down` → `make lab-up` → all apps healthy → `make lab-verify` passes): 360 s

## Proof it's idempotent

Second run of `make all` on the real machine (2026-12-15):

```text
PLAY RECAP *********************************************************************
localhost                  : ok=45   changed=0    unreachable=0    failed=0    skipped=4    rescued=0    ignored=0
```

## Security model

- **No open ports on the router.** Remote access only over Tailscale ([ADR 0002](docs/adr/0002-tailscale-not-port-forwarding.md)).
- **SSH:** keys only, no root login. Password login is only disabled once a key is present (lock-out guard).
- **Firewall:** default deny inbound; SSH from home LAN; everything else only on `tailscale0`.
- **Services** (Ollama, Grafana, ArgoCD) bind to localhost or the tailnet; Docker ports publish on `127.0.0.1` only.
- **Secrets never in Git in plain text.** Kubernetes secrets use SOPS + age (`*.enc.yaml`); gitleaks and
  `detect-private-key` run on every commit and in CI.

## Decisions

- [0001: Ansible for host configuration](docs/adr/0001-ansible-for-host-config.md)
- [0002: Tailscale instead of port forwarding](docs/adr/0002-tailscale-not-port-forwarding.md)
- [0003: GNOME RDP instead of RustDesk](docs/adr/0003-gnome-rdp-over-rustdesk.md)
- [0004: GitOps bootstrap and lab secrets](docs/adr/0004-gitops-bootstrap-and-secrets.md)
- [0005: cert-manager issues the Chaos Mesh certificates](docs/adr/0005-cert-manager-for-webhook-certs.md)
