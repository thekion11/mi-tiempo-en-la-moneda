# Índices sociales y apartado «Indicadores»

Pedido del dueño (23-dic-2026): «el legado debe verse épico… y a detalle los índices, como si fuera un informe… la visión y herencia cultural,
social, económica, nos faltan índices sociales en el juego, un apartado solo de los indicadores generales».

Código: `sim/motor_indices.gd` (motor, `motor.mod.indices`), `sim/indices_vista.gd` (lectura para la interfaz y el informe),
`game/componentes/panel_indicadores.gd` (apartado), `game/pantallas/hojas_gestion.gd` (botón «Indicadores» en Gestión).
Datos: `data/leyes.json › indices_sociales`, `data/indicadores_reales.json`, `data/fuentes.json`. Prueba: `tests/test_indices_sociales.gd`.
Medición con bots: `godot --headless --path . -s tools/medir_indices.gd -- 4`.

## Los diez índices

Cada uno parte de la última cifra oficial, leída en la fuente el 24-dic-2026. Si una cifra no se pudo comprobar, el índice no entró.

| id | Qué mide | Cifra de partida | Fuente y fecha | Mejor | Área |
|---|---|---|---|---|---|
| `pobreza_multi` | Personas en hogares con carencias en educación, salud, trabajo, vivienda o redes (5 dimensiones, 20 indicadores) | 17,7 % (2024; 20,0 % en 2022) | Ministerio de Desarrollo Social y Familia, Casen 2024, publicada el 8-ene-2026 | bajo | social |
| `gini` | Desigualdad del ingreso autónomo de los hogares (0 a 1) | 0,488 (2024; 0,491 en 2022) | MDSF, Casen 2024, resultados de ingresos | bajo | economico |
| `informalidad` | Ocupados sin contrato, sin cotizar o en un negocio sin registro | 26,4 % (jul-sep 2026) | INE, boletín de informalidad del 10-nov-2026 | bajo | economico |
| `deficit_habitacional` | Viviendas nuevas que faltan (miles) | 491,804 mil (Censo 2024) | MINVU, 3-oct-2025 | bajo | social |
| `victimizacion` | Hogares que sufrieron algún delito en 12 meses | 37,7 % (2025) | INE y Subsecretaría de Prevención del Delito, ENUSC 2025, 10-jul-2026 | bajo | social |
| `inseguridad` | Personas que creen que la delincuencia subió en el país | 82,9 % (2025; 4,8 puntos menos que 2024) | ENUSC 2025 | bajo | social |
| `confianza_gobierno` | Personas con mucha o bastante confianza en el Gobierno | 17 % (oct-nov 2026; 28 % en abr-may) | CEP, Encuesta N° 97, 1-dic-2026 (cifra leída en la nota de Emol del mismo día: la página del CEP la muestra como imagen) | alto | social |
| `participacion_cultural` | Personas de 15 años o más (zonas urbanas) que fueron al menos una vez al año a una actividad cultural | 75,4 % (2024) | INE y MINCAP, Encuesta Nacional de Participación Cultural y Comportamiento Lector 2024, 18-ago-2025 | alto | cultural |
| `actividad_fisica` | Personas de 18 años o más físicamente activas (docs/VITRINA.md) | 44,9 % (2024) | Mindep y Minsal, Encuesta Nacional de Actividad Física y Deporte 2024, 12-may-2025 | alto | social |
| `gasto_id` | Gasto en investigación y desarrollo como parte del PIB (docs/VITRINA.md) | 0,38 % (2024, preliminar) | INE, Gasto y personal en I+D, consultado el 24-dic-2026 | alto | cultural |

Las cifras de la economía que ya existían (pobreza por ingresos, desempleo, listas de espera, Simce, homicidios y las demás) siguen con su
fuente en `data/indicadores_reales.json` (PR #280) y se muestran en el mismo apartado.

## Contrato con el informe del legado (`sim/bitacora_legado.gd`, PR #278)

1. **Valores en vivo:** `estado.extra["indices_sociales"] = {id: valor}` con los ids de arriba (los ocho del principio más `actividad_fisica` y `gasto_id`, 24-dic-2026). Solo existe si la partida los calcula
   (no en un gobierno de época): si falta, el informe no los muestra.
2. **Catálogo:** `data/indicadores_reales.json › indicadores › <id>` trae `nombre`, `unidad`, `mejor` («alto» o «bajo»), `area` («social»,
   «cultural» o «economico»), `mide`, `dato` y `fuente` (`fuentes.json#…`, con `fecha_corte`). `tools/validar_indicadores_reales.py`
   comprueba que coincidan con `leyes.json` y que el inicial sea la cifra que cita el texto.
3. **Qué decisiones los movieron:** las cartas mueven los índices por su **categoría** (no por un efecto en cada carta). Para cada carta jugada,
   `motor.mod.indices.efectos_carta(categoria, es_ley, area = "")` devuelve `[{"ind": id, "delta": x}]` con el mismo formato de los efectos del catálogo
   (el impulso total; llega con rezago y se desgasta). Con el `area` de una carta de deporte, ciencia o cultura incluye lo de su área
   (`vitrina › indices_por_area`, docs/VITRINA.md); sin `area`, lo de siempre. Los eventos que los mueven están en `indices_sociales › familias_evento` y `› eventos`.

## Cómo los mueve el juego

Cada semana de gobierno (`MotorIndices.amanecer`, desde `ModulosExtra.amanecer_gobierno`, después de la economía):

`meta = inicial + Σ sigue[x] × (x − valor de partida de x) + impulso`, y el índice avanza `ajuste` de la distancia a la meta.

- **sigue:** indicadores de la economía (contra su `inicial`) o de arriba (contra `nucleo › ref`). Por ejemplo, la informalidad sube 0,4
  por cada punto de desempleo y baja 0,2 por punto de crecimiento; la confianza en el Gobierno sigue a la aprobación (0,35 por punto).
- **impulso:** cada carta jugada en el gobierno deja lo de su categoría (`indices_sociales › cartas`; una ley pesa `factor_ley` = 1,5).
  Llega `rezago` semanas después (4 en la confianza, 26 en el déficit habitacional) y se desgasta `desgaste` por semana.
- **eventos:** un desastre natural (familia `naturaleza`) sube el déficit y la pobreza; los choques del empleo y la inversión mueven la
  informalidad.
- Sin azar: la misma partida y el replay dan lo mismo. Límites `min` y `max` por índice. Cifras de movimiento ILUSTRATIVAS.
- Costo: unas decenas de operaciones por semana (≈ 19 µs medidos fuera del CI, en una máquina más lenta); no recorre listas grandes.

## Épocas

En un gobierno de época (calendario anterior a `anio_base` = 2026) los índices sociales no se calculan, no hay valores en vivo y el apartado
no los muestra: esas encuestas no existían o no se medían igual (Casen desde 1987, ENUSC desde 2003, participación cultural desde 2004) y
no se inventan cifras históricas. De la economía se muestran solo los indicadores que el escenario siembra con una cifra de su época (hoy, la
inflación); los cuatro de arriba siempre.

## El apartado «Indicadores»

Gestión › «Indicadores» (primer botón de la fila de hojas, en el gobierno y en la oposición). Arriba, «Tu gobierno en cifras»: cuántos
indicadores mejoraron, empeoraron o siguen igual desde el inicio del mandato y los tres que más mejoraron y empeoraron. Debajo, seis secciones
(generales, económicos, sociales, educación y cultura, seguridad, instituciones) con atajos de 44 px; cada fila trae su minigráfico desde el
inicio del mandato con la línea de partida punteada, el valor de hoy y el cambio en tu gobierno (verde si mejoró, rojo si empeoró, según si el
indicador es mejor alto o bajo). Al tocar una fila se abre su ficha: gráfico grande, al empezar, hoy y el cambio, y la cifra real de Chile con
su fuente y el botón para abrirla. En horizontal las secciones van en dos columnas.

## Cómo leer el cambio en un mandato

`motor.mod.indices.resumen_mandato(n = -1)`: con `n = -1`, el gobierno en curso (fin = hoy); con `n ≥ 0`, el gobierno cerrado `n` de los
guardados (0 = el más antiguo, hasta `max_mandatos`). Devuelve `{inicio: {id: x}, fin: {id: x}, semanas, cerrado, filas}` y cada fila
`{id, seccion, nombre, unidad, decimales, bueno_si_sube, inicio, fin, cambio, mejora}`: `cambio` es la diferencia redondeada a los decimales
del indicador y `mejora` es 1 si el cambio es bueno, −1 si es malo y 0 si no se movió al redondear. Una baja de la pobreza multidimensional de
17,7 a 14,2 es `cambio = −3,5` y `mejora = 1`. Mirar el resumen no escribe nada en la partida.

## Medición con bots (4 semillas, primer gobierno, cambio medio en 208 semanas)

| estrategia | pobreza multi | Gini | informalidad | déficit (miles) | victimización | inseguridad | confianza | part. cultural |
|---|---|---|---|---|---|---|---|---|
| humano | −3,25 | −0,015 | −1,55 | −48,9 | −2,80 | −4,48 | +6,8 | +2,53 |
| codicioso | −3,75 | −0,016 | −1,83 | −54,9 | −3,05 | −4,88 | +7,8 | +2,90 |
| experto | −5,10 | −0,022 | −2,40 | −72,7 | −4,75 | −6,43 | +4,3 | +3,85 |
| enfoque seguridad | −3,80 | −0,016 | −1,70 | −55,3 | −4,20 | −6,28 | +5,5 | +2,85 |
| enfoque social | −3,98 | −0,017 | −1,75 | −59,9 | −3,40 | −5,18 | +6,3 | +2,90 |
| enfoque vivienda | −3,75 | −0,016 | −1,68 | −63,6 | −3,08 | −4,50 | +5,5 | +2,75 |
| enfoque hacienda | −3,78 | −0,017 | −1,73 | −60,1 | −3,08 | −4,55 | +5,3 | +2,80 |
| enfoque educación | −3,65 | −0,016 | −1,63 | −54,2 | −3,05 | −4,43 | +4,5 | +2,83 |

El bot pasivo cae a las 14 semanas con la confianza −4,5 y la inseguridad +0,7. Cada enfoque deja su huella en su índice (seguridad en la
victimización y la inseguridad, vivienda en el déficit) y la confianza sigue a la aprobación: el experto, que gana más cifras pero termina
con menos aprobación, sube menos la confianza que el humano.
