#!/usr/bin/env bash
# Arrête et supprime une VM VirtualBox. Ne fait rien si elle n'existe pas.
set -euo pipefail
source "$(dirname "$0")/common.sh"

if vbox list vms | grep "^\"$VM_NAME\" " >/dev/null; then
  vbox controlvm "$VM_NAME" poweroff >/dev/null 2>&1 || true
  for essai in 1 2 3 4 5; do
    sleep 2
    vbox unregistervm "$VM_NAME" --delete && break
    [ "$essai" -lt 5 ] || { echo "Suppression de $VM_NAME impossible"; exit 1; }
  done
fi
rm -rf "${VM_DIR:?}/${VM_NAME:?}"
[ ! -f "$KNOWN_HOSTS" ] || ssh-keygen -R "$VM_IP" -f "$KNOWN_HOSTS" >/dev/null 2>&1 || true
