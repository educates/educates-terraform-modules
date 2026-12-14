variable "educates_version" {
  description = "Version of the educates CLI to install"
  type        = string
  default     = "3.3.2"
}

variable "cluster_name" {
  description = "Name for the Kind cluster"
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
