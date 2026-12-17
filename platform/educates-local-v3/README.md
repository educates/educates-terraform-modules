# Terraform module to install Educates 3 locally (via CLI)

Terraform module that deploys Educates 3 on a remote VM with the `educates`
CLI, a 3.x release from 3.3.3. It connects to the VM over SSH and runs
`educates create-cluster`, which creates a Kind cluster and deploys Educates on
it. For Educates 4, use the [`platform/educates-local`](../educates-local/)
module instead.

Unlike the `platform/educates` module, which deploys through kapp-controller
and the kubectl provider against an existing Kubernetes API, this module
creates the cluster itself, so it provisions over SSH rather than through a
Kubernetes provider.

## What this module does

1. **Waits for VM readiness.** It polls over SSH until the VM's startup script
   has installed Docker.
2. **Uploads the configuration.** It writes the configuration and the install
   script to `~/educates` on the VM.
3. **Runs the install script.** The script installs the `educates` CLI,
   deletes any existing cluster, creates the Kind cluster with
   `educates create-cluster --cluster-only`, checks that pods reach the GCE
   metadata server and deploys Educates with
   `educates admin platform deploy --config`. A failing step fails the apply.
   Its output is kept in `~/educates/install.log` on the VM.
4. **Fetches a kubeconfig.** It saves a kubeconfig for the cluster locally,
   with the server rewritten to the VM's external IP address and TLS
   verification turned off. Its cluster, user and context are named after
   `cluster_name`; on the VM the context stays `kind-educates`, the name the
   CLI gives it.

A new version or a change to the configuration deletes the cluster and
creates it again. When `vm_instance_id` is set, all the steps also run again on
a VM that replaces another.

## The cluster configuration

The configuration is an Educates 3 `values.yaml` with
`clusterInfrastructure.provider: custom`, which declares each cluster package:

* **Contour,** with Envoy on host ports 80 and 443 of the Kind node.
* **cert-manager and certificates,** a wildcard certificate from Let's
  Encrypt by ACME DNS01 on Cloud DNS (`certProvider: acme-gcp`). cert-manager
  signs in as the VM's service account, through the GCE metadata server.
* **external-dns,** on Cloud DNS for the ingress hosts, with
  `--policy=upsert-only`. Terraform also manages the wildcard record.
* **Kyverno,** as the cluster policy engine.
* **Educates,** with the lookup service.

The Kind API server listens on `api_server_address` and `api_server_port`,
`0.0.0.0:6443` by default, where the fetched kubeconfig reaches it. Registry
mirrors for `ghcr.io`, `docker.io`, `reg.kyverno.io` and `registry.k8s.io`
cache images on the VM.

## Configuration

This module is typically used through the
`root-modules/local-educates-v3-on-gce` root module, not standalone.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_local"></a> [local](#requirement\_local) | ~> 2.5 |
| <a name="requirement_null"></a> [null](#requirement\_null) | ~> 3.2 |

## Resources

| Name | Type |
|------|------|
| [null_resource.wait_for_startup](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |
| [null_resource.install_educates](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |
| [null_resource.fetch_kubeconfig](https://registry.terraform.io/providers/hashicorp/null/latest/docs/resources/resource) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_api_server_address"></a> [api\_server\_address](#input\_api\_server\_address) | Address on which the Kind API server listens | `string` | `"0.0.0.0"` | no |
| <a name="input_api_server_port"></a> [api\_server\_port](#input\_api\_server\_port) | Port of the Kind API server, which must match the GCE firewall rule | `number` | `6443` | no |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Name of the deployment, used for the default kubeconfig file name and for the kubeconfig's cluster, user and context | `string` | n/a | yes |
| <a name="input_create_kubeconfig"></a> [create\_kubeconfig](#input\_create\_kubeconfig) | Whether to fetch and save a kubeconfig for the cluster locally | `bool` | `true` | no |
| <a name="input_dns_zone"></a> [dns\_zone](#input\_dns\_zone) | Cloud DNS zone domain, which external-dns is limited to | `string` | n/a | yes |
| <a name="input_educates_version"></a> [educates\_version](#input\_educates\_version) | Version of the educates CLI to install, a 3.x release from 3.3.3 | `string` | `"3.8.0"` | no |
| <a name="input_gcp_project"></a> [gcp\_project](#input\_gcp\_project) | GCP project ID | `string` | n/a | yes |
| <a name="input_kubeconfig_file"></a> [kubeconfig\_file](#input\_kubeconfig\_file) | Local path to write the kubeconfig | `string` | `""` | no |
| <a name="input_ssh_connection"></a> [ssh\_connection](#input\_ssh\_connection) | SSH connection details to the VM | <pre>object({<br/>    host        = string<br/>    user        = string<br/>    private_key = string<br/>  })</pre> | n/a | yes |
| <a name="input_vm_instance_id"></a> [vm\_instance\_id](#input\_vm\_instance\_id) | ID GCE assigned to the VM, which changes when the VM is replaced. Every step then runs again, on the new VM | `string` | `null` | no |
| <a name="input_wildcard_domain"></a> [wildcard\_domain](#input\_wildcard\_domain) | Wildcard domain for Educates ingress | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_educates"></a> [educates](#output\_educates) | Educates deployment details (version, cluster name, domain, kubeconfig file) |
