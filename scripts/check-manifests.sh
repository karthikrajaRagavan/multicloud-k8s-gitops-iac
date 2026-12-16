#!/usr/bin/env sh
# Render every chart exactly as ArgoCD would for each cluster file, then validate the output
# against the Kubernetes and CRD schemas. Used by CI, Jenkins and `make manifests`.
# Needs: helm, yq (mikefarah), kubeconform.
set -eu

cd "$(dirname "$0")/.."
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

crds='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'
validate() {
  kubeconform -strict -summary -schema-location default -schema-location "$crds" "$@"
}

for cluster in gitops/clusters/*.yaml; do
  name="$(yq '.name' "$cluster")"
  env="$(yq '.env' "$cluster")"
  echo "== $name ($env)"

  yq '.aiService' "$cluster" > "$out/$name-ai-service.yaml"
  helm lint helm/ai-service -f "helm/ai-service/values-$env.yaml" -f "$out/$name-ai-service.yaml" --quiet
  helm template ai-service helm/ai-service --namespace ai-service \
    -f "helm/ai-service/values-$env.yaml" -f "$out/$name-ai-service.yaml" > "$out/$name-rendered.yaml"

  yq '.platformConfig' "$cluster" > "$out/$name-platform.yaml"
  helm template platform-config platform -f "$out/$name-platform.yaml" >> "$out/$name-rendered.yaml"

  validate "$out/$name-rendered.yaml"
done

echo "== ArgoCD objects"
validate gitops/bootstrap/*.yaml gitops/apps/*.yaml
