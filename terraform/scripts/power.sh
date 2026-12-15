#!/usr/bin/env bash
# Démarre ou éteint proprement toutes les VM d'un environnement.
# Usage : scripts/power.sh staging start | scripts/power.sh staging stop
set -euo pipefail
source "$(dirname "$0")/common.sh"

vbox list vms | grep -o "\"orion-$1-[^\"]*\"" | tr -d '"' | while read -r vm; do
  case "$2" in
    start) vbox startvm "$vm" --type headless || true ;;
    stop) vbox controlvm "$vm" acpipowerbutton || true ;;
    *) echo "Action inconnue : $2"; exit 1 ;;
  esac
done
