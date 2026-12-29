# Música del escritorio

Metrolist (YouTube Music) integrado en KDE Plasma 6, con una torreta de Portal 2 que canta. Es la pareja musical de [GLaDOS](https://github.com/sayalero123-ops/glados).

Proyecto personal de aficionado, sin relación con Valve, YouTube ni Metrolist.

## Qué hace

- **Buscador en la barra:** canciones y tus listas, pausa y mostrar u ocultar lo explícito.
- **Barras en el centro del escritorio** al ritmo de lo que suene, con la carátula y, debajo, una barra de controles. Sin canción, o tras un minuto en pausa, se encoge en un botón.
- **Torreta** con la canción, la barra de avance hecha con su láser y la letra en un desplegable. Sale cuando la música la pone GLaDOS, y entonces la carátula del centro es un cubo de compañía.
- **Todo con los colores de tu tema.** Lo que tapan las ventanas, o la pantalla bloqueada, no se anima.
- **`musica`**, el comando que lo mueve todo: `musica` a secas enseña las órdenes.

## Qué necesitas

- KDE Plasma 6 en Wayland, `playerctl`, `cava`, `secret-tool`, `kdialog`, `uv` y `dbus-python`.
- [Metrolist](https://github.com/MetrolistGroup/Metrolist) para Linux (AppImage) en `~/.local/opt/metrolist`, con su API local encendida en el puerto 8777. Probado con la 14.2.1.
- Portal 2 instalado en Steam: las imágenes se generan en tu PC a partir de tu copia. En este repo no están, y sin ellas no se ven la torreta ni los cubos.

## Instalar

Las rutas son fijas: los dos proyectos van en `~/Proyectos`.

```bash
git clone https://github.com/sayalero123-ops/glados ~/Proyectos/glados   # sus módulos leen los archivos de Portal 2
git clone https://github.com/sayalero123-ops/musica-escritorio ~/Proyectos/musica-escritorio
cd ~/Proyectos/musica-escritorio
mkdir -p ~/.local/bin ~/.local/share/plasma/plasmoids
ln -s "$PWD/musica.py" ~/.local/bin/musica
ln -s "$PWD/widget" ~/.local/share/plasma/plasmoids/local.musica
render/hacer.sh      # imágenes; tarda un rato
musica clave         # pide el token de la API de Metrolist y lo guarda en el llavero
```

Después, añade el widget «Música» a un panel. Solo está probado en un PC (CachyOS, pantalla de 1920×1080).

Las voces de la torreta son opcionales y no hay programa que las saque: son archivos `coger-*.ogg`, `volcar-*.ogg`, `pausa-*.ogg` y `adios-*.ogg` en `~/.local/share/musica-escritorio/voces`. Sin ellas, calla.

## Privacidad

- La letra se pide a [LRCLIB](https://lrclib.net), al que le llegan el título y el artista. Solo con el desplegable de la letra abierto.
- Las carátulas del buscador vienen de YouTube.
- Tus gustos, la copia de tus listas, las búsquedas y las letras se guardan en tu PC (`~/.local/share/musica-escritorio` y `~/.cache/musica-escritorio`).
- Con GLaDOS, a Claude le llega lo que cuenta la [privacidad de su README](https://github.com/sayalero123-ops/glados#privacidad).

## Por dentro

| Archivo | Qué es |
|---|---|
| `musica.py` | Mando de Metrolist por su API local |
| `escuchar.py` | Gustos, letra, parecido entre canciones y voces |
| `barras.py` | Lo que mide `cava`, por D-Bus |
| `widget/contents/ui/` | `main` (buscador), `Circulo` (barras), `Mandos` (controles), `Torreta` y `Escena` (tarjeta), `Letra`, `Tapado` (qué se ve) |
| `render/` | De los modelos de Portal 2 a imágenes |

- **Búsqueda:** `musica candidatas` mira primero en tus listas y luego en YouTube (guardado 14 días). Si ninguna se parece bastante, decide Claude (`elegir`, en el `cerebro.py` de GLaDOS). «YouTube Music search failed» es YouTube rechazando las búsquedas: se esperan 5 minutos antes de volver a intentarlo.
- **La sesión de DJ** la monta `musica sesion` y la presenta GLaDOS (`sesion.py`).
- **Tras un cambio en el widget:** `timeout 5 plasmawindowed local.musica` debe acabar con salida 124 antes de recargar la barra.

## Licencia

© 2026 sayalero123-ops. Con licencia [CC BY-NC-SA 4.0](LICENSE): puedes usarlo, cambiarlo y compartirlo **sin fines comerciales**, citando el origen y con tus cambios bajo la misma licencia.

La carpeta `render/` va aparte, con [GPL 3.0 o posterior](render/LICENSE), porque usa Blender. Tampoco cubre lo que es de Valve: ni Portal 2, ni las imágenes o voces que saques de él.
