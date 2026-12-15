# yaml-language-server: $schema=https://schemas.educates.dev/cli/v1alpha1/EducatesConfig.json
#
# Configuration of the default local cluster, a Kind cluster on a GCE VM.
# EducatesLocalConfig can't declare ACME or Cloud DNS, so this is the
# EducatesConfig escape hatch, whose target block makes
# 'educates local cluster create' create the Kind cluster.
apiVersion: cli.educates.dev/v1alpha1
kind: EducatesConfig
target:
  provider: kind
educatesClusterConfig:
  mode: Managed
  ingress:
    domain: ${wildcard_domain}
    ingressClassName: contour
    controller:
      provider: BundledContour
      bundledContour:
        # Kind has no load balancer. With ClusterIP, Envoy binds ports 80
        # and 443 on the node, where the router sends what it receives.
        envoyServiceType: ClusterIP
    certificates:
      provider: BundledCertManager
      bundledCertManager:
        issuerType: ACME
        acme:
          email: ${acme_email}
%{ if acme_server != "" ~}
          server: ${acme_server}
%{ endif ~}
%{ if acme_eab_key_id != "" ~}
          externalAccountBinding:
            keyID: ${jsonencode(acme_eab_key_id)}
            # The install script creates this Secret in the operator
            # namespace.
            keySecretRef:
              name: acme-eab
%{ endif ~}
          solvers:
            dns01:
              provider: CloudDNS
              cloudDNS:
                project: ${gcp_project}
%{ if dns_zone_name != "" ~}
                zone: ${dns_zone_name}
%{ endif ~}
                # Kind has no Workload Identity: the operator only writes
                # this email as an annotation on cert-manager's service
                # account, which nothing reads here. cert-manager signs in
                # as the VM's service account through the GCE metadata
                # server, so this is the VM's service account.
                workloadIdentityServiceAccount: ${service_account_email}
  dns:
    # Terraform manages the wildcard DNS record of the ingress domain.
    provider: Manual
  policyEnforcement:
    clusterPolicy:
      engine: Kyverno
    workshopPolicy:
      engine: Kyverno
    kyverno:
      provider: Bundled
secretsManager: {}
lookupService:
  ingress:
    prefix: lookup
sessionManager:
  storage:
    storageGroup: 1
  network:
    # The GCE metadata server hands out tokens for the VM's service
    # account, which can change the project's DNS records.
    blockedCidrs:
    - 169.254.169.254/32
  imagePrePuller:
    enabled: true
