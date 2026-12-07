#!/usr/bin/env bash
# Boot the vpnvm image with QEMU from Nix (Apple Silicon, HVF acceleration).
# Usage: bash run-vm.sh        (first run copies the image from ./result)
set -euo pipefail
cd "$(dirname "$0")"

DISK="${VM_DISK:-vpnvm.qcow2}"
MEM="${VM_MEM:-2048}"
CPUS="${VM_CPUS:-2}"

if [ ! -f "$DISK" ]; then
  src=$(ls result/*.qcow2 2>/dev/null | head -n1 || true)
  [ -n "$src" ] || { echo "No $DISK and no ./result image. Run: nix build .#packages.aarch64-linux.image" >&2; exit 1; }
  cp "$src" "$DISK"
  chmod u+w "$DISK"
  echo "Copied $src -> $DISK"
fi

exec nix shell nixpkgs#qemu -c bash -c '
  fw="$(dirname "$(command -v qemu-system-aarch64)")/../share/qemu/edk2-aarch64-code.fd"
  exec qemu-system-aarch64 \
    -machine virt,highmem=on \
    -accel hvf -cpu host \
    -smp "'"$CPUS"'" -m "'"$MEM"'" \
    -bios "$fw" \
    -device virtio-gpu-pci \
    -device qemu-xhci -device usb-kbd -device usb-tablet \
    -drive file="'"$DISK"'",if=virtio,format=qcow2 \
    -nic user,model=virtio-net-pci,hostfwd=tcp::2222-:22 \
    -display cocoa
'
