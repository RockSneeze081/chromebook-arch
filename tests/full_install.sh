#!/usr/bin/env bash
# Instalación completa en un disco de imagen. Solo para CI (contenedor Arch con --privileged).
set -Eeuo pipefail
cd "$(dirname "$0")/.."
source ./install.sh
VM=1 SRC=$PWD USERNAME=prueba HOST=deck PASSWORD=prueba EXTRA_OK=()
trap 'on_error $LINENO' ERR
IMG=${1:-/work/disk.img}
truncate -s 28G "$IMG"
DISK=$(losetup -fP --show "$IMG") P=p DISK_GIB=28
# En un contenedor no hay udev: se crean a mano los nodos de las particiones.
partprobe() { command partprobe "$@" || true
  local n dev; for n in 1 2; do dev=/sys/block/${DISK##*/}/${DISK##*/}p$n/dev
    [[ -b $DISK"p$n" ]] || mknod "$DISK"p$n b "$(cut -d: -f1 "$dev")" "$(cut -d: -f2 "$dev")"; done; }
udevadm() { :; }
prepare_pacman
partition
install_base
configure_system
chromebook_fixes
install_desktop
# Consola serie, para poder ver el arranque desde fuera.
sed -i 's/ quiet$/ console=ttyS0 systemd.log_target=console/' "$MNT/boot/loader/entries/arch.conf"
echo "=== Hyprland"
run runuser -l prueba -c 'XDG_RUNTIME_DIR=/tmp Hyprland --verify-config -c ~/.config/hypr/hyprland.lua'
echo "=== Noctalia"
run runuser -l prueba -c 'noctalia config validate'
echo "=== Espacio"; df -h "$MNT"
run bash -c 'rm -rf /var/cache/pacman/pkg/*'; sync; df -h "$MNT"
printf 'Avisos: %s\n' "${WARNINGS[@]:-ninguno}"
unmount_all; losetup -d "$DISK"
# Los extras tienen que haberse instalado.
if printf '%s\n' "${WARNINGS[@]}" | grep -E "no se ha instalado|lote de extras"; then exit 1; fi
