# Runbook: <symptom, e.g. "Pod stuck in CrashLoopBackOff">

**Alert / signal:** <which alert fires, or what the user sees>
**Severity:** <SEV1-4>   **Owner:** Akhmad   **Last tested:** <YYYY-MM-DD>

## 1. Confirm (2 min)
```bash
kubectl get pods -A | grep -v Running
```

## 2. Diagnose
| Check | Command | What "bad" looks like |
|---|---|---|
| Events | `kubectl describe pod <pod> -n <ns>` | `Back-off restarting failed container` |
| Logs | `kubectl logs <pod> -n <ns> --previous` | stack trace / config error |
| Recent change | `argocd app history <app>` | deploy in the last hour |

## 3. Mitigate
- Fastest safe action (e.g. roll back in Git: `git revert <sha>` → ArgoCD syncs).

## 4. Fix properly
- Root-cause fix via a PR to `gitops/`.

## 5. Verify
- Alert resolved, SLO dashboard back to normal.

## Links
- Related incidents: `docs/incidents/...`
