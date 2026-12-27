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
