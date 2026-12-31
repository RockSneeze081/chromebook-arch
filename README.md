# chromebook-arch

Arch Linux with Hyprland and Noctalia for the **Lenovo 300e Chromebook 2nd Gen (Intel)** with MrChromebox UEFI firmware. Installed from the Arch USB with one command, or typed in by a Flipper Zero.

**It wipes the internal storage completely.** It only continues if the model is Phaser, if there is a single internal disk, and if you type `ERASE`.

## With the Flipper

1. Copy `flipper/instalar_arch.txt` to `SD/badusb/`.
2. Boot the Chromebook from the official Arch USB (`Esc` at power-on).
3. When `root@archiso` appears, plug in the Flipper and run the file with the **en-US** layout.
4. Enter the Wi-Fi, username, your password and the disk password when asked, and confirm.

## Without the Flipper

```bash
curl -fsSLO https://raw.githubusercontent.com/RockSneeze081/chromebook-arch/main/install.sh
bash install.sh
```

## Use

Everything is keyboard-driven. `Super` is the Search key.

- **Super + H**: cheat sheet with every shortcut.
- **Super + D**: tool finder. Type `433`, `uart`, `wifi`, `pdf`...
- **Super + G**: letter-labelled pointer, for the few things that need a mouse.

## WiFi auditing

The built-in Intel card does not do reliable monitor mode or packet injection, so for real capture you need a USB adapter with an in-kernel driver (MediaTek MT7612U, e.g. Alfa AWUS036ACM, or an Atheros AR9271). Run `deck wifi` for a short guide. Only audit networks you own or have permission to test.

## Your character

The repo ships no character images. Prepare a `personaje.zip` with `pegatina.png`, `ficha.png`, `avatar.png`, `cara.png` and `acceso.png`, drop it in Downloads and run `deck character`.

Screenshots from the latest run are on the [`capturas`](../../tree/capturas) branch.

## Security

- No passwords in the repo or on the Flipper.
- The disk is encrypted (LUKS2). It asks for its password at boot; without it the data is unrecoverable.
- AUR tools are built by GitHub Actions in this repository.
- The audio and keyboard scripts are from [WeirdTreeThing](https://github.com/WeirdTreeThing), pinned to a specific revision.
