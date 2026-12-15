#!/usr/bin/env bash
# Set every chart (and every service's dependency on the shared chart) to the
# release version. Called by semantic-release during the prepare step.
set -euo pipefail

version="${1:?usage: $0 <version>}"
root="$(cd "$(dirname "$0")/.." && pwd)"

for chart in "$root"/helm/app/Chart.yaml "$root"/helm/charts/*/Chart.yaml; do
  sed -i -E \
    -e "s/^version: .*/version: ${version}/" \
    -e "s/^appVersion: .*/appVersion: \"${version}\"/" \
    "$chart"
done

# The services depend on the shared chart through file://, so the dependency
# version must match helm/app/Chart.yaml exactly.
for chart in "$root"/helm/charts/*/Chart.yaml; do
  sed -i -E "/^  - name: app$/,/^    repository:/ s/^(    version: ).*/\1${version}/" "$chart"
done

# The README examples pin the same dependency version.
sed -i -E "s/^( *version: )[^ ]+( +# must match helm\/app\/Chart\.yaml)$/\1${version}\2/" \
  "$root/README.md" "$root/helm/app/README.md"

echo "Charts set to ${version}"
