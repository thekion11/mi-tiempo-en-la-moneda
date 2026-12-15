# Preparación para Steam

Punto 11 de `/mnt/project-files/fondo-audiovisual/06-cambios-al-juego-para-postular.md` (logros de Steam mapeados a los 28 logros, cápsulas y capturas en los tamaños de Steam; build de Windows firmada si se puede). Pedido del dueño, 15-dic-2026: «cuando las revises, comparas y pues haces las mejoras necesarias». Registro en `docs/DECISIONES.md` §R9-STEAM. La ficha de texto (descripción, etiquetas, precio US$4) sigue en `docs/FICHA_STEAM_ITCH.md`; la versión de Windows, en `docs/WINDOWS.md`.

Nada se ha subido a Steam: todo lo de abajo está listo para cuando exista la cuenta.

## 1. Logros

- **Mapa:** `tools/steam/logros_steam.json` y `tools/steam/logros_steam.csv` (28 filas), generados por `python3 tools/steam/generar_logros_steam.py` desde `data/leyes.json › logros_carrera`, `data/desenlaces.json › logros` y `data/i18n/en/desenlaces.json`. Cada logro trae: nombre de API (`ACH_` + id en mayúsculas, p. ej. `ACH_IDOLO`), nombre y descripción en español y en inglés con sus cifras ya escritas, y si es oculto (los 7 «secretos» del juego van como *Hidden*). `--verificar` falla si el mapa quedó viejo respecto de los datos.
- **Íconos:** 256×256, uno logrado y uno gris por logro (`iconos/ACH_*.jpg` y `iconos/ACH_*_gris.jpg` en la carpeta de salida de abajo). Son provisorios: iniciales del nombre sobre la marca del juego; se pueden reemplazar por ilustraciones sin tocar nada más.
- **Solo los 28 logros para rejugar** van a Steam. Los 10 logros del gobierno (`leyes.json › logros`) dan bonos dentro de la partida y se repiten en cada mandato; los finales se ven en la galería. Si se quieren en Steam, se agregan al generador.
- **En el juego:** `game/componentes/logros_steam.gd` (`LogrosSteam`). Al arrancar, si existe el singleton `Steam` de GodotSteam y Steam responde (`isSteamRunning()` o `steamInitEx()`), engancha `Coleccion.al_desbloquear`: cada logro para rejugar que la colección desbloquea se marca con `setAchievement(ACH_…)` + `storeStats()`, y los que ya estaban en la colección se sincronizan una vez. Atiende `run_callbacks()` cada cuadro. **Sin GodotSteam no hace nada y no agrega ningún nodo** (Android, itch.io, navegador y las pruebas). No se instaló GodotSteam. Las partidas con trucos no ganan logros (la colección ya las excluye).
- Prueba: `tests/test_estadisticas_steam.gd` (sin Steam no cambia nada; con un doble de Steam marca los logros correctos, no marca los del gobierno ni los finales, y los nombres de API coinciden con el mapa).

### Cargar en Steamworks (cuando haya cuenta)
1. App Admin › *Stats & Achievements* › *Achievements*: una fila por logro del CSV (`api_name` → API Name, `nombre_es`/`descripcion_es` y, en la pestaña de idiomas, `nombre_en`/`descripcion_en`; `oculto` → Hidden; los dos íconos).
2. *Publish* los cambios (sin publicar, `setAchievement` devuelve falso).
3. Instalar GodotSteam (versión GDExtension para Godot 4.7) en `addons/`, poner `steam_appid.txt` con el App ID junto al ejecutable para probar fuera del cliente de Steam y exportar. El juego no necesita otro cambio de código.

## 2. Imágenes de la tienda

Script: `tools/steam/generar_imagenes_steam.py` (Pillow + cairosvg). Capturas: `tools/steam/capturas_steam.gd` (Godot, formato de escritorio). Salida: `/mnt/project-files/fondo-audiovisual/steam/` (no se versionan en el repositorio).

```
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 1920x1080 \
    -s tools/steam/capturas_steam.gd -- /tmp/steam_capturas
python3 tools/steam/generar_imagenes_steam.py --capturas /tmp/steam_capturas
```

| Archivo | Tamaño | Uso en Steam | Arte |
| --- | --- | --- | --- |
| `capsula_cabecera_920x430.jpg` | 920×430 | Header capsule | ilustración del menú + logo |
| `capsula_pequena_462x174.jpg` | 462×174 | Small capsule | ilustración del menú + título solo (más grande) |
| `capsula_principal_1232x706.jpg` | 1232×706 | Main capsule | ilustración del menú + logo |
| `capsula_vertical_748x896.jpg` | 748×896 | Vertical capsule | portada vertical + logo apilado |
| `biblioteca_capsula_600x900.jpg` | 600×900 | Library capsule | portada vertical + logo apilado |
| `biblioteca_heroe_3840x1240.jpg` | 3840×1240 | Library hero (sin texto, como pide Steam) | `tools/arte/svg/fin_mandato.svg` vectorial |
| `biblioteca_logo_1280x720.png` | 1280×720, transparente | Library logo | marca de La Moneda (`tools/arte/generar_icono.py`) + título en Space Grotesk 700 |
| `captura_01..05_*.jpg` | 1920×1080 | Screenshots | pantallas reales: día de gobierno, votación en el Senado, Comité (nueva línea de Metro), mapa urbano del Metro, final del mandato |
| `iconos/` | 256×256 | íconos de logros | marca del juego |
| `logros_steam.json` / `.csv` | — | copia del mapa de logros | — |
| `hoja_de_contacto.jpg` | — | todo junto para revisar | — |

Todo sale del arte del propio juego (`docs/LICENCIAS.md`, `docs/GUIA_ARTE_GEMINI.md`) y de su letra (Space Grotesk, OFL). Paleta de `CLAUDE.md` §5. Revisado a ojo: el título se lee en las siete piezas, también en la cápsula pequeña.

Faltan, opcionales: fondo de página (*page background* 1438×810), tráiler (Steam lo recomienda; el guion del video del fondo sirve, `docs/fondo/GUION_VIDEO_60S.md`), capturas en inglés y GIF/video corto para la descripción.

## 3. Lo que requiere cuenta, pago o firma (pendiente del dueño)

1. **Cuenta de Steamworks** (persona o empresa, con datos bancarios y fiscales; formulario W-8BEN como no residente en EE. UU.).
2. **Tasa de Steam Direct:** US$100 por juego, recuperable tras US$1.000 de ventas brutas (verificar el monto vigente al pagar).
3. **App ID**, página de la tienda (textos de `docs/FICHA_STEAM_ITCH.md`, actualizados: hoy el juego ya trae inglés y voces cortas), clasificación por edad (cuestionario de Steam) y revisión de la página y del build por Valve (algunos días).
4. **Cargar logros e íconos** (sección 1) e **instalar GodotSteam** en el proyecto; probar con el cliente de Steam.
5. **Subir el build** con SteamPipe (depósito Windows; `tools/windows/` ya arma el ejecutable).
6. **Firma de código del .exe:** opcional para Steam (Steam no la exige), pero evita el aviso de SmartScreen en la versión que se descarga fuera de Steam. Decisión del dueño del 8-dic-2026 (§EF punto 11): se compra después, si el juego gana el fondo. Cómo conectarla: `docs/WINDOWS.md` § firma de código.
7. **Fecha de lanzamiento y «Próximamente»:** Steam pide la página visible como «Próximamente» al menos dos semanas antes del lanzamiento.
