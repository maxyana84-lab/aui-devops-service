# Monitoring (bonus 3)

- **Prometheus + Grafana** are installed by Terraform (`terraform/02-platform`, Helm chart
  `kube-prometheus-stack`, values in `terraform/02-platform/values/monitoring.yaml`).
- The service exposes Prometheus metrics at `/metrics` (`http_requests_total`,
  `http_request_duration_seconds`, plus Python process metrics).
- `k8s/servicemonitor.yaml` tells Prometheus to scrape the service every 15 seconds.
- Grafana is served over HTTPS at `https://grafana.<ingress-ip>.sslip.io`
  (user `admin`, password: `terraform output -raw grafana_admin_password`).

Useful PromQL queries for a dashboard:

| Panel | Query |
|-------|-------|
| Requests per second | `sum(rate(http_requests_total{namespace="devops"}[1m])) by (path)` |
| p95 latency | `histogram_quantile(0.95, sum(rate(http_request_duration_seconds_bucket{namespace="devops"}[5m])) by (le))` |
| Error rate | `sum(rate(http_requests_total{namespace="devops",status=~"5.."}[5m]))` |
| Pods (HPA) | `kube_deployment_status_replicas{namespace="devops",deployment="aui-devops-service"}` |
| CPU per pod | `sum(rate(container_cpu_usage_seconds_total{namespace="devops",container="app"}[1m])) by (pod)` |
