# ---------------------------------------------------------------------------
# Traefik: ingress controller on the static IP. HTTP only redirects to HTTPS
# (Let's Encrypt HTTP-01 challenges are allowed to bypass the redirect).
# ingress-nginx was retired by the Kubernetes project in March 2026, so we
# use Traefik instead.
# ---------------------------------------------------------------------------
resource "helm_release" "traefik" {
  name             = "traefik"
  namespace        = "traefik"
  create_namespace = true
  repository       = "https://traefik.github.io/charts"
  chart            = "traefik"
  version          = "43.1.0"

  values = [templatefile("${path.module}/values/traefik.yaml", {
    ingress_ip = data.google_compute_address.ingress.address
  })]
}

# ---------------------------------------------------------------------------
# cert-manager: issues free TLS certificates from Let's Encrypt.
# ---------------------------------------------------------------------------
resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  namespace        = "cert-manager"
  create_namespace = true
  repository       = "https://charts.jetstack.io"
  chart            = "cert-manager"
  version          = "v1.21.3"

  set = [{
    name  = "crds.enabled"
    value = "true"
  }]
}

# The ClusterIssuer is a CRD object, so it is installed with a tiny local
# chart once cert-manager (and its CRDs) exist.
resource "helm_release" "cluster_issuer" {
  name      = "letsencrypt-issuer"
  namespace = "cert-manager"
  chart     = "${path.module}/charts/cluster-issuer"

  set = [{
    name  = "email"
    value = var.letsencrypt_email
  }]

  depends_on = [helm_release.cert_manager, helm_release.traefik]
}

# ---------------------------------------------------------------------------
# Namespaces + RBAC: Jenkins agents may only touch the `devops` namespace.
# ---------------------------------------------------------------------------
resource "kubernetes_namespace_v1" "devops" {
  metadata {
    name = "devops"
    labels = {
      "pod-security.kubernetes.io/enforce" = "restricted"
    }
  }
}

resource "kubernetes_namespace_v1" "jenkins" {
  metadata {
    name = "jenkins"
  }
}

resource "kubernetes_service_account_v1" "deployer" {
  metadata {
    name      = "jenkins-deployer"
    namespace = kubernetes_namespace_v1.jenkins.metadata[0].name
  }
}

resource "kubernetes_role_v1" "deployer" {
  metadata {
    name      = "jenkins-deployer"
    namespace = kubernetes_namespace_v1.devops.metadata[0].name
  }

  rule {
    api_groups = ["", "apps", "autoscaling", "networking.k8s.io", "policy", "monitoring.coreos.com"]
    resources = [
      "deployments", "deployments/scale", "replicasets", "pods", "pods/log", "services",
      "configmaps", "ingresses", "horizontalpodautoscalers", "poddisruptionbudgets",
      "networkpolicies", "servicemonitors", "events",
    ]
    verbs = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }

  # Needed to create the image pull secret for the private Docker Hub repo.
  rule {
    api_groups = [""]
    resources  = ["secrets"]
    verbs      = ["get", "create", "update", "patch"]
  }

  rule {
    api_groups = ["cert-manager.io"]
    resources  = ["certificates"]
    verbs      = ["get", "list", "watch"]
  }
}

resource "kubernetes_role_binding_v1" "deployer" {
  metadata {
    name      = "jenkins-deployer"
    namespace = kubernetes_namespace_v1.devops.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role_v1.deployer.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.deployer.metadata[0].name
    namespace = kubernetes_namespace_v1.jenkins.metadata[0].name
  }
}

# ---------------------------------------------------------------------------
# Jenkins (HTTPS via Traefik + cert-manager), dynamic Kubernetes agents,
# jobs created from code (JCasC + Job DSL).
# ---------------------------------------------------------------------------
resource "random_password" "jenkins_admin" {
  length  = 20
  special = false
}

resource "helm_release" "jenkins" {
  name       = "jenkins"
  namespace  = kubernetes_namespace_v1.jenkins.metadata[0].name
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = "5.14.10"
  timeout    = 900

  values = [templatefile("${path.module}/values/jenkins.yaml", {
    jenkins_host   = local.jenkins_host
    app_host       = local.app_host
    git_repo_url   = var.git_repo_url
    dockerhub_repo = var.dockerhub_repo
  })]

  set_sensitive = [{
    name  = "controller.admin.password"
    value = random_password.jenkins_admin.result
  }]

  depends_on = [helm_release.cluster_issuer, kubernetes_role_binding_v1.deployer]
}

# ---------------------------------------------------------------------------
# Monitoring (bonus): Prometheus + Grafana. Prometheus scrapes the service's
# /metrics through a ServiceMonitor defined in k8s/.
# ---------------------------------------------------------------------------
resource "random_password" "grafana_admin" {
  length  = 20
  special = false
}

resource "helm_release" "monitoring" {
  count            = var.enable_monitoring ? 1 : 0
  name             = "monitoring"
  namespace        = "monitoring"
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "94.5.0"
  timeout          = 900

  values = [templatefile("${path.module}/values/monitoring.yaml", {
    grafana_host = local.grafana_host
  })]

  set_sensitive = [{
    name  = "grafana.adminPassword"
    value = random_password.grafana_admin.result
  }]

  depends_on = [helm_release.cluster_issuer]
}
