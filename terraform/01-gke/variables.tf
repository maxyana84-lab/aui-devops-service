variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "GCP region"
  type        = string
  default     = "europe-west1"
}

variable "zone" {
  description = "GCP zone for the zonal GKE cluster (one zonal cluster's control plane is covered by the GKE free tier)"
  type        = string
  default     = "europe-west1-b"
}

variable "cluster_name" {
  description = "GKE cluster name"
  type        = string
  default     = "aui-devops"
}

variable "node_machine_type" {
  description = "Machine type for worker nodes"
  type        = string
  default     = "e2-standard-4"
}

variable "node_count_min" {
  type    = number
  default = 1
}

variable "node_count_max" {
  type    = number
  default = 3
}

variable "master_authorized_cidrs" {
  description = "CIDRs allowed to reach the Kubernetes API. Restrict to your own IP (x.x.x.x/32) for better security."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
