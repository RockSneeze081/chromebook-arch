# chromebook-arch

Arch Linux con Hyprland y Noctalia para el **Lenovo 300e Chromebook 2nd Gen (Intel)** con firmware UEFI de MrChromebox. Se instala desde el USB de Arch con un comando, o con un Flipper Zero que lo teclea.

**Borra por completo la memoria interna.** Solo continúa si el modelo es Phaser, si hay un único disco interno y si escribes `BORRAR`.

## Con el Flipper

1. Copia `flipper/instalar_arch.txt` a `SD/badusb/`.
2. Arranca el Chromebook con el USB oficial de Arch (`Esc` al encender).
3. Cuando salga `root@archiso`, conecta el Flipper y lanza el archivo con la distribución **en-US**.
4. Escribe la WiFi, el usuario, su contraseña y la del disco cuando los pida, y confirma.

## Sin el Flipper

```bash
curl -fsSLO https://raw.githubusercontent.com/RockSneeze081/chromebook-arch/main/install.sh
bash install.sh
```

## Uso

Todo se maneja con el teclado. `Super` es la tecla Buscar.

- **Super + H**: chuleta con todos los atajos.
- **Super + D**: buscador de herramientas. Escribe `433`, `uart`, `pdf`...
- **Super + G**: puntero con letras, para lo que solo admite ratón.

## Tu personaje

El repositorio no incluye imágenes de personajes. Prepara un `personaje.zip` con `pegatina.png`, `ficha.png`, `avatar.png`, `cara.png` y `acceso.png`, déjalo en Descargas y ejecuta `deck personaje`.

Capturas de la última prueba en la rama [`capturas`](../../tree/capturas).

## Seguridad

- No hay contraseñas en el repositorio ni en el Flipper.
- El disco va cifrado (LUKS2). Pide su contraseña al encender; sin ella los datos no se recuperan.
- Las herramientas de AUR las compila GitHub Actions en este repositorio.
- Los scripts de audio y teclado son de [WeirdTreeThing](https://github.com/WeirdTreeThing), fijados a una revisión concreta.
