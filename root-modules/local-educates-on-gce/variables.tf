###
# GCE Configuration for Local Educates
###

variable "project_id" {
  description = "GCP project"
  type        = string
}

variable "region" {
  description = "GCP region"
  type        = string
}

variable "zone" {
  description = "GCP zone for the compute instance. Defaults to first zone in the region"
  type        = string
  default     = ""
}

variable "cluster_name" {
  description = "Name used for resources and DNS records"
  type        = string
}

variable "machine_type" {
  description = "GCE machine type for the compute instance"
  type        = string
  default     = "e2-standard-4"
}

variable "disk_size_gb" {
  description = "Boot disk size in GB"
  type        = number
  default     = 100
}

variable "dns_zone_name" {
  description = "Name of an existing Cloud DNS managed zone"
  type        = string
}

##
# Configuration for the Educates Installer
##
variable "deploy_educates" {
  description = "Whether to deploy/install Educates platform onto the VM"
  type        = bool
  default     = true
}

variable "educates_version" {
  description = "Educates version to use, 4.0.0-alpha.15 or later"
  type        = string
  default     = "4.0.0-alpha.16"
}

variable "kubernetes_version" {
  description = "Kubernetes version of the Kind cluster. Empty means the educates CLI's default"
  type        = string
  default     = ""
}

variable "acme_email" {
  description = "Email address registered with the ACME server that issues the wildcard certificate"
  type        = string
}

variable "acme_server" {
  description = "ACME directory URL. Empty means Let's Encrypt production; use https://acme-staging-v02.api.letsencrypt.org/directory for repeated test runs"
  type        = string
  default     = ""
}

variable "acme_eab_key_id" {
  description = "Key ID of the external account binding credentials an ACME provider such as ZeroSSL requires. Needs acme_server, acme_eab_hmac_key and Educates 4.0.0-alpha.16 or later"
  type        = string
  default     = ""
}

variable "acme_eab_hmac_key" {
  description = "HMAC key of the external account binding credentials, encoded as base64url without padding"
  type        = string
  default     = ""
  sensitive   = true
}

variable "TLD" {
  description = "Top Level Domain to use for services deployed in the cluster (cluster_name will be prepended for final wildcard_domain)"
  type        = string
}

variable "create_kubeconfig" {
  description = "Whether to fetch and save a kubeconfig for the cluster locally"
  type        = bool
  default     = true
}

variable "kubeconfig_file" {
  description = "Local path to write the kubeconfig. Defaults to <cluster_name>-kubeconfig"
  type        = string
  default     = ""
}
