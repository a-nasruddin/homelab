# gitops/

Everything in the k3d `lab` cluster comes from this folder. **No manual `kubectl apply`**: change a file,
commit, push, and ArgoCD applies it within ~3 minutes (or click *Refresh* in the ArgoCD UI).

```
gitops/
├── bootstrap/argocd-values.yaml   # ArgoCD itself, installed by Helm (`make argocd`)
├── root-app.yaml                  # app-of-apps, applied once (`make gitops`)
└── apps/                          # one ArgoCD Application per file
    ├── monitoring.yaml            # kube-prometheus-stack 96.3.0 (Prometheus, Alertmanager, Grafana)
    ├── logging-loki.yaml          # Loki 7.7.0, single binary, filesystem, 3-day retention
    ├── logging-alloy.yaml         # Alloy 1.17.0, ships pod logs to Loki
    ├── cert-manager.yaml          # cert-manager v1.22.0, certs for the Chaos Mesh webhooks (ADR 0005)
    ├── chaos-mesh.yaml            # Chaos Mesh 2.8.10
    └── demo-podinfo.yaml          # podinfo 7.0.0, the service we break
```

Upgrading a chart = change `targetRevision` in one file, open a PR, CI passes, merge, ArgoCD syncs.

Secrets: the Grafana admin password is created by `make secrets` from `~/.config/lab/` and never stored here.
Later secrets go in `*.enc.yaml` files encrypted with SOPS (see `.sops.yaml`, ADR 0004).

Chaos experiments are NOT here (they'd re-run on every sync): see `chaos-experiments/`.
