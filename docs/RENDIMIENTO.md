# Rendimiento de la simulación: costo de una semana (turno)

Pedido del dueño (14-dic-2026): «aligera, optimiza mediante codigo hasta que baje de los 1 ms». Es también el punto 9 de
`fondo-audiovisual/06-cambios-al-juego-para-postular.md` («cerrar la meta de menos de 1 ms por semana y medir en un teléfono real»).
Regla de esta ronda: **el resultado no cambia**. Las pruebas de oro, `test_determinismo` y las huellas de las 12 partidas reproducidas
quedan idénticas; el tope `TOPE_TURNO_MS` de `tests/test_rendimiento.gd` no se tocó.

## Resultado (15-dic-2026, ronda 9, rama `r9-pF`)

**No se llegó a 1 ms.** La semana bajó alrededor de un 3 a 4 %. Las cifras en milisegundos dependen mucho de la carga del equipo
(4 núcleos compartidos con otros 5 agentes): la misma medición varía ±20 % entre una corrida y otra. Por eso la referencia estable
es el conteo de instrucciones (callgrind), que no depende de la carga.

| Medición | Antes (ee40f95) | Después (r9-pF) | Cambio |
|---|---|---|---|
| Instrucciones, 3 partidas reproducidas (546 semanas), callgrind | 5,360 G | 5,192 G | −3,1 % |
| Instrucciones por semana | 9,82 M | 9,51 M | −3,1 % |
| Reproducir 12 partidas (2.490 semanas), editor, mejor de 3, alternando antes/después | 4.199 / 4.286 ms | 4.109 / 4.001 ms | −2 % a −7 % |
| Lo mismo por semana (incluye crear la partida y validar el guardado) | 1,62–1,65 ms | 1,54–1,58 ms | |
| Lo mismo con la plantilla de exportación *release* de Linux (lo que corre en un equipo del jugador) | 1,38 ms | 1,33 ms | −3 % |
| `test_rendimiento`, turno medio (tope de la prueba 1,4 ms) | 2,05 ms | 1,93 ms | equipo cargado: no comparable entre corridas |
| Reproducir un guardado: copiar y liberar `data/leyes.json` | ~5 ms por guardado | ~0,2 ms (solo `tipos_ley`) | |

La plantilla *release* corre la simulación apenas un ~10 % más rápido que el editor: compilar sin depuración no cambia la conclusión.
En un teléfono de gama media (ARM) cabe esperar entre 2 y 3 veces lo de este equipo, unos 3 a 4 ms por semana. Para el jugador sigue
siendo instantáneo (la semana se simula una vez al tocar «Terminar semana»), pero la meta de 1 ms no se cumple. Medir en un teléfono
real queda **pendiente** (requiere el aparato).

## Qué se cambió (resultado idéntico)

- **Encuestadoras y prensa** (`sim/encuestadoras.gd`, `sim/motor_prensa.gd`): la aprobación por tema y la foto de la economía leen los
  indicadores de una vez (`economia.valores()`) en vez de una llamada por indicador; la medición de cada encuestadora va en línea; la
  postura de cada medio lee la relación de su periodista directamente del estado vivo.
- **Líder de cada vecino** (`MotorExterior.lider_clave`): el día y el resultado de su elección solo dependen de los datos y de la semilla;
  se arman una vez y cada consulta compara con el día de hoy (antes se recorría la lista de elecciones tres veces por semana).
- **Índice por tipo del registro de acciones** (`sim/indice_registro.gd`, nuevo): los lectores que buscan uno o dos tipos (cadena
  nacional, debate, crisis de gabinete, jefes de instituciones, voces regionales) visitan solo esas acciones, en el mismo orden.
- **Leyes compartidas al reproducir** (`Partida.leyes_motor`): reproducir un guardado ya no copia todo `data/leyes.json` (389 KB); el motor
  comparte las secciones, que la simulación solo lee, y copia `tipos_ley`, la única que `MotorLegal.configurar` completa. Comprobado:
  tras reproducir 12 partidas completas los datos quedan idénticos, y `test_rendimiento` lo vigila (la huella de los datos no cambia).
  Las partidas nuevas y las pruebas siguen con su copia completa.
- **Menos diccionarios y llamadas**: `MotorLegal.corregir` sin corrector devuelve una constante; `EmpresasPropiedad.existe` usa conjuntos de
  ids y nombres; el motivo de la luna de miel solo se calcula cuando se anotan motivos (al reproducir no).

## Lo que queda: costo por semana de cada parte

Perfil con todas las funciones de `sim/` instrumentadas (12 partidas, 2.490 semanas; se descuenta el costo de la instrumentación). Cifras
aproximadas en microsegundos por semana en este equipo; el total era ~1.690 µs en esa corrida.

| Parte | µs por semana | Nota |
|---|---|---|
| Jugar las cartas (≈4,2 por semana, ~70 µs cada una) | ~300 | efectos, ministro, economía, rellenar la mano |
| Eventos de la semana (`MotorEventos.procesar_semana`) | ~240 | incluye el cupo compartido: agendas del elenco y voces |
| Prensa y encuestas (14-dic) | ~165 | lectura del registro, edición, influencia, encuestas |
| Personajes con profundidad (14-dic) | ~150 | lectura del registro, pase de deriva, arcos |
| Rellenar y revisar la mano | ~75 | |
| Voces regionales y delegados (14 y 15-dic) | ~55 | pase cada pocas semanas |
| Proyectos de ley que se votan | ~50 | |
| Cadena nacional y debates (14-dic) | ~45 | |
| Redes y tendencia del día (15-dic) | ~45 + 27 | |
| Empresas del Estado | ~35 | |
| Obras, jefes de instituciones, crisis de gabinete, economía | ~30 cada uno | |
| Exterior, logros, movimientos y coalición | ~25 cada uno | |
| Otros ~40 módulos | < 20 cada uno | |

El perfil es plano: ninguna parte pasa del 20 % y las funciones más caras rondan el 2 %. Las rondas anteriores ya optimizaron lo
evidente (arreglos empaquetados, cachés con clave segura, una sola resolución de la referencia al motor por función). Lo que cuesta es la
cantidad de reglas: cada sistema nuevo de las rondas 5 a 8 sumó entre 20 y 170 µs por semana, y en GDScript cada operación
(leer un diccionario, llamar una función) cuesta entre 0,1 y 0,25 µs en este equipo.

## Cómo se podría llegar a 1 ms (no se hizo: cambia el resultado o es una reescritura)

1. **Bajar la frecuencia** de los sistemas más caros que no necesitan correr cada semana (prensa, encuestas y lectura de personajes cada
   dos semanas, por ejemplo): ahorraría unos 150 a 250 µs por semana, pero cambia el resultado. Necesita la autorización del dueño y
   regenerar las pruebas de oro.
2. **Pasar a C++ (GDExtension)** los sistemas más pesados: CLAUDE.md lo permite solo para bucles con cuello de botella comprobado, y aquí
   el costo está repartido en decenas de módulos; sería reescribir buena parte de `sim/`.
3. **Seguir afinando** módulo por módulo: cada cambio da entre 0,1 y 1 %; con lo que queda sería posible otro 10 a 15 %, no la mitad.

## Cómo medir

- `godot --headless --path . -s tests/test_rendimiento.gd`: turno medio y peor de 12 partidas (tiempo real; depende de la carga).
- Instrucciones: `valgrind --tool=callgrind --instr-atstart=no` con un script que active el conteo (`callgrind_control -i on`) solo
  mientras reproduce 3 partidas del bot «codicioso» (semillas 100 a 102) y compare sus huellas con las guardadas.
- Perfil por función: copiar el proyecto a `/tmp`, envolver cada función de `sim/` con una medición de `Time.get_ticks_usec()` y
  descontar el costo medio de la envoltura.
