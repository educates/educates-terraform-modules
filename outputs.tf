output "educates" {
  value = {
    educates_version = var.educates_version
    cluster_name     = var.cluster_name
    wildcard_domain  = var.wildcard_domain
    kubeconfig_file  = var.create_kubeconfig ? local.kubeconfig_file : null
  }

  depends_on = [null_resource.install_educates]
}
