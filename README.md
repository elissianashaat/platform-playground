# platform-playground

A GitOps lab for trying platform tools on Kubernetes, one experiment at a time.
A single Argo CD hub manages a small fleet of local clusters, and every change
reaches `main` through a pull request with automated checks.

## Roadmap

- [x] CI checks for every pull request
- [x] Argo CD hub bootstrapped from this repo
- [ ] Profiling: continuous profiling of the demo app with Pyroscope
- [ ] eBPF: metrics and traces without code changes, with Beyla
- [ ] Kyverno: policy as code, tested in CI
- [ ] Multi-cluster fleet with ApplicationSets

## Layout

| Path | What it is |
| ---- | ---------- |
| `bootstrap/argocd/` | Argo CD install: the upstream manifest pinned to a commit, plus its namespace |
| `bootstrap/root-app.yaml` | The root Application (app of apps). The only thing applied by hand |
| `clusters/hub/` | One file per Application on the hub. The root app syncs this folder |
| `scripts/` | Bootstrap and validation scripts |

## Bootstrap the hub

The hub is OrbStack's built-in Kubernetes (`orb config set k8s.enable true`, then restart OrbStack).

```sh
scripts/bootstrap-hub.sh            # KUBE_CONTEXT=orbstack by default
```

The script installs Argo CD, waits until it's running, and applies the root Application.
After that, everything comes from `main`:

- **Add an app:** add a file to `clusters/hub/` in a PR. Once merged, the root app creates it.
- **Upgrade Argo CD:** bump the pinned commit in `bootstrap/argocd/kustomization.yaml`. Argo CD upgrades itself.

## Checks on every pull request

| Check | Catches |
| ----- | ------- |
| yamllint (strict) | Invalid or inconsistent YAML |
| actionlint | Mistakes in GitHub Actions workflows |
| shellcheck | Shell script bugs |
| gitleaks | Secrets committed anywhere in the PR's history |
| zizmor | Security issues in workflows (injection, over-broad permissions, unpinned actions) |
| kubeconform (strict) | Kubernetes manifests, rendered kustomizations included, that don't match the schema for Kubernetes 1.36 or Argo CD's CRDs |
| promtool | Alert rules that don't parse, or that fire at the wrong time (unit tests with fake time series) |
| `ci-ok` | One required check that passes only when every job above passed |

Every third-party action is pinned to a full commit SHA, and each job gets the minimum token permissions.
