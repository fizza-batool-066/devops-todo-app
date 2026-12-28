#!/usr/bin/env bash
# Deploys published images through AWS Systems Manager, so no SSH access or stored keys are needed.
# Usage: ci/deploy-ssm.sh <tag>    (needs INSTANCE_ID, REGISTRY and AWS credentials)
set -euo pipefail
TAG="$1"
backend="${REGISTRY:?}/todo-backend:$TAG"
frontend="$REGISTRY/todo-frontend:$TAG"

# flock: Jenkins deploys to the same server, so only one deployment runs at a time.
remote="docker pull -q $backend && docker pull -q $frontend && \
docker tag $backend local/todo-backend:latest && docker tag $frontend local/todo-frontend:latest && \
cd /opt/todo && docker compose up -d --no-build --wait && docker compose ps && \
test \"\$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/api/tasks)\" = 401"
parameters="$(jq -n --arg command "flock /opt/todo sh -c $(printf '%q' "$remote")" '{commands: [$command]}')"

id="$(aws ssm send-command --instance-ids "${INSTANCE_ID:?}" --document-name AWS-RunShellScript \
  --comment "deploy $TAG" --parameters "$parameters" --query Command.CommandId --output text)"

status=Pending
for _ in $(seq 60); do
  sleep 5
  status="$(aws ssm get-command-invocation --command-id "$id" --instance-id "$INSTANCE_ID" --query Status --output text 2>/dev/null || echo Pending)"
  case "$status" in Pending|InProgress|Delayed) ;; *) break ;; esac
done
aws ssm get-command-invocation --command-id "$id" --instance-id "$INSTANCE_ID" \
  --query '[StandardOutputContent, StandardErrorContent]' --output text
echo "Deployment of $TAG: $status"
test "$status" = Success
