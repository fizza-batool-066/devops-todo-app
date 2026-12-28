#!/usr/bin/env bash
# Shows self-healing, persistent data and autoscaling. Run on the app server as root.
set -euo pipefail
K="sudo -u deploy -H kubectl -n todo"
set -a; . /opt/todo/.env; set +a
URL=http://127.0.0.1/api
TOKEN=$(curl -sf "$URL/login" -H 'content-type: application/json' \
  -d "{\"username\":\"$APP_USER\",\"password\":\"$APP_PASSWORD\"}" | python3 -c 'import json,sys; print(json.load(sys.stdin)["token"])')
api() { curl -sf -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' "$@"; }

echo '== Persistent data: add a task, delete the database pod, read it again'
api -d '{"title":"Data survives a new database pod"}' "$URL/tasks"; echo
$K delete pod -l app=postgres
$K rollout status deployment/postgres --timeout=120s
sleep 15
api "$URL/tasks"; echo

echo '== Self-healing: delete a backend pod'
$K get pods -l app=backend
$K delete "$($K get pods -l app=backend -o name | head -1)"
$K rollout status deployment/backend --timeout=120s
$K get pods -l app=backend

echo '== Autoscaling: send load for two minutes'
$K get hpa backend
for i in $(seq 1 24); do
  ( end=$((SECONDS + 120)); while [ $SECONDS -lt $end ]; do curl -s -o /dev/null "$URL/tasks" -H "authorization: Bearer $TOKEN"; done ) &
done
sleep 100
$K get hpa backend
$K get pods -l app=backend
wait
