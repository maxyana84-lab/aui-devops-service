variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-west1"
}

variable "zone" {
  type    = string
  default = "europe-west1-b"
}

variable "cluster_name" {
  type    = string
  default = "aui-devops"
}

variable "letsencrypt_email" {
  description = "E-mail for Let's Encrypt expiry notices"
  type        = string
}

variable "git_repo_url" {
  description = "Git repository with the Jenkinsfiles"
  type        = string
  default     = "https://github.com/maxyana84-lab/aui-devops-service.git"
}

variable "dockerhub_repo" {
  description = "Private Docker Hub repository, e.g. mydockerid/aui-devops-service"
  type        = string
}

variable "enable_monitoring" {
  description = "Install kube-prometheus-stack (Prometheus + Grafana)"
  type        = bool
  default     = true
}
