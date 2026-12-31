#!/usr/bin/env bash
# Instalación completa en un disco de imagen. Solo para CI (contenedor Arch con --privileged).
set -Eeuo pipefail
cd "$(dirname "$0")/.."
source ./install.sh
VM=1 SRC=$PWD USERNAME=prueba HOST=deck USER_PASSWORD='pruebañ' DISK_PASSWORD='prueba-disco' EXTRA_OK=()
export DM_DISABLE_UDEV=1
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
install_aur
configure_system
chromebook_fixes
install_desktop
# Registro por el puerto serie, dejando la contraseña del disco en pantalla.
sed -i 's/ quiet$/ console=ttyS0 console=tty0 systemd.log_target=console/' "$MNT/boot/loader/entries/arch.conf"
echo "=== Hyprland"
run runuser -l prueba -c 'XDG_RUNTIME_DIR=/tmp Hyprland --verify-config -c ~/.config/hypr/hyprland.lua'
echo "=== Noctalia"
run runuser -l prueba -c 'noctalia config validate'
echo "=== Herramientas del menú"
lacking=0
while IFS=$'\t' read -r name _ cmd _; do
  [[ $name && $name != \#* ]] || continue
  bin=${cmd%% *}
  [[ $bin == sudo ]] && bin=$(cut -d' ' -f2 <<<"$cmd")
  run runuser -l prueba -c "PATH=\$PATH:~/.local/bin command -v $bin" >/dev/null </dev/null || { echo "FALTA $name ($bin)"; lacking=1; }
done <tools.tsv
(( lacking == 0 )) && echo "todas presentes"
echo "=== Espacio"; df -h "$MNT"
run bash -c 'rm -rf /var/cache/pacman/pkg/*'; sync; df -h "$MNT"
printf 'Avisos: %s\n' "${WARNINGS[@]:-ninguno}"
unmount_all; losetup -d "$DISK"
# Los extras tienen que haberse instalado.
if (( lacking )) || printf '%s\n' "${WARNINGS[@]}" | grep -E "no se ha|no he podido|lote de extras"; then exit 1; fi
