# Cómo grabar el video de 3 a 5 minutos (Fondo Audiovisual)

Las bases piden un video de 3 a 5 minutos del juego. Debe mostrar el inicio, una semana, una votación, una crisis, el presupuesto y un final. Esta guía usa dos herramientas del juego (ronda 9, `docs/DECISIONES.md` §FC): la **partida de muestra del año 3** y el **modo captura**. Con ellas no hace falta jugar 200 semanas para llegar a las partes avanzadas.

## 1. Qué trae el juego para grabar
- **Partida de muestra (año 3):** botón en el menú. Abre una partida guardada en la semana 128 del gobierno (agosto de 2028), con el gabinete armado, obras y leyes en curso. Se guarda en un archivo propio (`user://muestra.json`): no toca tu partida ni tus ranuras. Cada vez que la eliges parte de nuevo en la semana 128.
- **Modo captura:** quita lo que solo sirve para pruebas (la consola de trucos y el botón «Informe de prueba») y deja avanzar semanas con el teclado, con decisiones automáticas:
  | Tecla | Qué hace (solo en la pantalla del día) |
  |---|---|
  | `F8` | juega 1 semana |
  | `F9` | juega hasta 4 semanas |
  | `F10` | juega hasta 13 semanas |
  Avanzar se detiene antes si llega una elección, el gabinete tras ganarla o el final del mandato. También se detiene la semana en que se abre una crisis o el plazo de la Ley de Presupuestos, para que puedas grabarlas. Las semanas avanzadas se guardan como cualquier otra.
- **Cómo encenderlo:** abre el juego con el argumento `--modo-captura`. En Windows: crea un acceso directo al `.exe`, abre sus Propiedades y agrega ` --modo-captura` al final de «Destino». Sin consola ni acceso directo, entra a **Ajustes**, baja hasta el final y toca **7 veces seguidas el número de versión** (aparece «Modo captura activado»). Repite el gesto para apagarlo. El modo dura hasta cerrar el juego.

## 2. Preparación
1. Usa la versión de Windows (formato horizontal 1280×720 o más). Para 1080p, pon la ventana en pantalla completa con `F11`.
2. En **Ajustes**: idioma español, letra «Normal», «Animaciones y movimiento» encendido, música y voces encendidas. Apaga «Métricas de prueba».
3. Graba con OBS Studio (gratis): fuente «Captura de ventana» sobre el juego, 1920×1080, 30 fps. Agrega el audio del escritorio para la música y las voces.
4. Ensaya una vez cada toma antes de grabar. Graba cada toma en un archivo aparte y únelas después en el editor de video.

## 3. Guion de tomas (≈ 4 min 10 s)
| # | Toma | Qué mostrar | Cómo llegar | Duración |
|---|---|---|---|---|
| 1 | Inicio | Menú con el título, la portada y la versión; tocar «Nueva partida» | Abrir el juego | 0:15 |
| 2 | Tu partido | Afiliación («Fundar mi partido»), el test ideológico de 6 preguntas (en el video bastan 2 o 3; el resto se corta al editar), nombre, sigla y emblema | Desde la toma 1 | 0:30 |
| 3 | Una semana | El mapa, la mano de cartas y los movimientos; jugar 2 cartas (arrastrar hacia arriba); «Terminar semana»; telón con los cambios y el noticiero | Menú › **Partida de muestra (año 3)** | 0:45 |
| 4 | Votación | Al cerrar esa semana el Congreso vota dos leyes que venían en trámite: votación en el hemiciclo, voto por bancada y firma | Sigue sola después de la toma 3 | 0:35 |
| 5 | Crisis | Sala de crisis del terremoto y tsunami (reloj H+1 … H+72): tomar las 4 decisiones | La semana siguiente (129) la abre. Si grabas aparte: muestra y `F8` | 0:40 |
| 6 | Presupuesto | Aviso «Ley de Presupuestos 2028»: elegir orientación, reparto por ministerio y debate en el Congreso | Muestra › `F8` (crisis) › `F9`: se detiene en la semana 134, con el plazo abierto | 0:40 |
| 7 | Mitad de mandato (opcional) | Noche electoral de gobernadores y alcaldías | Desde la toma 6, terminar semanas a mano hasta la 139 | 0:20 |
| 8 | Final | Pantalla final del mandato: puntaje, legado y destino | `F10` varias veces hasta el final (semana 208) | 0:25 |

Total sin la toma 7: unos 3 min 50 s; con ella, unos 4 min 10 s. Si sobra tiempo, la toma 3 puede abrir también el informe económico trimestral o la pestaña Mundo. Para una votación pedida por ti: pestaña **Congreso** › «Presentar un proyecto» con «Discusión inmediata»; el proyecto se vota unas 4 semanas después.

**Consejos:** deja 2 segundos quietos al principio y al final de cada toma para los cortes. Mueve el ratón despacio, como un dedo. Si una toma sale mal, vuelve al menú y elige otra vez la partida de muestra: siempre parte igual. La crisis llega en la semana 129 aunque juegues otras cartas en la 128, y con `F8` y `F9` la Ley de Presupuestos se abre en la 134.

## 4. Alternativa sin OBS (desde el código fuente)
El modo Movie Maker de Godot graba cada cuadro a ritmo fijo, sin perder cuadros aunque el equipo sea lento:
```
godot --path . --rendering-method gl_compatibility --write-movie /tmp/video/cuadro.png --fixed-fps 30 -- --modo-captura
ffmpeg -framerate 30 -i /tmp/video/cuadro%08d.png -i /tmp/video/cuadro.wav -c:v libx264 -pix_fmt yuv420p toma.mp4
```
Con Movie Maker el juego va más lento mientras graba; el video final sale a velocidad normal. Para el video corto automático de 60 s existe además `tests/grabar_video_fondo.gd` (guion en `docs/fondo/GUION_VIDEO_60S.md`).

## 5. Si la muestra no abre
Si el menú dice «La partida de muestra no corresponde a esta versión del juego», los datos cambiaron después de generarla. Se regenera con `godot --headless --path . -s tools/generar_muestra.gd` y se vuelve a exportar el juego (lo vigila `tests/test_partida_muestra.gd`).
