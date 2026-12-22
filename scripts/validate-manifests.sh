#!/usr/bin/env bash
# Check every Kubernetes manifest in bootstrap/ and clusters/ against its schema, so a
# typo like "selfHeel" fails the pull request instead of failing on the cluster.
# Needs kubeconform, and kustomize or kubectl, on PATH. CI installs both.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

# Same Kubernetes version as the hub cluster (OrbStack).
KUBERNETES_VERSION=1.36.0
# Where schemas come from, each pinned to a commit so results only change when we bump them.
K8S_SCHEMAS=https://raw.githubusercontent.com/yannh/kubernetes-json-schema/e62c03bd5a52fd34ff6ac28d083e2a300e0ae7c1
CRD_SCHEMAS=https://raw.githubusercontent.com/datreeio/CRDs-catalog/b50f3fbc45169a14b6d2d3f767b32fd96ef4a3fa

kubeconform_args=(
  -strict                                # unknown fields are errors, not ignored
  -summary                               # print a count at the end
  -kubernetes-version "$KUBERNETES_VERSION"
  -skip CustomResourceDefinition         # no schema for the CRD kind itself; resources that use CRDs are still checked
  -schema-location "$K8S_SCHEMAS/{{.NormalizedKubernetesVersion}}-standalone{{.StrictSuffix}}/{{.ResourceKind}}{{.KindSuffix}}.json"
  -schema-location "$CRD_SCHEMAS/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json"
)

if command -v kustomize >/dev/null; then
  render() { kustomize build "$1"; }
else
  render() { kubectl kustomize "$1"; }
fi

status=0

# 1. Folders with a kustomization.yaml: render them, then check what comes out.
kustomize_dirs=""
while read -r file; do
  dir="$(dirname "$file")"
  kustomize_dirs="$kustomize_dirs $dir"
  echo "==> $dir (rendered with kustomize)"
  render "$dir" | kubeconform "${kubeconform_args[@]}" - || status=1
done < <(git ls-files 'bootstrap/**kustomization.yaml' 'clusters/**kustomization.yaml')

# 2. Every other YAML file, checked as it is. Files inside a kustomize folder are skipped:
#    step 1 already checked them, and some may be partial patches that aren't valid alone.
while read -r file; do
  for dir in $kustomize_dirs; do
    case "$file" in "$dir"/*) continue 2 ;; esac
  done
  echo "==> $file"
  kubeconform "${kubeconform_args[@]}" "$file" || status=1
done < <(git ls-files 'bootstrap/*.yaml' 'clusters/*.yaml')

exit "$status"
