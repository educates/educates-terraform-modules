variable "educates_version" {
  description = "Version of the educates CLI to install, a 3.x release from 3.3.3"
  type        = string
  default     = "3.8.0"

  validation {
    condition = (
      can(regex("^3\\.", var.educates_version)) &&
      !can(regex("^3\\.([0-2]\\.|3\\.[0-2]($|-))", var.educates_version))
    )
    error_message = "educates_version must be a 3.x release from 3.3.3: earlier releases reject localKindCluster.registryMirrors, and Educates 4 needs the platform/educates-local module."
  }
}

variable "cluster_name" {
  description = "Name of the deployment, used for the default kubeconfig file name and for the kubeconfig's cluster, user and context"
  type        = string
}

variable "wildcard_domain" {
  description = "Wildcard domain for educates ingress (e.g. cluster-name.example.com)"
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

variable "vm_instance_id" {
  description = "ID GCE assigned to the VM, which changes when the VM is replaced. Every step then runs again, on the new VM"
  type        = string
  default     = null
}

variable "gcp_project" {
  description = "GCP project ID"
  type        = string
}

variable "dns_zone" {
  description = "Cloud DNS zone domain"
  type        = string
}

variable "api_server_address" {
  description = "Address on which the Kind API server should listen (use 0.0.0.0 for external access)"
  type        = string
  default     = "0.0.0.0"
}

variable "api_server_port" {
  description = "Fixed port for the Kind API server (must match the GCE firewall rule)"
  type        = number
  default     = 6443
}

variable "create_kubeconfig" {
  description = "Whether to fetch and save a kubeconfig for the cluster locally"
  type        = bool
  default     = true
}

variable "kubeconfig_file" {
  description = "Local path to write the kubeconfig. Defaults to <cluster_name>-kubeconfig in the current directory"
  type        = string
  default     = ""
}
