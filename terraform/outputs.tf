output "lb_ip" {
  description = "Adresse IP du répartiteur de charge"
  value       = local.lb_vms["lb1"].ip
}

output "web_ips" {
  description = "Adresses IP des serveurs web"
  value       = { for name, vm in local.web_vms : name => vm.ip }
}

output "db_ip" {
  description = "Adresse IP de la base de données"
  value       = local.db_vms["db1"].ip
}

output "application_url" {
  description = "Adresse de l'application"
  value       = "http://${local.lb_vms["lb1"].ip}"
}
