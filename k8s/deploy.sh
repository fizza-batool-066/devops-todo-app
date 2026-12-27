#!/usr/bin/env bash
# Deploys to Minikube. Run on the app server as the deploy user.
# Usage: deploy.sh [backend-image] [frontend-image]
set -euo pipefail
cd "$(dirname "$0")"
BACKEND="${1:-local/todo-backend:latest}"
FRONTEND="${2:-local/todo-frontend:latest}"

kubectl apply -f namespace.yaml
# The real Secret comes from the private .env file, never from Git.
grep -E '^(DB_PASSWORD|APP_USER|APP_PASSWORD|TOKEN_SECRET)=' /opt/todo/.env |
  kubectl create secret generic app-secret -n todo --from-env-file=/dev/stdin --dry-run=client -o yaml |
  kubectl apply -f -

docker tag "$BACKEND" todo-backend:k8s
docker tag "$FRONTEND" todo-frontend:k8s
minikube image load --overwrite=true todo-backend:k8s
minikube image load --overwrite=true todo-frontend:k8s

kubectl apply -f configmap.yaml -f persistent-volume.yaml -f persistent-volume-claim.yaml
kubectl apply -f deployment.yaml -f service.yaml -f hpa.yaml
# The ingress controller can take a moment to accept new rules after it starts.
for attempt in $(seq 1 12); do
  kubectl apply -f ingress.yaml && break
  sleep 10
done
kubectl rollout restart deployment/backend deployment/frontend -n todo
for name in postgres backend frontend; do
  kubectl rollout status "deployment/$name" -n todo --timeout=240s
done
