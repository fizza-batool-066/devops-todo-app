# Task Board: DevOps semester project

A three-tier to-do application (log in, add, view, complete, delete) with a full DevOps lifecycle on AWS.

| Tier | Technology |
|---|---|
| Frontend | HTML, CSS, JavaScript on Nginx (port 8080) |
| Backend | Node.js and Express (port 3000, `/health`, `/metrics`) |
| Database | PostgreSQL 17 |

## Architecture

```mermaid
flowchart LR
  Dev[Developer] -->|git push| GH[GitHub and Actions]
  GH -->|images| REG[GitHub Container Registry]
  GH -->|deploy via AWS SSM| APP
  subgraph AWS[AWS VPC, created by Terraform]
    CI[Server 1: Jenkins, SonarQube, Ansible, Trivy] -->|SSH| APP[Server 2: Docker Compose and Minikube]
    APP -->|SQL| DB[Server 3: PostgreSQL, Prometheus, Grafana, Loki]
  end
```

## Branches and releases

Feature branches are merged into `dev` through pull requests. `dev` is released to `main` through a pull request, and releases are tagged (`v0.5.0`, `v1.0.0`).

## Installation (run locally)

Needs Docker.

```bash
cp .env.example .env      # then set your own passwords
docker compose up -d --build
```

Open http://localhost:8080.

## Docker

Both images use multi-stage builds, run as a non-root user and have health checks. `docker-compose.yml` runs all three tiers on one machine with custom bridge networks and the named volume `db-data`. On AWS, `docker-compose.app.yml` runs on the application server and `docker-compose.db.yml` on the database server.

## Terraform

Creates the VPC, subnet, internet gateway, route table, security group, three EC2 instances, Elastic IPs, ECR repositories and IAM roles. Keep the state and variable files outside the repository.

```bash
terraform -chdir=infra/terraform init
terraform -chdir=infra/terraform fmt -check
terraform -chdir=infra/terraform validate
terraform -chdir=infra/terraform plan  -var my_ip=<your-ip> -var public_key_path=<key.pub>
terraform -chdir=infra/terraform apply -var my_ip=<your-ip> -var public_key_path=<key.pub>
terraform -chdir=infra/terraform output
```

## Ansible and deployment

`infra/configure.sh` installs Ansible on the CI server, writes the inventory from the Terraform state and runs `infra/ansible/site.yml`. It deploys the committed code, so commit first. A second run reports `changed=0`.

```bash
bash infra/configure.sh
```

Roles: `common`, `agents`, `database`, `app`, `kubernetes`, `monitoring`, `ci`.

## AWS

| Server | Runs |
|---|---|
| ci | Jenkins :8080, SonarQube :9000, Ansible |
| app | Frontend :8080, backend :3000, Minikube on port 80 |
| db | PostgreSQL :5432, Prometheus :9090, Grafana :3000, Alertmanager :9093, Loki |

Ports are open only to the address given as `my_ip` and between the servers. `ci/ecs-demo.sh up|status|down` runs the same images on ECS Fargate and removes them.

## Kubernetes (Minikube)

Manifests are in `k8s/`: namespace, configmap, secret (template only), persistent volume and claim, deployments, services, ingress and autoscaler. `k8s/deploy.sh` creates the real secret at deploy time and `k8s/demo.sh` shows persistence, self-healing and autoscaling.

```bash
kubectl get pods,deployments,services,ingress -n todo
```

## Jenkins

`Jenkinsfile` stages: Checkout, Install Dependencies, Build, Test, SonarQube Analysis, Docker Build, Trivy Scan, Docker Push, Deploy, post actions. The job builds `main`. Docker Push sends images to Amazon ECR. SonarQube Analysis, and the extra push to Docker Hub, need tokens stored on the CI server:

```bash
save-secret sonar_token        # SonarQube global analysis token
save-secret dockerhub_user
save-secret dockerhub_token
```

## GitHub Actions

`.github/workflows/ci-cd.yml`: lint, test, build, Docker build, Trivy scan, UI tests, image push, and deploy to AWS from `main`. Deployment uses a short-lived AWS role (secret `AWS_DEPLOY_ROLE`, variable `APP_INSTANCE_ID`). For Docker Hub add the variable `DOCKERHUB_USERNAME` and the secret `DOCKERHUB_TOKEN`.

## Monitoring and logging

Node Exporter, cAdvisor, API metrics and an HTTP probe feed Prometheus. Grafana shows CPU, memory, disk, containers, application status and logs. Alerts: `AppDown`, `HighCPU`. Promtail sends container logs to Loki.

## Security

- Trivy fails the pipeline on any critical image finding (`ci/trivy.sh`).
- SonarQube analysis: `sonar-project.properties`.
- Passwords are generated at deployment and never committed.
- Jenkins, SonarQube and Grafana allow view-only access without a login, behind the firewall.

## Testing

```bash
(cd app/backend && npm ci && npm run lint && npm test)
(cd app/frontend && npm ci && npm run lint && npm test)
bash tests/run-ui-tests.sh      # Selenium, Playwright and Pylenium on a throwaway copy
```

## Troubleshooting

| Problem | What to do |
|---|---|
| AWS sign-in fails with an expired token | Check the computer clock is synchronised |
| Servers unreachable | Your public IP changed; apply Terraform with the new `my_ip` |
| Trivy stops the build | Read `reports/`, update the base image or package |
| SonarQube or Docker Push stage skipped | The token is not stored on the CI server |
| Grafana blank in a headless browser | Set the browser locale to `en-US` |
