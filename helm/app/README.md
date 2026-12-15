# Shared app chart

Reusable Kubernetes application chart for the service wrappers in Borneo.
[`Chart.yaml`](Chart.yaml) declares `type: application`; its version follows the repository release.
Defaults are in [`values.yaml`](values.yaml), validation in
[`values.schema.json`](values.schema.json), and resources in [`templates/`](templates/).

## Value scope

Paths in this guide are relative to the **base chart**. Prefix them with
`app.` in a consumer's values file. For example, base `namespace.name` is
consumer `app.namespace.name`.

The schema validates merged values. Its required root objects are
`namespace`, `service` and `deployment`; inherited defaults can satisfy schema
requirements while still containing example names and an example image.
Supply meaningful service values rather than deploying defaults unchanged.

## Resource gates

| Template | Resource | Render condition |
| --- | --- | --- |
| [`00-namespace.yaml`](templates/00-namespace.yaml) | Namespace | `namespace.primary` is true |
| [`01-deployment.yaml`](templates/01-deployment.yaml) | Deployment or Rollout | Always; workload kind selected by `rollout.enabled` |
| [`02-configmap.yaml`](templates/02-configmap.yaml) | ConfigMap | Non-empty `configMap` |
| [`04-service.yaml`](templates/04-service.yaml) | Service | Always |
| [`05-pvc.yaml`](templates/05-pvc.yaml) | PersistentVolumeClaim | Non-empty `pvc` |
| [`06-vs.yaml`](templates/06-vs.yaml) | Istio VirtualServices | Non-empty `virtualService` and/or `externalVirtualService` |
| [`07-hpa.yaml`](templates/07-hpa.yaml) | HorizontalPodAutoscaler | Non-empty `hpa` |
| [`08-vpa.yaml`](templates/08-vpa.yaml) | VerticalPodAutoscaler | Non-empty `vpa` |
| [`09-external-secret.yaml`](templates/09-external-secret.yaml) | ExternalSecret | Non-empty `externalSecret` |
| [`10-service-account.yaml`](templates/10-service-account.yaml) | ServiceAccount | Non-empty `serviceAccount` |
| [`11-limit-range.yaml`](templates/11-limit-range.yaml) | LimitRange | `namespace.primary` is true |
| [`12-secret-registry.yaml`](templates/12-secret-registry.yaml) | Registry Secret | Non-empty `registry` |
| [`13-ingress.yaml`](templates/13-ingress.yaml) | Ingress | Non-empty `ingress` |
| [`14-pdb.yaml`](templates/14-pdb.yaml) | PodDisruptionBudget | Non-empty `podDisruptionBudget` |
| [`15-secret-store.yaml`](templates/15-secret-store.yaml) | SecretStore | Non-empty `secretStore` |
| [`16-waypoint.yaml`](templates/16-waypoint.yaml) | Gateway, optional waypoint PDB/HPA | `waypoint.enabled`; guarded by namespace ownership |
| [`17-migration-job.yaml`](templates/17-migration-job.yaml) | Migration Job | `migration.enabled` and an explicit command or args |
| [`18-rollout-service.yaml`](templates/18-rollout-service.yaml) | Preview/canary Service | Rollout enabled and strategy specifies its name |
| [`19-analysis-template.yaml`](templates/19-analysis-template.yaml) | AnalysisTemplate entries | Rollout enabled and analysis templates supplied |
| [`20-rollout-vs.yaml`](templates/20-rollout-vs.yaml) | Mesh VirtualService | Rollout enabled and `rollout.virtualService` supplied |
| [`21-sleepinfo.yaml`](templates/21-sleepinfo.yaml) | SleepInfo | Primary namespace and `sleep.enabled` |

Optional maps normally default to `null` or are absent. Setting an unrecognized
`enabled: false` inside a non-empty map does not disable that resource.
The current tree has no `03-secret.yaml` template and no opaque Secret
resource controlled by a `secret` key.

[`_helper.tpl`](templates/_helper.tpl) contains named helpers and
does not produce an independent resource.

## Core values

| Base path | Behavior or default |
| --- | --- |
| `namespace.name` | Namespace written into most rendered resources; default `my-namespace` |
| `namespace.primary` | Creates Namespace and fixed LimitRange; default false |
| `namespace.labels`, `namespace.annotations` | Optional Namespace metadata |
| `deployment.name`, `deployment.labels.app` | Explicit workload identity and pod selector |
| `deployment.replicas` | Default 1; coordinate with HPA and GitOps replica ownership |
| `deployment.strategy` | Passed through when non-empty |
| `deployment.minReadySeconds` | Default 0 |
| `deployment.revisionHistoryLimit` | Template fallback 3 |
| `deployment.progressDeadlineSeconds` | Template fallback 1200 |
| `deployment.enableServiceLinks` | Default false |
| `deployment.serviceAccount` | ServiceAccount name supplied to the pod |
| `deployment.podAnnotations`, `deployment.podSecurityContext` | Pod metadata and security settings |
| `reloader.enabled` | Default true; adds Stakater Reloader annotations to the workload metadata |
| `deployment.affinity`, `deployment.nodeSelector` | Scheduling settings |
| `deployment.topologySpreadConstraints` | Scheduling settings; an entry with `labelSelector` and no `matchLabelKeys` gets `matchLabelKeys: [pod-template-hash]`, or `[rollouts-pod-template-hash]` when `rollout.enabled`, so rollouts only count pods of the new revision. Set `matchLabelKeys` explicitly, even `[]`, to override it |
| `deployment.initContainers`, `deployment.sidecars` | Additional container definitions |
| `deployment.container.name`, `deployment.container.image` | Main container identity and image |
| `deployment.container.command`, `deployment.container.arguments` | Container command and args |
| `deployment.container.ports` | Non-empty container-port list |
| `deployment.container.envFrom`, `deployment.container.env` | Environment references and entries |
| `deployment.container.resources` | Requests and limits; inherited defaults are examples |
| `deployment.container.livenessProbe`, `deployment.container.readinessProbe` | Emitted when non-empty |
| `deployment.container.startupProbe.enable` | Enables startup probe; the `enable` key is removed from output |
| `deployment.container.securityContext` | Container security settings |
| `deployment.container.volumes`, `deployment.container.volumeMounts` | Pod volumes and main-container mounts |
| `deployment.container.enableImagePullSecrets` | Enables pod image-pull Secret references |
| `deployment.container.imagePullSecrets` | List of existing Secret names |
| `service.portName`, `service.appProtocol` | Default `http`; Service metadata also supports labels and annotations |
| `service.useWaypoint` | False, true for the derived waypoint, an explicit name or `none` |
| `service.name`, `service.selector.app` | Explicit Service name and selector |
| `service.port`, `service.targetPort`, `service.type` | One TCP Service port; default type `ClusterIP` |

Most names come directly from values, not from `.Release.Name`. Keep Deployment
labels, Service selectors and any PDB selectors aligned. `--namespace` does
not override explicit `app.namespace.name` fields in the rendered resources.

Creating `serviceAccount.name` does not automatically select it for the pod.
Set `deployment.serviceAccount` to the same **name string** when required.
The schema also permits an object there, but the template emits that value as
`serviceAccountName`; inspect the resulting Kubernetes field type.

## Optional resources

| Map | Important fields and behavior |
| --- | --- |
| `configMap` | `name`, `data`, optional annotations; data values are quoted as strings |
| `pvc` | `name`, `labels`, `accessMode`, `size`, optional `storageClass` |
| `virtualService` | Shared host/gateway plus a single route or `routes` list; optional `rewrite` (URI prefix rewrite), timeout, retries and CORS supported |
| `externalVirtualService` | Same shape as `virtualService`; a second VirtualService, normally bound to the external gateway with only the publicly reachable paths |
| `hpa` | Name, min/max replicas and CPU/memory utilization targets; targets the selected workload kind |
| `vpa` | Name, labels, update mode and min/max container resources; targets the selected workload kind |
| `externalSecret` | Name, namespace, store reference and `data` mappings; `refreshInterval` defaults to `5m` |
| `serviceAccount` | Optional name and annotations; name falls back to `secrets-reader` |
| `registry` | Secret name and registry host/user/password; renders encoded registry credentials |
| `ingress` | Name, class, annotations and hosts/paths; optional TLS requires both `enableTLS` and `tls` |
| `podDisruptionBudget` | Name, selector and availability fields; preserve selector consistency |
| `secretStore` | `provider.type` plus provider settings, and an authentication ServiceAccount reference for AWS. For other providers, set the block ESO expects (for example `provider.vault`); it is passed through without `type` |

`ExternalSecret` uses `external-secrets.io/v1`, `creationPolicy: Owner` and
individual `secretKey` to `remoteKey` mappings, with optional JSON `property`. Set its namespace explicitly.
Its target Secret name equals `externalSecret.name`. A referenced
`ClusterSecretStore` can be owned outside this chart.

With `reloader.enabled`, the workload metadata names the `externalSecret.name`
Secret and the `configMap.name` ConfigMap in Stakater Reloader annotations.
Reloader restarts the workload when either changes. A matching key in
`deployment.annotations` takes precedence. GitOps installs the controller.

The AWS SecretStore path emits JWT authentication only when
`secretStore.serviceAccount` is configured. Otherwise it omits that auth block.
Store/controller authentication is separate from the workload pod's identity.
Workload identity (IRSA or EKS Pod Identity) is configured outside this chart.

Only a namespace owner renders the fixed `resource-limits` LimitRange:
container default requests are 1 CPU and 2 GiB, and default limits are
2 CPUs and 4 GiB. There is no separate `limitRange.enabled` value.

Default pod security uses non-root UID/GID 10001 and RuntimeDefault seccomp.
Default container security disables privilege escalation and drops all
capabilities. Consumers can override those maps.

Default namespace labels enforce the `baseline` Pod Security Standard and
warn and audit at `restricted`, all pinned to `v1.37`. Consumer
`namespace.labels` merge with these defaults.

## Argo Rollouts support

`rollout.enabled: true` selects an Argo Rollout and requires a non-empty
`rollout.strategy`. HPA and VPA target references follow that workload kind.
VPA also emits `controlledValues` when supplied. The current schema does not
explicitly model `rollout`; helper guards and rendering are essential checks.
Argo Rollouts must be installed in the cluster.

## Contract boundaries

- The schema rejects unknown keys at the root and in `namespace`, `service`,
  `configMap`, `serviceAccount`, `secretStore`, `externalSecret`, `deployment`,
  `deployment.container`, `podDisruptionBudget` and `reloader`. Blocks passed
  through to Kubernetes or CRD specs (probes, strategy, rollout, VirtualService,
  HPA, VPA, migration, waypoint) stay open; inspect the template for those.
- Helm's `default` treats zero as empty, so `revisionHistoryLimit: 0` falls
  back to 3 in the current template.
- PDB availability fields are emitted using truthiness checks. Render and
  inspect zero-valued settings rather than assuming they appear unchanged.
- Optional VirtualService method, header and query fields become separate
  match entries. Inspect routing semantics before combining them.
- Helm rendering does not install CRDs or controllers. ESO, Istio, Gateway API,
  VPA, Argo Rollouts, Reloader, kube-green and ingress controllers are
  environment prerequisites managed elsewhere, each needed only when used.

## Additional features

Waypoints, migration Jobs and namespace working hours (kube-green SleepInfo)
are opt-in through their own value maps. Every pod also gets a `version` label
derived from its image tag or digest.
Migration-enabled workloads receive a later sync wave than their Job.
Shared-template changes require rebuilt dependencies across every
consumer catalog.

## Consumer example

The following files illustrate a new `helm/charts/example-api/` consumer.
The image and names are placeholders. This example renders locally; it is not
a production deployment specification.

Example `Chart.yaml`:

```yaml
apiVersion: v2
name: example-api
description: Example consumer of the shared app chart
version: 1.0.0
appVersion: "1.0.0"
dependencies:
  - name: app
    version: 1.2.1   # must match helm/app/Chart.yaml
    repository: file://../../app
```

Example `values.yaml`:

```yaml
app:
  namespace:
    name: example
    primary: false
  service:
    name: example-api-svc
    type: ClusterIP
    port: 8080
    targetPort: 8080
    selector:
      app: example-api
  deployment:
    name: example-api-deployment
    labels:
      app: example-api
    container:
      name: api
      image: registry.example.invalid/platform/example-api:0123456789ab
      ports:
        - containerPort: 8080
      envFrom: []
```

Build the dependency and run strict lint before rendering. Use the
temporary-copy procedure in the [root README](../../README.md) to avoid
creating dependency archives in the source checkout.

## Change the shared chart

Review every consumer affected by a default, schema, name, selector or template
change. Rebuild their local dependencies before lint and rendering; an old
`app-<version>.tgz` archive can otherwise hide changes to `helm/app`.

Keep the chart reusable and optional features opt-in. A breaking key change
requires a consumer migration plan. Update this guide, the schema and the
root README with the same reviewed change.

See [Helm schema behavior][schema] and [subchart value scoping][subcharts].

[schema]: https://helm.sh/docs/topics/charts/#schema-files
[subcharts]: https://helm.sh/docs/chart_template_guide/subcharts_and_globals/
