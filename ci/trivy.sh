#!/usr/bin/env bash
# Scans the images. Writes a report of HIGH and CRITICAL findings, then fails on any CRITICAL one.
# Usage: ci/trivy.sh <tag>
set -euo pipefail
TAG="$1"
mkdir -p reports
trivy() {
  docker run --rm -v /var/run/docker.sock:/var/run/docker.sock -v trivy-cache:/root/.cache \
    aquasec/trivy:0.77.0 image --scanners vuln --no-progress "$@"
}
for name in todo-backend todo-frontend; do
  trivy --severity HIGH,CRITICAL "$name:$TAG" | tee "reports/trivy-$name.txt"
done
for name in todo-backend todo-frontend; do
  trivy --quiet --severity CRITICAL --exit-code 1 "$name:$TAG"
done
