variable "educates_version" {
  description = "Version of the educates CLI to install, 4.0.0-alpha.15 or later"
  type        = string
  default     = "4.0.0-alpha.16"

  validation {
    condition = (
      can(regex("^([4-9]|[1-9][0-9]+)\\.", var.educates_version)) &&
      !can(regex("^4\\.0\\.0-alpha\\.([0-9]|1[0-4])$", var.educates_version))
    )
    error_message = "educates_version must be 4.0.0-alpha.15 or later: this module writes the configuration kinds and router files of that CLI."
  }
}

variable "cluster_name" {
  description = "Name of the deployment, used for the default kubeconfig file name and for the kubeconfig's cluster, user and context"
  type        = string
}

variable "wildcard_domain" {
  description = "Ingress domain of Educates, whose wildcard DNS record points at the VM (e.g. cluster-name.example.com)"
  type        = string
}

variable "ssh_connection" {
  description = "SSH connection details to the GCE VM"
  type = object({
    host        = string
    user        = string
    private_key = string
  })
  sensitive = true
}

variable "router_address" {
  description = "IP address of a network interface of the VM, on which the router publishes ports 80, 443 and 6443: the VM's internal IP address"
  type        = string
}

variable "vm_instance_id" {
  description = "ID GCE assigned to the VM, which changes when the VM is replaced. Every step then runs again, on the new VM"
  type        = string
  default     = null
}

variable "gcp_project" {
  description = "GCP project ID holding the Cloud DNS zone"
  type        = string
}

variable "dns_zone_name" {
  description = "Name of the Cloud DNS managed zone holding the ingress domain. Empty lets cert-manager find the zone itself"
  type        = string
  default     = ""
}

variable "service_account_email" {
  description = "Email of the VM's service account, which cert-manager signs in to Cloud DNS as through the GCE metadata server"
  type        = string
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

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]*$", var.acme_eab_hmac_key))
    error_message = "acme_eab_hmac_key must be base64url without padding: in standard base64, replace each + with - and each / with _, and remove any = at the end."
  }
}

variable "kubernetes_version" {
  description = "Kubernetes version of the Kind cluster, as 'educates local cluster create --kubernetes-version' takes it. Empty means the CLI's default"
  type        = string
  default     = ""
}

variable "registry_mirrors" {
  description = "Pull-through registry mirrors every local cluster on the VM pulls through"
  type = list(object({
    mirror = string
    url    = optional(string)
  }))
  default = [
    { mirror = "ghcr.io" },
    { mirror = "docker.io", url = "registry-1.docker.io" },
    { mirror = "reg.kyverno.io" },
    { mirror = "registry.k8s.io" },
  ]
}

variable "deploy_timeout" {
  description = "How long the deploy waits for each platform resource to be ready, issuing the wildcard certificate included"
  type        = string
  default     = "15m"
}

variable "create_kubeconfig" {
  description = "Whether to fetch and save a kubeconfig for the cluster locally"
  type        = bool
  default     = true
}

variable "kubeconfig_file" {
  description = "Local path to write the kubeconfig. Defaults to <cluster_name>-kubeconfig in the root module's directory"
  type        = string
  default     = ""
}
