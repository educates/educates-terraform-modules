provider "google" {
  # project = var.project_id
  # region  = var.region
}

module "gce_for_local_educates" {
  source = "../../infrastructure/gce-for-local-educates"

  project_id    = var.project_id
  region        = var.region
  zone          = var.zone
  cluster_name  = var.cluster_name
  machine_type  = var.machine_type
  disk_size_gb  = var.disk_size_gb
  dns_zone_name = var.dns_zone_name
  TLD           = var.TLD
}

module "educates_local" {
  count = var.deploy_educates ? 1 : 0

  source = "../../platform/educates-local"

  educates_version   = var.educates_version
  kubernetes_version = var.kubernetes_version
  cluster_name       = var.cluster_name
  wildcard_domain    = "${var.cluster_name}.${var.TLD}"
  # Data dependency through outputs ensures VM + IAM are ready
  ssh_connection        = module.gce_for_local_educates.ssh_connection
  vm_instance_id        = module.gce_for_local_educates.gce.instance_id
  router_address        = module.gce_for_local_educates.gce.internal_ip
  service_account_email = module.gce_for_local_educates.gce.service_account_email
  gcp_project           = var.project_id
  dns_zone_name         = var.dns_zone_name

  acme_email        = var.acme_email
  acme_server       = var.acme_server
  acme_eab_key_id   = var.acme_eab_key_id
  acme_eab_hmac_key = var.acme_eab_hmac_key

  create_kubeconfig = var.create_kubeconfig
  kubeconfig_file   = var.kubeconfig_file
}
