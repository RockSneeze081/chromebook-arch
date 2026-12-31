#!/usr/bin/env bash
# Arranca la imagen con QEMU y saca capturas. Solo para CI.
set -uo pipefail
mode=$1 mon=/tmp/mon log=shots/$1.log
mkdir -p shots; rm -f "$mon"
[[ -f /tmp/vars.fd ]] || cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/vars.fd
qemu-system-x86_64 -enable-kvm -cpu host -m 4096 -smp 4 -display none -serial "file:$log" \
  -monitor "unix:$mon,server,nowait" -device virtio-vga,xres=1280,yres=720 -device virtio-tablet \
  -nic user,model=virtio-net-pci \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/vars.fd \
  -drive file=/mnt/work/disk.img,format=raw,if=virtio &
qemu=$!
hmp() { echo "$1" | socat - "unix-connect:$mon" >/dev/null 2>&1; }
shot() { hmp "screendump /tmp/s.ppm"; sleep 2; convert /tmp/s.ppm "shots/$1.png"; }
if [[ $mode == acceso ]]; then
  sleep 60; shot acceso
  # Contraseña con ñ: solo entra si el teclado es el español.
  for k in p r u e b a semicolon ret; do hmp "sendkey $k"; sleep 1; done
  sleep 30; shot acceso-dentro
else
  sleep 75; shot 0-previo; shot 1-inicio
  hmp "sendkey meta_l-t"; sleep 7; shot 2-tokyo
  hmp "sendkey meta_l-t"; sleep 7; shot 3-gruvbox
  hmp "sendkey meta_l-d"; sleep 5; shot 4-herramientas
  for k in 4 3 3; do hmp "sendkey $k"; sleep 1; done; sleep 1; shot 5-busca-433
  hmp "sendkey esc"; sleep 2
  hmp "sendkey meta_l-h"; sleep 4; shot 6-chuleta
  hmp "sendkey q"; sleep 2
  hmp "sendkey meta_l-spc"; sleep 4; shot 7-lanzador
  hmp "sendkey esc"; sleep 2
  hmp "sendkey meta_l-g"; sleep 3; shot 8-puntero
  hmp "sendkey esc"; sleep 1
  hmp "sendkey meta_l-b"; sleep 30; shot 9-navegador
  hmp "sendkey meta_l-3"; sleep 2
  hmp "sendkey meta_l-e"; sleep 5; shot 10-archivos
  hmp "sendkey meta_l-s"; sleep 4; shot 11-control
fi
hmp system_powerdown; sleep 12; kill "$qemu" 2>/dev/null
grep -aE 'Failed to start|Dependency failed' "$log" && exit 1
grep -aE 'Reached target.*Graphical|Started.*[Gg]reet' "$log"
