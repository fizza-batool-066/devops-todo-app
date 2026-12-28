#!/usr/bin/env bash
# Copies the tested images to the application server and restarts the app with them.
# Usage: ci/deploy.sh <tag>    (needs APP_HOST and SSH_KEY)
set -euo pipefail
TAG="$1"
SSH=(ssh -i "${SSH_KEY:?}" -o BatchMode=yes -o StrictHostKeyChecking=accept-new "deploy@${APP_HOST:?}")

docker save "todo-backend:$TAG" "todo-frontend:$TAG" | "${SSH[@]}" docker load
"${SSH[@]}" "docker tag todo-backend:$TAG local/todo-backend:latest &&
  docker tag todo-frontend:$TAG local/todo-frontend:latest &&
  cd /opt/todo && flock /opt/todo docker compose up -d --no-build --wait && docker compose ps"
# 401 means the page server is up and the API is asking for a login.
test "$(curl -s -o /dev/null -w '%{http_code}' "http://$APP_HOST:8080/api/tasks")" = 401
echo "Deployed build $TAG to $APP_HOST"
