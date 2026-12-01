{{- define "DockerConfigJsonB64" }}
{{- $credentials:= printf "%s:%s" .Values.registry.user .Values.registry.pwd | b64enc }}
{{- printf "{ \"auths\": { \"%s\": { \"auth\": \"%s\" } } }" .Values.registry.host $credentials | b64enc }}
{{ end -}}


{{- define "chart.serviceAccountName" -}}
{{- if .Values.serviceAccount.name -}}
{{ .Values.serviceAccount.name }}
{{- else if .Values.deployment.serviceAccount.name -}}
{{ .Values.deployment.serviceAccount.name }}
{{- end -}}
{{- end }}


{{- define "chart.versionLabel" -}}
{{- $ref := .Values.deployment.container.image -}}
{{- $lastSeg := $ref | splitList "/" | last -}}
{{- if contains "@" $lastSeg -}}
{{- $ref | splitList ":" | last | trunc 12 -}}
{{- else if contains ":" $lastSeg -}}
{{- $ref | splitList ":" | last -}}
{{- else -}}
latest
{{- end -}}
{{- end }}


{{- define "chart.waypointName" -}}
{{- if and .Values.waypoint .Values.waypoint.name -}}
{{ .Values.waypoint.name }}
{{- else -}}
{{ printf "%s-waypoint" .Values.namespace.name }}
{{- end -}}
{{- end }}


{{- define "chart.serviceWaypoint" -}}
{{- $w := .Values.service.useWaypoint -}}
{{- if kindIs "bool" $w -}}
{{- if $w }}{{ include "chart.waypointName" . }}{{ end -}}
{{- else if $w -}}
{{ $w }}
{{- end -}}
{{- end }}


{{- define "chart.waypointGuard" -}}
{{- $wp := .Values.waypoint | default dict -}}
{{- if and $wp.enabled (not .Values.namespace.primary) -}}
{{- fail (printf "waypoint.enabled is set but this chart does not own namespace %q: only the namespace.primary chart provisions the namespace waypoint" .Values.namespace.name) -}}
{{- end -}}
{{- $target := include "chart.serviceWaypoint" . -}}
{{- if and .Values.namespace.primary $target (ne $target "none") (eq $target (include "chart.waypointName" .)) (not $wp.enabled) -}}
{{- fail (printf "service %q opts into waypoint %q but waypoint.enabled is false in the chart that owns namespace %q" .Values.service.name $target .Values.namespace.name) -}}
{{- end -}}
{{- end }}


{{- define "chart.migrationName" -}}
{{- $m := .Values.migration | default dict -}}
{{- if $m.name -}}
{{ $m.name }}
{{- else -}}
{{ printf "%s-migration" (.Values.deployment.labels.app | default .Values.service.selector.app | default .Values.namespace.name) }}
{{- end -}}
{{- end }}


{{- define "chart.migrationGuard" -}}
{{- $m := .Values.migration | default dict -}}
{{- if $m.enabled -}}
{{- if and (not $m.command) (not $m.args) -}}
{{- fail (printf "migration.enabled is true for %q but neither migration.command nor migration.args is set: the Job would re-run the service's default entrypoint instead of its migrator" .Values.deployment.name) -}}
{{- end -}}
{{- end -}}
{{- end }}


{{- define "chart.migrationSyncWave" -}}
{{- $m := .root.Values.migration | default dict -}}
{{- if $m.enabled -}}
argocd.argoproj.io/sync-wave: {{ add ($m.syncWave | default 1 | int) (.offset | default 0) | quote }}
{{- end -}}
{{- end }}


{{- define "chart.rolloutEnabled" -}}
{{- if and .Values.rollout .Values.rollout.enabled -}}true{{- end -}}
{{- end }}


{{- define "chart.workloadRef" -}}
{{- if include "chart.rolloutEnabled" . -}}
apiVersion: argoproj.io/v1alpha1
kind: Rollout
{{- else -}}
apiVersion: apps/v1
kind: Deployment
{{- end -}}
{{- end }}


{{- define "chart.rolloutGuard" -}}
{{- if and (include "chart.rolloutEnabled" .) (empty .Values.rollout.strategy) -}}
{{- fail "rollout.enabled requires rollout.strategy (canary or blueGreen)" -}}
{{- end -}}
{{- end }}


{{- define "chart.rolloutServiceName" -}}
{{- if include "chart.rolloutEnabled" . -}}
{{- with .Values.rollout.strategy.canary -}}
{{- .canaryService -}}
{{- end -}}
{{- with .Values.rollout.strategy.blueGreen -}}
{{- .previewService -}}
{{- end -}}
{{- end -}}
{{- end }}

{{- define "chart.reloaderAnnotations" -}}
{{- $existing := .Values.deployment.annotations | default dict -}}
{{- if (.Values.reloader | default dict).enabled -}}
{{- with .Values.externalSecret }}
{{- if not (hasKey $existing "secret.reloader.stakater.com/reload") }}
secret.reloader.stakater.com/reload: {{ .name | quote }}
{{- end }}
{{- end }}
{{- with .Values.configMap }}
{{- if not (hasKey $existing "configmap.reloader.stakater.com/reload") }}
configmap.reloader.stakater.com/reload: {{ .name | quote }}
{{- end }}
{{- end }}
{{- end -}}
{{- end }}
