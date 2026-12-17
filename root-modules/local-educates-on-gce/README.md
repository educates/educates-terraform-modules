# Local Educates on GCE

Reference root module that deploys Educates on a Google Compute Engine VM
running a Kind cluster. This is the GCE equivalent of the `educates-on-gke`
and `educates-on-eks` root modules, but instead of using a managed Kubernetes
service, it creates a single VM and uses the `educates` CLI, version
4.0.0-alpha.15 or later, to create a local Kind cluster. To deploy Educates 3
on the same VM, use the
[`local-educates-v3-on-gce`](../local-educates-v3-on-gce/) root module.

## Architecture

```
                    ┌──────────────────────────────────────────┐
                    │   GCE VM (Ubuntu + Docker)               │
                    │                                          │
  *.cluster.TLD ──► │   educates-router                        │
  (static IP,       │   ports 80, 443, 6443 on the internal IP │
   ports 80, 443,   │        │                                 │
   6443)            │        ▼                                 │
                    │   ┌──────────────────────────────────┐   │
                    │   │   Kind cluster                   │   │
                    │   │   Educates platform              │   │
                    │   │   Contour (node ports 80/443)    │   │
                    │   │   cert-manager (ACME, Cloud DNS) │   │
                    │   │   Kyverno                        │   │
                    │   └──────────────────────────────────┘   │
                    └──────────────────────────────────────────┘
```

## What this module creates

1. **Infrastructure** (`infrastructure/gce-for-local-educates`):
   - A GCE VM with Docker, a static IP address, a VPC and firewall rules
   - A wildcard DNS record in an existing Cloud DNS zone
   - A service account for the VM with `roles/dns.admin`

2. **Platform** (`platform/educates-local`):
   - Installs the `educates` CLI on the VM
   - Creates a Kind cluster with `educates local cluster create` and deploys
     Educates on it, from an `EducatesConfig`
   - Issues a wildcard certificate from Let's Encrypt, or another ACME
     provider such as ZeroSSL, by ACME DNS01 on Cloud DNS, with cert-manager
     signed in as the VM's service account through the GCE metadata server
   - Saves a kubeconfig for the cluster locally

See the [platform module's README](../../platform/educates-local/README.md)
for the configuration and the router of the Educates 4 CLI.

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
acme_email      = "ops@example.com"
```

Educates is served at `*.my-educates.educates.example.com`.

### Optional configuration

```hcl
zone               = "us-central1-a"    # Default: first zone of the region
machine_type       = "e2-standard-4"    # Default, x86 or Arm
disk_size_gb       = 100                # Default
deploy_educates    = true               # Default
educates_version   = "4.0.0-alpha.16"   # Default, 4.0.0-alpha.15 or later
kubernetes_version = "1.35"             # Default: the educates CLI's default
acme_server        = "https://acme-staging-v02.api.letsencrypt.org/directory"
create_kubeconfig  = true               # Default
kubeconfig_file    = "./my-kubeconfig"  # Default: <cluster_name>-kubeconfig
```

Let's Encrypt production issues at most five certificates for the same set of
names in seven days. For repeated create and destroy cycles of one
deployment, set `acme_server` to Let's Encrypt staging, as above, whose
certificates browsers don't trust.

### Certificates from ZeroSSL

To issue the wildcard certificate from ZeroSSL, set its ACME directory and
the key ID of your external account binding (EAB) credentials, which need
Educates 4.0.0-alpha.16 or later:

```hcl
acme_server     = "https://acme.zerossl.com/v2/DV90"
acme_eab_key_id = "my-key-id"
```

Give the HMAC key of the credentials in the environment, to keep it out of
`main.tfvars`:

```
export TF_VAR_acme_eab_hmac_key="<hmac-key>"
```

The same variables serve any other ACME provider that requires external
account binding. See the
[platform module's README](../../platform/educates-local/README.md#another-acme-provider)
for the encoding of the key and for what to check when the provider refuses
it.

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

The kubeconfig reaches the API server through the router on port 6443 of the
VM's external IP address, with the TLS server name `educates-control-plane`,
which the API server's certificate covers. Its context is named after
`cluster_name`.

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

## Differences from GKE/EKS root modules

| Aspect | GKE/EKS | GCE (this module) |
|--------|---------|-------------------|
| Kubernetes | Managed cluster (GKE/EKS) | Kind on a VM |
| Educates deployment | kapp-controller + kubectl provider | `educates` CLI via SSH |
| cert-manager auth | Workload Identity / IRSA | The VM's service account, through the metadata server |
| DNS | external-dns | Wildcard record created by Terraform |
| Providers needed | google, kubectl, kubernetes | google, tls, null, local |
| kubeconfig | Available locally | Fetched from the VM |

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
| <a name="module_educates_local"></a> [educates\_local](#module\_educates\_local) | ../../platform/educates-local | n/a |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_acme_eab_hmac_key"></a> [acme\_eab\_hmac\_key](#input\_acme\_eab\_hmac\_key) | HMAC key of the external account binding credentials, encoded as base64url without padding | `string` | `""` | no |
| <a name="input_acme_eab_key_id"></a> [acme\_eab\_key\_id](#input\_acme\_eab\_key\_id) | Key ID of the external account binding credentials an ACME provider such as ZeroSSL requires | `string` | `""` | no |
| <a name="input_acme_email"></a> [acme\_email](#input\_acme\_email) | Email address registered with the ACME server | `string` | n/a | yes |
| <a name="input_acme_server"></a> [acme\_server](#input\_acme\_server) | ACME directory URL. Empty means Let's Encrypt production | `string` | `""` | no |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Name used for resources and DNS records | `string` | n/a | yes |
| <a name="input_create_kubeconfig"></a> [create\_kubeconfig](#input\_create\_kubeconfig) | Whether to fetch and save a kubeconfig for the cluster locally | `bool` | `true` | no |
| <a name="input_deploy_educates"></a> [deploy\_educates](#input\_deploy\_educates) | Whether to deploy/install Educates platform onto the VM | `bool` | `true` | no |
| <a name="input_disk_size_gb"></a> [disk\_size\_gb](#input\_disk\_size\_gb) | Boot disk size in GB | `number` | `100` | no |
| <a name="input_dns_zone_name"></a> [dns\_zone\_name](#input\_dns\_zone\_name) | Name of an existing Cloud DNS managed zone | `string` | n/a | yes |
| <a name="input_educates_version"></a> [educates\_version](#input\_educates\_version) | Educates version to use, 4.0.0-alpha.15 or later | `string` | `"4.0.0-alpha.16"` | no |
| <a name="input_kubeconfig_file"></a> [kubeconfig\_file](#input\_kubeconfig\_file) | Local path to write the kubeconfig | `string` | `""` | no |
| <a name="input_kubernetes_version"></a> [kubernetes\_version](#input\_kubernetes\_version) | Kubernetes version of the Kind cluster | `string` | `""` | no |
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
