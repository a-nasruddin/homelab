# make help to list targets
PLAYBOOK = ansible-playbook ansible/site.yml --ask-become-pass

.PHONY: help deps all check base security tailscale docker devtools ai rdp verify cluster cluster-down lint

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
verify:          ## Print versions of everything
	ansible-playbook ansible/site.yml --tags verify

cluster:         ## Create the k3d lab cluster
	k3d cluster create --config cluster/k3d-lab.yaml
cluster-down:    ## Delete the k3d lab cluster
	k3d cluster delete lab

lint:            ## Lint the playbook
	ansible-lint ansible/
