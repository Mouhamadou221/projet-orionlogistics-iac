#!/usr/bin/env bash
# Crée et démarre une VM VirtualBox. Appelé par Terraform (variables d'environnement).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/common.sh"

# Repartir d'une situation propre si une création précédente a échoué.
flock -o /tmp/orion-vbox.lock bash "$here/destroy_vm.sh"

[ -f "$BASE_DISK" ] || { echo "Image absente : lancer scripts/prepare_image.sh"; exit 1; }

# 1. Disque cloud-init : un petit CD nommé "cidata" lu au premier démarrage.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
printf '%s\n' "$USER_DATA" > "$tmp/user-data"
printf '%s\n' "$NETWORK_CONFIG" > "$tmp/network-config"
printf 'instance-id: %s-%s\nlocal-hostname: %s\n' \
  "$VM_NAME" "$(date +%s)" "${VM_NAME##*-}" > "$tmp/meta-data"
genisoimage -quiet -output "$tmp/seed.iso" -volid cidata -joliet -rock \
  "$tmp/user-data" "$tmp/meta-data" "$tmp/network-config"

mkdir -p "$VM_DIR/$VM_NAME"
cp "$tmp/seed.iso" "$VM_DIR/$VM_NAME/seed.iso"

# 2. Carte réseau privé hôte : celle qui porte l'adresse 192.168.56.1.
adapter="$(vbox list hostonlyifs | awk -F': +' -v ip="$HOST_IP" \
  '/^Name:/ {name=$2} /^IPAddress:/ && $2 == ip {print name}')"
[ -n "$adapter" ] || { echo "Aucune carte réseau privé hôte en $HOST_IP"; exit 1; }

# 3. Création de la VM. Le verrou évite que deux VM copient l'image en même temps.
(
  flock 9
  vbox createvm --name "$VM_NAME" --ostype Ubuntu_64 \
    --basefolder "$(host_path "$VM_DIR")" --register
  vbox modifyvm "$VM_NAME" \
    --memory "$VM_MEMORY" --cpus "$VM_CPUS" --ioapic on --rtcuseutc on \
    --graphicscontroller vmsvga --vram 16 \
    --nic1 nat --nictype1 virtio --macaddress1 "$MAC_NAT" --natdnshostresolver1 on \
    --nic2 hostonly --nictype2 virtio --macaddress2 "$MAC_INTERNAL" \
    --hostonlyadapter2 "$adapter" \
    --uart1 0x3F8 4 --uartmode1 file "$(host_join "$VM_DIR/$VM_NAME" console.log)"
  vbox clonemedium disk "$(host_path "$BASE_DISK")" \
    "$(host_join "$VM_DIR/$VM_NAME" disk.vdi)" --format VDI
  vbox storagectl "$VM_NAME" --name SATA --add sata --portcount 2 --bootable on
  vbox storageattach "$VM_NAME" --storagectl SATA --port 0 --device 0 \
    --type hdd --medium "$(host_join "$VM_DIR/$VM_NAME" disk.vdi)"
  vbox storageattach "$VM_NAME" --storagectl SATA --port 1 --device 0 \
    --type dvddrive --medium "$(host_join "$VM_DIR/$VM_NAME" seed.iso)"
  vbox startvm "$VM_NAME" --type headless
) 9>/tmp/orion-vbox.lock

# 4. Attendre que SSH réponde, puis que cloud-init ait terminé.
ssh_vm() {
  ssh -n -i "$SSH_KEY" -o BatchMode=yes -o ConnectTimeout=5 \
    -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile="$KNOWN_HOSTS" \
    "$SSH_USER@$VM_IP" "$@"
}
for _ in $(seq 1 60); do
  if ssh_vm true 2>/dev/null; then
    ssh_vm "cloud-init status --wait" || [ $? -eq 2 ]
    echo "$VM_NAME est prête ($VM_IP)"
    exit 0
  fi
  sleep 5
done
echo "$VM_NAME ne répond pas en SSH. Voir $VM_DIR/$VM_NAME/console.log"
exit 1
