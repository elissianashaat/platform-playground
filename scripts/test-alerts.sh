#!/usr/bin/env bash
# Check and unit-test the Prometheus alert rules with promtool.
# PrometheusRule manifests are unwrapped to plain rule files (their .spec) first,
# because promtool reads Prometheus's own format, not the Kubernetes resource.
# Needs promtool and yq (mikefarah) on PATH.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir "$work/rules"
for rule in platform/monitoring/rules/*.yaml; do
  yq '.spec' "$rule" > "$work/rules/$(basename "$rule")"
done

echo "==> promtool check rules"
promtool check rules --lint=all --lint-fatal "$work"/rules/*.yaml

echo "==> promtool test rules"
# Test files name their rule files by basename, so run them next to the unwrapped rules.
cp platform/monitoring/tests/*.test.yaml "$work/rules/"
cd "$work/rules"
promtool test rules ./*.test.yaml
