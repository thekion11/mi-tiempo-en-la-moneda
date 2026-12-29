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
| `inicio` (Fase 4) | `"campana"` (lo de siempre; es lo mismo que no ponerlo) o `"gobierno"`: la partida empieza en la semana 1 de gobierno. |
| `bancada_propia` (Fase 4) | Solo con `"inicio": "gobierno"`: `{"senadores": n, "diputados": n}`, tu bancada al asumir. Cada cifra va de 0 al total de su cámara y, sumada a los escaños de los partidos del escenario, no pasa de 50 senadores ni de 155 diputados (con los 15 partidos del juego quedan 6 y 6 libres). |
| `gabinete_sugerido` (Fase 4) | `{"<ministerio>": "<ministro>"}` con ids de `data/ministros.json` (el ministro debe ser candidato a ese ministerio). |
| `eventos` (épocas, bloque 2) | Lista de eventos programados propios del escenario, en el formato del catálogo del juego (ver «Eventos propios» abajo). Hasta 40. |
| `quitar_eventos_reales` (épocas, bloque 2) | `true` quita de la partida los eventos con fecha real de hoy (`meta.fecha_real`, las leyes y hechos de 2025-2026 de `data/juego_eventos_reales.json`). Los eventos genéricos sin fecha se quedan. |
| `quitar_eventos` (épocas, bloque 3) | Lista de ids de eventos del juego (`data/eventos.json` y los reales) que no entran en la partida, sin repetir; a lo más tantos como eventos tiene el juego (sin tope en `reglas.json`). Las épocas quitan así los eventos genéricos de hoy (`tools/epocas_eventos_genericos.json`). Quitar un evento no rompe nada: lo que lo busca por id mira lo que ocurrió, y un seguimiento cuyo evento falta no se dispara. |
| `mover_eventos` (épocas, revisión del 22-dic-2026) | `{"<id>": día}`: eventos programados del juego (no los `esc_`, ni uno que se quita) que en esta partida caen otro día, de 1 al largo de su etapa. Las épocas mueven así los eventos con fecha civil (Fiestas Patrias, Cuenta Pública…) a esa fecha de la época. Se aplica sobre copias de esos eventos; la partida corta no los comprime. |
| `quitar_cartas` (épocas, mazo por época) | Lista de ids de cartas del juego (`data/cartas.json`, `cartas_reales.json` y `cartas_curadas.json`) que no entran en la partida, sin repetir; a lo más tantas como cartas tiene el juego. No va junto con `conservar_cartas`. Se aplica sobre una copia de la lista de cartas con sus propios índices (`sim/escenario_cartas.gd`). **Piso del mazo** (seguridad, sin `reglas.json`): lo que queda debe tener, en cada año del mandato, al menos `mano.tamano` cartas de uso libre (no únicas: sin ley, obra, propuesta del Comité ni proyecto real; y sin condición de evento, caja o meta) de las categorías que habilita cualquier gabinete (`gabinete.categorias_siempre` con sus alias) que **no sean de gasto** (costo fiscal menor que `mano.sin_caja.costo_minimo`: sin caja, el robo salta las de gasto), y otras tantas de la oposición que circulen el año 1: así la mano siempre se llena. Las épocas quitan así las cartas de hoy (`tools/epocas_cartas.json`); un escenario de la comunidad también puede usarlo. |
| `conservar_cartas` (épocas, revisión del mazo) | Lista blanca: ids de las **únicas** cartas del juego que entran en la partida, sin repetir; a lo más tantas como cartas tiene el juego. Excluyente con `quitar_cartas` (los dos juntos: el escenario no es válido, tampoco su forma en un guardado). Mismo piso del mazo sobre las cartas que quedan; una lista vacía no deja ninguna y no pasa el piso. Juega exactamente igual que `quitar_cartas` con el complemento (misma lista, en el orden del catálogo). `Epoca.a_escenario` escribe la más corta de las dos (`EscenarioCartas.lista_corta`): las épocas antiguas dejan pocas cartas y así el escenario, el guardado y la instantánea pesan menos (Prieto 1831: 13 ids en vez de 2.013). Una carta que el juego sume después no entra en un escenario con lista blanca. |
| `calendario` (épocas, bloque 3) | `{"inicio_mandato": "AAAA-MM-DD"}`: una fecha que existe, desde el año 1001 (política: desde `anio_min_calendario`, 1541) y no posterior al inicio del mandato del juego (11-mar-2026). El mandato empieza ese día; la campaña y la etapa previa se corren los mismos días y, si la fecha no es la del juego, se apagan las elecciones de mitad de mandato, las de los países vecinos y las cumbres del continente (`sim/escenario_calendario.gd`). La duración del mandato no cambia. |
| `cartas` (épocas, cartas y eventos de la época) | Lista de cartas propias del escenario en un subconjunto estricto del formato de las cartas del juego (ver «Cartas propias» abajo): se suman al mazo de la partida y cuentan para el piso. Hasta 60. |

| `jugador` (modos de época) | `{"partido": "<id>", "nombre": "…", "cargo": "…", "resena": "…"}`: juegas en ese partido del escenario (seguridad: un partido final del escenario) y, con `nombre` (opcional; política: `max_alias`, textos limpios), la interfaz te muestra con ese nombre. `cargo` y `resena` (opcionales; `max_cargo_jugador` y `max_resena_jugador`): quién era la figura al empezar y una o dos frases sobre ella. Ver «Modos de época». |
| `rival` (modos de época) | `{"nombre": "…", "partido": "<id>", "estilo": "…"}`: el rival de la campaña (debates). `nombre` obligatorio (`max_alias`); `partido` opcional, un partido del escenario; `estilo` opcional (`max_texto_evento`). |
| `historia_siguiente` (modos de época) | Texto (política: `max_historia_siguiente`, 320): lo que vino después en la historia real; la pantalla final lo muestra junto a tu resultado. |

`lider_nombre` cambia al jefe de la bancada (`lider` del catálogo, el que muestran las bancadas). Quien preside el partido es otra persona, de `data/figuras_entorno.json`; un partido agregado no tiene presidente propio y el panel de la coalición lo omite.

Los escaños de los partidos son los pesos de hoy (bancadas y apoyo de los aliados); la bancada del jugador sigue saliendo de su partido. El Congreso fijo y el voto por región llegan en la Fase 3.

## Empezar en el gobierno (Fase 4)
Decisión del dueño (22-dic-2026): «el jugador elige: campaña o directo en el gobierno». Con `"inicio": "gobierno"`, `Partida.crear` deja la partida como la deja una elección ganada (`sim/inicio_escenario.gd › InicioEscenario`), sin entradas nuevas en el guardado: reproducir o restaurar la instantánea da la misma partida.
- El partido es el que el jugador fundó o eligió en la afiliación, como siempre, pero sin etapa previa ni semana del partido (se quitan del partido del guardado: no hay campaña que preparar ni «Arma tu partido»). No hay promesas de campaña: el legado se mide con `legado.fraccion_sin_promesas`, como en una campaña sin promesas.
- Quien asume tiene al menos la aprobación que pide ganar en 1ª vuelta (`hemiciclo.umbral_victoria_presidencial` más el ajuste de la dificultad); si el partido parte con más, se queda con la suya. Las regiones se rearman con esa aprobación, con el bastión y la variación de siempre.
- Congreso: sin `bancada_propia`, sale de la misma elección parlamentaria conjunta de la 1ª vuelta (`MotorMandato.elegir_congreso`, la que usa la elección presidencial) con tu aprobación en cada región como voto y listas automáticas; el panel del Congreso muestra ese resultado. Con `bancada_propia`, tu bancada es esa (`estado.extra.congreso` con `fijo: true` y sin regiones) y no se muestra un resultado electoral. **La bancada fija vale solo para el arranque** (pulido del 22-dic-2026): la elección parlamentaria siguiente (ciclo 2 de la carrera) es la de siempre, y como la bancada fija no trae regiones, la mitad del Senado que no se vota conserva su parte proporcional (`EleccionParlamentaria.calcular` lee `fijo`: senadores fijos × senadores que no se votan ÷ total del Senado; antes se perdía y se usaban los escaños de la afiliación). Desde ahí el Congreso es uno normal, con regiones y sin `fijo`.
- Luego `MotorMandato.asumir_gobierno` (el mismo paso de la elección ganada): etapa «gobierno», semana 1, día 1 (11 de marzo de 2026), con la luna de miel desde la semana 1. El selector del gabinete se abre como tras ganar (`GabineteVistas.pendiente_confirmar` lo reconoce en el primer ciclo de un escenario que empieza en el gobierno) y el gabinete se puede cambiar en esa semana.
- `gabinete_sugerido` vale para los dos inicios: el gabinete parte con esos ministros y el relleno automático de siempre en los demás ministerios; el selector los muestra ya elegidos y se pueden cambiar.
- Guardado: sigue en la versión 20. Los campos nuevos viven dentro de `partido.escenario`; una versión del juego sin la Fase 4 rechaza el escenario (campo desconocido) y con él el guardado, en vez de jugarlo distinto.
- **El jugador elige en cada partida** (dueño: «pero uno decide»): «Jugar» en una tarjeta de escenario (Del juego, Míos, Importados y los gobiernos de Épocas) abre la hoja «¿Desde dónde quieres jugar?» con «Jugar desde la campaña» y «Jugar desde el gobierno» (`game/componentes/hoja_inicio.gd › HojaInicio`). El `inicio` del escenario sale marcado como «Sugerencia del autor»; las épocas sugieren el gobierno. La elección se escribe en la copia que se juega (`HojaInicio.con_inicio`): si es la sugerida, la copia es idéntica; si no, `EditorInicio.poner_inicio` pone `"inicio": "gobierno"` o lo quita (y quita `bancada_propia`, que solo vale en el gobierno). Como la copia viaja en `partido.escenario`, el replay, la instantánea, «Volver a jugar» (repite la misma elección) y los logros de escenario la respetan sin nada nuevo; el id no cambia. La afiliación muestra «Escenario: … · desde gobierno» o «· desde campaña». El editor («Guardar y jugar») juega con el inicio que fija la pestaña General.
- Editor: `game/componentes/editor_inicio.gd › EditorInicio.construir(ed, escenario, al_cambiar)` agrega a la pestaña General «Empieza en campaña» / «Empieza en el gobierno» y, en el gobierno, la bancada (− y +, hasta lo que dejan libre los partidos; «Que la elija la elección» la quita). Si la bancada y los partidos no caben en una cámara, lo avisa en rojo debajo. Falta un selector del gabinete sugerido en la pestaña Gabinete.

## Eventos propios (épocas, bloque 2)
Para vivir un gobierno histórico (`docs/EPOCAS.md`), un escenario puede traer sus propios eventos. Viajan **dentro** del escenario, y por lo tanto dentro del guardado: si `data/epocas/` cambia después, la partida se reproduce igual. `sim/escenario_eventos.gd › EscenarioEventos` los valida y `Escenario.aplicar` los agrega al final de la **copia** del catálogo de eventos (la huella no cambia; sin `eventos` ni `quitar_eventos_reales`, el catálogo es el mismo objeto de los datos y el índice de eventos se sigue compartiendo).

```json
"eventos": [{
  "id": "esc_ev_1990_enlace", "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 283,
  "titulo": "Ejercicio de enlace", "descripcion": "Unidades del Ejército se acuartelan…", "familia": "seguridad",
  "fuente": "CNN Chile: …",
  "opciones": [{"texto": "Negociar en reserva con la comandancia", "efectos": [{"ind": "riesgo_ejecucion", "delta": -2}]}],
  "historia": "El episodio se cerró sin quiebre institucional…",
  "meta": {"fecha_real": "1990-12-19"}
}]
```

| Campo del evento | Regla (seguridad: siempre; política: al jugar o importar, `reglas.json`) |
|---|---|
| `id` | Empieza con `esc_` (seguridad), sin repetirse ni chocar con un evento del juego; política: `patron_id_evento`. |
| `tipo`, `etapa` | Solo `"programado"`; etapa de las que tienen turnos (`MotorTurno.ETAPAS_JUEGO`: previa, campana, gobierno, oposicion). |
| `dia_objetivo` | Entero de 1 a la duración de su etapa (`EscenarioEventos.dias_etapa`): previa, `etapa_previa.semanas` (56 días); campaña con segunda vuelta, `semanas_campana + semanas_balotaje` (84); gobierno y oposición, `hemiciclo.duracion_mandato_dias` (1.460). El día 1 es el primer día de la etapa (en el gobierno, el 11 de marzo del calendario del juego). En la partida corta, los días de gobierno se comprimen a sus 52 semanas al jugar (`EscenarioEventos.para_partido`; el escenario guardado no cambia). |
| `hora_etiqueta` | Opcional, `HH:MM` (si falta, «10:00»). |
| `titulo`, `descripcion` | Obligatorios; textos con las reglas de siempre (`max_titulo_evento` 80, `max_texto_evento` 320). |
| `historia` | Opcional: lo que pasó en la realidad. Con opciones se muestra en una hoja propia **después** de decidir; sin opciones, junto al aviso. |
| `fuente` | Opcional, texto (`max_fuente_evento` 200); sale en la línea de tiempo de la pantalla final. |
| `familia` | Opcional; política: una familia de los eventos del juego o una categoría de las cartas. |
| `memoria` | Opcional, verdadero o falso. `true`: aviso de memoria (los hechos sensibles de una época): sin opciones ni efectos (seguridad), y fuera del titular de las redes, la carta por hecho, la cadena nacional, la prensa y el noticiero de «última hora». |
| `efectos_base`, `opciones[].efectos` | `{ind, delta}`: un indicador del juego (`EstadoSimulacion.IND_DEFECTO`) y un delta finito dentro del rango de `leyes.limites_indicadores`; política: `max_delta_evento` (±8, el mismo tope del dataset de épocas) y `max_efectos_evento`. |
| `opciones` | Si está, al menos una (seguridad: una lista vacía dejaría la hoja sin salida); política: `max_opciones_evento` (4). Cada opción lleva solo `texto` y `efectos`. Con opciones, `efectos_base` va vacío o no va (seguridad: no se aplicaría). |
| `meta` | Opcional, solo `fecha_real` (AAAA-MM-DD, AAAA-MM, AAAA o AAAA/AAAA). Como los eventos reales del juego: el evento ocurre solo en el primer periodo de la carrera y aparece en «Línea de tiempo: eventos reales que viviste». |
| `votacion` | Solo `null` (un evento de escenario no vota leyes). Cualquier otra clave del catálogo (`plazo`, `ventana`, `cadena`, `actor`, `requiere`…) se rechaza: un escenario importado no puede programar mecánicas. Tampoco por el id: las palabras de un id `esc_…` no disparan las mecánicas que miran el id (crisis de la cadena nacional, cartas por hecho, incendios del mapa). |

**Dilema de entrada (§C5-4):** un evento propio del día 1 cuyo id termina en `_dilema` es la primera decisión del escenario: se anuncia en la lista, se lee completo en la hoja de inicio y «Decidir ya» entra directo a él (`game/componentes/dilema_entrada.gd`, prueba `tests/test_dilema_entrada.gd`).

Pruebas: `tests/test_epocas_eventos.gd` (partida de 1990, replay, instantánea y 24 errores esperados), `tests/test_epocas_memoria.gd` (partida corta, avisos de memoria, ids `esc_`, reglas nuevas) y `python3 tools/validar_escenarios.py` (las mismas reglas en Python, con 29 pruebas negativas y 4 positivas propias de los eventos). Los 79 escenarios de época con eventos pasan las dos validaciones: `Escenario.errores` y, exportados a archivos por `tests/test_epocas_memoria.gd`, `tools/validar_escenarios.py` (que sin argumentos solo revisa `data/escenarios/`).

## Cartas propias (épocas: «Cartas y eventos de la época»)
Como los eventos, un escenario puede traer sus propias cartas en el campo opcional de la raíz `cartas` (`sim/escenario_cartas_propias.gd › EscenarioCartasPropias`; formato 1 y guardado 20 sin cambio: una versión anterior rechaza el escenario por campo desconocido). Viajan **dentro** del escenario (y del guardado): el catálogo de cartas, que está en la huella, no cambia. `Escenario.aplicar` las agrega al final de la **copia** de la lista de cartas, con sus propios índices (`EscenarioCartas.armar`, la misma copia de `quitar_cartas` y `conservar_cartas`), en el formato completo del catálogo (`requisitos`, `corrector: null`, `abre_propuesta_comite: null`, `cifras_ilustrativas: true` y números decimales, para que el replay y la instantánea sean iguales).

```json
"cartas": [{
  "id": "esc_c_col_real_audiencia", "categoria": "estado", "costo_pa": 2, "titulo": "Consultar a la Real Audiencia",
  "sabor": "Los oidores revisan tus órdenes: todo va más lento, pero con más respaldo.",
  "efectos": [{"ind": "capital", "delta": -1}, {"ind": "cohesion", "delta": 2}, {"ind": "aprobacion", "delta": 0.5, "alcance": "nacional", "campana": 0.5}],
  "dato_real": "La Real Audiencia funcionó en Concepción entre 1567 y 1575 y se restableció en Santiago en 1609…",
  "fuente": "Memoria Chilena (Biblioteca Nacional): La Real Audiencia"
}]
```

| Campo de la carta | Regla (seguridad: siempre, con los datos del juego; política: `reglas.json`) |
|---|---|
| `id` | Empieza con `esc_c_`, sin repetirse ni chocar con una carta del juego; política: `patron_id_carta`. |
| `categoria` | Una categoría de las cartas del juego (decide qué ministerio la habilita, como siempre). |
| `costo_pa` | Entero de `mano.costo_min` a `mano.costo_max` (1 a 3). |
| `titulo`, `sabor`, `dato_real` | Textos con las reglas de siempre; `titulo` obligatorio (`max_titulo_carta` 60), los otros hasta `max_texto_carta` (240). `dato_real` es el hecho histórico que muestra la ficha de la carta («Dato real: …», con su fuente). |
| `vigencia` | Opcional: `[primer día, último día]` del mandato (enteros desde 1, en orden) en que la carta circula; fuera de esas semanas no se roba y sale de la mano, y en el piso del mazo cuenta solo en los años que cubre enteros. Las épocas la ponen cuando la fecha de la carta empieza o termina dentro del gobierno. |
| `fuente` | Texto (`max_fuente_evento` 200), «institución: título», sin enlaces. La ficha la muestra junto al dato real. |
| `efectos` | Al menos uno. `{ind, delta}` con un indicador que usan las cartas del juego y un delta no mayor (en valor absoluto) que el del efecto más fuerte del catálogo con el **mismo costo, indicador y alcance** (`EscenarioCartasPropias.cotas`, clave `clave(costo, ind, alcance)`: efectos, riesgo y diferido; desde la revisión de PR #262: antes la cota era la del indicador en todo el catálogo y una aprobación nacional de costo 1 aceptaba 7, el mayor valor regional de costo 3); `alcance` (`nacional` o `regional`) y `campana` solo en la aprobación, con `campana` dentro de la mayor del catálogo de ese costo y alcance (sin alcance, la mayor aprobación sin alcance de ese costo). Política: `max_efectos_carta` (6). |
| `requisitos` | Opcional: `{ley, quorum}` con el mismo tipo de ley de `leyes.tipos_ley` en los dos, o `null` (por omisión, sin ley). Una carta con ley se tramita como cualquier ley del juego y es única. |
| `diferido` | Opcional: `{semanas, texto, efectos}`, de 1 a las semanas del diferido más largo del catálogo. |
| `riesgo` | Opcional: `{prob, efectos}`, con una probabilidad mayor que 0 y no mayor que la más alta del catálogo. |

No se aceptan `obra`, `abre_propuesta_comite`, `meta`, `disponibilidad`, `exterior` ni ninguna otra clave: un escenario importado no puede programar obras, propuestas, condiciones ni relaciones exteriores. Las cifras no tienen tope propio en `reglas.json`: la seguridad las acota con la carta más fuerte del juego de su costo y alcance, sin números nuevos en `sim/`. Una carta propia de uso libre (sin ley) de las categorías de cualquier gabinete que no sea de gasto **cuenta para el piso del mazo** (`EscenarioCartas.errores` recibe sus pozos), igual que una de la oposición: un escenario puede conservar pocas cartas del juego si trae las suyas. La política limita el campo a `max_cartas` (60). La ficha de la galería dice «Cartas propias: N», igual en `FichaEscenario` y `tools/ficha_escenario.py`. Validación igual en GDScript y en `tools/validar_escenarios_cartas_propias.py` (lo llama `tools/validar_escenarios_cartas.py`, con pruebas negativas y positivas, también del piso). Prueba: `tests/test_epocas_cartas_propias.gd`.

## Modos de época
Dueño (22-dic-2026): «14 si pero uno decide, asi puedes ganarle al presidente real de la epoca y cambiar la historia o poder usar personajes reales muertos y poder vivir su historia y quizas cambiarla». `sim/escenario_modos.gd › EscenarioModos` valida y aplica tres campos opcionales de la raíz (formato 1 y guardado 20 sin cambio; una versión anterior rechaza el escenario por campo desconocido). Son autocontenidos: viajan en `partido.escenario` y el replay, la instantánea y la pantalla final no leen `data/epocas/`. Los arma `sim/epoca_modos.gd` para los gobiernos de las épocas (`docs/EPOCAS.md` › «Modos»), pero un escenario de la comunidad también puede traerlos.
- `jugador`: la afiliación muestra una sola tarjeta, «Juegas como …», que entra a ese partido («entrar a un partido»). El nombre se muestra en tu ficha de personaje, tu cara y los debates (`Animo.nombre_jugador`); con él, el paso «Tu personaje» lo muestra y no pide otro. Si está, `nombre` no puede quedar en blanco (`Escenario.en_blanco`: también «\u3000» o «\u00a0»; la misma regla en Python). La nota «Personaje histórico» de la ficha solo sale en un escenario de las épocas; en uno de la comunidad dice «Personaje del escenario». La simulación no cambia: es la misma partida que entrar a ese partido. «Intentar de nuevo» tras perder vuelve a esa tarjeta, no a un partido propio (`FlujoEscenarios.reintentar`). La simulación no exige el partido: lo fija la interfaz (y el guardado lo lleva).
- `rival`: en una copia de las leyes, el rival de los debates de la campaña (`cadena_debates.debate.rival_campana`) toma ese nombre y, con `partido`, el nombre del partido como cargo. La elección sigue siendo tu voto contra el umbral (el juego no modela un voto por candidato). La afiliación no ofrece el partido del rival. Vale solo en la primera campaña de la carrera: en las siguientes vuelve el rival del juego.
- `historia_siguiente`: sección «Cambiar la historia» de la pantalla final (`game/componentes/seccion_historia.gd`).
- `jugador.cargo` y `jugador.resena` (figuras de las épocas, `sim/epoca_figuras.gd`; `docs/EPOCAS.md` › «Figuras»): la afiliación muestra el cargo bajo el nombre, la ficha de personaje suma «Quién fue» y la pantalla final dice «Jugaste como … (cargo)» en vez de «Gobernaste como …». Un `jugador` con `cargo` es una figura que no fue la gobernante: para los logros cuenta como `modo: figura`, no como `jugar_como`. Si están, no pueden quedar en blanco; textos limpios, en GDScript y en Python (`tools/validar_escenarios_modos.py`, con pruebas negativas).
- **Nombres**: los escenarios del juego solo traen personas reales fallecidas hace 5 años o más. En un escenario escrito o importado por un jugador, los nombres de `jugador` y `rival` son responsabilidad de quien lo escribe (decisión del dueño: «solo los que escribe el jugador»): no hay forma de comprobar si una persona vive, así que la validación solo exige un texto limpio y corto. Un escenario importado ya muestra el aviso de comunidad.
- Logros: «Cambiaste la historia» (`gana_eleccion` con `modo: ["enfrentar", "figura"]` e `inicio: campana`: ganarle al presidente real o llegar a La Moneda con una figura; `modo` acepta una lista y basta uno) y «Mejor que el original» (`fin_mandato` con `modo: jugar_como`, solo el gobernante, sin `cargo`, y `aprobacion_min_ley`, la aprobación de `hemiciclo.umbral_victoria_presidencial`). El filtro `modo` solo se cumple en un escenario de las épocas (`EpocaModos.de_epoca`), como «Viaje en el tiempo».
- Pruebas: `tests/test_epocas_modos.gd`, `tests/test_epocas_modos_revision.gd` y las pruebas negativas y positivas de `tools/validar_escenarios_modos.py` (que importa `tools/validar_escenarios.py`).

## Economía de la época
Campo opcional de la raíz (`sim/escenario_economia.gd › EscenarioEconomia`; épocas: `docs/EPOCAS.md` › «Economía de la época»), autocontenido como los demás: viaja en `partido.escenario`, así el replay y la instantánea aplican lo mismo sin leer `data/epocas/`.
```json
"economia": {"indicadores": {"inflacion": {"inicial": 15.0, "media": 15.0}}, "informe": false, "contexto": "Inflación de 1973: 352,8 % …"}
```
- `indicadores`: por id de `data/leyes.json › economia › indicadores`, `inicial` (el valor con que parte) y/o `media` (el nivel al que vuelve cada semana; la aprobación y la caja se mueven con la distancia a la media), números finitos dentro del `[min, max]` del indicador (sin `max`, el techo de seguridad que sale de sus datos: la media más su distancia al mínimo dividida por la reversión semanal, `EscenarioEconomia.techo`; hoy 202 para el crecimiento y 212.400 para las listas de espera). Lo que no se nombra queda con los valores del juego.
- `informe`: `false` oculta el informe trimestral (el aviso de la semana y el botón de Hacienda).
- `contexto`: texto (hasta `max_contexto_economia` caracteres, con las reglas de texto del formato) que Hacienda muestra como «La economía de la época».
- `Escenario.aplicar` lo aplica en una **copia** de las leyes que copia solo `leyes`, `economia`, su lista de indicadores y los indicadores tocados (lo demás se comparte; los datos del juego no cambian). Validación igual en `Escenario.errores` y `tools/validar_escenarios_economia.py` (con pruebas negativas). La ficha de la galería dice «Indicadores económicos de la época: N» y «Sin informe económico trimestral».

## Legitimidad (régimen militar)
Campo opcional de la raíz (`sim/escenario_legitimidad.gd › EscenarioLegitimidad`, `tools/validar_escenarios_legitimidad.py`; épocas: `docs/EPOCAS.md` › «Legitimidad»), autocontenido:
```json
"legitimidad": {"rotulo": "legitimidad", "deriva_semanal": 1.5, "texto_deriva": "Aislamiento internacional del régimen", "fuente_deriva": "…", "epilogo": "…",
                "presiones": [{"id": "onu", "desde": 1, "hasta": 209, "semanal": 0.36, "texto": "Condena de la Asamblea General de la ONU", "fuente": "…"}]}
```
- `rotulo`: hoy solo `legitimidad`. La interfaz rotula así el indicador de aprobación.
- `deriva_semanal` y `presiones[].semanal`: puntos que se restan cada semana de gobierno del primer periodo (`desde` y `hasta` son semanas del mandato, enteros de 1 a los días del mandato). Seguridad: de 0 al rango de los indicadores; política: hasta `max_semanal_legitimidad` y `max_presiones_legitimidad` presiones.
- Textos: `texto_deriva` y `presiones[].texto` hasta `max_texto_presion` (salen en los motivos de la semana), fuentes hasta `max_fuente_evento`, `epilogo` hasta `max_epilogo_legitimidad` (la pantalla final lo muestra en lugar del epílogo del juego).
- Con el campo no se dan los logros de escenario marcados `celebra` en `data/escenarios/logros.json`.

## Cáscara de época, duración y finales (R2-epocas_cascara)
Campos opcionales de la raíz, autocontenidos (`sim/escenario_cascara.gd`, `sim/escenario_finales.gd`, `sim/escenario_calendario.gd`; Python: `tools/validar_escenarios_cascara.py`; épocas: `docs/EPOCAS.md` › «Cáscara de época»):
```json
"cascara": {"ministerios": [{"id": "min_interior"}, {"id": "min_defensa", "cartera": "Ministerio de Guerra y Marina", "corto": "Guerra"}, …],
            "absorbe": {"min_educacion": "min_justicia", …}, "regiones_fuera": ["aysen"], "ocultar": ["mundo", "redes"], "quitar_elenco": ["fiscal_alarcon"]},
"calendario": {"inicio_mandato": "1886-09-18", "fin_mandato": "1891-09-18"},
"finales": [{"id": "guerra_civil_1891", "semana": 259, "si": [{"ind": "aprobacion", "bajo": 45}], "titulo": "…", "texto": "…", "evitado": "…", "fuente": "…"}]
```
- `cascara.ministerios`: los cargos que existen (ids de ministerio del juego, sin repetir; deben estar Interior y Hacienda), con `cartera` y `corto` juntos o sin ellos (nombre de hoy). `absorbe`: cada cargo ausente va a uno presente. `regiones_fuera` deja al menos una región. `ocultar`: de `continente`, `mundo`, `empresas`, `ciencia`, `comite`, `instituciones`, `nombramientos`, `fees`, `redes`. `quitar_elenco`: ids del elenco ampliado. Un `gabinete_sugerido` solo con cargos que existen. Política: `max_cartera` y `max_corto_cartera`.
- `calendario.fin_mandato`: fecha que existe, posterior al inicio y a lo más `max_dias_mandato` días (política). El mandato pasa a las semanas enteras entre las dos fechas; los días de los eventos y las semanas de las presiones se miden contra él.
- `finales`: hasta `max_finales`; `semana` de 1 a las semanas del mandato; `si` con indicadores del juego y umbrales dentro de los límites; textos hasta `max_titulo_evento`, `max_texto_final` y `max_fuente_evento`. Solo valen en el primer periodo.

## Medidor y ramas (épocas, ronda 2)
- **`medidor`** (`sim/escenario_medidor.gd › EscenarioMedidor`, `tools/validar_escenarios_medidor.py`): `{"id", "rotulo", "descripcion", "fuente", "inicial", "semanal", "desde", "hasta", "sigue": [{ind, peso}], "decisiones": [{evento, deltas}], "tramos": [{desde, hasta, texto, efectos, economia, aviso, censura}], "carteras", "rebote", "votacion": {semana, umbral, si, no}, "lectura": {cada, titulo, descripcion, normal}}`. Valor de 0 a 100 que, cada semana de gobierno del primer periodo entre `desde` y `hasta`, suma `semanal`, `peso × (indicador − 50) / 50` por cada indicador que sigue y el delta de la opción elegida en los eventos de `decisiones`. Mientras el valor está en un tramo (y dentro de `desde`-`hasta`), sus efectos y su empuje a la economía cada semana; al entrar, su aviso; con `censura`, cae el ministro de la siguiente cartera y el valor baja `rebote`. `votacion` compara con `umbral` la semana indicada; `lectura` avisa el valor cada `cada` semanas. En los textos, `$valor`, `$rotulo`, `$ministro`, `$nuevo` y `$estado`. Política: `max_semanal_medidor`, `max_delta_medidor`, `max_tramos_medidor` y los largos de siempre.
- **Ramas** (`sim/escenario_ramas.gd › EscenarioRamas`): una opción puede llevar `cadena` `{"evento": id, "semanas": n}` hacia un evento del escenario de tipo `cadena` (sin `dia_objetivo`), que llega n semanas después de elegirla (MotorEventos.decidir). Seguridad: el evento existe y es `cadena`, n de 1 a las semanas del mandato, y todo evento `cadena` lo pide alguna opción.
- `economia.indicadores.<id>.max` (ronda 2): techo propio del indicador en el escenario, hasta el techo de seguridad (`EscenarioEconomia.techo_libre`; inflación 103).

## Apoyo inicial por partido (épocas, semana del 29-dic-2026)
- **`apoyo_inicial`** (`sim/escenario_apoyo.gd › EscenarioApoyo`, `tools/validar_escenarios.py › _apoyo`): `{"id de partido del escenario": puntos}`. Los puntos se suman a `coalicion.satisfaccion_inicial` (data/leyes.json) cuando ese partido entra a tu coalición o es tu partido; después converge como siempre (cuotas y afinidad), así que solo inclina el comienzo. Seguridad: objeto, ids de partidos del escenario y una satisfacción inicial de 0 a 100. Epoca.a_escenario lo arma con la posición de cada bando al empezar el gobierno (la del paquete, o la de `escenario.apoyo_inicio` si el paquete trae la de otro momento, como Balmaceda 1886) y `escenario.apoyo_posicion` de data/epocas/indice.json: gobierno +8, oposición −8, dividido igual. Sin el campo, todo parte igual que siempre.

## Galería
Decisión del dueño: compartir por archivo y texto «con galería mía», curada por él en el devlog de itch.io. Cada escenario elegido para la galería va con su **ficha**: una tarjeta corta en Markdown que se lee bien como texto plano.
- `python3 tools/ficha_escenario.py archivo.json [más.json | carpeta]`: imprime la ficha de cada escenario. Antes lo valida con las funciones de `tools/validar_escenarios.py` (se importan, no se copian) y **se niega** con un escenario que tiene errores (los lista y sale con 1).
- En el juego, las tarjetas de «Míos» e «Importados» tienen «Copiar ficha» (`game/componentes/ficha_escenario.gd › FichaEscenario.texto`): copia la misma ficha, para mandarla junto al texto del escenario («Copiar texto»). Un borrador con errores no tiene ficha (el botón queda apagado).
- La ficha dice: título, autor, descripción, tipo (ficción, hechos reales o época histórica, por el prefijo `ep_`), dónde empieza (y que el jugador puede elegir lo otro), a quién encarnas (`jugador`), a quién enfrentas (`rival`) y lo que vino después (`historia_siguiente`), partidos al final, cambiados (nombre y qué cambia), nuevos (nombre, sigla y en qué partido se basan) y quitados (o «los 15 partidos del juego»), el Congreso (escaños fijos con su suma, o elegido por región con `fuerza_regional`), la bancada propia si empieza en el gobierno, el gabinete sugerido, ministros con cambios, eventos propios, si quita los eventos reales, cuántos eventos del juego quita, el inicio del calendario de la época, el tamaño del texto que se comparte y «Cómo jugarlo: Nueva partida → Escenarios → Importar…». El tamaño es el del texto de «Copiar texto» (`JSON.stringify` con sangría de 2, como lo da Godot); la herramienta lo calcula igual.
- Las dos versiones deben dar el mismo texto: `tests/datos/fichas/<id>.md` guarda las fichas de los 7 escenarios de muestra (`python3 tools/ficha_escenario.py --escribir` las regenera; `--verificar` corre en el CI) y `tests/test_ficha_escenario.gd` las compara con `FichaEscenario.texto`. Si se cambia una ficha, se cambian las dos.
- Importar un archivo: se pega el texto o el código corto, o (Android y escritorio) «Abrir archivo» abre el selector del sistema y lee el `.json` (`CompartirEscenario.abrir_json`). En la web se importa pegando.
- La ficha dice también la **dificultad** (medida con bots para los escenarios del juego, `data/escenarios/medidas.json`; estimada para los demás) y la **duración** (semanas de gobierno y, desde la campaña, las semanas antes): `DificultadEscenario` en el juego y la misma cuenta en `tools/ficha_escenario.py`. Ver «Ronda 2» abajo.

## Logros de escenario (Fase 4)
Decisión del dueño: «logros de escenario aparte». Una partida con escenario no suma a la colección normal (finales, logros del gobierno, logros para rejugar y Steam, que se engancha a la colección) ni al contador anónimo (`Estadisticas`). Suma a una lista corta propia, `data/escenarios/logros.json` (fuera de la huella; condiciones `gana_eleccion`, `fin_mandato` con `aprobacion_min` o `aprobacion_min_ley` (ruta a una regla de `data/leyes.json`) y `epoca` por prefijo de id, «ep_»; filtros para cualquier condición: `inicio` y `modo`, «jugar_como» o «enfrentar»), guardada en `user://logros_escenario.json` (`game/componentes/logros_escenario.gd`). Se revisan al abrir el gabinete tras ganar (o al empezar en el gobierno) y en la pantalla de fin; la colección («Finales y logros» del menú) los muestra en su sección «Logros de escenario». Las partidas con trucos no suman. Los logros dentro del gobierno (`MotorLogros`, aprobación por semana) siguen funcionando en la partida: son parte de la simulación.

## Nombres de partido dentro de los textos
Los textos de `data/figuras_entorno.json` (y su traducción) ya no escriben la sigla ni el nombre del partido: usan `{sigla}` y `{partido}`, que `sim/nombres_partido.gd › NombresPartido` resuelve al mostrar con el catálogo vivo de la partida. Un escenario que renombra un partido cambia también esos textos.

## Escenarios de muestra (`data/escenarios/`)
Además de los escenarios, la carpeta trae `reglas.json`, `logros.json` y `medidas.json`, que no son escenarios (`Escenario.NO_ESCENARIOS`). Chile 2025 tal cual, Dos bloques, Congreso fragmentado, Sin el centro, Presidente sin mayoría, Coalición de siete partidos y Regiones primero. Partidos y líderes ficticios.

## Validación y pruebas
- `python3 tools/validar_escenarios.py [archivo.json]`: mismas reglas en Python, para los escenarios del juego y los que se elijan para la galería (corre en el CI).
- `godot --headless --path . -s tests/test_escenario.gd`: muestras válidas, 14 errores esperados, aplicar sin tocar `datos`, partida con el catálogo del escenario, determinismo, replay e instantánea.
- `godot --headless --path . -s tests/test_nombres_partido.gd`: marcas `{sigla}` y `{partido}` resueltas en español e inglés.

- `godot --headless --path . -s tests/test_escenario_inicio.gd`: inicio en el gobierno (semana 1, gabinete por confirmar, Congreso, bots, guardado, replay e instantánea), bancada propia, gabinete sugerido, errores, «campana» igual que sin campo, logros de escenario aparte, la sección de la colección, el selector del editor y la partida nueva por la interfaz.
- `godot --headless --path . -s tests/test_escenario_pulido.gd`: la bancada fija en la elección del ciclo 2, cada error de `sim/` con plantilla y traducción (y en inglés), e instantánea a media partida (fuerza por región desde la campaña, cruzando la elección, y desde el gobierno; inicio en el gobierno con y sin bancada fija): restaurar y seguir da lo mismo que sin cortar.
- Capturas de revisión (no es una prueba): `tests/captura_escenarios.gd` saca la afiliación con un escenario elegido, la lista (cada pestaña), los gobiernos de una época, la hoja «Jugar», las pestañas del editor (y Revisar con escaños que no caben) en vertical (`-- carpeta v`, 390×844), horizontal (`-- carpeta h`, 1280×720) y en inglés con la letra máxima (`-- carpeta en`, 390×693); `tests/test_editor_escenarios.gd` revisa esa última combinación sin capturas (nada se sale de la columna ni se corta). En horizontal la lista y el editor se leen en una columna de 1000 px (`Disposicion.ANCHOS`).
- `godot --headless --path . -s tests/test_ficha_escenario.gd` y `python3 tools/ficha_escenario.py --verificar`: la ficha de la galería, igual en el juego y en Python.
- `godot --headless --path . -s tests/test_epocas_mazo.gd`: `quitar_cartas` (79 gobiernos, piso del mazo, copia sin mutar, bots largos en 1541 y 1891 sin cartas quitadas, oposición, replay e instantánea, campos malos y la ficha igual en Python).
- `godot --headless --path . -s tests/test_epocas_mazo_revision.gd`: `conservar_cartas` (juega igual que `quitar_cartas`, un campo a la vez, casos malos), piso sin cartas de gasto ni de la oposición fuera del año 1, `reservar` que salta un pozo imposible, tabla y memo de la revisión (siguen a las leyes cambiadas en su lugar; una instantánea con la lista dañada no se aplica).
- `godot --headless --path . -s tests/test_editor_escenarios.gd`: almacén (copiar, guardar, borrar, importar), escenario elegido en la afiliación, la partida, la sesión y «Volver a jugar», editor y tamaños de pantalla.

## Congreso de la época: `congreso` y `sin_congreso`
Dos campos opcionales de la raíz que no van juntos (`sim/escenario_camaras.gd › EscenarioCamaras`, `tools/validar_escenarios_congreso.py`; detalle en `docs/EPOCAS.md` › «Congreso de la época»). `"congreso": {"senadores": N, "diputados": M}`: enteros de 1 al tamaño de hoy de cada cámara (50 y 155); en una copia de las leyes, el hemiciclo, los votos mínimos de cada tipo de ley y los cupos por región de la elección parlamentaria (por restos mayores, por región) pasan a esas cámaras, y los escaños de los partidos, su tope y la bancada propia se miden contra ellas. `"sin_congreso": true`: se gobierna por decreto (toda ley sin votación ni Tribunal Constitucional, sin elección parlamentaria, sin acuerdos del Senado ni acusaciones, eventos con votación como decreto; la pestaña Congreso dice «Sin Congreso en esta época»; un decreto ley tarda lo del decreto supremo, sin plebiscito ni etapa previa, y las épocas quitan las acusaciones y las votaciones de la oposición). Con cámaras propias, los votos firmes de un evento se llevan a la misma fracción de la cámara y la bancada heredada al entrar a un partido no pasa del Senado. Errores con plantilla y traducción (`ErroresEscenario`, `en.po`). Prueba: `tests/test_epocas_congreso.gd` y la autoprueba de `tools/validar_escenarios.py`.

## Congreso «elegido»: `fuerza_regional` (Fase 3)
Campo opcional de la raíz: `{"<región>": {"<partido>": fuerza de 0 a 100}}`, con regiones de `data/regiones.json` y partidos del escenario (los del juego que quedan y los agregados). Con él, los escaños de los partidos no son los que trae cada uno: se reparten con D'Hondt en cada región con los cupos reales (`leyes.congreso_electo`: diputados y senadores por región) y el resultado se lleva, con restos mayores, al total de escaños de los partidos del juego (la suma de `data/coalicion.json`), para que el peso de los aliados en el Congreso sea el mismo de una partida normal. Una región que el escenario no nombra usa como fuerza los diputados que trae cada partido. Errores: región o partido desconocido, fuerza fuera de 0 a 100 o que no es número (seguridad) y una región nombrada sin ningún partido con fuerza (reglas). Código: `sim/escenario_congreso.gd`; prueba: `tests/test_escenario_congreso.gd`.

## En el juego (Fase 2)
- Entrada: en «¿Cómo entras a la política?», el botón «Escenarios». Con uno elegido, el botón muestra su título y «Cambiar».
- Lista: pestañas «Del juego» (solo lectura, se editan como copia), «Épocas», «Míos» e «Importados». Cada escenario: Jugar (pregunta si desde la campaña o desde el gobierno), Editar (o Editar una copia), Copiar texto, Descargar archivo (web y escritorio), Copiar ficha y Borrar (propios, con doble toque).
- Importar: se pega el texto; se revisa con `Escenario.errores` antes de guardarlo en `user://escenarios/importados/`. Un id que ya existe recibe otro.
- Editor: General, Partidos (agregar a partir de un partido del juego, quitar, devolver, color), Congreso (escaños fijos o fuerza por región, con dos hemiciclos en vivo), Gabinete y Revisar.
- Devolver un partido del juego que se quitó repone el color y los demás cambios que tenía (se recuerdan mientras el editor está abierto: `PantallaEditorEscenario.cambios_quitados`) y no pasa del máximo de partidos de `reglas.json` (con el máximo, «Devolver» queda apagado). Un partido sin color propio usa el de la paleta según su lugar en `data/coalicion.json` (los agregados, después), así que quitar o devolver otro no le cambia el color.
- Escaños que no caben (partidos, y tu bancada fija si empieza en el gobierno, por encima del total de una cámara): `EditorCongreso.avisos` los dice en rojo y con qué hacer en la lista de Partidos, en el formulario del partido (al instante con − y +), en la pestaña Congreso, en General y en Revisar, que además muestra siempre «Escaños» con lo que ocupa cada cámara. Mientras el escenario tiene un error, el editor arma la lista de partidos sin pasar por `Escenario.aplicar` (que avisaría en el registro de Godot en cada toque).
- Los errores de `Escenario.errores` (y de `EscenarioCongreso`, `InicioEscenario` y `EscenarioEventos`) siguen en español en `sim/`; en Revisar y al importar se muestran con `game/componentes/errores_escenario.gd › ErroresEscenario.texto`, que reconoce la plantilla de cada mensaje, la traduce con `game/i18n/en.po` y la vuelve a llenar (las marcas entre «» son ids o campos del JSON y no se traducen). Un mensaje nuevo en esos archivos necesita su plantilla allí y su entrada en `en.po`: `tests/test_escenario_pulido.gd` lo revisa.
- En la partida: el color de cada partido se ve como una franja junto a su nombre en el panel de coalición y en la lista de partidos de la afiliación; si el escenario nombra un jefe de bancada, el panel lo muestra aparte del presidente del partido. Guarda en `user://escenarios/mios/` aunque falte corregir algo (borrador); jugar exige que no haya errores.

## Nombres reales
El juego no trae nombres reales de personas vivas. Decisión del dueño: los escenarios del juego pueden traer personajes reales solo si fallecieron hace al menos 5 años, con fecha y fuente; el jugador puede escribir los nombres que quiera en su copia. Al importar un escenario ajeno se mostrará el aviso «Escenario de la comunidad: Mis Años en La Moneda no lo respalda».

## Maqueta
`recursos/maquetas/editor_escenarios.html` (Fase 0, 8 pantallas a 390×844). La carpeta `recursos/` no entra al juego.

## Ronda 2 (R2-editor, 23-dic-2026)
Evaluación del 22-dic: el editor solo cambiaba la composición del Congreso (alcance 35/100) y 5 de las 7 muestras daban lo mismo que la partida normal.

**Bloques que votan unidos** (`sim/escenario_bloques.gd › EscenarioBloques`). Un escenario que escribe el mismo `alias_bloque` a dos o más partidos (en `partidos.cambiar` o `partidos.agregar`) declara un bloque: si uno de sus partidos está en tu coalición, todo el bloque vota contigo, con el ánimo del socio más descontento. `Escenario._catalogo` marca la copia de cada partido del bloque (`bloque_unido`) y `MotorCoalicion._recalcular_apoyo` usa `EscenarioBloques.factores`. Sin bloques declarados (la partida normal y las épocas) el cálculo es el de siempre: la huella, el oro y el replay no cambian. En el editor, el campo del partido dice «Bloque (los partidos con el mismo bloque votan unidos)».

**Muestras con dientes.** Cinco muestras empiezan en el gobierno con una bancada propia más chica que la de la elección normal (unos 20 senadores y 75 diputados): Dos bloques 24/76, Sin el centro, Presidente sin mayoría y Regiones primero 18/64, Congreso fragmentado 17/60; los escaños de los demás partidos se repartieron en proporción para que quepan. Además: 3 eventos propios en Presidente sin mayoría y en Congreso fragmentado, 5 de crisis de coalición, ministros y gabinete sugerido repartidos entre los siete en Coalición de siete, 4 de obras regionales en Regiones primero, y bloques en Dos bloques, Coalición de siete y Regiones primero. Medición en `tests/medir_muestras.gd` (208 semanas desde el gobierno, semillas 13, 7 y 21): con el bot «humano» las seis muestras difieren de Chile 2025 en 10 puntos o más de aprobación o de porcentaje de leyes aprobadas; el bot «experto», que arma coalición en la semana 1, compensa casi todo (ver `docs/DECISIONES.md` › R2-editor).

**Dificultad medida** (`data/escenarios/medidas.json`, fuera de la huella): la escribe `tests/medir_muestras.gd -- humano 13,7,21 todos escribir` (escenarios) y `-- humano 13,7 epocas escribir` (los 79 gobiernos de las épocas). Nivel por la aprobación final media: fácil desde 50, normal desde 35, difícil desde 20 y muy difícil bajo 20. Las épocas cambian con su contenido: hay que volver a medirlas después de tocar `data/epocas/`. Un escenario sin medir tiene una dificultad **estimada** (`DificultadEscenario.puntos`: bancada propia, presión de los eventos, legitimidad, inflación de la época), igual en Python.

**Código corto** (`AlmacenEscenarios.codigo` y `desde_codigo`): `MAM1:` + base64 del JSON compacto comprimido con DEFLATE (formato zlib, el de `zlib.compress` en Python) + `.` final. Se lee aunque venga con texto antes y después o partido en líneas (un comentario de itch.io corta las líneas largas); lo que sigue al punto no cuenta. No descomprime más del doble de `max_bytes`. Una muestra pesa de 0,6 a 2,1 KB como código (de 1,3 a 8,4 KB como texto) y un gobierno de época unos 14 KB (63 KB como texto).

**Hoja «Compartir»** (`CompartirEscenario.hoja`, en cada tarjeta de «Del juego», «Épocas», «Míos» e «Importados»): copiar código corto, compartir con otra app (Android: `Intent.ACTION_SEND` por `AndroidRuntime`; web: `navigator.share`), copiar texto completo, guardar `.json` (diálogo del sistema) y copiar ficha; borrar en los propios. Pendiente: recibir un archivo desde otra app de Android (necesita un filtro de intent en el manifiesto).

**Editor**: ocho pestañas en una fila que se desliza (General, Época, Partidos, Congreso, Gabinete, Eventos, Cartas, Revisar) y abajo, siempre a la vista, «Volver» y «Revisar (N)» con los errores que quedan.
- General: vista previa de la ficha (`FichaEscenario.vista_previa`), descripción de varias líneas con contador (sin saltos de línea, que el formato no admite).
- Época (`EditorEpoca`): fecha de inicio del mandato (`calendario`), Congreso de hoy, cámaras de otro tamaño (`congreso`) o sin Congreso (`sin_congreso`), inflación inicial y media con el informe trimestral y el contexto (`economia`), jugador, rival e `historia_siguiente`.
- Eventos (`EditorEventos`, `EditorEfectos`): semana del mandato, título, texto, tema, 2 a 4 opciones con efectos topados en `max_delta_evento`, o aviso de memoria sin opciones; qué pasó en la realidad y fuente.
- Cartas (`EditorCartas`): el subconjunto `cartas` con las cotas de `EscenarioCartasPropias.cotas` (cada efecto llega hasta lo que hace la carta más fuerte del juego con el mismo costo).
- Gabinete (`EditorGabinete`): lista plegable por cartera con buscador; ministro sugerido (`gabinete_sugerido`), alias y partido.
- Partidos: «Repartir en proporción hasta llenar las cámaras» (lo que deja la bancada propia).

**Lista**: buscador (título, autor o descripción, sin tildes) en «Del juego», «Míos» e «Importados»; en «Épocas», buscador por gobernante o año y filtro por siglo (antes de 1810) o década. La tarjeta dice dificultad, semanas, partidos y modos; la de cada gobierno, cuánto duró de verdad, su dificultad medida y sus modos (jugar como el gobernante, enfrentar al presidente real, figuras).

Pruebas: `tests/test_editor_r2.gd` (cada pestaña nueva, código corto de ida y vuelta con texto alrededor, roto y hecho en Python, hoja Compartir, búsqueda, filtro por década, ficha y bloques); `tests/test_editor_escenarios.gd` recorre también las pestañas nuevas en inglés con la letra máxima.
