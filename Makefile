# make help to list targets
PLAYBOOK = ansible-playbook ansible/site.yml --ask-become-pass

.PHONY: help deps all check base security tailscale docker devtools ai rdp verify idempotency cluster cluster-down lint lint-deps hooks age-key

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

cluster:         ## Create the k3d lab cluster
	k3d cluster create --config cluster/k3d-lab.yaml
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
