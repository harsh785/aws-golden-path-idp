.DEFAULT_GOAL := help

CLUSTER_NAME := aws-golden-path-idp
KUBECONFIG_FILE := .local/kubeconfig

.PHONY: help up test down

help: ## List available targets.
	@awk 'BEGIN { FS = ": ## "; print "Usage: make <target>"; print "" } /^[a-z]+: ## / { printf "  %-8s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

up: ## Start the local kind cluster and write its kubeconfig.
	@command -v kind >/dev/null || { printf '%s\n' 'kind is required for make up.' >&2; exit 1; }
	@mkdir -p "$(dir $(KUBECONFIG_FILE))"
	@set -e; \
		clusters=$$(kind get clusters); \
		if printf '%s\n' "$$clusters" | grep -Fxq -- "$(CLUSTER_NAME)"; then \
			kind export kubeconfig --name "$(CLUSTER_NAME)" --kubeconfig "$(KUBECONFIG_FILE)"; \
		else \
			kind create cluster --name "$(CLUSTER_NAME)" --kubeconfig "$(KUBECONFIG_FILE)" --wait 120s; \
		fi

test: ## Verify the README and Git ignore rules.
	@test -s README.md
	@set -e; \
		for path in .env .env.local .local/kubeconfig infra/.terraform/providers \
			infra/terraform.tfstate infra/terraform.tfstate.backup infra/changes.tfplan \
			infra/changes.tofuplan infra/secrets.tfvars infra/secrets.tfvars.json; do \
			git check-ignore --quiet --no-index -- "$$path" || { \
				printf 'Expected Git to ignore %s\n' "$$path" >&2; exit 1; \
			}; \
		done; \
		for path in .env.example infra/.terraform.lock.hcl; do \
			if git check-ignore --quiet --no-index -- "$$path"; then \
				printf 'Expected Git to allow %s\n' "$$path" >&2; exit 1; \
			fi; \
		done
	@printf '%s\n' 'Scaffold checks passed.'

down: ## Delete the local kind cluster and its workloads.
	@command -v kind >/dev/null || { printf '%s\n' 'kind is required for make down.' >&2; exit 1; }
	kind delete cluster --name "$(CLUSTER_NAME)" --kubeconfig "$(KUBECONFIG_FILE)"
