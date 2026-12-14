output "gce" {
  value     = module.gce_for_local_educates.gce
  sensitive = true
}

output "ssh_connection" {
  value = {
    host = module.gce_for_local_educates.ssh_connection.host
    user = module.gce_for_local_educates.ssh_connection.user
  }
  sensitive = true
}

output "educates" {
  value = var.deploy_educates ? module.educates_local[0].educates : null
}

output "kubeconfig_file" {
  value       = var.deploy_educates && var.create_kubeconfig ? module.educates_local[0].educates.kubeconfig_file : null
  description = "Local path to the generated kubeconfig file"
}
