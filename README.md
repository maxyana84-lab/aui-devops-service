# AUI DevOps Assignment

A small REST API service, containerized and deployed to Kubernetes (GKE) with Terraform and Jenkins.

## Repository layout

| Path | What it contains |
|------|------------------|
| `app/` | Python/FastAPI REST service, tests, `Dockerfile` |
| `terraform/` | IaC for the GKE cluster and network (GCP) |
| `k8s/` | Kubernetes manifests for the `devops` namespace |
| `jenkins/` | Jenkins deployment and the three pipelines |
| `monitoring/` | Prometheus/Grafana setup (bonus) |
| `loadtest/` | Load test for the HPA (bonus) |
| `docs/` | Run logs, screenshots, setup notes |

## The service

| Method | Path | Description |
|--------|------|-------------|
| GET | `/` | Service name, version (image tag), pod name |
| GET | `/health`, `/ready` | Liveness / readiness probes |
| GET | `/metrics` | Prometheus metrics |
| GET/POST | `/items` | List / create items (in memory) |
| GET/DELETE | `/items/{id}` | Read / delete an item |
| GET | `/files`, `/files/{name}` | Files injected into the pod by pipeline C |

### Run locally

```bash
cd app
pip install -r requirements-dev.txt
pytest -q
uvicorn app.main:app --port 8080
```

### Build and run the container

```bash
cd app
docker build -t aui-devops-service:local --build-arg APP_VERSION=local .
docker run --rm -p 8080:8080 aui-devops-service:local
curl http://localhost:8080/health
```

The image is multi-stage, based on `python:3.12-slim`, runs as a non-root user (UID 10001) and has a `HEALTHCHECK`.

## Status

- [x] Service + tests
- [x] Dockerfile
- [ ] Terraform: GKE cluster
- [ ] Jenkins over HTTPS + pipelines A, B, C
- [ ] Service over HTTPS in `devops` namespace
- [ ] Bonus: dynamic agents, HPA + load test, monitoring
