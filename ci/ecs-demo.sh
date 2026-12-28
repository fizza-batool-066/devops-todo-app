#!/usr/bin/env bash
# Runs the published images on AWS ECS (Fargate) in the project network, for a demonstration.
# Usage: ci/ecs-demo.sh up | status | down     (needs AWS credentials)
set -euo pipefail
export AWS_DEFAULT_REGION=us-east-1 AWS_PAGER=""
NAME=todo-ecs
REGISTRY=ghcr.io/fizza-batool-066

lookup() { aws ec2 "$1" --filters "Name=$2,Values=$3" --query "$4" --output text | tr -d '\r'; }
random() { head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n'; }

up() {
  subnet="$(lookup describe-subnets tag:Project todo-devops 'Subnets[0].SubnetId')"
  group="$(lookup describe-security-groups tag:Project todo-devops 'SecurityGroups[0].GroupId')"
  db_password="$(random)"
  # All containers of a Fargate task share one network, so Nginx reaches the API on 127.0.0.1.
  nginx="sed s/backend:3000/127.0.0.1:3000/ /etc/nginx/http.d/default.conf > /tmp/site.conf && sed 's#/etc/nginx/http.d/\*.conf#/tmp/site.conf#' /etc/nginx/nginx.conf > /tmp/nginx.conf && exec nginx -c /tmp/nginx.conf -g 'daemon off;'"
  containers="$(python -c '
import json, sys
registry, db_password, app_password, token, nginx = sys.argv[1:]
env = lambda **values: [{"name": k, "value": v} for k, v in values.items()]
print(json.dumps([
  {"name": "db", "image": "public.ecr.aws/docker/library/postgres:17-alpine",
   "environment": env(POSTGRES_USER="todo", POSTGRES_DB="todo", POSTGRES_PASSWORD=db_password),
   "healthCheck": {"command": ["CMD-SHELL", "pg_isready -U todo"], "interval": 10, "retries": 10}},
  {"name": "backend", "image": registry + "/todo-backend:latest",
   "environment": env(PGHOST="127.0.0.1", PGUSER="todo", PGDATABASE="todo", PGPASSWORD=db_password,
                      APP_USER="admin", APP_PASSWORD=app_password, TOKEN_SECRET=token),
   "dependsOn": [{"containerName": "db", "condition": "HEALTHY"}]},
  {"name": "frontend", "image": registry + "/todo-frontend:latest",
   "command": ["sh", "-c", nginx], "portMappings": [{"containerPort": 8080}]},
]))' "$REGISTRY" "$db_password" "$(random)" "$(random)" "$nginx")"

  aws ecs create-cluster --cluster-name "$NAME" --query cluster.status --output text
  aws ecs register-task-definition --family "$NAME" --requires-compatibilities FARGATE --network-mode awsvpc \
    --cpu 512 --memory 1024 --container-definitions "$containers" --query taskDefinition.revision --output text
  aws ecs create-service --cluster "$NAME" --service-name "$NAME" --task-definition "$NAME" --desired-count 1 \
    --launch-type FARGATE --network-configuration "awsvpcConfiguration={subnets=[$subnet],securityGroups=[$group],assignPublicIp=ENABLED}" \
    --query service.status --output text
  aws ecs wait services-stable --cluster "$NAME" --services "$NAME"
  status
}

status() {
  task="$(aws ecs list-tasks --cluster "$NAME" --query 'taskArns[0]' --output text | tr -d '\r')"
  echo '$ aws ecs describe-clusters'
  aws ecs describe-clusters --clusters "$NAME" --query 'clusters[].{Cluster:clusterName,Status:status,Services:activeServicesCount,RunningTasks:runningTasksCount}' --output table
  echo '$ aws ecs describe-services'
  aws ecs describe-services --cluster "$NAME" --services "$NAME" --query 'services[].{Service:serviceName,Status:status,Desired:desiredCount,Running:runningCount,LaunchType:launchType}' --output table
  echo '$ aws ecs describe-tasks'
  aws ecs describe-tasks --cluster "$NAME" --tasks "$task" --query 'tasks[].containers[].{Container:name,Status:lastStatus,Image:image}' --output table
  eni="$(aws ecs describe-tasks --cluster "$NAME" --tasks "$task" --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value | [0]" --output text | tr -d '\r')"
  echo "Task private address: $(lookup describe-network-interfaces network-interface-id "$eni" 'NetworkInterfaces[0].PrivateIpAddress')"
}

down() {
  aws ecs delete-service --cluster "$NAME" --service "$NAME" --force --query service.status --output text
  aws ecs wait services-inactive --cluster "$NAME" --services "$NAME"
  for arn in $(aws ecs list-task-definitions --family-prefix "$NAME" --query 'taskDefinitionArns' --output text | tr -d '\r'); do
    aws ecs deregister-task-definition --task-definition "$arn" --query taskDefinition.status --output text
  done
  aws ecs delete-cluster --cluster "$NAME" --query cluster.status --output text
}

"${1:?up, status or down}"
