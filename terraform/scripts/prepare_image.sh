#!/usr/bin/env bash
# Prépare l'image de base Ubuntu 22.04 (à lancer une seule fois).
set -euo pipefail
source "$(dirname "$0")/common.sh"

URL="https://cloud-images.ubuntu.com/jammy/current"
IMAGE="jammy-server-cloudimg-amd64.vmdk"
BASE_DIR="${1:-$ORION_VM_ROOT/base}"
DISK_MB=10240

mkdir -p "$BASE_DIR"
BASE_DIR="$(cd "$BASE_DIR" && pwd)"
cd "$BASE_DIR"

if [ -f jammy.vdi ]; then
  echo "L'image $BASE_DIR/jammy.vdi existe déjà."
  exit 0
fi

echo "1/3 Téléchargement de l'image officielle Ubuntu (environ 650 Mo)..."
curl -fsSL "$URL/SHA256SUMS" | grep "$IMAGE\$" > SHA256SUMS
if ! sha256sum --check --status SHA256SUMS 2>/dev/null; then
  curl -fL -o "$IMAGE" "$URL/$IMAGE"
  sha256sum --check SHA256SUMS
fi

echo "2/3 Conversion au format VirtualBox (VDI)..."
src="$(host_join "$BASE_DIR" "$IMAGE")"
vdi="$(host_join "$BASE_DIR" jammy.vdi)"
vbox clonemedium disk "$src" "$vdi" --format VDI

echo "3/3 Agrandissement du disque si nécessaire..."
size="$(vbox showmediuminfo disk "$vdi" | awk '/^Capacity:/ {print $2}')"
if [ "$size" -lt "$DISK_MB" ]; then
  vbox modifymedium disk "$vdi" --resize "$DISK_MB"
fi

vbox closemedium disk "$vdi"
vbox closemedium disk "$src" 2>/dev/null || true
rm -f "$IMAGE" SHA256SUMS
echo "Image prête : $BASE_DIR/jammy.vdi"
