# ADR 0004: GitOps bootstrap (Helm for ArgoCD, app-of-apps for the rest) and lab secrets

- **Status:** Accepted
- **Date:** 2026-12-16

## Context
The k3d `lab` cluster must be rebuildable from Git in minutes, and nothing should be changed by hand
(`kubectl apply`) so that Git is the single source of truth. Something has to install ArgoCD first,
and some values (Grafana admin password) must not be committed to a public repo.

## Decision
1. **ArgoCD is installed by Helm from the Makefile** (`make argocd`, pinned chart version,
   values in `gitops/bootstrap/`). It does not manage itself yet; this avoids the chicken-and-egg problem
   and keeps a broken ArgoCD upgrade recoverable with one Helm command.
2. **Everything else is app-of-apps**: `gitops/root-app.yaml` points ArgoCD at `gitops/apps/`, one
   `Application` per file, each pinning a Helm chart version with values inline (`valuesObject`).
   Automated sync with prune and self-heal: manual drift is reverted.
3. **Secrets stay out of Git.** For now the only one (Grafana admin password) is generated into
   `~/.config/lab/` and turned into a Kubernetes Secret by `make secrets`. When agents need API keys,
   switch to SOPS-encrypted `*.enc.yaml` files decrypted by ArgoCD (KSOPS or the SOPS secrets operator).
4. **Chaos experiments are not synced**: they live in `chaos-experiments/` and are applied on purpose.

## Alternatives considered
| Option | Why not (yet) |
|---|---|
| ArgoCD manages itself (self-managed app) | Nice end state, but a bad values change can lock you out; do it once the platform is stable |
| Flux instead of ArgoCD | Both fine; ArgoCD's UI is more useful for demos and screenshots, and job ads ask for it more often |
| SOPS + KSOPS from day one | Extra moving parts before there is a single secret worth encrypting |
| kubectl apply / helm install per app | No drift detection, no audit trail, no one-click rebuild |

## Consequences
- Rebuild: `make lab-up` creates the cluster, installs ArgoCD, creates secrets and syncs every app.
- Chart upgrades are one-line PRs (`targetRevision`), reviewed by CI before ArgoCD applies them.
- The Grafana password must be backed up with the rest of `~/.config/lab/`.
