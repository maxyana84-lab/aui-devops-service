output "cluster_name" {
  value = google_container_cluster.this.name
}

output "cluster_location" {
  value = google_container_cluster.this.location
}

output "ingress_ip" {
  description = "Static IP of the HTTPS load balancer"
  value       = google_compute_address.ingress.address
}

output "app_host" {
  value = "app.${replace(google_compute_address.ingress.address, ".", "-")}.sslip.io"
}

output "jenkins_host" {
  value = "jenkins.${replace(google_compute_address.ingress.address, ".", "-")}.sslip.io"
}

output "get_credentials_command" {
  value = "gcloud container clusters get-credentials ${google_container_cluster.this.name} --zone ${var.zone} --project ${var.project_id}"
}
