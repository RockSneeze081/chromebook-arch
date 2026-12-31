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

## Atajos

`Super` es la tecla Buscar.

| Tecla | Acción |
|---|---|
| Super + Enter | Terminal |
| Super + Espacio | Lanzador |
| Super + T | Tema siguiente: pastel, neón, retro |
| Super + B / E | Navegador / archivos |
| Super + S | Centro de control |
| Super + Q / F / V | Cerrar / pantalla completa / flotar |
| Super + 1..5 | Escritorios |
| Super + P / L | Captura / bloquear |

`deck` en la terminal muestra las utilidades propias.

## Seguridad

- No hay contraseñas en el repositorio ni en el Flipper.
- El disco no va cifrado.
- Los scripts de audio y teclado son de [WeirdTreeThing](https://github.com/WeirdTreeThing), fijados a una revisión concreta.
