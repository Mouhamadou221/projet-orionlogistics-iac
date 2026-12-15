#!/usr/bin/env bash
# Déploie un environnement complet : Terraform puis Ansible.
# Usage : ./deploy.sh staging ou ./deploy.sh production
set -euo pipefail
cd "$(dirname "$0")"

environnement="${1:-}"
case "$environnement" in
  staging|production) ;;
  *) echo "Usage : $0 staging|production"; exit 1 ;;
esac

cd terraform
terraform init -input=false
terraform workspace select -or-create "$environnement"
terraform apply -var-file="$environnement.tfvars"

cd ../ansible
ansible-playbook -i "inventories/$environnement/hosts.ini" site.yml --ask-vault-pass
