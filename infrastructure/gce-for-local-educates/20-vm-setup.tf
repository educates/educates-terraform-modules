# Install Ghostty terminfo so that SSH sessions from a Ghostty terminal do not
# produce "xterm-ghostty: unknown terminal type" errors. A VM that replaces
# another gets it too.
resource "null_resource" "ghostty_terminfo" {
  triggers = {
    instance_id = google_compute_instance.this.instance_id
  }

  connection {
    type        = "ssh"
    host        = google_compute_address.this.address
    user        = var.ssh_user
    private_key = tls_private_key.ssh.private_key_pem
    timeout     = "10m"
  }

  provisioner "remote-exec" {
    inline = [
      "while [ ! -f /tmp/startup-complete ]; do sleep 5; done",
    ]
  }

  provisioner "file" {
    source      = "${path.module}/assets/ghostty.terminfo"
    destination = "/home/${var.ssh_user}/ghostty.terminfo"
  }

  provisioner "remote-exec" {
    inline = [
      "tic -x ~/ghostty.terminfo 2>/dev/null",
    ]
  }

  depends_on = [google_compute_instance.this]
}
