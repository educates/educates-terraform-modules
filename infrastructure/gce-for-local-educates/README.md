# GCE Terraform module for Local Educates

This module creates a Google Compute Engine (GCE) instance suitable to run a
local Educates cluster, a Kind cluster created with the `educates` CLI. Both
the Educates 4 platform module, `platform/educates-local`, and the Educates 3
one, `platform/educates-local-v3`, run on it.

Unlike the GKE module, which creates a managed Kubernetes cluster, this module
creates a single VM with Docker installed, a static external IP address, a
wildcard DNS record and a service account for the VM. Kind clusters don't
support GKE Workload Identity, so cert-manager inside the Kind cluster signs
in to Cloud DNS as the VM's service account, through the GCE metadata server.
No service account key is exported.

## What this module creates

- A VPC with a single subnet, and firewall rules for HTTP, HTTPS, SSH and the
  Kubernetes API server, on `api_server_port`: the Kind API server's port with
  Educates 3, and 6443, where the router serves it, with Educates 4
- A static external IP address
- A GCE instance with Docker, `kubectl` and `k9s` installed by its startup
  script
- A wildcard DNS A record (`*.{cluster_name}.{TLD}`) pointing to the static IP
  address
- A service account for the VM with `roles/dns.admin` on the project
- An auto-generated SSH keypair for VM access
- The Ghostty terminfo on the VM, so that SSH sessions from a Ghostty terminal
  know its terminal type

## Configuration

Create a file named `main.tfvars` and place all the required configuration
there.

### Required variables

| Variable | Description |
|----------|-------------|
| `project_id` | GCP project ID |
| `region` | GCP region for the instance |
| `cluster_name` | Name used for resources and DNS records |
| `dns_zone_name` | Name of an existing Cloud DNS managed zone |
| `TLD` | Top-level domain (e.g. `educates.example.com`) |

### Optional variables

| Variable | Default | Description |
|----------|---------|-------------|
| `zone` | first zone of the region | GCP zone for the instance, which must be in `region` |
| `machine_type` | `"e2-standard-4"` | GCE machine type, x86 or [Arm](#arm-machine-types) |
| `disk_size_gb` | `100` | Boot disk size in GB |
| `disk_type` | `"pd-balanced"`, or `"hyperdisk-balanced"` for machine series that take Hyperdisk only, such as N4 and C4A | Boot disk type |
| `image_family` | `"ubuntu-2604-lts-amd64"`, or `"ubuntu-2604-lts-arm64"` for an Arm machine type | OS image family |
| `image_project` | `"ubuntu-os-cloud"` | OS image project |
| `ssh_user` | `"educates"` | SSH username |
| `api_server_port` | `6443` | Port the Kind API server is reached on, opened in the firewall. Educates 4's router always uses 6443 |

### Arm machine types

With a machine type of the T2A, C4A or N4A series, such as `c4a-standard-4`,
the VM starts from the Arm image of Ubuntu and gets the Arm builds of
`kubectl` and `k9s`. Not every zone offers these series, so set `zone` to one
that does:

```
gcloud compute machine-types list --filter="name=c4a-standard-4"
```

Educates runs on both architectures, but a workshop only starts on Arm when
the images it uses are built for `arm64`.

### When a zone has no capacity

A zone can offer a machine type and still have none free. The apply then fails
to create the VM, with an error such as:

```
The zone 'projects/my-gcp-project/zones/us-central1-a' does not have enough
resources available to fulfill the request.
```

Google Cloud has no way to check this beforehand for a standard VM. Set `zone`
to another zone of the region in `main.tfvars` and apply again: only the VM
belongs to a zone, so the network, the IP address and the DNS record stay. Keep
the zone in the file, since a later apply without it goes back to the first
zone of the region and replaces the VM.

When every zone of the region is full, try a smaller machine type, another
machine series or a later time. Another region also works, with a `zone` in
it, but replaces the subnet and the IP address.

## How to run

### Create

```
terraform apply -var-file main.tfvars
```

### Destroy

```
terraform destroy -var-file main.tfvars
```

## Differences from GKE module

| Aspect | GKE module | GCE module |
|--------|-----------|-----------|
| Kubernetes | Managed GKE cluster | Kind cluster on VM (created separately) |
| Networking | VPC with pod/service CIDRs | Simple VPC, single subnet |
| cert-manager auth | Workload Identity bindings | The VM's service account, through the metadata server |
| DNS | Managed by external-dns | Wildcard A record created by Terraform |
| Output | Kubernetes API connection info | VM addresses, service account and SSH connection info |

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_google"></a> [google](#requirement\_google) | >= 6.47.0, < 9.0.0 |
| <a name="requirement_null"></a> [null](#requirement\_null) | ~> 3.2 |
| <a name="requirement_tls"></a> [tls](#requirement\_tls) | 4.1.0 |

## Resources

| Name | Type |
|------|------|
| [google_compute_address.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_address) | resource |
| [google_compute_firewall.allow_api_server](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_firewall) | resource |
| [google_compute_firewall.allow_http](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_firewall) | resource |
| [google_compute_firewall.allow_https](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_firewall) | resource |
| [google_compute_firewall.allow_ssh](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_firewall) | resource |
| [google_compute_instance.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_instance) | resource |
| [google_compute_network.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_network) | resource |
| [google_compute_subnetwork.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/compute_subnetwork) | resource |
| [google_dns_record_set.wildcard](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/dns_record_set) | resource |
| [google_project_iam_member.vm_dns_admin](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/project_iam_member) | resource |
| [google_service_account.vm](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/service_account) | resource |
| [null_resource.ghostty_terminfo](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |
| [tls_private_key.ssh](https://registry.terraform.io/providers/hashicorp/tls/4.1.0/docs/resources/private_key) | resource |
| [google_compute_zones.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/compute_zones) | data source |
| [google_dns_managed_zone.this](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/dns_managed_zone) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Name used for resources and DNS records | `string` | n/a | yes |
| <a name="input_disk_size_gb"></a> [disk\_size\_gb](#input\_disk\_size\_gb) | Boot disk size in GB | `number` | `100` | no |
| <a name="input_disk_type"></a> [disk\_type](#input\_disk\_type) | Boot disk type. Defaults to hyperdisk-balanced for machine series that take Hyperdisk only, such as N4 and C4A, and to pd-balanced for others | `string` | `null` | no |
| <a name="input_dns_zone_name"></a> [dns\_zone\_name](#input\_dns\_zone\_name) | Name of an existing Cloud DNS managed zone | `string` | n/a | yes |
| <a name="input_image_family"></a> [image\_family](#input\_image\_family) | OS image family for the compute instance, of the same architecture as machine\_type. Defaults to Ubuntu 26.04 for that architecture | `string` | `null` | no |
| <a name="input_image_project"></a> [image\_project](#input\_image\_project) | GCP project hosting the OS image | `string` | `"ubuntu-os-cloud"` | no |
| <a name="input_machine_type"></a> [machine\_type](#input\_machine\_type) | GCE machine type for the compute instance | `string` | `"e2-standard-4"` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | GCP project ID | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | GCP region where this instance will be created | `string` | n/a | yes |
| <a name="input_ssh_user"></a> [ssh\_user](#input\_ssh\_user) | SSH username for the compute instance | `string` | `"educates"` | no |
| <a name="input_api_server_port"></a> [api\_server\_port](#input\_api\_server\_port) | Port the Kind API server is reached on from outside the VM, opened in the firewall | `number` | `6443` | no |
| <a name="input_TLD"></a> [TLD](#input\_TLD) | Top-level domain for DNS records (e.g. educates.example.com) | `string` | n/a | yes |
| <a name="input_zone"></a> [zone](#input\_zone) | GCP zone for the compute instance, one of the zones of region. Defaults to the first of them | `string` | `""` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_gce"></a> [gce](#output\_gce) | Instance name and ID, zone, external and internal IP addresses and the VM's service account email |
| <a name="output_ssh_connection"></a> [ssh\_connection](#output\_ssh\_connection) | SSH connection details for the VM (sensitive) |
