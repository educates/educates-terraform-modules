# Local Educates 3 on GCE

Reference root module that deploys Educates 3 on a Google Compute Engine VM
running a Kind cluster, with the `educates` CLI, a 3.x release from 3.3.3. It
shares the VM, network and DNS of the
[`local-educates-on-gce`](../local-educates-on-gce/) root module, which deploys
Educates 4, and differs only in the platform module it uses,
[`platform/educates-local-v3`](../../platform/educates-local-v3/).

## Architecture

```
                    ┌─────────────────────────────────────┐
                    │   GCE VM (Ubuntu + Docker)          │
                    │                                     │
                    │   ┌─────────────────────────────┐   │
  *.cluster.TLD ──► │   │   Kind cluster              │   │
  (static IP,       │   │   Educates platform         │   │
   ports 80, 443,   │   │   Contour (host ports)      │   │
   6443)            │   │   cert-manager, external-dns│   │
                    │   │   Kyverno                   │   │
                    │   └─────────────────────────────┘   │
                    └─────────────────────────────────────┘
```

## What this module creates

1. **Infrastructure** (`infrastructure/gce-for-local-educates`):
   - A GCE VM with Docker, a static IP address, a VPC and firewall rules
   - A wildcard DNS record in an existing Cloud DNS zone
   - A service account for the VM with `roles/dns.admin`

2. **Platform** (`platform/educates-local-v3`):
   - Installs the `educates` CLI on the VM
   - Runs `educates create-cluster` to create a Kind cluster with Educates
   - Issues a wildcard certificate from Let's Encrypt, by ACME DNS01 on Cloud
     DNS, with cert-manager signed in as the VM's service account through the
     GCE metadata server
   - Saves a kubeconfig for the cluster locally

## Prerequisites

- A GCP project with Compute Engine and Cloud DNS APIs enabled
- An existing Cloud DNS managed zone for your domain
- Terraform >= 1.5.0
- `ssh` locally, to fetch the kubeconfig

## Login to gcloud with gcloud CLI

```
gcloud auth application-default login
```

## Configuration

Create a file named `main.tfvars`:

```hcl
project_id      = "my-gcp-project"
region          = "us-central1"
cluster_name    = "my-educates"
dns_zone_name   = "my-dns-zone"
TLD             = "educates.example.com"
```

Educates is served at `*.my-educates.educates.example.com`.

### Optional configuration

```hcl
zone              = "us-central1-a"    # Default: first zone of the region
machine_type      = "e2-standard-4"    # Default, x86 or Arm
disk_size_gb      = 100                # Default
deploy_educates   = true               # Default
educates_version  = "3.8.0"            # Default, a 3.x release from 3.3.3
api_server_port   = 6443               # Default
create_kubeconfig = true               # Default
kubeconfig_file   = "./my-kubeconfig"  # Default: <cluster_name>-kubeconfig
```

Let's Encrypt production issues at most five certificates for the same set of
names in seven days, so repeated create and destroy cycles of one deployment
need a different `cluster_name` once those run out.

## How to run

### Create

```
terraform init
terraform apply -var-file main.tfvars
```

The install script's output is kept on the VM in `~/educates/install.log`.

### Use the cluster

```
kubectl --kubeconfig $(terraform output -raw kubeconfig_file) get nodes
```

The kubeconfig reaches the Kind API server on `api_server_port` of the VM's
external IP address, with TLS verification turned off. Its context is named
after `cluster_name`.

### Connect via SSH

```
terraform state pull | jq -r '.. | select(.private_key_pem? != null) | .private_key_pem' > /tmp/educates-ssh-key
chmod 600 /tmp/educates-ssh-key

ssh -i /tmp/educates-ssh-key educates@$(terraform output -json ssh_connection | jq -r '.host')
```

### Destroy

```
terraform destroy -var-file main.tfvars
```

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_google"></a> [google](#requirement\_google) | 8.12.0 |
| <a name="requirement_local"></a> [local](#requirement\_local) | ~> 2.5 |
| <a name="requirement_null"></a> [null](#requirement\_null) | ~> 3.2 |
| <a name="requirement_tls"></a> [tls](#requirement\_tls) | 4.1.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_gce_for_local_educates"></a> [gce\_for\_local\_educates](#module\_gce\_for\_local\_educates) | ../../infrastructure/gce-for-local-educates | n/a |
| <a name="module_educates_local"></a> [educates\_local](#module\_educates\_local) | ../../platform/educates-local-v3 | n/a |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_api_server_port"></a> [api\_server\_port](#input\_api\_server\_port) | Port of the Kind API server, opened in the GCE firewall | `number` | `6443` | no |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Name used for resources and DNS records | `string` | n/a | yes |
| <a name="input_create_kubeconfig"></a> [create\_kubeconfig](#input\_create\_kubeconfig) | Whether to fetch and save a kubeconfig for the cluster locally | `bool` | `true` | no |
| <a name="input_deploy_educates"></a> [deploy\_educates](#input\_deploy\_educates) | Whether to deploy/install Educates platform onto the VM | `bool` | `true` | no |
| <a name="input_disk_size_gb"></a> [disk\_size\_gb](#input\_disk\_size\_gb) | Boot disk size in GB | `number` | `100` | no |
| <a name="input_dns_zone_name"></a> [dns\_zone\_name](#input\_dns\_zone\_name) | Name of an existing Cloud DNS managed zone | `string` | n/a | yes |
| <a name="input_educates_version"></a> [educates\_version](#input\_educates\_version) | Educates version to use, a 3.x release from 3.3.3 | `string` | `"3.8.0"` | no |
| <a name="input_kubeconfig_file"></a> [kubeconfig\_file](#input\_kubeconfig\_file) | Local path to write the kubeconfig | `string` | `""` | no |
| <a name="input_machine_type"></a> [machine\_type](#input\_machine\_type) | GCE machine type for the compute instance | `string` | `"e2-standard-4"` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | GCP project | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | GCP region | `string` | n/a | yes |
| <a name="input_TLD"></a> [TLD](#input\_TLD) | Top Level Domain to use for services deployed in the cluster | `string` | n/a | yes |
| <a name="input_zone"></a> [zone](#input\_zone) | GCP zone for the compute instance | `string` | `""` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_gce"></a> [gce](#output\_gce) | GCE instance details (sensitive) |
| <a name="output_educates"></a> [educates](#output\_educates) | Educates deployment details |
| <a name="output_kubeconfig_file"></a> [kubeconfig\_file](#output\_kubeconfig\_file) | Local path to the generated kubeconfig file |
| <a name="output_ssh_connection"></a> [ssh\_connection](#output\_ssh\_connection) | SSH host and user for VM access (sensitive) |
