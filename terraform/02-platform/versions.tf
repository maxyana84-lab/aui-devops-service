terraform {
  required_version = ">= 1.6"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# Connect to the cluster created by ../01-gke
data "google_client_config" "current" {}

data "google_container_cluster" "this" {
  name     = var.cluster_name
  location = var.zone
}

data "google_compute_address" "ingress" {
  name   = "${var.cluster_name}-ingress-ip"
  region = var.region
}

locals {
  k8s_host  = "https://${data.google_container_cluster.this.endpoint}"
  k8s_ca    = base64decode(data.google_container_cluster.this.master_auth[0].cluster_ca_certificate)
  ip_dashed = replace(data.google_compute_address.ingress.address, ".", "-")

  jenkins_host = "jenkins.${local.ip_dashed}.sslip.io"
  grafana_host = "grafana.${local.ip_dashed}.sslip.io"
  app_host     = "app.${local.ip_dashed}.sslip.io"
}

provider "kubernetes" {
  host                   = local.k8s_host
  cluster_ca_certificate = local.k8s_ca
  token                  = data.google_client_config.current.access_token
}

provider "helm" {
  kubernetes = {
    host                   = local.k8s_host
    cluster_ca_certificate = local.k8s_ca
    token                  = data.google_client_config.current.access_token
  }
}
