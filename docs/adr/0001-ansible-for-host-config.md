# ADR 0001: Ansible for host configuration

## Context
The mini PC will be reinstalled several times (experiments, rebuild drills). Installing ~30 tools by hand
is slow, error-prone and leaves no record.

## Decision
All host configuration lives in `ansible/` and is applied locally (`ansible_connection=local`).
One role per concern (base, hardening, tailscale, docker, devtools, ai, remote_desktop), tags per role,
feature switches in `group_vars/all.yml`. Secrets and interactive logins stay manual.

## Consequences
- A fresh OS becomes a working lab with one command (`bootstrap.sh`).
- Every change is reviewed in Git; `make check` shows the diff before applying.
- Using "latest" tool versions trades reproducibility for freshness; pin versions in `mise_tools` before demos.
