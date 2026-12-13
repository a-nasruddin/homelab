# gitops/

Everything in this folder is synced to the k3d `lab` cluster by ArgoCD (Phase 6).
Rule: **no manual `kubectl apply`**. Change a file here, commit, push, and ArgoCD applies it.

Planned layout:
```
gitops/
├── root-app.yaml        # app-of-apps: points ArgoCD at the folders below
├── monitoring/          # kube-prometheus-stack
├── logging/             # Loki + Alloy
├── otel/                # OpenTelemetry Collector + Tempo
├── chaos-mesh/          # failure injection
└── demo-apps/           # services to break on Sundays
```
Secrets go in files named `*.enc.yaml`, encrypted with SOPS (see `.sops.yaml`).
