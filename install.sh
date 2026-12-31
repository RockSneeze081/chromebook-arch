#!/usr/bin/env bash
# Instala Arch + Hyprland + Noctalia en un Lenovo 300e Chromebook 2nd Gen (Intel).
# Se ejecuta como root desde el USB de instalación de Arch. BORRA la memoria interna.
set -Eeuo pipefail

REPO="${DECK_REPO:-RockSneeze081/chromebook-arch}"
REF="${DECK_REF:-main}"
KEYMAP="${DECK_KEYMAP:-es}"
XKB="${DECK_XKB:-es}"
LOCALE="${DECK_LOCALE:-es_ES.UTF-8}"
TZONE="${DECK_TZ:-Europe/Madrid}"
VM="${DECK_VM:-0}"               # 1 = ensayo en máquina virtual

# Scripts de terceros fijados a una versión revisada.
AUDIO_REPO=https://github.com/WeirdTreeThing/chromebook-linux-audio
AUDIO_REV=84b700e271145df82ae71d0497af11705a2bb166
KBD_REPO=https://github.com/WeirdTreeThing/cros-keyboard-map
KBD_REV=965a6839dcf17627e717dc07bfde0650f882679b

SYS="${DECK_SYS:-/sys}"
MNT=/mnt
LOG=/tmp/deck-install.log
SRC=""
WARNINGS=()

# Sin estos paquetes no hay sistema: si falta uno, se para antes de borrar.
CORE=(base pacman archlinux-keyring linux linux-firmware intel-ucode sof-firmware btrfs-progs dosfstools cryptsetup
  networkmanager sudo git base-devel zram-generator python nano man-db
  hyprland noctalia noctalia-greeter greetd kitty
  pipewire pipewire-pulse pipewire-alsa pipewire-jack wireplumber alsa-utils alsa-ucm-conf
  mesa vulkan-intel xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  xdg-user-dirs keyd bluez bluez-utils polkit upower brightnessctl playerctl accountsservice
  noto-fonts ttf-jetbrains-mono-nerd)

# Si uno de estos ya no existe con ese nombre, se salta y se apunta.
EXTRA=(
  # Escritorio, todo manejable con el teclado
  firefox firefox-i18n-es-es yazi neovim fastfetch btop cava mpv imv starship fzf fd ripgrep
  papirus-icon-theme spotify-launcher
  bash-completion unzip wget openssh wiremix bluetui
  noto-fonts-emoji power-profiles-daemon iio-sensor-proxy
  # Flipper, micros y buses
  qflipper esptool platformio-core arduino-cli python-pipx picocom openocd
  avrdude flashrom gdb sigrok-cli pulseview
  # Radio y señales
  rtl-sdr hackrf soapyrtlsdr gnuradio gnuradio-companion gnuradio-osmosdr gqrx inspectrum urh
  rtl_433 multimon-ng sox
  # Redes y reversing
  wireshark-qt termshark nmap tcpdump kismet aircrack-ng hcxtools hcxdumptool
  hashcat bettercap mitmproxy iw usbutils binwalk radare2 ghidra
  # Estudio
  zathura zathura-pdf-poppler xournalpp libqalculate tectonic typst
  jupyterlab python-numpy python-scipy python-matplotlib python-sympy)

say()  { printf '\n\033[1;35m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
ok()   { printf '    \033[32m%s\033[0m\n' "$*"; }
warn() { printf '    \033[33maviso: %s\033[0m\n' "$*"; WARNINGS+=("$*"); }
die()  { printf '\n\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

on_error() {
  local code=$? line=$1
  printf '\n\033[1;31mHa fallado en la línea %s (código %s).\033[0m\n' "$line" "$code" >&2
  printf 'Registro: %s\nPuedes volver a lanzar el script: empieza de cero.\n' "$LOG" >&2
  exit "$code"
}

ask() { # ask VARIABLE "texto" "por defecto"
  local reply
  read -rp "    $2 [$3]: " reply </dev/tty
  printf -v "$1" '%s' "${reply:-$3}"
}

# Deja la contraseña en PASSWORD.
ask_password() {
  local a b
  while :; do
    read -rsp "    Contraseña $1: " a </dev/tty; echo
    read -rsp "    Repítela: " b </dev/tty; echo
    [[ -n $a && $a == "$b" ]] && break
    echo "    Vacía o distinta. Otra vez."
  done
  PASSWORD=$a
}

# ---------------------------------------------------------------- comprobaciones

check_model() {
  local product
  product=$(cat "$SYS/class/dmi/id/product_name" 2>/dev/null || true)
  if [[ $VM == 1 ]]; then
    systemd-detect-virt --vm --quiet || die "DECK_VM=1 solo vale dentro de una máquina virtual."
    ok "Ensayo en máquina virtual"
    return
  fi
  shopt -s nocasematch
  if [[ $product == phaser* ]]; then
    ok "Modelo: $product"
  else
    die "Este equipo es '$product', no el Chromebook 300e Intel (Phaser). No toco nada."
  fi
  shopt -u nocasematch
}

find_disk() {
  local dev name size live found=()
  live=$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null || true)
  if [[ $VM == 1 ]]; then
    found=("$SYS"/block/vd[a-z])
    [[ -e ${found[0]} ]] || die "No encuentro el disco virtual (usa VirtIO)."
  else
    # "MMC" es memoria soldada; una microSD dice "SD".
    for dev in "$SYS"/block/mmcblk[0-9]; do
      [[ -r $dev/device/type && $(<"$dev/device/type") == MMC ]] && found+=("$dev")
    done
  fi
  (( ${#found[@]} == 1 )) || die "Esperaba un solo disco interno y he visto ${#found[@]}."
  name=${found[0]##*/}
  DISK=/dev/$name
  [[ -n $live && $live == "$DISK"* ]] && die "$DISK es el USB de instalación."
  size=$(( $(<"${found[0]}/size") / 2097152 ))
  (( size >= 14 && size <= 256 )) || die "$DISK mide ${size} GiB, no me cuadra."
  DISK_GIB=$size
  if [[ $DISK == *[0-9] ]]; then P=p; else P=""; fi
  ok "Disco interno: $DISK (${size} GiB)"
}

check_live() {
  (( EUID == 0 )) || die "Ejecútalo como root."
  [[ $(cat "$SYS/firmware/efi/fw_platform_size" 2>/dev/null) == 64 ]] ||
    die "No ha arrancado en modo UEFI de 64 bits."
  command -v pacstrap >/dev/null || die "Esto se lanza desde el USB de Arch."
  curl -fsS -m 15 -o /dev/null https://geo.mirror.pkgbuild.com/ || die "No hay conexión a internet."
  timedatectl set-ntp true || true
}

prepare_pacman() {
  say "Preparando los repositorios"
  local _
  for _ in $(seq 60); do
    [[ $(systemctl show -p SubState --value pacman-init.service 2>/dev/null) == exited ]] && break
    sleep 2
  done
  pacman -Sy --noconfirm --needed archlinux-keyring

  local missing=() pkg
  for pkg in "${CORE[@]}"; do
    pacman -Sp --print-format %n "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
  done
  (( ${#missing[@]} == 0 )) || die "Faltan paquetes imprescindibles: ${missing[*]}. No he borrado nada."

  EXTRA_OK=()
  for pkg in "${EXTRA[@]}"; do
    if pacman -Sp --print-format %n "$pkg" >/dev/null 2>&1; then
      EXTRA_OK+=("$pkg")
    else
      warn "no está en los repositorios: $pkg"
    fi
  done
  ok "${#CORE[@]} paquetes base y ${#EXTRA_OK[@]} extra disponibles"
}

fetch_source() {
  local here
  here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
  if [[ -f $here/config/hypr/hyprland.lua ]]; then
    SRC=$here
    return
  fi
  SRC=$(mktemp -d)
  curl -fsSL "https://github.com/$REPO/archive/$REF.tar.gz" | tar xz -C "$SRC" --strip-components=1
  [[ -f $SRC/config/hypr/hyprland.lua ]] || die "La descarga de la configuración está incompleta."
}

# ----------------------------------------------------------------- instalación

partition() {
  say "Particionando $DISK"
  swapoff -a || true
  umount -R "$MNT" 2>/dev/null || true
  wipefs -af "$DISK"
  sgdisk --zap-all "$DISK"
  sgdisk -n 1:0:+1G -t 1:ef00 -c 1:ESP -n 2:0:0 -t 2:8309 -c 2:cifrado "$DISK"
  partprobe "$DISK" || true
  udevadm settle
  ESP=$DISK${P}1 LUKS=$DISK${P}2 ROOT=/dev/mapper/root
  [[ -e $ROOT ]] && cryptsetup close root
  printf '%s' "$DISK_PASSWORD" | cryptsetup luksFormat --batch-mode --type luks2 --key-file - "$LUKS"
  printf '%s' "$DISK_PASSWORD" | cryptsetup open --key-file - "$LUKS" root
  mkfs.fat -F 32 -n ESP "$ESP"
  mkfs.btrfs -f -L arch "$ROOT"

  mount "$ROOT" "$MNT"
  local sub
  for sub in @ @home @pkg; do btrfs subvolume create "$MNT/$sub"; done
  umount "$MNT"

  local opts=noatime,compress=zstd:1
  mount -o "$opts,subvol=@" "$ROOT" "$MNT"
  mkdir -p "$MNT"/{home,boot,var/cache/pacman/pkg}
  mount -o "$opts,subvol=@home" "$ROOT" "$MNT/home"
  mount -o "$opts,subvol=@pkg" "$ROOT" "$MNT/var/cache/pacman/pkg"
  mount -o umask=0077 "$ESP" "$MNT/boot"
}

run() { arch-chroot "$MNT" "$@"; }

write_fstab() {
  local esp_id opts=rw,noatime,compress=zstd:1
  ROOT_ID=$(blkid -s UUID -o value "$ROOT")
  esp_id=$(blkid -s UUID -o value "$ESP")
  LUKS_ID=$(blkid -s UUID -o value "$LUKS")
  [[ -n $ROOT_ID && -n $LUKS_ID && -n $esp_id ]] || die "No puedo leer los identificadores de $DISK."
  cat >"$MNT/etc/fstab" <<CONF
UUID=$ROOT_ID  /                      btrfs  $opts,subvol=/@      0 0
UUID=$ROOT_ID  /home                  btrfs  $opts,subvol=/@home  0 0
UUID=$ROOT_ID  /var/cache/pacman/pkg  btrfs  $opts,subvol=/@pkg   0 0
UUID=$esp_id   /boot                  vfat   rw,relatime,umask=0077      0 2
CONF
}

install_base() {
  say "Instalando el sistema (es lo que más tarda)"
  mkdir -p "$MNT/etc"
  # XKBLAYOUT lo lee la pantalla de acceso: sin él usaría teclado americano.
  printf 'KEYMAP=%s\nXKBLAYOUT=%s\n' "$KEYMAP" "$XKB" >"$MNT/etc/vconsole.conf"
  pacstrap -K "$MNT" "${CORE[@]}"
  write_fstab

  say "Instalando aplicaciones y herramientas"
  if ! run pacman -S --noconfirm --needed "${EXTRA_OK[@]}"; then
    warn "el lote de extras ha fallado; pruebo uno a uno"
    local pkg
    for pkg in "${EXTRA_OK[@]}"; do
      run pacman -S --noconfirm --needed "$pkg" || warn "no se ha instalado: $pkg"
    done
  fi
}

# Paquetes de AUR compilados en GitHub, para no tener al Celeron horas compilando.
install_aur() {
  say "Instalando las herramientas de radio de AUR"
  local dir=$MNT/root/aur
  mkdir -p "$dir"
  if curl -fsSL "https://github.com/$REPO/releases/download/paquetes/aur.tar" | tar x -C "$dir" &&
    (cd "$dir" && sha256sum -c --quiet SHA256SUMS); then
    run bash -c 'pacman -U --noconfirm --needed /root/aur/*.pkg.tar.zst' || warn "no se han instalado las herramientas de AUR"
  else
    warn "no he podido descargar las herramientas de AUR"
  fi
  rm -rf "$dir"
}

configure_system() {
  say "Configurando el sistema"
  ln -sf "/usr/share/zoneinfo/$TZONE" "$MNT/etc/localtime"
  run hwclock --systohc || true
  sed -i "s/^#\(${LOCALE}\|en_US.UTF-8\) /\1 /" "$MNT/etc/locale.gen"
  run locale-gen
  echo "LANG=$LOCALE" >"$MNT/etc/locale.conf"
  echo "$HOST" >"$MNT/etc/hostname"

  cat >"$MNT/etc/systemd/zram-generator.conf" <<'CONF'
[zram0]
zram-size = ram
compression-algorithm = zstd
CONF
  cat >"$MNT/etc/sysctl.d/99-deck.conf" <<'CONF'
vm.swappiness = 150
vm.page-cluster = 0
CONF

  run useradd -m -G wheel,uucp,video -s /bin/bash "$USERNAME"
  local group
  for group in wireshark kismet; do
    if run getent group "$group" >/dev/null; then run usermod -aG "$group" "$USERNAME"; fi
  done
  printf '%s:%s\n' "$USERNAME" "$USER_PASSWORD" | run chpasswd
  run passwd -l root
  echo '%wheel ALL=(ALL:ALL) ALL' >"$MNT/etc/sudoers.d/10-wheel"
  chmod 440 "$MNT/etc/sudoers.d/10-wheel"

  say "Instalando el arranque"
  # sd-vconsole carga el teclado español antes de pedir la contraseña del disco.
  mkdir -p "$MNT/etc/mkinitcpio.conf.d"
  echo 'HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck)' \
    >"$MNT/etc/mkinitcpio.conf.d/cifrado.conf"
  run mkinitcpio -P
  run bootctl --variables=yes install || run bootctl install
  cat >"$MNT/boot/loader/loader.conf" <<'CONF'
default arch.conf
timeout 1
editor no
CONF
  cat >"$MNT/boot/loader/entries/arch.conf" <<CONF
title   Arch Linux
linux   /vmlinuz-linux
initrd  /intel-ucode.img
initrd  /initramfs-linux.img
options rd.luks.name=$LUKS_ID=root rd.luks.options=discard root=/dev/mapper/root rootflags=subvol=@ rw quiet
CONF
  [[ -f $MNT/boot/intel-ucode.img ]] || sed -i '/intel-ucode/d' "$MNT/boot/loader/entries/arch.conf"
  [[ -f $MNT/boot/vmlinuz-linux && -f $MNT/boot/initramfs-linux.img ]] || die "Falta el kernel en /boot."

  run systemctl enable NetworkManager bluetooth keyd greetd systemd-timesyncd fstrim.timer systemd-boot-update
}

# Pasa a NetworkManager las WiFi usadas durante la instalación.
copy_wifi() {
  local file ssid key out n=0
  for file in /var/lib/iwd/*.psk; do
    [[ -f $file ]] || continue
    ssid=$(basename "$file" .psk)
    if [[ $ssid == =* ]]; then ssid=$(printf '%b' "$(sed 's/^=//; s/../\\x&/g' <<<"$ssid")"); fi
    key=$(sed -n 's/^Passphrase=//p' "$file")
    [[ -n $key ]] || key=$(sed -n 's/^PreSharedKey=//p' "$file")
    [[ -n $key ]] || continue
    n=$((n + 1))
    out=$MNT/etc/NetworkManager/system-connections/wifi-$n.nmconnection
    install -Dm600 /dev/null "$out"
    {
      printf '[connection]\nid=wifi-%s\nuuid=%s\ntype=wifi\n\n' "$n" "$(cat /proc/sys/kernel/random/uuid)"
      printf '[wifi]\nmode=infrastructure\nssid=%s\n\n' "${ssid//\\/\\\\}"
      printf '[wifi-security]\nkey-mgmt=wpa-psk\npsk=%s\n\n' "${key//\\/\\\\}"
      printf '[ipv4]\nmethod=auto\n\n[ipv6]\nmethod=auto\n'
    } >"$out"
  done
  ok "Redes WiFi guardadas: $n"
}

clone_pinned() { # clone_pinned URL REVISIÓN DESTINO
  git clone -q "$1" "$3" && git -C "$3" checkout -q "$2"
}

chromebook_fixes() {
  say "Teclado y audio del Chromebook"
  mkdir -p "$MNT/opt/deck" "$MNT/etc/keyd" "$MNT/etc/libinput"
  if clone_pinned "$KBD_REPO" "$KBD_REV" "$MNT/opt/deck/keyboard"; then
    run python3 /opt/deck/keyboard/cros-keyboard-map.py -f /etc/keyd/cros.conf ||
      warn "la fila superior del teclado no se ha configurado"
    cp "$MNT/opt/deck/keyboard/local-overrides.quirks" "$MNT/etc/libinput/"
  else
    warn "no he podido descargar el mapa del teclado"
  fi
  if [[ $VM == 1 ]]; then return; fi
  if clone_pinned "$AUDIO_REPO" "$AUDIO_REV" "$MNT/opt/deck/audio"; then
    run bash -c 'cd /opt/deck/audio && printf "1\n" | ./setup-audio' ||
      warn "el script de audio ha fallado; luego puedes probar: deck audio"
  else
    warn "no he podido descargar el script de audio"
  fi
}

# Fondo del cerezo, tal cual lo publica sddm-astronaut-theme.
install_look() {
  local dir=$1/fondos url
  url=https://raw.githubusercontent.com/Keyitdev/sddm-astronaut-theme/abb3163c724935af888ba5ea9ac0c4f22afd8048/Backgrounds/pixel_sakura_static.png
  mkdir -p "$dir"
  curl -fsSL -o "$dir/cerezo.png" "$url" || warn "no he podido descargar el fondo"
  run papirus-folders -C pink --theme Papirus-Light || warn "las carpetas no se han puesto rosas"
  run ls /usr/share/icons/catppuccin-latte-pink-cursors >/dev/null || warn "falta el cursor rosa"
  mkdir -p "$MNT/etc/dconf/profile" "$MNT/etc/dconf/db/local.d"
  printf 'user-db:user\nsystem-db:local\n' >"$MNT/etc/dconf/profile/user"
  printf "[org/gnome/desktop/interface]\nicon-theme='Papirus-Light'\ncursor-theme='catppuccin-latte-pink-cursors'\n" \
    >"$MNT/etc/dconf/db/local.d/00-fresita"
  run dconf update || warn "dconf no se ha actualizado"
}

install_desktop() {
  say "Poniendo tu escritorio"
  local home=$MNT/home/$USERNAME share
  share=$home/.local/share/deck
  mkdir -p "$home/.config" "$share" "$home/captures"
  cp -R "$SRC/config/." "$home/.config/"
  cp "$SRC/tools.tsv" "$SRC/keys.txt" "$SRC/system/prompt.bash" \
    "$SRC/system/personaje.toml" "$SRC/system/personaje.jsonc" "$share/"
  install_look "$share"
  install -Dm644 "$SRC/system/firefox-policies.json" "$MNT/etc/firefox/policies/policies.json"
  # shellcheck disable=SC2016
  echo 'source ~/.local/share/deck/prompt.bash' >>"$home/.bashrc"
  install -Dm755 "$SRC/bin/deck" "$MNT/usr/local/bin/deck"
  sed -i "s|@HOME@|/home/$USERNAME|g; s|@XKB@|$XKB|g" \
    "$home/.config/noctalia/config.toml" "$home/.config/hypr/hyprland.lua"
  run chown -R "$USERNAME:$USERNAME" "/home/$USERNAME"

  cat >"$MNT/etc/greetd/config.toml" <<'CONF'
[terminal]
vt = 1

[default_session]
command = "/usr/bin/noctalia-greeter-session"
user = "greeter"
CONF
  run test -x /usr/bin/noctalia-greeter-session || die "No encuentro la pantalla de acceso."
  run systemd-tmpfiles --create noctalia-greeter.conf || true
  run noctalia-greeter-apply-appearance --setup-system || warn "la pantalla de acceso usará su aspecto por defecto"
  install -Dm644 "$SRC/system/greeter.toml" "$MNT/var/lib/noctalia-greeter/greeter.toml"
  sed -i "s|@USER@|$USERNAME|g; s|@XKB@|$XKB|g" "$MNT/var/lib/noctalia-greeter/greeter.toml"
  install -m644 "$share/fondos/cerezo.png" "$MNT/var/lib/noctalia-greeter/fondo.png" || true
  run chown -R greeter: /var/lib/noctalia-greeter || true

  run runuser -u "$USERNAME" -- noctalia config validate ||
    warn "Noctalia avisa de algo en su configuración (mira el registro)"

  if run test -x /usr/bin/pipx; then
    run runuser -l "$USERNAME" -c 'pipx install ufbt && pipx ensurepath' || warn "ufbt no se ha instalado"
  fi
}

# gpg-agent se queda vivo tras usar pacman e impide desmontar.
unmount_all() {
  run gpgconf --homedir /etc/pacman.d/gnupg --kill all || true
  sync
  local _
  for _ in 1 2 3 4 5; do
    umount -R "$MNT" 2>/dev/null && { cryptsetup close root; return; }
    sleep 2
  done
  warn "algo sigue usando el disco; lo suelto igualmente"
  umount -Rl "$MNT"
  sync
}

finish() {
  say "Limpiando"
  run bash -c 'rm -rf /var/cache/pacman/pkg/*'
  if (( ${#WARNINGS[@]} )); then
    printf '\n    Avisos:\n'; printf '    - %s\n' "${WARNINGS[@]}"
  fi
  install -Dm644 "$LOG" "$MNT/var/log/deck-install.log" 2>/dev/null || true
  unmount_all
  say "Listo. Quita el USB cuando se apague la pantalla."
  read -rp "    Pulsa Enter para reiniciar " </dev/tty
  reboot
}

main() {
  trap 'on_error $LINENO' ERR
  exec > >(tee "$LOG") 2>&1

  loadkeys "$KEYMAP" 2>/dev/null || true
  say "Comprobaciones"
  check_live
  check_model
  find_disk
  fetch_source
  prepare_pacman

  say "Tus datos"
  while :; do
    ask USERNAME "Usuario" manu
    [[ $USERNAME =~ ^[a-z_][a-z0-9_-]{0,30}$ ]] && break
    echo "    Solo minúsculas, números, - y _"
  done
  while :; do
    ask HOST "Nombre del equipo" arch
    [[ $HOST =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] && break
    echo "    Solo letras, números y guiones"
  done
  ask_password "para $USERNAME"
  USER_PASSWORD=$PASSWORD
  echo "    El disco va cifrado. Su contraseña se pide al encender; mejor larga y distinta."
  ask_password "del disco"
  DISK_PASSWORD=$PASSWORD

  say "ÚLTIMO AVISO"
  lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL "$DISK" || true
  printf '\n    Se va a borrar TODO lo que hay en %s (%s GiB).\n' "$DISK" "$DISK_GIB"
  local answer
  read -rp "    Escribe BORRAR para seguir: " answer </dev/tty
  [[ $answer == BORRAR ]] || die "Cancelado. No he tocado nada."

  partition
  install_base
  install_aur
  configure_system
  copy_wifi
  chromebook_fixes
  install_desktop
  finish
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
