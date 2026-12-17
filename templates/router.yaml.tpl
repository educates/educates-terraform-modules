# yaml-language-server: $schema=https://schemas.educates.dev/cli/v1alpha1/EducatesLocalRouter.json
#
# The router publishes ports 80, 443 and 6443 on this address, the VM's
# internal IP address, to which GCE forwards traffic for its external one.
apiVersion: cli.educates.dev/v1alpha1
kind: EducatesLocalRouter
address: ${router_address}
