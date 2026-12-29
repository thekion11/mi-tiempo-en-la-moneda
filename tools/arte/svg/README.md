# Ilustraciones vectoriales de Claude (14-dic-2026)

Fuentes SVG de los fondos que dibujó Claude a mano en código («Claude Design», pedido del dueño). Son obra propia,
sin IA de imágenes ni recursos de terceros: se pueden usar sin restricción (equivalente a CC0).

| Archivo SVG | Imagen del juego | Tamaño |
|---|---|---|
| `politica`, `ministerio`, `institucion`, `externo`, `economia`, `cadena`, `naturaleza`, `vecino`, `medios`, `comision`, `oposicion`, `memoria`, `partido` | `game/arte/eventos/<familia>.jpg` | 1080 × 1440 |
| `acusacion`, `interpelacion`, `terremoto`, `incendio`, `cuenta_publica`, `eleccion` (ronda 4) | `game/arte/eventos/<tema>.jpg`, compartidas por los eventos cuyo id contiene el tema (`ArtePropio.TEMAS`) | 1080 × 1440 |
| `plan_*` (8 cartas del plan del dueño, ronda 4) | `game/arte/cartas_id/<id>.jpg` | 640 × 512, < 120 KB |
| `modo_*`, `ritmo_*`, `casas_*`, `alcalde_*`, `combina_*`, `trenes_*`, `buses_*`, `andenes_*`, `pago_*`, `con_*` y `ampliar` (29 cartas para construir líneas propias, 28-dic-2026; `cartas_lineas.py` y `consejos_lineas.py`) | `game/arte/lineas/<id>.jpg` | 640 × 512, < 60 KB |
| `cambio_mando` | `game/arte/pantallas/cambio_mando.jpg` | 1080 × 1640 |
| `fin_mandato`, `derrota` | `game/arte/pantallas/<nombre>.jpg` | 1440 × 1060 |

## Cómo regenerarlas

```
python3 -m pip install cairosvg pillow numpy
python3 tools/arte/generar_svg.py             # todas
python3 tools/arte/generar_svg.py politica    # solo una
python3 tools/arte/revisar_paleta.py          # paleta y peso (< 250 KB)
godot --headless --import --path .            # que Godot las importe
```

Los SVG de esta carpeta **los escribe el generador**: para cambiar un dibujo se edita su función en
`tools/arte/eventos_a.py`, `eventos_b.py`, `eventos_c.py` (eventos insignia), `eventos_d.py` (segunda versión de
naturaleza, economía, externo, vecino y comisión) o `pantallas.py` (piezas comunes y paleta en `svg_base.py`) y se vuelve a
generar. `.gdignore` evita que Godot importe los SVG (además `tools/*` no se exporta).

## Reglas que siguen

- Paleta congelada de CLAUDE.md §5: océano, panel, oro, rojo (un solo acento por imagen), crema; los tonos intermedios
  son mezclas de dos colores de la paleta. Celeste solo para tecnología (no se usa aquí).
- Todo ficticio y sin texto: sin rostros, logos, escudos ni banderas.
- Eventos: el sujeto va arriba (filas ≈150 a 850, lo que se ve con claridad en el teléfono) y desde la fila ≈800 se
  funde a océano liso, porque ahí va el texto. Al rasterizar, `franja_titulo` baja las luces más fuertes en la franja
  donde el juego escribe el título y la bajada (filas ≈110 a 760), para que el texto crema tenga contraste ≥ 4,5:1 sobre
  el velo de `Tema.fondo_hero`.
- Pantallas: tamaño según la fracción de `Tema.fondo_hero` que usa cada una (cambio de mando 70 %, fin y derrota 34 %).
  El cambio de mando no lleva banda: el juego la dibuja encima.

## Ronda 4 (14-dic-2026): profundidad y formato horizontal

- Cuatro capas de valor en cada pieza: fondo apagado (cordillera, ciudad o muro en océano y panel), plano medio (panel
  claro), sujeto (oro y crema, con luz de contorno) y primer plano en sombra (océano hondo) que enmarca por los lados.
  Viñeta radial (`svg_base.vineta`) y haces de luz planos (`svg_base.rayos`); helpers nuevos `cordillera`, `ciudad`,
  `nube`, `pino`, `g`.
- En el formato horizontal la franja de arriba es baja y ancha: `ArtePropio.FOCO` recorta alrededor del sujeto (eventos
  0,36 del alto; fin y derrota 0,4; cambio de mando 0,3). Por eso el centro de interés de un evento va cerca de y≈520 y
  todo lo importante entre y≈300 y y≈740.
- Contraste: el texto suave (`#B9C9D8`) queda ≥ 4,5:1 sobre el percentil 99,5 de la franja del título en el teléfono y en
  el escritorio (velo y oscurecido de `Tema.fondo_hero` incluidos).
