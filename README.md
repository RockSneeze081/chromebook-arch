# chromebook-arch

Arch Linux con Hyprland y Noctalia para el **Lenovo 300e Chromebook 2nd Gen (Intel)** con firmware UEFI de MrChromebox. Se instala desde el USB de Arch con un comando, o con un Flipper Zero que lo teclea.

**Borra por completo la memoria interna.** Solo continúa si el modelo es Phaser, si hay un único disco interno y si escribes `BORRAR`.

## Con el Flipper

1. Copia `flipper/instalar_arch.txt` a `SD/badusb/`.
2. Arranca el Chromebook con el USB oficial de Arch (`Esc` al encender).
3. Cuando salga `root@archiso`, conecta el Flipper y lanza el archivo con la distribución **en-US**.
4. Escribe la WiFi, el usuario y la contraseña cuando los pida, y confirma.

## Sin el Flipper

```bash
curl -fsSLO https://raw.githubusercontent.com/RockSneeze081/chromebook-arch/main/install.sh
bash install.sh
```

## Uso

Todo se maneja con el teclado. `Super` es la tecla Buscar.

- **Super + H**: chuleta con todos los atajos.
- **Super + D**: buscador de herramientas. Escribe `433`, `uart`, `pdf`...
- **Super + T**: tema siguiente (Catppuccin, Tokyo Night, Gruvbox).
- **Super + G**: puntero con letras, para lo que solo admite ratón.

Capturas de la última prueba en la rama [`capturas`](../../tree/capturas).

## Seguridad

- No hay contraseñas en el repositorio ni en el Flipper.
- El disco no va cifrado.
- Las herramientas de AUR las compila GitHub Actions en este repositorio.
- Los scripts de audio y teclado son de [WeirdTreeThing](https://github.com/WeirdTreeThing), fijados a una revisión concreta.
