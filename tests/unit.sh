#!/usr/bin/env bash
# shellcheck disable=SC2016
# Pruebas de los seguros: modelo, disco y WiFi. No tocan ningún disco.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); fails=0
check() { if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "MAL  $1: esperaba '$3', sale '$2'"; fails=1; fi; }
fake() { # fake MODELO disco:tipo:GiB...
  rm -rf "${T:?}/sys"; mkdir -p "$T/sys/class/dmi/id"; echo "$1" >"$T/sys/class/dmi/id/product_name"; shift
  local d n t g; for d; do IFS=: read -r n t g <<<"$d"; mkdir -p "$T/sys/block/$n/device"
    echo "$t" >"$T/sys/block/$n/device/type"; echo $((g * 2097152)) >"$T/sys/block/$n/size"; done
}
sub() { DECK_SYS=$T/sys bash -c "source ./install.sh; set +e; $1" 2>&1; }
yes_no() { if DECK_SYS=$T/sys bash -c "source ./install.sh; $1" >/dev/null 2>&1; then echo si; else echo no; fi; }

fake Phaser360 mmcblk0:MMC:29 mmcblk1:SD:64
check "acepta el 300e Intel" "$(yes_no check_model)" si
check "elige la eMMC y no la microSD" "$(sub 'find_disk >/dev/null; echo $DISK$P')" /dev/mmcblk0p
fake Phaser360 mmcblk1:MMC:29 mmcblk0:SD:29
check "eMMC con otro número" "$(sub 'find_disk >/dev/null; echo $DISK')" /dev/mmcblk1
fake "Prestige 14 AI Studio C1VFG" mmcblk0:MMC:29
check "rechaza el MSI" "$(yes_no check_model)" no
fake Phaser360 mmcblk1:SD:64
check "se niega si solo hay microSD" "$(yes_no find_disk)" no
fake Phaser360 mmcblk0:MMC:29 mmcblk1:MMC:29
check "se niega si hay dos internos" "$(yes_no find_disk)" no
fake Treeya360 mmcblk0:MMC:29
check "rechaza el 300e AMD" "$(yes_no check_model)" no

mkdir -p /var/lib/iwd "$T/mnt"
printf '[Security]\nPreSharedKey=abc\nPassphrase=cla\\ve 1\n' >/var/lib/iwd/Casa.psk
printf '[Security]\nPassphrase=otra\n' >"/var/lib/iwd/=436166c3a9.psk"
sub "MNT=$T/mnt; copy_wifi" >/dev/null
W=$(cat "$T"/mnt/etc/NetworkManager/system-connections/*)
check "WiFi: nombre simple" "$(grep -c '^ssid=Casa$' <<<"$W")" 1
check "WiFi: nombre con acentos" "$(grep -c '^ssid=Café$' <<<"$W")" 1
check "WiFi: clave escapada" "$(grep -cF 'psk=cla\\ve 1' <<<"$W")" 1
check "WiFi: permisos" "$(stat -c %a "$T"/mnt/etc/NetworkManager/system-connections/wifi-1.nmconnection)" 600
rm -f /var/lib/iwd/Casa.psk "/var/lib/iwd/=436166c3a9.psk"; rm -rf "$T"
exit $fails
