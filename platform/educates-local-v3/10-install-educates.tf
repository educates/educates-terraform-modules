locals {
  # The user name is no secret, and a sensitive value in a provisioner's
  # arguments would hide its output, the install log included.
  staging_dir = "/home/${nonsensitive(var.ssh_connection.user)}/educates"

  educates_config_yaml = templatefile("${path.module}/templates/educates-config.yaml.tpl", {
    wildcard_domain    = var.wildcard_domain
    gcp_project        = var.gcp_project
    dns_zone           = var.dns_zone
    api_server_address = var.api_server_address
    api_server_port    = var.api_server_port
  })

  install_script = templatefile("${path.module}/templates/install-educates.sh.tpl", {
    educates_version = var.educates_version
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
# Educates. A new version or configuration deletes the cluster and creates
# it again, and a VM that replaces another gets one of its own.
resource "null_resource" "install_educates" {
  triggers = {
    vm_instance_id   = var.vm_instance_id
    educates_version = var.educates_version
    config_hash      = sha256(local.educates_config_yaml)
    script_hash      = sha256(local.install_script)
  }

  connection {
    type        = "ssh"
    host        = var.ssh_connection.host
    user        = var.ssh_connection.user
    private_key = var.ssh_connection.private_key
    timeout     = "10m"
  }

  provisioner "remote-exec" {
    inline = ["mkdir -p ${local.staging_dir}"]
  }

  provisioner "file" {
    content     = local.educates_config_yaml
    destination = "${local.staging_dir}/config.yaml"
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

# Step 3: Fetch the Kind kubeconfig and save it locally with the external IP.
# Its cluster, user and context are named after the deployment, instead of
# the CLI's kind-educates, which is the same on every VM.
resource "null_resource" "fetch_kubeconfig" {
  count = var.create_kubeconfig ? 1 : 0

  triggers = {
    install_id      = null_resource.install_educates.id
    cluster_name    = var.cluster_name
    kubeconfig_file = local.kubeconfig_file
  }

  provisioner "local-exec" {
    command = <<-EOT
      TMPKEY=$(mktemp)
      chmod 600 "$TMPKEY"
      printf '%s' "$PRIVATE_KEY" > "$TMPKEY"
      ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i "$TMPKEY" \
        '${var.ssh_connection.user}@${var.ssh_connection.host}' \
        'kubectl config view --raw' | \
        sed \
          -e 's|server: https://[^:/]*:|server: https://${var.ssh_connection.host}:|' \
          -e 's|certificate-authority-data:.*|insecure-skip-tls-verify: true|' \
          -e 's|: kind-educates$|: ${var.cluster_name}|' \
        > '${local.kubeconfig_file}'
      rm -f "$TMPKEY"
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
