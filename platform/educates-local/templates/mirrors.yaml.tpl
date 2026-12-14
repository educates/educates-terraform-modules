# yaml-language-server: $schema=https://schemas.educates.dev/cli/v1alpha1/EducatesLocalMirrors.json
apiVersion: cli.educates.dev/v1alpha1
kind: EducatesLocalMirrors
%{ if length(registry_mirrors) == 0 ~}
registryMirrors: []
%{ else ~}
registryMirrors:
%{ for m in registry_mirrors ~}
- mirror: ${m.mirror}
%{ if m.url != null ~}
  url: ${m.url}
%{ endif ~}
%{ endfor ~}
%{ endif ~}
