## [1.2.1](https://github.com/jose-mclanghlin/borneo/compare/v1.2.0...v1.2.1) (2026-12-15)

### Bug Fixes

* render valid non-AWS SecretStores, VPA updateMode Off and default values ([26394a8](https://github.com/jose-mclanghlin/borneo/commit/26394a871fd40805672199522cb0a2a95612f3aa))

## [1.2.0](https://github.com/jose-mclanghlin/borneo/compare/v1.1.0...v1.2.0) (2026-12-01)

### Features

* run example services on podinfo and support VirtualService rewrites ([8c96180](https://github.com/jose-mclanghlin/borneo/commit/8c96180a8c29877c99457d3575435bdbefc51f23))

## 1.1.0 (2026-12-01)

### Features

* shared Helm app chart with catalog and promotions-sync-worker services
* helm-unittest suites, strict values schema and kubeconform validation in CI
* readiness, liveness and startup probes for both services
* automated semantic releases that keep every Chart.yaml version in sync
