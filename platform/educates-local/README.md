# Terraform module to install Educates locally (via CLI)

Terraform module that deploys Educates 4 on a remote VM with the `educates`
CLI, version 4.0.0-alpha.15 or later. Unlike the `platform/educates` module,
which deploys through kapp-controller and the kubectl provider against an
existing Kubernetes API, this module connects to the VM over SSH and runs
`educates local cluster create`, which creates a Kind cluster and deploys
Educates on it. For Educates 3, use the
[`platform/educates-local-v3`](../educates-local-v3/) module instead.

## What this module does

1. **Waits for VM readiness.** It polls over SSH until the VM's startup
   script has installed Docker.
2. **Uploads the configuration.** It writes five files to `~/educates` on the
   VM, which only the SSH user can read: the cluster configuration, the router
   address, the registry mirrors, the HMAC key of the ACME external account
   binding, empty when there is none, and the install script.
3. **Runs the install script.** The script installs the `educates` CLI,
   copies the three configuration files into the CLI data home
   (`~/.local/share/educates`), creates the Kind cluster with
   `educates local cluster create --cluster-only`, checks that pods reach the
   GCE metadata server, creates the Secret holding the HMAC key when there is
   one, and deploys Educates with
   `educates admin platform deploy --local-config`. Its output is kept in
   `~/educates/install.log` on the VM.
4. **Fetches a kubeconfig.** It saves a kubeconfig for the cluster locally,
   which reaches the API server through the router on port 6443 of the VM's
   external IP address. Its cluster, user and context are named after
   `cluster_name`; on the VM the context stays `kind-educates`, the name the
   CLI gives it.

A change to any uploaded file deletes the cluster and creates it again. When
`vm_instance_id` is set, all the steps also run again on a VM that replaces
another.

## The cluster configuration

The configuration is an `EducatesConfig`, the escape hatch of the Educates 4
CLI, since `EducatesLocalConfig` can't declare ACME or Cloud DNS. Its
`target.provider: kind` block makes `educates local cluster create` create
the Kind cluster. It lives in the data home as the default local cluster's
`config.yaml`, where the router reads the cluster's domain whenever it
renders its configuration again.

It declares:

* **Ingress.** The bundled Contour, with Envoy as a `ClusterIP` service bound
  to ports 80 and 443 of the Kind node, behind the router.
* **Certificates.** A wildcard certificate from Let's Encrypt, or from
  [another ACME provider](#another-acme-provider), by ACME DNS01 on Cloud DNS.
  cert-manager signs in to Cloud DNS as the VM's service
  account, through the GCE metadata server. The operator requires
  `workloadIdentityServiceAccount`, which on Kind is only an annotation that
  nothing reads, so it is set to the VM's service account.
* **DNS.** `Manual`, since Terraform manages the wildcard record.
* **Policy.** The bundled Kyverno, for cluster and workshop policy.
* **Workshop sessions.** The GCE metadata server is blocked for them, as the
  VM's service account can change the project's DNS records.

## The router

Every local cluster of the Educates 4 CLI is served through one router, the
`educates-router` container, which publishes ports 80, 443 and 6443 on the
router address, an IP address of a network interface of the host. This module
sets it to the VM's internal IP address, to which GCE forwards the traffic for
its external one. The router sends HTTPS by server name to the cluster, and
the API server connections on port 6443 by the TLS server name
`educates-control-plane`, which the fetched kubeconfig sets.

## Let's Encrypt rate limits

Let's Encrypt production issues at most five certificates for the same set of
names in seven days, so repeated create and destroy cycles of one deployment
hit the limit. For test runs, set `acme_server` to
`https://acme-staging-v02.api.letsencrypt.org/directory`, whose certificates
browsers don't trust.

## Another ACME provider

To issue the wildcard certificate from another ACME provider, set
`acme_server` to the URL of its ACME directory. Some providers, such as
ZeroSSL, also require external account binding credentials, a key ID and an
HMAC key they issue to you. Set them in `acme_eab_key_id` and
`acme_eab_hmac_key`, which need Educates 4.0.0-alpha.16 or later:

```hcl
acme_server       = "https://acme.zerossl.com/v2/DV90"
acme_eab_key_id   = "<key-id>"
acme_eab_hmac_key = "<hmac-key>"
```

The HMAC key must be encoded as base64url without padding. The install script
stores it in the Secret `acme-eab` of the operator namespace,
`educates-installer`, which the cluster configuration names. The Terraform
state holds only a hash that covers the key, but a plan saved with
`terraform plan -out` holds the key itself.

Every cluster registers an ACME account of its own, so the provider must let
you use the same credentials again when the cluster is created again. ZeroSSL
does, while Google's public CA accepts a key for one account only.

When the provider refuses the credentials, the deploy waits until
`deploy_timeout` and fails. The `CertificatesReady` condition of the
`EducatesClusterConfig` then gives the error cert-manager reports.

## Configuration

This module is typically used through the `root-modules/local-educates-on-gce`
root module, not standalone.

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
| <a name="input_acme_eab_hmac_key"></a> [acme\_eab\_hmac\_key](#input\_acme\_eab\_hmac\_key) | HMAC key of the external account binding credentials, encoded as base64url without padding | `string` | `""` | no |
| <a name="input_acme_eab_key_id"></a> [acme\_eab\_key\_id](#input\_acme\_eab\_key\_id) | Key ID of the external account binding credentials an ACME provider such as ZeroSSL requires | `string` | `""` | no |
| <a name="input_acme_email"></a> [acme\_email](#input\_acme\_email) | Email address registered with the ACME server | `string` | n/a | yes |
| <a name="input_acme_server"></a> [acme\_server](#input\_acme\_server) | ACME directory URL. Empty means Let's Encrypt production | `string` | `""` | no |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | Name of the deployment, used for the default kubeconfig file name and for the kubeconfig's cluster, user and context | `string` | n/a | yes |
| <a name="input_create_kubeconfig"></a> [create\_kubeconfig](#input\_create\_kubeconfig) | Whether to fetch and save a kubeconfig for the cluster locally | `bool` | `true` | no |
| <a name="input_deploy_timeout"></a> [deploy\_timeout](#input\_deploy\_timeout) | How long the deploy waits for each platform resource to be ready | `string` | `"15m"` | no |
| <a name="input_dns_zone_name"></a> [dns\_zone\_name](#input\_dns\_zone\_name) | Name of the Cloud DNS managed zone holding the ingress domain | `string` | `""` | no |
| <a name="input_educates_version"></a> [educates\_version](#input\_educates\_version) | Version of the educates CLI to install, 4.0.0-alpha.15 or later | `string` | `"4.0.0-alpha.16"` | no |
| <a name="input_gcp_project"></a> [gcp\_project](#input\_gcp\_project) | GCP project ID holding the Cloud DNS zone | `string` | n/a | yes |
| <a name="input_kubeconfig_file"></a> [kubeconfig\_file](#input\_kubeconfig\_file) | Local path to write the kubeconfig | `string` | `""` | no |
| <a name="input_kubernetes_version"></a> [kubernetes\_version](#input\_kubernetes\_version) | Kubernetes version of the Kind cluster. Empty means the CLI's default | `string` | `""` | no |
| <a name="input_registry_mirrors"></a> [registry\_mirrors](#input\_registry\_mirrors) | Pull-through registry mirrors every local cluster on the VM pulls through | `list(object)` | ghcr.io, docker.io, reg.kyverno.io, registry.k8s.io | no |
| <a name="input_router_address"></a> [router\_address](#input\_router\_address) | The VM's internal IP address, on which the router publishes its ports | `string` | n/a | yes |
| <a name="input_service_account_email"></a> [service\_account\_email](#input\_service\_account\_email) | Email of the VM's service account | `string` | n/a | yes |
| <a name="input_ssh_connection"></a> [ssh\_connection](#input\_ssh\_connection) | SSH connection details to the VM | <pre>object({<br/>    host        = string<br/>    user        = string<br/>    private_key = string<br/>  })</pre> | n/a | yes |
| <a name="input_vm_instance_id"></a> [vm\_instance\_id](#input\_vm\_instance\_id) | ID GCE assigned to the VM, which changes when the VM is replaced. Every step then runs again, on the new VM | `string` | `null` | no |
| <a name="input_wildcard_domain"></a> [wildcard\_domain](#input\_wildcard\_domain) | Ingress domain of Educates | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_educates"></a> [educates](#output\_educates) | Educates deployment details (version, cluster name, domain, kubeconfig file) |
