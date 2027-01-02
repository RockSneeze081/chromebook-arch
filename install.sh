#!/usr/bin/env bash
# Installs Arch + Hyprland + Noctalia on a Lenovo 300e Chromebook 2nd Gen (Intel).
# Run as root from the Arch install USB. ERASES the internal storage.
set -Eeuo pipefail

REPO="${DECK_REPO:-RockSneeze081/chromebook-arch}"
REF="${DECK_REF:-main}"
KEYMAP="${DECK_KEYMAP:-es}"
XKB="${DECK_XKB:-es}"
LOCALE="${DECK_LOCALE:-en_US.UTF-8}"
TZONE="${DECK_TZ:-Europe/Madrid}"
VM="${DECK_VM:-0}"               # 1 = virtual-machine dry run

# Third-party scripts pinned to a reviewed revision.
AUDIO_REPO=https://github.com/WeirdTreeThing/chromebook-linux-audio
AUDIO_REV=84b700e271145df82ae71d0497af11705a2bb166
KBD_REPO=https://github.com/WeirdTreeThing/cros-keyboard-map
KBD_REV=965a6839dcf17627e717dc07bfde0650f882679b

SYS="${DECK_SYS:-/sys}"
MNT=/mnt
LOG=/tmp/deck-install.log
SRC=""
WARNINGS=()

# Without these there is no system: if one is missing, stop before erasing.
CORE=(base pacman archlinux-keyring linux linux-firmware intel-ucode sof-firmware btrfs-progs dosfstools cryptsetup plymouth
  networkmanager sudo git base-devel zram-generator python nano man-db
  hyprland noctalia noctalia-greeter greetd kitty
  pipewire pipewire-pulse pipewire-alsa pipewire-jack wireplumber alsa-utils alsa-ucm-conf
  mesa vulkan-intel xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  xdg-user-dirs keyd bluez bluez-utils polkit upower brightnessctl playerctl accountsservice
  noto-fonts ttf-jetbrains-mono-nerd)

# If one of these no longer exists under that name, skip it and note it.
EXTRA=(
  # Desktop, all keyboard-driven
  firefox firefox-i18n-es-es yazi neovim fastfetch btop cava mpv imv starship fzf fd ripgrep
  papirus-icon-theme spotify-launcher
  bash-completion unzip wget openssh wiremix bluetui tailscale iputils
  noto-fonts-emoji power-profiles-daemon iio-sensor-proxy
  # Flipper, microcontrollers and buses
  qflipper esptool platformio-core arduino-cli python-pipx picocom openocd
  avrdude flashrom gdb sigrok-cli pulseview
  # Radio and signals
  rtl-sdr hackrf soapyrtlsdr gnuradio gnuradio-companion gnuradio-osmosdr gqrx inspectrum urh
  rtl_433 multimon-ng sox
  # Networking and reversing
  wireshark-qt termshark nmap tcpdump iw wavemon
  kismet aircrack-ng hcxtools hcxdumptool wifite reaver pixiewps bully cowpatty
  macchanger hostapd dnsmasq hashcat bettercap mitmproxy
  usbutils binwalk radare2 ghidra
  # Study
  zathura zathura-pdf-poppler xournalpp libqalculate tectonic typst
  jupyterlab python-numpy python-scipy python-matplotlib python-sympy)

say()  { printf '\n\033[1;35m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
ok()   { printf '    \033[32m%s\033[0m\n' "$*"; }
warn() { printf '    \033[33maviso: %s\033[0m\n' "$*"; WARNINGS+=("$*"); }
die()  { printf '\n\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

on_error() {
  local code=$? line=$1
  printf '\n\033[1;31mFailed at line %s (code %s).\033[0m\n' "$line" "$code" >&2
  printf 'Log: %s\nYou can run the script again: it starts from scratch.\n' "$LOG" >&2
  exit "$code"
}

ask() { # ask VARIABLE "text" "default"
  local reply
  read -rp "    $2 [$3]: " reply </dev/tty
  printf -v "$1" '%s' "${reply:-$3}"
}

# Leaves the password in PASSWORD.
ask_password() {
  local a b
  while :; do
    read -rsp "    Password $1: " a </dev/tty; echo
    read -rsp "    Repeat it: " b </dev/tty; echo
    [[ -n $a && $a == "$b" ]] && break
    echo "    Empty or mismatched. Try again."
  done
  PASSWORD=$a
}

# ---------------------------------------------------------------- checks

check_model() {
  local product
  product=$(cat "$SYS/class/dmi/id/product_name" 2>/dev/null || true)
  if [[ $VM == 1 ]]; then
    systemd-detect-virt --vm --quiet || die "DECK_VM=1 only works inside a virtual machine."
    ok "Virtual-machine dry run"
    return
  fi
  shopt -s nocasematch
  if [[ $product == phaser* ]]; then
    ok "Modelo: $product"
  else
    die "This machine is '$product', not the 300e Intel Chromebook (Phaser). Touching nothing."
  fi
  shopt -u nocasematch
}

find_disk() {
  local dev name size live found=()
  live=$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null || true)
  if [[ $VM == 1 ]]; then
    found=("$SYS"/block/vd[a-z])
    [[ -e ${found[0]} ]] || die "No virtual disk found (use VirtIO)."
  else
    # "MMC" is the soldered eMMC; a microSD reports "SD".
    for dev in "$SYS"/block/mmcblk[0-9]; do
      [[ -r $dev/device/type && $(<"$dev/device/type") == MMC ]] && found+=("$dev")
    done
  fi
  (( ${#found[@]} == 1 )) || die "Expected exactly one internal disk, saw ${#found[@]}."
  name=${found[0]##*/}
  DISK=/dev/$name
  [[ -n $live && $live == "$DISK"* ]] && die "$DISK is the install USB."
  size=$(( $(<"${found[0]}/size") / 2097152 ))
  (( size >= 14 && size <= 256 )) || die "$DISK is ${size} GiB, that does not look right."
  DISK_GIB=$size
  if [[ $DISK == *[0-9] ]]; then P=p; else P=""; fi
  ok "Internal disk: $DISK (${size} GiB)"
}

check_live() {
  (( EUID == 0 )) || die "Run it as root."
  [[ $(cat "$SYS/firmware/efi/fw_platform_size" 2>/dev/null) == 64 ]] ||
    die "Not booted in 64-bit UEFI mode."
  command -v pacstrap >/dev/null || die "Run this from the Arch install USB."
  curl -fsS -m 15 -o /dev/null https://geo.mirror.pkgbuild.com/ || die "No internet connection."
  timedatectl set-ntp true || true
}

prepare_pacman() {
  say "Preparing repositories"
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
  (( ${#missing[@]} == 0 )) || die "Missing essential packages: ${missing[*]}. Nothing was erased."

  EXTRA_OK=()
  for pkg in "${EXTRA[@]}"; do
    if pacman -Sp --print-format %n "$pkg" >/dev/null 2>&1; then
      EXTRA_OK+=("$pkg")
    else
      warn "not in the repositories: $pkg"
    fi
  done
  ok "${#CORE[@]} base packages and ${#EXTRA_OK[@]} extras available"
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
  [[ -f $SRC/config/hypr/hyprland.lua ]] || die "The config download is incomplete."
}

# ----------------------------------------------------------------- installation

partition() {
  say "Partitioning $DISK"
  swapoff -a || true
  umount -R "$MNT" 2>/dev/null || true
  wipefs -af "$DISK"
  sgdisk --zap-all "$DISK"
  sgdisk -n 1:0:+1G -t 1:ef00 -c 1:ESP -n 2:0:0 -t 2:8309 -c 2:crypt "$DISK"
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
  say "Installing the system (this takes the longest)"
  mkdir -p "$MNT/etc"
  # The login screen reads XKBLAYOUT: without it the keyboard would be US.
  printf 'KEYMAP=%s\nXKBLAYOUT=%s\n' "$KEYMAP" "$XKB" >"$MNT/etc/vconsole.conf"
  pacstrap -K "$MNT" "${CORE[@]}"
  write_fstab

  say "Installing apps and tools"
  if ! run pacman -S --noconfirm --needed "${EXTRA_OK[@]}"; then
    warn "the extras batch failed; trying one by one"
    local pkg
    for pkg in "${EXTRA_OK[@]}"; do
      run pacman -S --noconfirm --needed "$pkg" || warn "not installed: $pkg"
    done
  fi
}

# AUR packages built on GitHub, so the Celeron is not compiling for hours.
install_aur() {
  say "Installing the AUR radio tools"
  local dir=$MNT/root/aur
  mkdir -p "$dir"
  if curl -fsSL "https://github.com/$REPO/releases/download/paquetes/aur.tar" | tar x -C "$dir" &&
    (cd "$dir" && sha256sum -c --quiet SHA256SUMS); then
    run bash -c 'pacman -U --noconfirm --needed /root/aur/*.pkg.tar.zst' || warn "the AUR tools were not installed"
  else
    warn "could not download the AUR tools"
  fi
  rm -rf "$dir"
}

configure_system() {
  say "Configuring the system"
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

  say "Installing the bootloader"
  # sd-vconsole loads the Spanish keymap before asking for the disk password.
  mkdir -p "$MNT/etc/mkinitcpio.conf.d"
  echo 'HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole plymouth block sd-encrypt filesystems fsck)' \
    >"$MNT/etc/mkinitcpio.conf.d/cifrado.conf"
  install -d "$MNT/usr/share/plymouth/themes/deck"
  install -m644 "$SRC/system/plymouth/deck.plymouth" "$SRC/system/plymouth/deck.script" \
    "$SRC/system/plymouth/shiroko.png" "$MNT/usr/share/plymouth/themes/deck/"
  run plymouth-set-default-theme deck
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
options rd.luks.name=$LUKS_ID=root rd.luks.options=discard root=/dev/mapper/root rootflags=subvol=@ rw quiet splash
CONF
  [[ -f $MNT/boot/intel-ucode.img ]] || sed -i '/intel-ucode/d' "$MNT/boot/loader/entries/arch.conf"
  [[ -f $MNT/boot/vmlinuz-linux && -f $MNT/boot/initramfs-linux.img ]] || die "Falta el kernel en /boot."

  run systemctl enable NetworkManager bluetooth keyd greetd systemd-timesyncd fstrim.timer systemd-boot-update tailscaled
}

# Hand the Wi-Fi networks used during install over to NetworkManager.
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
  ok "Wi-Fi networks saved: $n"
}

clone_pinned() { # clone_pinned URL REVISIÓN DESTINO
  git clone -q "$1" "$3" && git -C "$3" checkout -q "$2"
}

chromebook_fixes() {
  say "Chromebook keyboard and audio"
  mkdir -p "$MNT/opt/deck" "$MNT/etc/keyd" "$MNT/etc/libinput"
  if clone_pinned "$KBD_REPO" "$KBD_REV" "$MNT/opt/deck/keyboard"; then
    run python3 /opt/deck/keyboard/cros-keyboard-map.py -f /etc/keyd/cros.conf ||
      warn "the keyboard top row was not configured"
    cp "$MNT/opt/deck/keyboard/local-overrides.quirks" "$MNT/etc/libinput/"
  else
    warn "could not download the keyboard map"
  fi
  if [[ $VM == 1 ]]; then return; fi
  if clone_pinned "$AUDIO_REPO" "$AUDIO_REV" "$MNT/opt/deck/audio"; then
    run bash -c 'cd /opt/deck/audio && printf "1\n" | ./setup-audio' ||
      warn "the audio script failed; you can try later: deck audio"
  else
    warn "could not download the audio script"
  fi
}

# Cherry-blossom wallpaper, exactly as sddm-astronaut-theme publishes it.
install_look() {
  local dir=$1/fondos url
  url=https://raw.githubusercontent.com/Keyitdev/sddm-astronaut-theme/abb3163c724935af888ba5ea9ac0c4f22afd8048/Backgrounds/pixel_sakura_static.png
  mkdir -p "$dir"
  curl -fsSL -o "$dir/cerezo.png" "$url" || warn "could not download the wallpaper"
  run papirus-folders -C pink --theme Papirus-Light || warn "folders were not turned pink"
  run ls /usr/share/icons/catppuccin-latte-pink-cursors >/dev/null || warn "the pink cursor is missing"
  mkdir -p "$MNT/etc/dconf/profile" "$MNT/etc/dconf/db/local.d"
  printf 'user-db:user\nsystem-db:local\n' >"$MNT/etc/dconf/profile/user"
  printf "[org/gnome/desktop/interface]\nicon-theme='Papirus-Light'\ncursor-theme='catppuccin-latte-pink-cursors'\n" \
    >"$MNT/etc/dconf/db/local.d/00-fresita"
  run dconf update || warn "dconf did not update"
}

install_desktop() {
  say "Setting up your desktop"
  local home=$MNT/home/$USERNAME share
  share=$home/.local/share/deck
  mkdir -p "$home/.config" "$share" "$home/captures"
  cp -R "$SRC/config/." "$home/.config/"
  cp "$SRC/tools.tsv" "$SRC/keys.txt" "$SRC/system/prompt.bash" \
    "$SRC/system/personaje.toml" "$share/"
  install_look "$share"
  install -Dm644 "$SRC/system/firefox-policies.json" "$MNT/etc/firefox/policies/policies.json"
  install -Dm644 "$SRC/system/logind-lid.conf" "$MNT/etc/systemd/logind.conf.d/10-lid.conf"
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
  run test -x /usr/bin/noctalia-greeter-session || die "Login screen not found."
  run systemd-tmpfiles --create noctalia-greeter.conf || true
  run noctalia-greeter-apply-appearance --setup-system || warn "the login screen will use its default look"
  install -Dm644 "$SRC/system/greeter.toml" "$MNT/var/lib/noctalia-greeter/greeter.toml"
  sed -i "s|@USER@|$USERNAME|g; s|@XKB@|$XKB|g" "$MNT/var/lib/noctalia-greeter/greeter.toml"
  install -m644 "$share/fondos/cerezo.png" "$MNT/var/lib/noctalia-greeter/fondo.png" || true
  run chown -R greeter: /var/lib/noctalia-greeter || true

  run runuser -u "$USERNAME" -- noctalia config validate ||
    warn "Noctalia warns about its config (see the log)"

  if run test -x /usr/bin/pipx; then
    run runuser -l "$USERNAME" -c 'pipx install ufbt && pipx ensurepath' || warn "ufbt was not installed"
  fi
}

# gpg-agent stays alive after pacman and blocks unmount.
unmount_all() {
  run gpgconf --homedir /etc/pacman.d/gnupg --kill all || true
  sync
  local _
  for _ in 1 2 3 4 5; do
    umount -R "$MNT" 2>/dev/null && { cryptsetup close root; return; }
    sleep 2
  done
  warn "something still uses the disk; unmounting anyway"
  umount -Rl "$MNT"
  sync
}

finish() {
  say "Cleaning up"
  run bash -c 'rm -rf /var/cache/pacman/pkg/*'
  if (( ${#WARNINGS[@]} )); then
    printf '\n    Warnings:\n'; printf '    - %s\n' "${WARNINGS[@]}"
  fi
  install -Dm644 "$LOG" "$MNT/var/log/deck-install.log" 2>/dev/null || true
  unmount_all
  say "Done. Remove the USB when the screen turns off."
  read -rp "    Press Enter to reboot " </dev/tty
  reboot
}

main() {
  trap 'on_error $LINENO' ERR
  exec > >(tee "$LOG") 2>&1

  loadkeys "$KEYMAP" 2>/dev/null || true
  say "Checks"
  check_live
  check_model
  find_disk
  fetch_source
  prepare_pacman

  say "Your details"
  while :; do
    ask USERNAME "Username" manu
    [[ $USERNAME =~ ^[a-z_][a-z0-9_-]{0,30}$ ]] && break
    echo "    Lowercase, numbers, - and _ only"
  done
  while :; do
    ask HOST "Hostname" arch
    [[ $HOST =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] && break
    echo "    Letters, numbers and hyphens only"
  done
  ask_password "for $USERNAME"
  USER_PASSWORD=$PASSWORD
  echo "    The disk is encrypted. Its password is asked at boot; make it long and distinct."
  ask_password "for the disk"
  DISK_PASSWORD=$PASSWORD

  say "LAST WARNING"
  lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL "$DISK" || true
  printf '\n    EVERYTHING on %s (%s GiB) will be erased.\n' "$DISK" "$DISK_GIB"
  local answer
  read -rp "    Type ERASE to continue: " answer </dev/tty
  [[ $answer == ERASE ]] || die "Cancelled. Nothing was touched."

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
