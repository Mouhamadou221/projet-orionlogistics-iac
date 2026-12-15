variable "environment" {
  description = "Nom de l'environnement (staging ou production)"
  type        = string
  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "L'environnement doit être staging ou production."
  }
}

variable "web_count" {
  description = "Nombre de serveurs web"
  type        = number
  validation {
    condition     = var.web_count >= 1 && var.web_count <= 9
    error_message = "Le nombre de serveurs web doit être compris entre 1 et 9."
  }
}

variable "memory" {
  description = "Mémoire de chaque type de VM, en Mo"
  type = object({
    lb  = number
    web = number
    db  = number
  })
  default = {
    lb  = 1024
    web = 1024
    db  = 1024
  }
}

variable "cpus" {
  description = "Nombre de processeurs par VM"
  type        = number
  default     = 1
}

variable "network_cidr" {
  description = "Réseau privé hôte (host-only) de VirtualBox"
  type        = string
  default     = "192.168.56.0/24"
}

variable "lb_host_number" {
  description = "Dernier nombre de l'adresse IP du répartiteur de charge"
  type        = number
}

variable "db_host_number" {
  description = "Dernier nombre de l'adresse IP de la base de données"
  type        = number
}

variable "web_first_host_number" {
  description = "Dernier nombre de l'adresse IP du premier serveur web (les suivants s'incrémentent)"
  type        = number
}

variable "vm_dir" {
  description = "Dossier des VM. Vide : ~/orion-vms sous Linux, /mnt/c/orion-vms sous WSL (voir scripts/common.sh)"
  type        = string
  default     = ""
}

variable "base_disk" {
  description = "Image de base Ubuntu 22.04 (scripts/prepare_image.sh). Vide : <dossier des VM>/base/jammy.vdi"
  type        = string
  default     = ""
}

variable "ssh_user" {
  description = "Utilisateur créé par cloud-init et utilisé par Ansible"
  type        = string
  default     = "ansible"
}

variable "ssh_key_path" {
  description = "Chemin de la clé SSH privée (la clé publique est le même chemin avec .pub)"
  type        = string
  default     = "~/.ssh/id_ed25519_orion"
}
