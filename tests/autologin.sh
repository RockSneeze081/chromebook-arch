#!/usr/bin/env bash
# Solo para CI: entra solo al escritorio en la imagen de prueba.
set -euo pipefail
dev=$(sudo losetup -fP --show "$1"); sleep 2
sudo mkdir -p /tmp/root; sudo mount -o subvol=@ "${dev}p2" /tmp/root
printf '\n[initial_session]\ncommand = "start-hyprland"\nuser = "prueba"\n' | sudo tee -a /tmp/root/etc/greetd/config.toml
sudo umount /tmp/root; sudo losetup -d "$dev"
