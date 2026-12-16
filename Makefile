# make help to list targets
PLAYBOOK = ansible-playbook ansible/site.yml --ask-become-pass
ARGOCD_CHART_VERSION = 10.20.12
LAB_SECRETS = $(HOME)/.config/lab

.PHONY: help deps all check base security tailscale docker devtools ai rdp verify idempotency cluster cluster-down lint lint-deps hooks age-key \
        argocd secrets gitops lab-up lab-status lab-verify passwords chaos-test

help:            ## Show targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-14s %s\n", $$1, $$2}'

deps:            ## Install Ansible collections
	ansible-galaxy collection install -r ansible/requirements.yml

all: deps        ## Apply the whole machine config
	$(PLAYBOOK)

check: deps      ## Dry run: show what would change
	$(PLAYBOOK) --check --diff

base:            ## OS basics only
	$(PLAYBOOK) --tags base
security:        ## ufw + ssh hardening
	$(PLAYBOOK) --tags hardening
tailscale:       ## Tailscale only
	$(PLAYBOOK) --tags tailscale
docker:          ## Docker only
	$(PLAYBOOK) --tags docker
devtools:        ## CLI tools (mise), Claude Code, pipx tools
	$(PLAYBOOK) --tags devtools
ai:              ## Ollama + models
	$(PLAYBOOK) --tags ai
rdp:             ## GNOME Remote Desktop package + firewall
	$(PLAYBOOK) --tags remote_desktop
verify:          ## Print versions of everything (no sudo needed)
	ansible-playbook ansible/verify.yml

cluster:         ## Create the k3d lab cluster (skips if it exists)
	@k3d cluster list lab >/dev/null 2>&1 && echo "Cluster 'lab' already exists." || k3d cluster create --config cluster/k3d-lab.yaml
	kubectl config use-context k3d-lab
	kubectl get nodes
cluster-down:    ## Delete the k3d lab cluster
	k3d cluster delete lab

idempotency:     ## Apply twice; second recap should show changed=0
	$(PLAYBOOK)
	$(PLAYBOOK) | tee /tmp/homelab-second-run.log | tail -n 3
	@grep -q "changed=0" /tmp/homelab-second-run.log && echo "IDEMPOTENT ✔" || echo "NOT idempotent: check the tasks marked 'changed' in /tmp/homelab-second-run.log"

lint-deps:       ## Collections for the pipx ansible-lint (it can't see the apt ones)
	@test -d $$HOME/.ansible/collections/ansible_collections/community/general \
	  && test -d $$HOME/.ansible/collections/ansible_collections/ansible/posix \
	  || ansible-galaxy collection install -r ansible/requirements.yml -p $$HOME/.ansible/collections --force

lint: lint-deps  ## ansible-lint + all pre-commit hooks
	ansible-lint
	pre-commit run --all-files

hooks:           ## Install git pre-commit hooks (once per clone)
	pre-commit install

age-key:         ## Create the SOPS age key (once) and print the public key
	@mkdir -p $$HOME/.config/sops/age
	@test -f $$HOME/.config/sops/age/keys.txt && echo "Key already exists." || age-keygen -o $$HOME/.config/sops/age/keys.txt
	@chmod 600 $$HOME/.config/sops/age/keys.txt
	@echo "Public key (put this in .sops.yaml):"; age-keygen -y $$HOME/.config/sops/age/keys.txt
	@echo "BACK UP $$HOME/.config/sops/age/keys.txt offline (password manager). Never commit it."

# ---------------------------------------------------------------- Phase 6: GitOps platform
argocd:          ## Install/upgrade ArgoCD with Helm (bootstrap only; ArgoCD manages the rest)
	helm repo add argo https://argoproj.github.io/argo-helm --force-update >/dev/null
	helm upgrade --install argocd argo/argo-cd -n argocd --create-namespace \
	  --version $(ARGOCD_CHART_VERSION) -f gitops/bootstrap/argocd-values.yaml --wait --timeout 10m
	kubectl -n argocd get pods

secrets:         ## Create in-cluster secrets from ~/.config/lab (never from Git)
	@mkdir -p $(LAB_SECRETS) && chmod 700 $(LAB_SECRETS)
	@test -s $(LAB_SECRETS)/grafana_admin_password || (openssl rand -base64 24 | tr -d '\n' > $(LAB_SECRETS)/grafana_admin_password && echo "Generated a new Grafana admin password.")
	@chmod 600 $(LAB_SECRETS)/grafana_admin_password
	@kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f - >/dev/null
	@kubectl -n monitoring create secret generic grafana-admin \
	  --from-literal=admin-user=admin \
	  --from-literal=admin-password="$$(cat $(LAB_SECRETS)/grafana_admin_password)" \
	  --dry-run=client -o yaml | kubectl apply -f -

gitops:          ## Apply the root app-of-apps once; ArgoCD syncs gitops/apps/ from GitHub
	kubectl apply -f gitops/root-app.yaml

lab-up: cluster argocd secrets gitops  ## Everything: cluster + ArgoCD + secrets + apps (safe to re-run)
	@echo "Apps are syncing. Watch with: make lab-status   (all Synced/Healthy takes ~5-10 min)"

lab-status:      ## ArgoCD apps and any pod that is not Running
	@kubectl -n argocd get applications -o custom-columns=APP:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status,REVISION:.status.sync.revision
	@echo; echo "Pods not Running/Completed:"; kubectl get pods -A --no-headers | grep -vE "Running|Completed" || echo "  none"

lab-verify:      ## End-to-end checks with PASS/FAIL (apps, ingress, Prometheus, Loki, chaos)
	@bash scripts/lab-verify.sh

passwords:       ## Print the ArgoCD and Grafana admin passwords (local terminal only!)
	@echo "ArgoCD  (admin): $$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"
	@echo "Grafana (admin): $$(cat $(LAB_SECRETS)/grafana_admin_password)"

chaos-test:      ## Kill one podinfo pod with Chaos Mesh and check Kubernetes replaces it
	@bash scripts/lab-verify.sh chaos
