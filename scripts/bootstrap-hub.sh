#!/usr/bin/env bash
# Install Argo CD on the hub cluster from bootstrap/argocd, then hand control to the
# root Application (bootstrap/root-app.yaml), which syncs everything in clusters/hub/.
# Usage: scripts/bootstrap-hub.sh   (KUBE_CONTEXT defaults to orbstack)
# Safe to re-run: applying the same manifest again changes nothing.
set -euo pipefail

context="${KUBE_CONTEXT:-orbstack}"
cd "$(git rev-parse --show-toplevel)"

# Every kubectl call goes to the chosen cluster, never to whatever context is current.
kc() { kubectl --context "$context" "$@"; }

echo "==> Installing Argo CD on context '$context'"
# --server-side: the ApplicationSet CRD is too big for a normal (client-side) apply,
#   which stores a full copy of every object in an annotation limited to 256 KB.
# --force-conflicts: on a re-run, take back fields that another tool last set.
kc kustomize bootstrap/argocd | kc apply --server-side --force-conflicts -f -

echo "==> Waiting for Argo CD to start (the first run pulls ~1 GB of images)"
kc -n argocd wait --for=condition=Available deployment --all --timeout=600s
kc -n argocd rollout status statefulset/argocd-application-controller --timeout=600s

echo "==> Applying the root Application (app of apps)"
kc apply -f bootstrap/root-app.yaml

echo
echo "Done. Open the UI with:"
echo "  kubectl --context $context -n argocd port-forward svc/argocd-server 8080:443"
echo "Then log in as admin with the password from:"
echo "  kubectl --context $context -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
