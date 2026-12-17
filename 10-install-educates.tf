locals {
  # The user name is no secret, and a sensitive value in a provisioner's
  # arguments would hide its output, the install log included.
  staging_dir = "/home/${nonsensitive(var.ssh_connection.user)}/educates"

  acme_eab_enabled = var.acme_eab_key_id != ""

  educates_config_yaml = templatefile("${path.module}/templates/educates-config.yaml.tpl", {
    wildcard_domain       = var.wildcard_domain
    gcp_project           = var.gcp_project
    dns_zone_name         = var.dns_zone_name
    service_account_email = var.service_account_email
    acme_email            = var.acme_email
    acme_server           = var.acme_server
    acme_eab_key_id       = var.acme_eab_key_id
  })

  router_yaml = templatefile("${path.module}/templates/router.yaml.tpl", {
    router_address = var.router_address
  })

  mirrors_yaml = templatefile("${path.module}/templates/mirrors.yaml.tpl", {
    registry_mirrors = var.registry_mirrors
  })

  install_script = templatefile("${path.module}/templates/install-educates.sh.tpl", {
    educates_version   = var.educates_version
    kubernetes_version = var.kubernetes_version
    deploy_timeout     = var.deploy_timeout
    acme_eab_enabled   = local.acme_eab_enabled
  })

  kubeconfig_file = var.kubeconfig_file != "" ? var.kubeconfig_file : "${path.root}/${var.cluster_name}-kubeconfig"
}

# Step 1: Wait for the VM startup script to complete (Docker installed)
resource "null_resource" "wait_for_startup" {
  triggers = {
    vm_instance_id = var.vm_instance_id
  }

  connection {
    type        = "ssh"
    host        = var.ssh_connection.host
    user        = var.ssh_connection.user
    private_key = var.ssh_connection.private_key
    timeout     = "10m"
  }

  provisioner "remote-exec" {
    inline = [
      "echo 'Waiting for startup script to complete...'",
      "while [ ! -f /tmp/startup-complete ]; do sleep 5; done",
      "echo 'Startup script completed.'",
    ]
  }
}

# Step 2: Install the educates CLI, create the Kind cluster and deploy
# Educates. A change to any uploaded file deletes the cluster and creates
# it again, and a VM that replaces another gets one of its own.
resource "null_resource" "install_educates" {
  triggers = {
    vm_instance_id   = var.vm_instance_id
    educates_version = var.educates_version
    files_hash = sha256(join("\n", concat([
      local.educates_config_yaml,
      local.router_yaml,
      local.mirrors_yaml,
      local.install_script,
    ], local.acme_eab_enabled ? [nonsensitive(sha256(var.acme_eab_hmac_key))] : [])))
  }

  lifecycle {
    precondition {
      condition     = local.acme_eab_enabled == (var.acme_eab_hmac_key != "")
      error_message = "acme_eab_key_id and acme_eab_hmac_key must be set together."
    }

    precondition {
      condition     = !local.acme_eab_enabled || var.acme_server != ""
      error_message = "acme_server must be set with acme_eab_key_id: the credentials belong to the ACME provider that issued them, and an empty acme_server means Let's Encrypt."
    }

    precondition {
      condition     = !local.acme_eab_enabled || var.educates_version != "4.0.0-alpha.15"
      error_message = "acme_eab_key_id needs educates_version 4.0.0-alpha.16 or later."
    }
  }

  connection {
    type        = "ssh"
    host        = var.ssh_connection.host
    user        = var.ssh_connection.user
    private_key = var.ssh_connection.private_key
    timeout     = "10m"
  }

  provisioner "remote-exec" {
    inline = ["mkdir -p ${local.staging_dir} && chmod 700 ${local.staging_dir}"]
  }

  provisioner "file" {
    content     = local.educates_config_yaml
    destination = "${local.staging_dir}/config.yaml"
  }

  provisioner "file" {
    content     = local.router_yaml
    destination = "${local.staging_dir}/router.yaml"
  }

  provisioner "file" {
    content     = local.mirrors_yaml
    destination = "${local.staging_dir}/mirrors.yaml"
  }

  # Empty without external account binding, which also clears the key of an
  # earlier apply.
  provisioner "file" {
    content     = var.acme_eab_hmac_key
    destination = "${local.staging_dir}/acme-eab-hmac-key"
  }

  provisioner "file" {
    content     = local.install_script
    destination = "${local.staging_dir}/install-educates.sh"
  }

  provisioner "remote-exec" {
    inline = ["bash ${local.staging_dir}/install-educates.sh"]
  }

  depends_on = [null_resource.wait_for_startup]
}

# Step 3: Fetch the Kind kubeconfig and save it locally. It reaches the
# API server through the router, on port 6443 of the VM's external IP,
# and names the control plane container as the TLS server name, which
# the API server's certificate covers and the router routes by. Its cluster,
# user and context are named after the deployment, instead of the CLI's
# kind-educates, which is the same on every VM.
resource "null_resource" "fetch_kubeconfig" {
  count = var.create_kubeconfig ? 1 : 0

  triggers = {
    install_id      = null_resource.install_educates.id
    host            = var.ssh_connection.host
    cluster_name    = var.cluster_name
    kubeconfig_file = local.kubeconfig_file
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -eu
      TMPKEY=$(mktemp)
      trap 'rm -f "$TMPKEY"' EXIT
      chmod 600 "$TMPKEY"
      printf '%s' "$PRIVATE_KEY" > "$TMPKEY"
      ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$TMPKEY" \
        '${var.ssh_connection.user}@${var.ssh_connection.host}' \
        'f=$(mktemp) &&
         kubectl config view --raw --minify --flatten --context kind-educates > "$f" &&
         kubectl --kubeconfig "$f" config set-cluster kind-educates \
           --server=https://${var.ssh_connection.host}:6443 \
           --tls-server-name=educates-control-plane > /dev/null &&
         sed "s|: kind-educates\$|: ${var.cluster_name}|" "$f"; rc=$?; rm -f "$f"; exit $rc' \
        > '${local.kubeconfig_file}'
      chmod 600 '${local.kubeconfig_file}'
    EOT
    environment = {
      PRIVATE_KEY = var.ssh_connection.private_key
    }
  }

  provisioner "local-exec" {
    when    = destroy
    command = "rm -f '${self.triggers.kubeconfig_file}'"
  }
}
