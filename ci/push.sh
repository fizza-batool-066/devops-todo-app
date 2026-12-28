#!/usr/bin/env bash
# Pushes the tested images to Amazon ECR using the CI server's role (no stored keys),
# and also to Docker Hub when its username and token are stored.
# Usage: ci/push.sh <tag>
set -euo pipefail
TAG="$1"
export DOCKER_CONFIG="$(mktemp -d)"
trap 'rm -rf "$DOCKER_CONFIG"' EXIT
aws() { docker run --rm --network host amazon/aws-cli --region us-east-1 "$@"; }

publish() {
  for name in todo-backend todo-frontend; do
    for tag in "$TAG" latest; do
      docker tag "$name:$TAG" "$1/$name:$tag"
      docker push "$1/$name:$tag"
    done
  done
}

registry="$(aws sts get-caller-identity --query Account --output text | tr -d '\r').dkr.ecr.us-east-1.amazonaws.com"
aws ecr get-login-password | docker login -u AWS --password-stdin "$registry"
publish "$registry"

if [ -f "${SECRETS:-}/dockerhub_token" ]; then
  user="$(cat "$SECRETS/dockerhub_user")"
  docker login -u "$user" --password-stdin < "$SECRETS/dockerhub_token"
  publish "$user"
else
  echo "Docker Hub is not configured, pushed to Amazon ECR only"
fi
