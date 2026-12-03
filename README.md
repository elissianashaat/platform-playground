# platform-playground

A GitOps lab for trying platform tools on Kubernetes, one experiment at a time.
A single Argo CD hub manages a small fleet of local clusters, and every change
reaches `main` through a pull request with automated checks.

## Roadmap

- [x] CI checks for every pull request
- [x] Argo CD hub bootstrapped from this repo
- [x] Observability: metrics and alerting, with alert rules unit-tested in CI
- [ ] Observability: logs (Loki) and a demo app with SLO alerts
- [ ] Kyverno: policy as code, tested in CI
- [ ] Multi-cluster fleet with ApplicationSets

## Layout

| Path | What it is |
| ---- | ---------- |
| `bootstrap/argocd/` | Argo CD install: upstream manifest pinned to a commit, plus the namespace |
| `bootstrap/root-app.yaml` | The root Application (app of apps), applied once at bootstrap |
| `clusters/hub/` | Every Application on the hub, synced by the root app. Includes Argo CD itself |
| `platform/monitoring/` | kube-prometheus-stack values, the Argo CD ServiceMonitor, our alert rules and their tests |
| `scripts/` | Bootstrap and validation scripts |

## Bootstrap the hub

The hub is OrbStack's built-in Kubernetes (`orb config set k8s.enable true`, then restart OrbStack).

```sh
scripts/bootstrap-hub.sh            # KUBE_CONTEXT=orbstack by default
```

The script installs Argo CD with server-side apply, waits for it, and applies the root Application.
From then on Argo CD manages itself from `main`: an upgrade is a PR that bumps the pinned commit in
`bootstrap/argocd/kustomization.yaml`.

It also creates the Grafana admin password as a Secret on the cluster, so it never goes into Git.
The script prints how to open Argo CD and Grafana when it finishes.

## Checks on every pull request

| Check | Catches |
| ----- | ------- |
| yamllint (strict) | Invalid or inconsistent YAML |
| actionlint | Mistakes in GitHub Actions workflows |
| shellcheck | Shell script bugs |
| gitleaks | Secrets committed anywhere in the PR's history |
| zizmor | Security issues in workflows (injection, over-broad permissions, unpinned actions) |
| promtool | Alert rules that don't parse, or that fire at the wrong time (unit tests with fake time series) |
| kubeconform (strict) | Kubernetes manifests (rendered kustomizations included) that don't match the schema for Kubernetes 1.36 or Argo CD's CRDs |
| `ci-ok` | One required check that passes only when every job above passed |

Every third-party action is pinned to a full commit SHA, and each job gets the minimum token permissions.
