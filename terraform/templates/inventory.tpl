# Environnement ${environment} - fichier généré par Terraform, ne pas modifier.
[lb]
%{ for name, vm in lb ~}
${name} ansible_host=${vm.ip}
%{ endfor ~}

[web]
%{ for name, vm in web ~}
${name} ansible_host=${vm.ip}
%{ endfor ~}

[db]
%{ for name, vm in db ~}
${name} ansible_host=${vm.ip}
%{ endfor ~}
