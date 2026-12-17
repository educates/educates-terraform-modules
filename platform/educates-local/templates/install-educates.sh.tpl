#!/usr/bin/env bash
#
# Installs the educates CLI and creates the default local cluster, a Kind
# cluster running Educates, from the files Terraform uploads beside this
# script. Run again, it deletes the cluster and creates it anew.
set -euo pipefail

staging_dir="$(cd "$(dirname "$0")" && pwd)"
data_home="$${XDG_DATA_HOME:-$HOME/.local/share}/educates"
kube_context=kind-educates

exec > >(tee "$staging_dir/install.log") 2>&1

echo "==> Installing the educates CLI ${educates_version}"
arch="$(dpkg --print-architecture)"
curl -fsSL -o /tmp/educates \
  "https://github.com/educates/educates-training-platform/releases/download/${educates_version}/educates-linux-$arch"
sudo install -m 0755 /tmp/educates /usr/local/bin/educates
rm -f /tmp/educates
educates completion bash | sudo tee /etc/bash_completion.d/educates >/dev/null
educates version

# The cluster is deleted with the config it was created from, so this runs
# before the new config is written.
if docker container inspect educates-control-plane >/dev/null 2>&1; then
  echo "==> Deleting the existing local cluster"
  educates local cluster delete
fi

# The data home holds the router address and the registry mirrors, which
# every local cluster shares, and the default local cluster's config. The
# router reads each cluster's domain from its config there.
echo "==> Writing the router address, registry mirrors and cluster config"
install -d -m 0755 "$data_home"
install -m 0644 "$staging_dir/router.yaml" "$data_home/router.yaml"
install -m 0600 "$staging_dir/mirrors.yaml" "$data_home/mirrors.yaml"
install -m 0644 "$staging_dir/config.yaml" "$data_home/config.yaml"

echo "==> Creating the Kind cluster"
educates local cluster create --cluster-only%{ if kubernetes_version != "" } --kubernetes-version ${kubernetes_version}%{ endif }

# cert-manager signs in to Cloud DNS as the VM's service account, through
# the GCE metadata server, to answer the ACME DNS01 challenge. Without it
# the wildcard certificate is never issued, so fail here, before deploying.
echo "==> Checking that pods reach the GCE metadata server"
kubectl --context "$kube_context" run metadata-check --rm -i --restart=Never \
  --pod-running-timeout=5m --image=curlimages/curl:8.11.1 --command -- \
  curl -fsS --retry 5 --retry-connrefused -H 'Metadata-Flavor: Google' \
  http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/email
echo

%{ if acme_eab_enabled ~}
# The operator reads the HMAC key from its own namespace, which the deploy
# would otherwise create.
echo "==> Creating the Secret holding the ACME external account binding key"
kubectl --context "$kube_context" create namespace educates-installer
kubectl --context "$kube_context" --namespace educates-installer \
  create secret generic acme-eab --from-file=secret="$staging_dir/acme-eab-hmac-key"

%{ endif ~}
echo "==> Deploying Educates"
educates admin platform deploy --local-config --context "$kube_context" --timeout ${deploy_timeout}
