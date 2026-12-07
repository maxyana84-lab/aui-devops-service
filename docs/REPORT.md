# Delivery report

This report maps each requirement of the assignment to the code that implements it and to the evidence
from the running environment. Screenshots are in [`docs/screenshots/`](screenshots/).

**Environment:** GKE Standard cluster `aui-devops` in `europe-west1-b` on GCP. Public entry point
`34.140.226.24`, with Traefik ingress and Let's Encrypt certificates.

| Endpoint | URL |
|---|---|
| Application | https://app.34-140-226-24.sslip.io |
| Jenkins | https://jenkins.34-140-226-24.sslip.io |
| Grafana | https://grafana.34-140-226-24.sslip.io |

## Summary

| # | Requirement | Implementation | Evidence |
|---|---|---|---|
| 1 | Kubernetes cluster as IaC (Terraform, GCP) | [`terraform/01-gke`](../terraform/01-gke), [`terraform/02-platform`](../terraform/02-platform) | [state](state/), [14](screenshots/14-terraform-01-gke-outputs.jpg), [15](screenshots/15-terraform-02-platform-state.jpg) |
| 2 | Dockerfile for the service | [`app/Dockerfile`](../app/Dockerfile) | [02](screenshots/02-jenkins-app-ci-cd-console-unit-tests.jpg), [01](screenshots/01-jenkins-app-ci-cd-stage-view-green.jpg) (build & push stage) |
| 3 | Jenkins installed on the cluster | `helm_release.jenkins` in [`02-platform/main.tf`](../terraform/02-platform/main.tf), [`values/jenkins.yaml`](../terraform/02-platform/values/jenkins.yaml) | [01](screenshots/01-jenkins-app-ci-cd-stage-view-green.jpg), [07](screenshots/07-jenkins-app-scale-stage-view.jpg), [09](screenshots/09-jenkins-app-inject-file-stage-view.jpg) |
| 3a | CI/CD pipeline on PR merge to main: build, push to private Docker Hub repo, deploy to `devops` | [`jenkins/Jenkinsfile.cicd`](../jenkins/Jenkinsfile.cicd) | [16](screenshots/16-jenkins-app-ci-cd-auto-triggered-by-merge.jpg), [log](logs/app-ci-cd-9.log), [01](screenshots/01-jenkins-app-ci-cd-stage-view-green.jpg), [02](screenshots/02-jenkins-app-ci-cd-console-unit-tests.jpg), [04](screenshots/04-rest-root.jpg) |
| 3b | Pipeline: set replicas and image tag | [`jenkins/Jenkinsfile.scale`](../jenkins/Jenkinsfile.scale) | [log](logs/app-scale-2.log), [07](screenshots/07-jenkins-app-scale-stage-view.jpg), [08](screenshots/08-kubectl-pods-3-replicas.jpg) |
| 3c | Pipeline: inject a file into the pods, with content from a parameter | [`jenkins/Jenkinsfile.inject`](../jenkins/Jenkinsfile.inject) | [log](logs/app-inject-file-1.log), [09](screenshots/09-jenkins-app-inject-file-stage-view.jpg), [10](screenshots/10-rest-files-injected.jpg) |
| 4 | Service reachable over HTTPS only | [`k8s/ingress.yaml`](../k8s/ingress.yaml), [`values/traefik.yaml`](../terraform/02-platform/values/traefik.yaml), [`charts/cluster-issuer`](../terraform/02-platform/charts/cluster-issuer) | [03](screenshots/03-cloudshell-secret-patched-and-ingress.jpg), [04](screenshots/04-rest-root.jpg)–[06](screenshots/06-rest-items.jpg), [10](screenshots/10-rest-files-injected.jpg) |
| 5 | Kubernetes manifests | [`k8s/`](../k8s) | [08](screenshots/08-kubectl-pods-3-replicas.jpg), [11](screenshots/11-hpa-scaled-to-10.jpg) |
| 6 | REST calls to the service | [`app/app/main.py`](../app/app/main.py) | [04](screenshots/04-rest-root.jpg), [05](screenshots/05-rest-health.jpg), [06](screenshots/06-rest-items.jpg), [10](screenshots/10-rest-files-injected.jpg) |
| 7 | Security best practices | see [Security](#7-security-best-practices) | — |
| B1 | Bonus: dynamic Jenkins agents | [`jenkins/pod-templates/`](../jenkins/pod-templates) | [01](screenshots/01-jenkins-app-ci-cd-stage-view-green.jpg), [02](screenshots/02-jenkins-app-ci-cd-console-unit-tests.jpg) |
| B2 | Bonus: HPA + load test | [`k8s/hpa.yaml`](../k8s/hpa.yaml), [`loadtest/`](../loadtest) | [11](screenshots/11-hpa-scaled-to-10.jpg), [12](screenshots/12-hpa-back-to-3.jpg) |
| B3 | Bonus: monitoring | kube-prometheus-stack, [`k8s/servicemonitor.yaml`](../k8s/servicemonitor.yaml), [`monitoring/`](../monitoring) | [13](screenshots/13-grafana-cpu-peak.jpg) |

## 1. Infrastructure as code

The Terraform code is split into two stages, so that the Kubernetes and Helm providers only start once the cluster exists.

- **`terraform/01-gke`** creates:
  - the VPC and subnet with secondary ranges, a Cloud Router and Cloud NAT (the nodes are private);
  - a static ingress IP;
  - a least-privilege node service account;
  - the zonal GKE Standard cluster, with Workload Identity, Dataplane V2 (network policies) and shielded nodes;
  - an autoscaling node pool (e2-standard-4, 1–2 nodes, sized to the free-trial quota of 8 vCPU).
- **`terraform/02-platform`** installs with Helm: Traefik, cert-manager and the Let's Encrypt
  ClusterIssuer, Jenkins (configured as code with JCasC and Job DSL), and kube-prometheus-stack. It also creates the `devops` and `jenkins` namespaces, and the
  `jenkins-deployer` service account with a Role limited to the `devops` namespace.

Evidence:

- [14-terraform-01-gke-outputs](screenshots/14-terraform-01-gke-outputs.jpg) shows the `terraform output` of stage 1:
  the cluster name, zone, ingress IP and hosts.
- [15-terraform-02-platform-state](screenshots/15-terraform-02-platform-state.jpg) shows `terraform state list` with all
  resources of both stages. Sensitive outputs (admin passwords) are masked by Terraform.

**State files** ([`docs/state/`](state/)):

- `01-gke.tfstate.redacted.json` and `02-platform.tfstate.redacted.json` are the real state files exported from the
  running environment. Secret attributes (generated admin passwords and their hashes, the provider access token, Helm
  `values`/`set_sensitive`, cluster certificates) and the ACME e-mail are replaced with `REDACTED`.
- `01-gke-show.txt` and `02-platform-show.txt` hold `terraform show` output for both stages, in readable form (Terraform masks sensitive values itself).

The live state uses a local backend in Cloud Shell. In a team setup it belongs in a versioned GCS bucket (`backend "gcs"`).

## 2. Dockerfile

[`app/Dockerfile`](../app/Dockerfile) builds the image in two stages:

- a builder stage installs wheels into a virtualenv;
- the runtime stage is `python:3.12-slim` with only the virtualenv and the app code.

It runs as a non-root user (UID 10001), exposes port 8080, and has a `HEALTHCHECK`. `.dockerignore` keeps tests and caches out of the build context.
Dependencies are pinned in `requirements.txt`. The image is built in-cluster with rootless BuildKit, so no Docker daemon or privileged pods are needed.

## 3. Jenkins pipelines

Jenkins runs in the `jenkins` namespace and is configured entirely as code. The jobs `app-ci-cd`,
`app-scale` and `app-inject-file` are created by Job DSL from this repository. Credentials are Kubernetes secrets,
read by the kubernetes-credentials-provider plugin. None are stored in Jenkins or in Git.

### 3a. CI/CD: `app-ci-cd`

- **Trigger:** a GitHub webhook to the Generic Webhook Trigger. The job runs only for `pull_request` events with
  `action=closed`, `merged=true` and base branch `main`, and the webhook token is checked.
- **Stages:** Checkout, unit tests (pytest), build and push of `maxyana/aui-devops-service:<build>-<sha>` to the
  **private** Docker Hub repository, deploy to the `devops` namespace (manifests with the image tag substituted,
  `kubectl rollout status`), then a smoke test over HTTPS.
- [16](screenshots/16-jenkins-app-ci-cd-auto-triggered-by-merge.jpg) shows builds #10 and #11 started automatically by
  the webhook when PRs 5 and 6 were merged into `main`. #10 failed its smoke test while old pods were terminating.
  PR 6 fixed that with a `preStop` delay and a stricter smoke test, and #11 is green end to end.
- [01](screenshots/01-jenkins-app-ci-cd-stage-view-green.jpg) shows the stage view: all stages are green.
- [02](screenshots/02-jenkins-app-ci-cd-console-unit-tests.jpg) shows the console output of the unit tests stage.
- [04](screenshots/04-rest-root.jpg) shows `/`, which returns the deployed `version` (`<build>-<sha>`) and the pod name.

### 3b. Scale and image tag: `app-scale`

- **Parameters:** `REPLICAS` and `IMAGE_TAG` (empty means keep the current one).
- The job validates the input and updates the image (optional). It then sets the HPA `minReplicas` to `REPLICAS`, so the HPA does not
  scale it back, scales the deployment, and checks the rollout.
- [07](screenshots/07-jenkins-app-scale-stage-view.jpg) shows a successful run with `REPLICAS=3`.
- [08](screenshots/08-kubectl-pods-3-replicas.jpg) shows `kubectl get pods`: 3 pods running.

### 3c. Inject a file: `app-inject-file`

- **Parameters:** `FILE_NAME`, `FILE_CONTENT` (multi-line) and `RESTART_PODS`.
- The job validates the file name and patches the `injected-files` ConfigMap, which is mounted read-only at
  `/app/injected` in every pod. It then waits for the kubelet to sync, or restarts the pods, and checks the file inside each pod.
- [09](screenshots/09-jenkins-app-inject-file-stage-view.jpg) shows a successful run.
- [10](screenshots/10-rest-files-injected.jpg) shows `GET /files`, which lists `message.txt`.

## 4. HTTPS

- Traefik redirects port 80 to 443 for every route. The app ingress uses only the `websecure` entrypoint and has
  a TLS section.
- cert-manager issues Let's Encrypt certificates (HTTP-01) for the app, Jenkins and Grafana hosts.
- [03](screenshots/03-cloudshell-secret-patched-and-ingress.jpg) shows the ingress on ports 80/443 with the public IP.
- Screenshots [04](screenshots/04-rest-root.jpg)–[06](screenshots/06-rest-items.jpg) and [10](screenshots/10-rest-files-injected.jpg)
  were taken over `https://`.

## 5. Kubernetes manifests

| File | Purpose |
|---|---|
| [`deployment.yaml`](../k8s/deployment.yaml) | App deployment: probes, resources, restricted security context, read-only root FS, ConfigMap volume |
| [`service.yaml`](../k8s/service.yaml) | ClusterIP service |
| [`ingress.yaml`](../k8s/ingress.yaml) | HTTPS ingress with cert-manager annotation |
| [`hpa.yaml`](../k8s/hpa.yaml) | CPU-based autoscaling (60%) |
| [`pdb.yaml`](../k8s/pdb.yaml) | PodDisruptionBudget |
| [`networkpolicy.yaml`](../k8s/networkpolicy.yaml) | Ingress only from Traefik and Prometheus |
| [`servicemonitor.yaml`](../k8s/servicemonitor.yaml) | Prometheus scraping of `/metrics` |

## 6. REST evidence

- [04-rest-root](screenshots/04-rest-root.jpg) shows `GET /`: the service name, version and pod.
- [05-rest-health](screenshots/05-rest-health.jpg) shows `GET /health`.
- [06-rest-items](screenshots/06-rest-items.jpg) shows `GET /items`.
- [10-rest-files-injected](screenshots/10-rest-files-injected.jpg) shows `GET /files`.

## 7. Security best practices

- **Cluster:**
  - private nodes, with egress through Cloud NAT;
  - a dedicated least-privilege node service account;
  - Workload Identity;
  - shielded nodes and auto-upgrade;
  - network policies (Dataplane V2).
- **Workloads:**
  - non-root UID;
  - `runAsNonRoot`, `allowPrivilegeEscalation: false` and all capabilities dropped;
  - seccomp `RuntimeDefault`;
  - read-only root filesystem;
  - resource requests and limits;
  - the service account token is not mounted;
  - a NetworkPolicy and a PDB.
- **CI/CD:**
  - the Jenkins controller has 0 executors, and builds run in short-lived agent pods;
  - images are built with rootless BuildKit and no privileged containers;
  - the deployer service account has RBAC rights only in `devops`;
  - secrets live in Kubernetes secrets, never in Git;
  - the webhook is protected by a token and by event filters;
  - the Docker Hub repository is private and uses an access token, not a password.
- **Edge:** HTTPS only, with automatic certificates; Jenkins and Grafana sit behind TLS with generated admin passwords.
- **Supply chain:** pinned versions for Terraform providers, Helm charts, base images and Python packages.

## Bonus

- **Dynamic agents:** each build runs in a new Kubernetes pod defined in
  [`jenkins/pod-templates/`](../jenkins/pod-templates): jnlp plus python, BuildKit and kubectl containers. The pod is removed after the build.
- **HPA and load test:** the k6 job ([`loadtest/k6-job.yaml`](../loadtest/k6-job.yaml)) drove CPU to 213% of
  the target, and the HPA scaled to 10 replicas ([11](screenshots/11-hpa-scaled-to-10.jpg)). After the test it
  scaled back to 3 ([12](screenshots/12-hpa-back-to-3.jpg)).
- **Monitoring:** kube-prometheus-stack (Prometheus, Grafana, Alertmanager), with a ServiceMonitor for the app metrics.
  [13](screenshots/13-grafana-cpu-peak.jpg) shows the CPU peak of the `devops` pods during the load test.

## Run logs

Full console output of the verified pipeline runs, exported from Jenkins (`consoleText`), is in [`docs/logs/`](logs/).
Credentials are masked by Jenkins (`********`):

| Pipeline | Build | Log | Result |
|---|---|---|---|
| app-ci-cd | #9 | [app-ci-cd-9.log](logs/app-ci-cd-9.log) | SUCCESS |
| app-scale | #2 (`REPLICAS=3`) | [app-scale-2.log](logs/app-scale-2.log) | SUCCESS |
| app-inject-file | #1 (`message.txt`) | [app-inject-file-1.log](logs/app-inject-file-1.log) | SUCCESS |
