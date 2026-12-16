# Every check runs in a pinned container, so the only local requirement is Docker.
# The same commands run in GitHub Actions (.github/workflows/ci.yml) and Jenkins (Jenkinsfile).

TF_IMAGE     := hashicorp/terraform:1.17.3
TFLINT_IMAGE := ghcr.io/terraform-linters/tflint:v0.66.0
K8S_IMAGE    := alpine/k8s:1.37.4
TRIVY_IMAGE  := aquasec/trivy:0.77.0
PY_IMAGE     := python:3.13-slim

STACKS := gcp aws azure
RUN    := docker run --rm -v "$(CURDIR)":/repo -w /repo

.PHONY: help fmt fmt-check validate tf-test lint manifests scan test build ci

help:
	@echo "make fmt        format Terraform"
	@echo "make ci         everything CI runs: fmt-check validate tf-test lint manifests scan test build"

fmt:
	$(RUN) $(TF_IMAGE) fmt -recursive terraform

fmt-check:
	$(RUN) $(TF_IMAGE) fmt -check -recursive terraform

validate:
	@for s in $(STACKS); do \
	  echo "== terraform validate: $$s"; \
	  $(RUN) -w /repo/terraform/live/$$s $(TF_IMAGE) init -backend=false -input=false >/dev/null && \
	  $(RUN) -w /repo/terraform/live/$$s $(TF_IMAGE) validate || exit 1; \
	done

tf-test:
	@for s in $(STACKS); do \
	  echo "== terraform test: $$s"; \
	  $(RUN) -w /repo/terraform/modules/$$s-platform $(TF_IMAGE) init -backend=false -input=false >/dev/null && \
	  $(RUN) -w /repo/terraform/modules/$$s-platform $(TF_IMAGE) test || exit 1; \
	done

lint:
	@for s in $(STACKS); do \
	  echo "== tflint: $$s"; \
	  $(RUN) -w /repo/terraform/live/$$s --entrypoint sh $(TFLINT_IMAGE) -c \
	    "tflint --init --config /repo/.tflint.hcl >/dev/null && tflint --config /repo/.tflint.hcl --format compact" || exit 1; \
	done

manifests:
	$(RUN) --entrypoint sh $(K8S_IMAGE) scripts/check-manifests.sh

scan:
	$(RUN) $(TRIVY_IMAGE) config --severity HIGH,CRITICAL --exit-code 1 --ignorefile .trivyignore .

test:
	$(RUN) -w /repo/app $(PY_IMAGE) python -m unittest -v

build:
	docker build -t ai-service:local app

ci: fmt-check validate tf-test lint manifests scan test build
