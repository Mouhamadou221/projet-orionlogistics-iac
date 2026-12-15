terraform {
  required_version = ">= 1.5.0"
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

locals {
  # Les serveurs web sont calculés à partir de web_count : web1, web2, web3...
  web_vms = {
    for i in range(var.web_count) : "web${i + 1}" => {
      ip     = cidrhost(var.network_cidr, var.web_first_host_number + i)
      memory = var.memory.web
    }
  }
  lb_vms = { lb1 = { ip = cidrhost(var.network_cidr, var.lb_host_number), memory = var.memory.lb } }
  db_vms = { db1 = { ip = cidrhost(var.network_cidr, var.db_host_number), memory = var.memory.db } }
  vms    = merge(local.lb_vms, local.db_vms, local.web_vms)

  ssh_private_key = pathexpand(var.ssh_key_path)
  ssh_public_key  = trimspace(file("${local.ssh_private_key}.pub"))
}

# Une ressource par VM. Elle pilote VirtualBox avec VBoxManage.
resource "terraform_data" "vm" {
  for_each = local.vms

  # Valeurs gardées dans l'état : le script de destruction en a besoin.
  input = {
    name   = "orion-${var.environment}-${each.key}"
    ip     = each.value.ip
    vm_dir = var.vm_dir
  }

  # Si une de ces valeurs change, la VM est détruite puis recréée.
  triggers_replace = [
    each.value.ip,
    each.value.memory,
    var.cpus,
    var.base_disk,
    var.ssh_user,
    local.ssh_public_key,
  ]

  lifecycle {
    precondition {
      condition     = terraform.workspace == var.environment
      error_message = "Mauvais workspace. Lancer : terraform workspace select -or-create ${var.environment}"
    }
  }

  provisioner "local-exec" {
    command = "bash ${path.module}/scripts/create_vm.sh"
    environment = {
      VM_NAME      = self.output.name
      VM_IP        = self.output.ip
      VM_DIR       = self.output.vm_dir
      VM_MEMORY    = each.value.memory
      VM_CPUS      = var.cpus
      BASE_DISK    = var.base_disk
      HOST_IP      = cidrhost(var.network_cidr, 1)
      SSH_USER     = var.ssh_user
      SSH_KEY      = local.ssh_private_key
      MAC_NAT      = format("0800270A00%02X", split(".", each.value.ip)[3])
      MAC_INTERNAL = format("0800270B00%02X", split(".", each.value.ip)[3])
      USER_DATA = templatefile("${path.module}/templates/user-data.tpl", {
        hostname       = each.key
        ssh_user       = var.ssh_user
        ssh_public_key = local.ssh_public_key
      })
      NETWORK_CONFIG = templatefile("${path.module}/templates/network-config.tpl", {
        mac_nat      = format("08:00:27:0a:00:%02x", split(".", each.value.ip)[3])
        mac_internal = format("08:00:27:0b:00:%02x", split(".", each.value.ip)[3])
        ip_cidr      = "${each.value.ip}/${split("/", var.network_cidr)[1]}"
      })
    }
  }

  provisioner "local-exec" {
    when    = destroy
    command = "bash ${path.module}/scripts/destroy_vm.sh"
    environment = {
      VM_NAME = self.output.name
      VM_IP   = self.output.ip
      VM_DIR  = self.output.vm_dir
    }
  }
}

# Inventaire Ansible généré à partir du template.
resource "local_file" "inventory" {
  filename        = "${path.module}/../ansible/inventories/${var.environment}/hosts.ini"
  file_permission = "0644"
  content = templatefile("${path.module}/templates/inventory.tpl", {
    environment = var.environment
    lb          = local.lb_vms
    web         = local.web_vms
    db          = local.db_vms
  })
  depends_on = [terraform_data.vm]
}
