#!/usr/bin/env bash
# Solo para CI: entra solo al escritorio en la imagen de prueba.
set -euo pipefail
dev=$(sudo losetup -fP --show "$1"); sleep 2
printf 'prueba-disco' | sudo cryptsetup open --key-file - "${dev}p2" ci
sudo mkdir -p /tmp/root; sudo mount -o subvol=@ /dev/mapper/ci /tmp/root
printf '\n[initial_session]\ncommand = "start-hyprland"\nuser = "prueba"\n' | sudo tee -a /tmp/root/etc/greetd/config.toml
sudo umount /tmp/root; sudo cryptsetup close ci; sudo losetup -d "$dev"
