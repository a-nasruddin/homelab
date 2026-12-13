# Rules for Claude Code on minipc
- This is a 16 GB single-node lab. Prefer lightweight options; state the RAM impact of anything new.
- The machine is defined by ansible/. If you change the host (packages, config, services),
  change the Ansible role too, then run `make check` before `make all`. Never install by hand.
- The cluster is defined by gitops/ (ArgoCD). No manual `kubectl apply` except for debugging.
- Never run destructive commands (rm -rf, kubectl delete ns, terraform destroy, docker system prune)
  without asking first.
- Never print, commit or log secrets. Secrets live in ~/.config/lab/ and SOPS files only.
- Write docs in clear, concise English. Add an ADR in docs/adr/ for any architectural choice.
