# Editor de escenarios: formato y reglas

Idea de un jugador (DanMata, itch.io, 18-dic-2026) planificada con el dueño: armar escenarios con partidos, ministros, Congreso y resultados propios, y más adelante épocas históricas de Chile. Decisiones del dueño en `docs/DECISIONES.md` §FD. Plan completo y fechas: documento «Plan: editor de escenarios para Mis Años en La Moneda» (22-dic-2026).

## Qué es un escenario
Un archivo JSON que **solo trae lo que cambia** sobre los datos del juego. Se aplica una vez, antes de armar el motor (`Partida.armar`), sobre una **copia** de los catálogos de coalición, ministros y voces regionales (`sim/escenario.gd › Escenario.aplicar`). `datos` nunca cambia: la huella de los datos es la misma y otra partida sin escenario no se entera.

El escenario completo viaja en el guardado, en `partido.escenario` (versión 20 del guardado). Al reproducir (`Partida.reproducir`) y al restaurar una instantánea (`Instantanea.restaurar`) se vuelve a aplicar. Sus números se normalizan como el resto del partido, así que el replay es idéntico.

Dos niveles de revisión (`sim/escenario.gd`):
- **Seguridad** (`Escenario.errores(esc, datos, false)`): tipos, ids que existen, rangos y sumas de escaños que fija `leyes.json`. No depende de `data/escenarios/reglas.json`. Es lo que exigen `aplicar` y `Partida.crear`: un escenario que no la pasa no se aplica y `Partida.crear` lo quita del partido, así que el guardado no dice que lo trae.
- **Política** (`Escenario.errores(esc, datos)`): además los largos, textos sin enlaces ni caracteres invisibles, patrones de id, sigla y color, cantidad de partidos y siglas y nombres únicos, según `reglas.json`. Es lo que usa la interfaz antes de jugar o importar. Cambiar `reglas.json` no cambia cómo se reproduce un guardado ya hecho.

## Formato, versión 1
```json
{
  "formato": "escenario-mis-anos-en-la-moneda",
  "version": 1,
  "id": "congreso_fragmentado",
  "titulo": "Congreso fragmentado",
  "autor": "Mis Años en La Moneda",
  "descripcion": "Diecinueve partidos y ninguno grande.",
  "ficcion": true,
  "partidos": {
    "quitar": ["concilio_familia"],
    "cambiar": {"frente_tradicion": {"escanos_camara": 16, "color": "#283747"}},
    "agregar": [{"id": "movimiento_brujula", "basado_en": "sociedad_abierta", "nombre": "Movimiento Brújula", "sigla": "MBR"}]
  },
  "ministros": {"min_interior": {"alias": "La Prefecta", "partido": "movimiento_brujula"}}
}
```

| Campo | Regla |
|---|---|
| `formato`, `version` | Fijos (`data/escenarios/reglas.json`). |
| `id` | Minúsculas, números y `_`, de 3 a 31 caracteres. En `data/escenarios/` coincide con el nombre del archivo. |
| `titulo` (obligatorio), `autor`, `descripcion` | Texto de hasta 60, 40 y 280 caracteres, sin enlaces, etiquetas `< >`, corchetes, llaves ni caracteres de control. |
| `partidos.quitar` | Ids de partidos del juego. Sus ministros pasan a «independiente» y sus gobernadores y alcaldes quedan sin partido. |
| `partidos.cambiar` | Por id: `nombre`, `sigla` (2 a 5 mayúsculas o números), `alias_bloque`, `color` (#RRGGBB), `ideologia` (`eco` e `inst` entre -1 y 1; el eje que no se nombra se mantiene), `region_fuerte` (id de `data/regiones.json`), `lider_nombre`, `escanos_senado`, `escanos_camara`. |
| `partidos.agregar` | `id` nuevo y `basado_en` (un partido del juego): copia lo que pide, sus categorías y su comportamiento en bancadas; el líder recibe el id `jb_<id>`. Parte con 0 senadores y 0 diputados salvo que el escenario se los dé. Lleva `nombre` y `sigla`, y los demás campos de `cambiar`. |
| Partidos finales | Entre 2 y 20, siglas y nombres sin repetir, escaños que no pasen de 50 senadores y 155 diputados. |
| `ministros` | Por id de `data/ministros.json`: `alias` y `partido` (un partido del escenario o «independiente»). |

`lider_nombre` cambia al jefe de la bancada (`lider` del catálogo, el que muestran las bancadas). Quien preside el partido es otra persona, de `data/figuras_entorno.json`; un partido agregado no tiene presidente propio y el panel de la coalición lo omite.

Los escaños de los partidos son los pesos de hoy (bancadas y apoyo de los aliados); la bancada del jugador sigue saliendo de su partido. El Congreso fijo, el voto por región y el inicio en el gobierno llegan en las fases 3 y 4.

## Nombres de partido dentro de los textos
Los textos de `data/figuras_entorno.json` (y su traducción) ya no escriben la sigla ni el nombre del partido: usan `{sigla}` y `{partido}`, que `sim/nombres_partido.gd › NombresPartido` resuelve al mostrar con el catálogo vivo de la partida. Un escenario que renombra un partido cambia también esos textos.

## Escenarios de muestra (`data/escenarios/`)
Chile 2025 tal cual, Dos bloques, Congreso fragmentado, Sin el centro, Presidente sin mayoría, Coalición de siete partidos y Regiones primero. Partidos y líderes ficticios.

## Validación y pruebas
- `python3 tools/validar_escenarios.py [archivo.json]`: mismas reglas en Python, para los escenarios del juego y los que se elijan para la galería (corre en el CI).
- `godot --headless --path . -s tests/test_escenario.gd`: muestras válidas, 14 errores esperados, aplicar sin tocar `datos`, partida con el catálogo del escenario, determinismo, replay e instantánea.
- `godot --headless --path . -s tests/test_nombres_partido.gd`: marcas `{sigla}` y `{partido}` resueltas en español e inglés.

- `godot --headless --path . -s tests/test_editor_escenarios.gd`: almacén (copiar, guardar, borrar, importar), escenario elegido en la afiliación, la partida, la sesión y «Volver a jugar», editor y tamaños de pantalla.

## Congreso «elegido»: `fuerza_regional` (Fase 3)
Campo opcional de la raíz: `{"<región>": {"<partido>": fuerza de 0 a 100}}`, con regiones de `data/regiones.json` y partidos del escenario (los del juego que quedan y los agregados). Con él, los escaños de los partidos no son los que trae cada uno: se reparten con D'Hondt en cada región con los cupos reales (`leyes.congreso_electo`: diputados y senadores por región) y el resultado se lleva, con restos mayores, al total de escaños de los partidos del juego (la suma de `data/coalicion.json`), para que el peso de los aliados en el Congreso sea el mismo de una partida normal. Una región que el escenario no nombra usa como fuerza los diputados que trae cada partido. Errores: región o partido desconocido, fuerza fuera de 0 a 100 o que no es número (seguridad) y una región nombrada sin ningún partido con fuerza (reglas). Código: `sim/escenario_congreso.gd`; prueba: `tests/test_escenario_congreso.gd`.

## En el juego (Fase 2)
- Entrada: en «¿Cómo entras a la política?», el botón «Escenarios». Con uno elegido, el botón muestra su título y «Cambiar».
- Lista: pestañas «Del juego» (solo lectura, se editan como copia), «Míos» e «Importados». Cada escenario: Jugar, Editar (o Editar una copia), Copiar texto, Descargar archivo (web y escritorio) y Borrar (propios, con doble toque).
- Importar: se pega el texto; se revisa con `Escenario.errores` antes de guardarlo en `user://escenarios/importados/`. Un id que ya existe recibe otro.
- Editor: General, Partidos (agregar a partir de un partido del juego, quitar, devolver, color), Congreso (escaños fijos o fuerza por región, con dos hemiciclos en vivo), Gabinete y Revisar.
- En la partida: el color de cada partido se ve como una franja junto a su nombre en el panel de coalición y en la lista de partidos de la afiliación; si el escenario nombra un jefe de bancada, el panel lo muestra aparte del presidente del partido. Guarda en `user://escenarios/mios/` aunque falte corregir algo (borrador); jugar exige que no haya errores.

## Nombres reales
El juego no trae nombres reales de personas vivas. Decisión del dueño: los escenarios del juego pueden traer personajes reales solo si fallecieron hace al menos 5 años, con fecha y fuente; el jugador puede escribir los nombres que quiera en su copia. Al importar un escenario ajeno se mostrará el aviso «Escenario de la comunidad: Mis Años en La Moneda no lo respalda».

## Maqueta
`recursos/maquetas/editor_escenarios.html` (Fase 0, 8 pantallas a 390×844). La carpeta `recursos/` no entra al juego.
