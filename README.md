# Borneo

[![CI](https://github.com/jose-mclanghlin/borneo/actions/workflows/helm-lint.yaml/badge.svg)](https://github.com/jose-mclanghlin/borneo/actions/workflows/helm-lint.yaml)
[![Release](https://img.shields.io/github/v/release/jose-mclanghlin/borneo)](https://github.com/jose-mclanghlin/borneo/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Helm](https://img.shields.io/badge/Helm-3-0F1689?logo=helm&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-326CE5?logo=kubernetes&logoColor=white)
![Istio](https://img.shields.io/badge/Istio-ambient-466BB0?logo=istio&logoColor=white)
![Argo CD](https://img.shields.io/badge/Argo%20CD-GitOps-EF7B4D?logo=argo&logoColor=white)

**One reusable Helm chart that packages every microservice on the platform.**
Each service only declares what makes it different (image, ports, config,
secrets, routes); the shared chart turns that into Kubernetes resources with
secure defaults and opt-in settings for high availability.

The templates are not tied to a cloud provider, so Borneo is designed for any
conformant cluster, such as EKS, GKE, AKS, k3s or kind. CI validates the
manifests against the Kubernetes 1.33 schemas; it does not deploy to a cluster.

It is modeled on a GitOps platform that runs dozens of services with Istio
ambient mesh, External Secrets Operator and Argo CD. This repository contains
the shared chart and two example services; the Argo CD `Application` manifests
are not included. All names, domains, registry paths and account IDs are
placeholders.

## Contents

- [Highlights](#highlights)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Example services](#example-services)
- [Add a new service](#add-a-new-service)
- [Render locally](#render-locally)
- [Test and validate](#test-and-validate)
- [CI and releases](#ci-and-releases)
- [Design decisions](#design-decisions)
- [License](#license)

## Highlights

| Area | What the chart provides |
| --- | --- |
| **Reuse** | One chart for every service. A service is a `Chart.yaml` plus a `values.yaml` with overrides under `app:`. |
| **Opt-in resources** | Most resources render only when their value map is non-empty, so a service declares only what it needs. |
| **Zero-downtime deploys** | Supported per service and configured in both examples: surge-only `RollingUpdate` (`maxSurge: 1`, `maxUnavailable: 0`), `minReadySeconds`, a `preStop` sleep, a termination grace period and a PodDisruptionBudget. |
| **High availability** | Configured in both examples: three replicas spread across nodes and zones with `topologySpreadConstraints`; `matchLabelKeys: [pod-template-hash]` counts only the new revision during a rollout. |
| **Secrets** | Nothing sensitive in Git: a `SecretStore` reads AWS Secrets Manager (or any External Secrets provider, such as Vault, GCP or Azure) and an `ExternalSecret` maps JSON properties to environment variables. |
| **Config reloads** | Stakater Reloader annotations restart pods when their ConfigMap or Secret changes. |
| **Security** | Non-root UID/GID `10001`, `RuntimeDefault` seccomp, no privilege escalation, all capabilities dropped, Pod Security Standard labels and a namespace `LimitRange`. |
| **Service mesh** | Istio ambient namespaces, `VirtualService` routing with timeout and CORS, optional waypoints. |
| **Health checks** | Readiness, liveness and startup probes; the startup probe gives slow starts time before liveness applies. |
| **Validation** | `values.schema.json` rejects unknown keys in the core blocks, so a typo fails at lint time. |
| **Testing** | 20 helm-unittest cases cover the chart's behavior; kubeconform validates the example services and most optional features against Kubernetes and CRD schemas. |

The shared chart also supports features the examples do not use: HPA, VPA,
Ingress, PVC, Istio waypoints, Argo CD hook migration Jobs, Argo Rollouts
(canary Services, AnalysisTemplates, rollout VirtualService) and kube-green
SleepInfo working-hours scaling. See the [chart reference](helm/app/README.md).

## Architecture

How a service gets from Git to the cluster:

```mermaid
flowchart LR
    S["helm/charts/&lt;service&gt;/values.yaml"] --> R["Helm render"]
    A["helm/app<br/>templates + defaults + schema"] --> R
    R --> G["Argo CD Application"]
    G --> K["Kubernetes cluster"]
```

What runs in the cluster for one service:

```mermaid
flowchart LR
    U["Client"] --> GW["Istio external gateway"]
    GW -->|"VirtualService<br/>/catalog"| SVC["Service"]
    SVC --> P["Pods (3 replicas,<br/>spread across zones)"]
    SM["Secrets manager<br/>(e.g. AWS Secrets Manager)"] -->|"SecretStore +<br/>ExternalSecret"| SEC["Secret"]
    CM["ConfigMap"] --> P
    SEC --> P
    PDB["PodDisruptionBudget"] -.-> P
```

In this model, Argo CD renders the charts and reconciles the resources. It does
not create a Helm release per service, so `helm rollback` is not part of the
workflow: rolling back means reverting the commit.

## Repository layout

```text
.
├── .github/workflows/helm-lint.yaml   # CI: tests, lint, validation and release
├── .releaserc.json                    # semantic-release configuration
├── CHANGELOG.md                       # generated on each release
├── LICENSE
├── scripts/bump-chart-versions.sh     # sets chart versions on release
└── helm/
    ├── app/                           # shared chart
    │   ├── templates/                 # 21 resource templates + helpers
    │   ├── tests/                     # helm-unittest suites
    │   ├── values.yaml                # secure defaults
    │   └── values.schema.json         # values validation
    └── charts/
        ├── catalog/                   # HTTP API
        └── promotions-sync-worker/    # background worker
```

## Example services

| Service | Type | Rendered resources |
| --- | --- | --- |
| [`catalog`](helm/charts/catalog/values.yaml) | HTTP API exposed at `api.example.com/catalog/` (rewritten to `/`) | Namespace, LimitRange, ConfigMap, SecretStore, ExternalSecret, Service, Deployment, PodDisruptionBudget, VirtualService |
| [`promotions-sync-worker`](helm/charts/promotions-sync-worker/values.yaml) | Temporal worker that runs scheduled reconciliations | Namespace, LimitRange, ConfigMap, SecretStore, ExternalSecret, ServiceAccount, Service, Deployment, PodDisruptionBudget |

Both services run [podinfo](https://github.com/stefanprodan/podinfo)
(`ghcr.io/stefanprodan/podinfo:6.17.0`) as a stand-in for the real
application, so the probes hit endpoints that exist: `/readyz` for readiness
and `/healthz` for liveness and startup, on port `9898`. The ConfigMap sets
`PODINFO_UI_MESSAGE`, so each pod reports which service it is. The rest of the
configuration and the secret mappings show what a real service would receive.

Both examples select nodes labeled `example.com/nodepool: arm64`. Change or
remove `nodeSelector` to schedule them on your own cluster.

## Add a new service

1. Create `helm/charts/<service>/Chart.yaml` that depends on the shared chart:

   ```yaml
   apiVersion: v2
   name: example-api
   version: 1.0.0
   dependencies:
     - name: app
       version: 1.2.0   # must match helm/app/Chart.yaml
       repository: file://../../app
   ```

2. Create `helm/charts/<service>/values.yaml` with only what is specific to it:

   ```yaml
   app:
     namespace:
       name: example
       primary: true          # this service creates the Namespace and LimitRange
     service:
       name: example-api-svc
       port: 8080
       targetPort: 8080
       selector:
         app: example-api
     deployment:
       name: example-api-deployment
       replicas: 3
       labels:
         app: example-api
       container:
         name: example-api
         image: registry.example.com/example-api:1.0.0
         ports:
           - containerPort: 8080
         envFrom: []          # list the ConfigMap and Secret here once you add them
   ```

3. Add maps such as `configMap`, `externalSecret`, `podDisruptionBudget` or
   `externalVirtualService` to turn on more resources.
4. Open a pull request. CI picks up the new chart automatically.

## Render locally

Requires Helm 3. Work in a temporary copy so the generated `Chart.lock` and
`charts/` dependency archive stay out of the repository:

```bash
tmp="$(mktemp -d)"
cp -R helm "$tmp/helm"
chart="$tmp/helm/charts/catalog"

helm dependency build "$chart" --skip-refresh
helm lint "$chart" --strict
helm template catalog "$chart"
```

Rendering does not install CRDs or controllers. Each feature a service uses
needs its own in the cluster: Istio, External Secrets Operator, Stakater
Reloader, VPA, Argo Rollouts, Gateway API (waypoints) or kube-green (SleepInfo).

## Test and validate

Unit tests use [helm-unittest](https://github.com/helm-unittest/helm-unittest)
and live in [`helm/app/tests`](helm/app/tests). They cover namespace
ownership, security defaults, the version label, spread constraints, probes,
Reloader annotations, PodDisruptionBudgets, External Secrets, SecretStore
providers, VirtualService rewrites and schema errors.

```bash
helm plugin install https://github.com/helm-unittest/helm-unittest.git --version v1.2.1
helm unittest helm/app
```

[kubeconform](https://github.com/yannh/kubeconform) checks the rendered
manifests against the Kubernetes API schemas and the
[CRDs catalog](https://github.com/datreeio/CRDs-catalog) for Istio and External
Secrets, using the `$tmp` copy from the previous section:

```bash
helm template catalog "$chart" | kubeconform -strict -summary \
  -kubernetes-version 1.33.0 \
  -schema-location default \
  -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'
```

## CI and releases

The [CI workflow](.github/workflows/helm-lint.yaml) runs on every pull request
and push to `main`:

1. **Unit tests**: `helm unittest helm/app`.
2. **Lint, render and validate**: `helm lint --strict`, `helm template` and
   `kubeconform` for the shared chart with its
   [optional features](helm/app/tests/values) and for every chart in
   `helm/charts/`.
3. **Release** (push to `main` only, after both jobs pass):
   [semantic-release](https://semantic-release.gitbook.io/) reads the
   [Conventional Commits](https://www.conventionalcommits.org/) since the last
   tag, sets every `Chart.yaml` and the README examples to the new version,
   then creates the `vX.Y.Z`
   tag, a GitHub Release with notes and an updated [`CHANGELOG.md`](CHANGELOG.md).

| Commit type | Version bump |
| --- | --- |
| `fix:`, `perf:` | Patch |
| `feat:` | Minor |
| `feat!:` or a `BREAKING CHANGE:` footer | Major |
| `docs:`, `ci:`, `chore:`, `refactor:` and others | No release |

## Design decisions

- **One chart, many thin wrappers.** Template fixes reach every service at
  once, and each service file stays short enough to review in a pull request.
- **Explicit names over generated names.** Resource names come from values, not
  from the Helm release name, so they stay stable whatever Argo CD calls the
  release.
- **A namespace has one owner.** Only the service with `namespace.primary: true`
  creates the Namespace and its LimitRange, so several services can share a
  namespace without conflicts.
- **Secure by default, override when needed.** Pod and container security
  contexts are set in the defaults; a service relaxes them only on purpose.
- **GitOps, not Helm releases.** Argo CD owns sync and drift correction, and
  Git is the only source of truth.

## License

[MIT](LICENSE)
