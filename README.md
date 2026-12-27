# Task Board: DevOps semester project

A 3-tier to-do application.

| Tier | Technology |
|---|---|
| Frontend | HTML, CSS, JavaScript on Nginx |
| Backend | Node.js, Express |
| Database | PostgreSQL |

## Run with Docker Compose

1. Copy `.env.example` to `.env` and fill in the four values.
2. `docker compose up -d --build`
3. Open `http://localhost:8080` and log in with `APP_USER` and `APP_PASSWORD`.

## Run the backend tests

    cd app/backend
    npm ci
    npm test

## Deploy to AWS

Needs Terraform, the AWS CLI (signed in), Git Bash and Python.

1. Create an SSH key: `ssh-keygen -t ed25519 -f ~/.ssh/devops-todo`
2. Create the servers:
   `terraform -chdir=infra/terraform init` then
   `terraform -chdir=infra/terraform apply -state="$HOME/.devops-todo/terraform.tfstate" -var "my_ip=<your IP>" -var "public_key_path=$HOME/.ssh/devops-todo.pub"`
3. Install the tools and start the app with Ansible: `bash infra/configure.sh`
4. Open `http://<app server IP>:8080`. The login is in `/opt/todo/.env` on the app server.
