#!/usr/bin/env bash
#
# Installs the educates CLI and creates a Kind cluster running Educates 3,
# from the configuration Terraform uploads beside this script. Run again, it
# deletes the cluster and creates it anew.
set -euo pipefail

staging_dir="$(cd "$(dirname "$0")" && pwd)"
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

if docker container inspect educates-control-plane >/dev/null 2>&1; then
  echo "==> Deleting the existing cluster"
  educates delete-cluster
fi

echo "==> Creating the Kind cluster"
educates create-cluster --cluster-only --verbose --config "$staging_dir/config.yaml"

# cert-manager and external-dns sign in to Cloud DNS as the VM's service
# account, through the GCE metadata server. Without it the wildcard
# certificate is never issued, so fail here, before deploying.
echo "==> Checking that pods reach the GCE metadata server"
kubectl --context "$kube_context" run metadata-check --rm -i --restart=Never \
  --pod-running-timeout=5m --image=curlimages/curl:8.11.1 --command -- \
  curl -fsS --retry 5 --retry-connrefused -H 'Metadata-Flavor: Google' \
  http://169.254.169.254/computeMetadata/v1/instance/service-accounts/default/email
echo

echo "==> Deploying Educates"
educates admin platform deploy --verbose --context "$kube_context" --config "$staging_dir/config.yaml"
