#!/usr/bin/env bash
# Install Argo CD on the hub cluster and hand control to the root Application.
# Usage: scripts/bootstrap-hub.sh   (KUBE_CONTEXT defaults to orbstack)
set -euo pipefail

context="${KUBE_CONTEXT:-orbstack}"
cd "$(git rev-parse --show-toplevel)"

kc() { kubectl --context "$context" "$@"; }

echo "==> Installing Argo CD on context '$context'"
# Server-side apply: the ApplicationSet CRD is too large for the client-side annotation.
kc kustomize bootstrap/argocd | kc apply --server-side --force-conflicts -f -

echo "==> Waiting for Argo CD to become available (first run pulls ~1 GB of images)"
kc -n argocd wait --for=condition=Available deployment --all --timeout=600s
kc -n argocd rollout status statefulset/argocd-application-controller --timeout=600s

echo "==> Applying the root Application"
kc apply -f bootstrap/root-app.yaml

echo
echo "Done. Open the UI with:"
echo "  kubectl --context $context -n argocd port-forward svc/argocd-server 8080:443"
echo "Initial admin password:"
echo "  argocd admin initial-password -n argocd --kube-context $context"
