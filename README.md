# AUI DevOps Assignment

A small REST API service, containerized and deployed to Kubernetes (GKE) with Terraform and Jenkins.

## Repository layout

| Path | What it contains |
|------|------------------|
| `app/` | Python/FastAPI REST service, tests, `Dockerfile` |
| `terraform/` | IaC: `01-gke` (network + cluster), `02-platform` (Traefik, cert-manager, Jenkins, monitoring) |
| `k8s/` | Kubernetes manifests for the `devops` namespace |
| `jenkins/` | The three pipelines and agent pod templates |
| `monitoring/` | Monitoring notes and queries (bonus) |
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

## Architecture

```
GitHub (PR merged) --webhook--> Jenkins (HTTPS) --dynamic agent pod-->
   pytest -> BuildKit (rootless) -> private Docker Hub -> kubectl apply -> namespace `devops`

Internet --HTTPS--> GCP LB (static IP) --> Traefik --> app / Jenkins / Grafana
                                            (Let's Encrypt certs via cert-manager, HTTP -> HTTPS redirect)
```

- **Infrastructure (Terraform, GCP):** `terraform/01-gke` creates a VPC, subnet, Cloud NAT, a static IP,
  a least-privilege node service account and a zonal GKE Standard cluster (private nodes,
  Workload Identity, shielded nodes, Dataplane V2 for NetworkPolicy, autoscaling node pool).
  `terraform/02-platform` installs Traefik, cert-manager + Let's Encrypt issuer, Jenkins and
  kube-prometheus-stack with Helm, plus the `devops` namespace and RBAC for Jenkins.
- **HTTPS only:** Traefik redirects port 80 to 443; every Ingress is bound to the `websecure`
  entry point with a Let's Encrypt certificate. Host names use `sslip.io`
  (`app.<ip>.sslip.io`), so no domain purchase is needed.
- **Jenkins:** configured as code (JCasC). The three jobs are created by Job DSL from the
  Jenkinsfiles in `jenkins/`. The controller has 0 executors: every build runs in a
  dynamic Kubernetes agent pod (bonus 1) under the `jenkins-deployer` service account,
  which can only touch the `devops` namespace.

## Pipelines

| Job | File | What it does |
|-----|------|--------------|
| `app-ci-cd` | `jenkins/Jenkinsfile.cicd` | Triggered by a GitHub webhook when a PR is merged into `main`. Runs tests, builds the image with rootless BuildKit, pushes `<repo>:<build>-<sha>` to private Docker Hub, deploys to `devops`, smoke-tests over HTTPS. |
| `app-scale` | `jenkins/Jenkinsfile.scale` | Parameters `REPLICAS` and optional `IMAGE_TAG`. Updates the image, moves the HPA minimum and scales the deployment. |
| `app-inject-file` | `jenkins/Jenkinsfile.inject` | Parameters `FILE_NAME` and `FILE_CONTENT`. Stores the file in the `injected-files` ConfigMap mounted at `/app/injected` in every pod, then verifies it through `GET /files/<name>`. |

## Security practices

- Non-root container (UID 10001), read-only root filesystem, all capabilities dropped,
  seccomp `RuntimeDefault`; the `devops` namespace enforces the Pod Security `restricted` profile.
- NetworkPolicy: only Traefik and Prometheus can reach the pods.
- Private GKE nodes behind Cloud NAT, dedicated node service account (no default Editor SA).
- Secrets (Docker Hub token, webhook token) are created with `kubectl` and read by the
  Kubernetes Credentials Provider plugin: they never go to Git or Terraform state.
- Images are built without Docker-in-Docker or privileged containers (rootless BuildKit).
- Parameters of pipelines B and C are validated; file content never passes through the shell.

## Bonus

- **Dynamic agents:** `jenkins/pod-templates/`.
- **Autoscaling + load test:** `k8s/hpa.yaml` (CPU 60 %, 2-10 pods) and `loadtest/` (k6).
- **Monitoring:** Prometheus + Grafana, see `monitoring/README.md`.

## How to run it

Step-by-step guides (in Russian): `docs/01-accounts-ru.md`, `docs/02-gcp-ru.md`.

## Status

- [x] Service + tests, Dockerfile
- [x] Terraform code (GKE + platform)
- [x] Kubernetes manifests, Jenkins pipelines, load test, monitoring config
- [x] Applied in GCP: all three pipelines green, HTTPS, HPA load test, monitoring
- [x] Evidence: [docs/REPORT.md](docs/REPORT.md) maps every requirement to code and [screenshots](docs/screenshots/)
- [x] Terraform state (secrets redacted) in [docs/state/](docs/state/) and pipeline console logs in [docs/logs/](docs/logs/)
