output "jenkins_url" {
  value = "https://${local.jenkins_host}"
}

output "app_url" {
  value = "https://${local.app_host}"
}

output "grafana_url" {
  value = var.enable_monitoring ? "https://${local.grafana_host}" : null
}

output "jenkins_admin_password" {
  value     = random_password.jenkins_admin.result
  sensitive = true
}

output "grafana_admin_password" {
  value     = random_password.grafana_admin.result
  sensitive = true
}
