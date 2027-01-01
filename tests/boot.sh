#!/usr/bin/env bash
# Arranca la imagen con QEMU y saca capturas. Solo para CI.
set -uo pipefail
mode=$1 mon=/tmp/mon log=shots/$1.log
mkdir -p shots; rm -f "$mon"
[[ -f /tmp/vars.fd ]] || cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/vars.fd
qemu-system-x86_64 -enable-kvm -cpu host -m 4096 -smp 4 -display none -serial "file:$log" \
  -monitor "unix:$mon,server,nowait" -device virtio-vga,xres=1344,yres=768 -device virtio-tablet \
  -nic user,model=virtio-net-pci -audiodev none,id=a -device intel-hda -device hda-duplex,audiodev=a \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/vars.fd \
  -drive file=/mnt/work/disk.img,format=raw,if=virtio &
qemu=$!
hmp() { echo "$1" | socat - "unix-connect:$mon" >/dev/null 2>&1; }
shot() { hmp "screendump /tmp/s.ppm"; sleep 2; convert /tmp/s.ppm "shots/$1.png"; }
type_keys() { local k; for k in "$@"; do hmp "sendkey $k"; sleep 0.4; done; }
run_term() { hmp "sendkey meta_l-ret"; sleep 5; type_keys f a s t f e t c h ret; sleep 4; }
sleep 25; [[ $mode == acceso ]] && shot 0-disco
# prueba-disco: el guion está en otra tecla si el teclado no es español.
type_keys p r u e b a slash d i s c o ret
sleep 60
if [[ $mode == acceso ]]; then
  shot acceso
  type_keys p r u e b a semicolon ret
  sleep 30; shot acceso-dentro
else
  shot 1-al-entrar
  type_keys l s ret; sleep 1; type_keys n o e x i s t e ret; sleep 2; shot 2-caritas
  type_keys m u s i c a ret; sleep 8
  hmp "sendkey meta_l-q"; sleep 3; shot 3-escritorio-con-musica
  # Preview of the cockpit startup mode (deck startup cockpit)
  hmp "sendkey meta_l-ret"; sleep 4
  type_keys d e c k spc s t a r t u p spc c o c k p i t ret; sleep 12; shot 3b-cockpit
  hmp "sendkey meta_l-spc"; sleep 4; shot 4-lanzador
  hmp "sendkey esc"; sleep 2
  hmp "sendkey meta_l-s"; sleep 4; shot 5-control
  hmp "sendkey esc"; sleep 2
  hmp "sendkey meta_l-q"; sleep 2
  hmp "sendkey meta_l-d"; sleep 4; shot 6-herramientas
  hmp "sendkey esc"; sleep 2
  hmp "sendkey meta_l-e"; sleep 4; shot 7-archivos
  hmp "sendkey meta_l-b"; sleep 25; shot 8-navegador
  hmp "sendkey meta_l-l"; sleep 6; shot 9-bloqueo
fi
hmp system_powerdown; sleep 12; kill "$qemu" 2>/dev/null
grep -aE 'Failed to start|Dependency failed' "$log" && exit 1
exit 0
