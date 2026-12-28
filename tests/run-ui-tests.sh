#!/usr/bin/env bash
# Starts a throwaway copy of the app and runs the Selenium and Playwright tests against it.
# Needs Docker only. Reports are written to test-results/.
set -euo pipefail
cd "$(dirname "$0")/.."
PROJECT="uitest-${BUILD_NUMBER:-$$}"
ENV_FILE="$(mktemp)"
random() { head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
printf 'DB_PASSWORD=%s\nAPP_USER=tester\nAPP_PASSWORD=%s\nTOKEN_SECRET=%s\n' "$(random)" "$(random)" "$(random)" > "$ENV_FILE"
compose() { docker compose -p "$PROJECT" --env-file "$ENV_FILE" -f docker-compose.yml -f docker-compose.test.yml "$@"; }
cleanup() {
  docker rm -f "$PROJECT-selenium" >/dev/null 2>&1 || true
  compose down -v >/dev/null 2>&1 || true
  rm -f "$ENV_FILE"
}
trap cleanup EXIT

compose up -d --build --wait
docker run -d --name "$PROJECT-selenium" --network "${PROJECT}_web" --network-alias selenium \
  --shm-size=1g selenium/standalone-chromium:latest >/dev/null
mkdir -p test-results && chmod 777 test-results
docker run --rm --network "${PROJECT}_web" --env-file "$ENV_FILE" \
  -v "$PWD/tests/ui:/tests:ro" -v "$PWD/tests/pylenium:/pylenium:ro" -v "$PWD/test-results:/results" -w /tests \
  mcr.microsoft.com/playwright/python:v1.55.0-noble bash -c '
    pip install -q -r requirements.txt &&
    until curl -sf http://selenium:4444/status | grep -q "\"ready\": *true"; do sleep 2; done &&
    pytest -v -p no:cacheprovider --html=/results/ui-report.html --self-contained-html --junitxml=/results/ui-report.xml &&
    pip install -q -r /pylenium/requirements.txt &&
    pytest -v -p no:cacheprovider /pylenium --rootdir=/pylenium --html=/results/pylenium-report.html --self-contained-html --junitxml=/results/pylenium-report.xml'
