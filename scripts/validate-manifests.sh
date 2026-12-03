#!/usr/bin/env bash
# Validate every Kubernetes manifest in the repo against its schema with kubeconform.
# Kustomizations are rendered first; plain manifests are checked as they are.
# Needs kubeconform, and kustomize or kubectl, on PATH.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

# Kubernetes version of the hub cluster (OrbStack)
KUBERNETES_VERSION=1.36.0
# Both schema sources are pinned to a commit, so CI results only change when we bump them.
K8S_SCHEMAS_SHA=e62c03bd5a52fd34ff6ac28d083e2a300e0ae7c1   # yannh/kubernetes-json-schema
CRD_SCHEMAS_SHA=b50f3fbc45169a14b6d2d3f767b32fd96ef4a3fa   # datreeio/CRDs-catalog (Argo CD CRDs and more)

manifest_dirs=(bootstrap clusters platform)

if command -v kustomize >/dev/null; then
  render() { kustomize build "$1"; }
else
  render() { kubectl kustomize "$1"; }
fi

cache="${TMPDIR:-/tmp}/kubeconform-cache"
mkdir -p "$cache"

kubeconform_args=(
  -strict
  -summary
  -kubernetes-version "$KUBERNETES_VERSION"
  -cache "$cache"
  # Neither schema source publishes a schema for CRDs themselves. The only CRDs here are Argo CD's,
  # unmodified from upstream; the resources that use them (Applications etc.) are still validated.
  -skip CustomResourceDefinition
  -schema-location "https://raw.githubusercontent.com/yannh/kubernetes-json-schema/${K8S_SCHEMAS_SHA}/{{.NormalizedKubernetesVersion}}-standalone{{.StrictSuffix}}/{{.ResourceKind}}{{.KindSuffix}}.json"
  -schema-location "https://raw.githubusercontent.com/datreeio/CRDs-catalog/${CRD_SCHEMAS_SHA}/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json"
)

status=0
yaml_files="$(git ls-files "${manifest_dirs[@]}" | grep -E '\.ya?ml$' || true)"

# 1. Every kustomization, rendered
kustomize_dirs="$(printf '%s\n' "$yaml_files" | grep -E '(^|/)kustomization\.yaml$' | xargs -n1 dirname || true)"
for dir in $kustomize_dirs; do
  echo "==> kustomize build $dir"
  render "$dir" | kubeconform "${kubeconform_args[@]}" - || status=1
done

# 2. Every other YAML file outside a kustomization (files inside one may be partial patches)
plain=""
for f in $yaml_files; do
  for dir in $kustomize_dirs; do
    case "$f" in "$dir"/*) continue 2 ;; esac
  done
  plain="$plain $f"
done

if [ -n "$plain" ]; then
  echo "==> plain manifests:$plain"
  # shellcheck disable=SC2086 # word splitting is intended; repo paths have no spaces
  kubeconform "${kubeconform_args[@]}" $plain || status=1
fi

exit "$status"
