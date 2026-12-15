# Fonctions partagées par les scripts. Ce fichier est chargé avec "source".
# Le même code fonctionne sous WSL (VirtualBox côté Windows) et sous Linux natif.

if grep -qi microsoft /proc/version 2>/dev/null; then
  ORION_WSL=1
  VBOXMANAGE="${VBOXMANAGE:-/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe}"
  ORION_VM_ROOT="${ORION_VM_ROOT:-/mnt/c/orion-vms}"
else
  ORION_WSL=0
  VBOXMANAGE="${VBOXMANAGE:-VBoxManage}"
  ORION_VM_ROOT="${ORION_VM_ROOT:-$HOME/orion-vms}"
fi
KNOWN_HOSTS="$HOME/.ssh/known_hosts_orion"

# Lance VBoxManage. Sous WSL, on retire les fins de ligne Windows (\r).
vbox() {
  "$VBOXMANAGE" "$@" </dev/null | tr -d '\r'
}

# Chemin d'un fichier tel que VirtualBox le voit.
# WSL : /mnt/c/orion-vms + disk.vdi -> C:\orion-vms\disk.vdi
# Linux : /home/moi/orion-vms + disk.vdi -> /home/moi/orion-vms/disk.vdi
# Le dossier doit exister, le fichier non.
host_join() {
  if [ "$ORION_WSL" = 1 ]; then
    printf '%s\\%s' "$(wslpath -w "$1")" "$2"
  else
    printf '%s/%s' "$(readlink -f "$1")" "$2"
  fi
}

# Chemin d'un dossier tel que VirtualBox le voit.
host_path() {
  if [ "$ORION_WSL" = 1 ]; then wslpath -w "$1"; else readlink -f "$1"; fi
}

# Valeurs par défaut quand Terraform laisse vm_dir ou base_disk vides.
VM_DIR="${VM_DIR:-$ORION_VM_ROOT}"
BASE_DISK="${BASE_DISK:-$ORION_VM_ROOT/base/jammy.vdi}"
