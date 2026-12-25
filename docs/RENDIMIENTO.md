# Rendimiento de la simulación: costo de una semana (turno)

Pedido del dueño (14-dic-2026): «aligera, optimiza mediante codigo hasta que baje de los 1 ms». Es también el punto 9 de
`fondo-audiovisual/06-cambios-al-juego-para-postular.md` («cerrar la meta de menos de 1 ms por semana y medir en un teléfono real»).
Regla de esta ronda: **el resultado no cambia**. Las pruebas de oro, `test_determinismo` y las huellas de las 12 partidas reproducidas
quedan idénticas; el tope `TOPE_TURNO_MS` de `tests/test_rendimiento.gd` no se tocó.

## Ronda 10, «recorte» (15-dic-2026, rama `r10-recorte`): meta de 1,7 ms

Dueño, 15-dic-2026: «baja a 1.7 ms y con eso estamos». `TOPE_TURNO_MS` = 1,7; los demás topes de `tests/test_rendimiento.gd` no cambiaron
(peor < 2,0 ms, reproducir sin instantánea < 400 ms, cargar un guardado). Sobre `r10-cpp` (todos los núcleos en C++). El resultado no
cambia: oro (30 días, 4 semanas, completa), `test_determinismo` y `test_nativo` pasan con y sin `SIM_SIN_NATIVO=1`, y las huellas de las
12 partidas reproducidas del banco son las mismas.

| Medición (mismo equipo y misma sesión; 4 núcleos) | Antes (`r10-cpp`) | Después (`r10-recorte`) |
|---|---|---|
| `test_rendimiento` con la extensión: turno medio / peor / reproducir peor | 1,70 / 1,87 / 404 ms | **1,43 / 1,51 / 326**, **1,56 / 1,70 / 366**, **1,49 / 1,68 / 364** (3 corridas seguidas, OK) |
| `test_rendimiento` sin la extensión (`SIM_SIN_NATIVO=1`) | 2,05 / 2,17 / 468 ms | 1,90 / 2,01 / 435 y 1,91 / 2,07 / 448 (no llega a los topes: son para la extensión) |
| Instrucciones, 3 partidas reproducidas tras una de calentamiento (524 semanas), con la extensión | 3,898 G (7,44 M por semana) | **3,445 G** (6,57 M; −11,6 %) |
| Ídem, ruta GDScript | 5,174 G | 4,895 G (−5,4 %) |

El equipo varía mucho entre corridas (en esta sesión el mismo código «antes» dio reproducir peor entre 404 y 563 ms y turno medio entre
1,62 y 2,07): las cifras valen en la misma sesión y alternadas. Medido así, el turno medio bajó ~12 % con la extensión y ~7 % sin ella.

**Qué se cambió (mismo resultado):**

- Costos fijos de cada partida compartidos entre motores con los mismos datos (las reproducciones usan las secciones de leyes sin copiar,
  así que la identidad de esas secciones es la clave; cada caché guarda las dos últimas configuraciones: la de las reproducciones y la del
  último motor con leyes propias): índice del catálogo de eventos (`IndiceEventos`), eventos de las agendas del elenco (`AgendasEventos`),
  posiciones y adyacencia del grafo de trazado, fichas del elenco ampliado y de figuras del entorno, núcleos configurados de mazo y
  personajes (`MazoNativo`, `PersonajesNativo`: configurarlos costaba ~2 ms por partida cada uno; al pasar de un motor a otro rehacen sus
  cachés) y el gabinete inicial (`MotorGabinete.por_defecto`, ~2 ms). Crear un motor bajó de ~6,5 a ~3,3 ms.
- Mazo en C++ (`NucleoMazo` 3): reponer el mazo con el sorteo de cartas reales y el barajado con el RNG de la partida (antes volvía a
  GDScript, ~0,9 M instrucciones cada vez), incorporar cartas desbloqueadas, la carta que trae un hecho (`MazoAuxiliar.por_hecho`), el costo
  fiscal de cada carta y el reconocimiento de cartas del catálogo por la identidad de su diccionario (sin leer su id).
- Ids por condición de disponibilidad armados una vez en los índices compartidos (`IndicesCartas.ids_con`).
- `DelegadosPresidenciales.pase` con la configuración leída una vez y calidad, gobernador y aliado en línea; `AgendasElenco.empujar` con un
  índice por personaje (las dos propuestas de diseño de la sección «personajes y voces» de abajo).
- `ValidarGuardado`: las claves y tipos de cada entrada se compilan una vez; `RelacionesActores._vector` recorre solo las decisiones
  tomadas; `RellenoGabinete.vueltas` con índices enteros; `MotorEventos.semana_abs` sin llamadas intermedias.
- `Huella.fnv32` por C++ cuando hay extensión (`NucleoPrensa.fnv32_mas`; `Huella.fnv32_gd` es la referencia y `test_nativo` las compara).
- Registros de acciones con diccionarios recién armados sin copia profunda (`registrar_accion(..., true)`).

**Lo que queda** (perfil por función, ruta nativa): la semana es GDScript en ~85 %, repartido en ~70 módulos sin uno dominante. Los más
caros: jugar una carta (~20 %: efectos, economía, delegación, titular, registro), el paso de eventos (~15 %: cupo, debates, cadena
nacional, pendientes, cumbres), el cierre (~10 %: proyectos y votaciones, obras) y el amanecer de los módulos (profundidad y prensa ya en
C++). Crear y liberar diccionarios pesa más que las instrucciones: liberar un motor de mandato completo cuesta ~9 ms, ~5,5 de ellos el
registro de acciones (~2.800 acciones de dos diccionarios cada una, cuyo formato entra en la huella). Bajar a ~1,5 / 1,8 / 350 con margen
en cualquier equipo pide portar a C++ el resto de jugar una carta y del paso de eventos con el estado caliente en estructuras nativas
(ver `docs/NATIVO.md › Por qué portar un módulo no basta`).

## Ronda 10 (15-dic-2026, rama `r10-cpp`): extensión nativa en C++ (prensa y encuestas; tendencia de redes)

Decisión del dueño (15-dic-2026): «Reescribir en C++». Base, reglas y patrón en `docs/NATIVO.md`. El resultado sigue idéntico: las
mismas partidas con y sin la extensión dan prensa, encuestas, tendencia e indicadores iguales **byte a byte** cada semana (`tests/test_nativo.gd`),
y las pruebas de oro y `test_determinismo` pasan con y sin ella. Las cifras «sin» son la ruta GDScript (la de web y la de cualquier
plataforma sin binario), medidas en este mismo equipo con `SIM_SIN_NATIVO=1`.

| Medición (este equipo) | Sin extensión (GDScript) | Con extensión (C++) | Cambio |
|---|---|---|---|
| Instrucciones, 3 partidas reproducidas (524 semanas), callgrind | 5,203 G | 4,703 G | **−9,6 %** |
| Instrucciones por semana | 9,93 M | 8,98 M | −0,95 M |
| `test_rendimiento`, turno medio (editor, solo, 2 corridas alternadas) | 2,13 y 2,17 ms | 1,92 y 1,99 ms | −8 a −11 % |
| Prensa y encuestas por semana (`prensa.amanecer()`, editor) | ~245 µs | ~120 µs | −51 % |
| Lo mismo con la plantilla *release* de Linux (biblioteca `template_release`) | ~206 µs | ~96 µs | −53 % |
| Tendencia del día de las redes por semana (`tendencia.semana()`, editor; segundo núcleo) | ~43–48 µs | ~30–31 µs | −30 % |
| Mazo y mano + aprobación regional (`NucleoMazo`, `NucleoRegiones`; rama `r10-cartas`), instrucciones por semana, callgrind | 9,01 M (con prensa y tendencia en C++) | 8,62 M | **−4,3 %** (−0,39 M) |
| Eventos de la semana por semana (`eventos.procesar_semana()`, editor, instrumentado; tercer núcleo `NucleoEventos`, rama `r10-eventos`) | ~336–357 µs | ~292–312 µs | −12 % |
| Economía y tensiones con los vecinos en C++ (`NucleoEconomia`, `NucleoExterior`; rama `r10-leyes`): instrucciones por semana, callgrind, mismas 3 partidas | 9,94 M | 8,98 M (`r10-cpp`) → 8,75 M | −0,23 M (−2,5 %) |
| Economía por semana (`economia.amanecer()`, editor, perfil instrumentado) | ~45 µs | ~23,5 µs | −48 % |
| Tensiones con los vecinos por semana (`exterior.amanecer()`, ídem) | ~46,5 µs | ~29,7 µs | −36 % |
| `test_rendimiento`, turno medio, `r10-cpp` y `r10-leyes`, ambos con la extensión (3 corridas alternadas) | 2,10–2,15 ms (`r10-cpp`) | 1,91–2,10 ms | ~−5 % (ruido ±5 %) |

Desglose de la ruta nativa de la prensa (editor, µs por semana): preparación en GDScript (relación con cada periodista, partido) 13,
`NucleoPrensa.amanecer` en C++ 61, resta de aprobación de la prensa hostil (`fx.sumar_ind`, GDScript) 7, encuestas en C++ 27. En C++, leer un
diccionario con clave de texto sigue costando ~450–700 instrucciones (hay que hashear la clave), por eso el código de diccionarios rinde
~2 veces GDScript y no 10: la ganancia vino de compilar la configuración una vez, no armar diccionarios intermedios (solo los 5 hechos que
quedan en la edición) y comparar tipos como enteros.

**La meta de 1 ms sigue lejos:** con la prensa y la tendencia en C++ la semana queda en ~1,92–1,99 ms en este equipo (en el CI de GitHub, que medía 1,52 ms
con GDScript, la misma proporción daría ≈1,37, apenas bajo el tope de 1,4; el trabajo «pruebas» del CI sigue midiendo la ruta GDScript y el trabajo
«nativo» informa la cifra con la extensión). Portar un módulo de ~60 ahorra lo que pesa ese módulo; para bajar de 1 ms hay que portar la mayor parte de `sim/` y mantener
el estado caliente en estructuras nativas (ver `docs/NATIVO.md › Por qué portar un módulo no basta`). Siguientes candidatos, en orden, en
`docs/NATIVO.md › Próximos candidatos`. En la plantilla *release* la reproducción completa de 12 partidas varió ±5 % entre corridas (1,73 a
1,88 ms por semana con y sin la extensión), más que lo que ahorra la prensa (~0,11 ms): para comparar, usar callgrind o la medición por parte. **Desde `r10-leyes`, `test_rendimiento` corre en el trabajo «nativo» (con la extensión, bloqueante) y ya no en «pruebas».**

**Cartas (rama `r10-cartas`).** Antes de portar se midió con callgrind envolviendo cada función de GDScript en un llamado nativo
(instrucciones exactas por función, sin el ruido del reloj): jugar una carta cuesta ~415 mil instrucciones (~4,5 cartas y ~1,86 M por
semana) y votar los proyectos ~0,32 M por semana, repartidas en ~25 funciones. Se portaron las dos piezas concentradas: el mazo
(robar, revisar la mano, descartar: ~0,4 M por semana en GDScript contando lo que sigue en GDScript, como reponer el mazo con el
RNG; ~0,18 M menos en C++) y el recorrido de la aprobación por región (~31 mil instrucciones por llamada en GDScript, ~11 llamadas por
semana entre cartas, eventos y decisiones; en C++ queda el costo de cruzar: ~0,21 M menos). Total: 3 partidas reproducidas (524 semanas) 4,723 G → 4,518 G
instrucciones (todo en GDScript: 5,222 G). A ~4,6 mil instrucciones por µs (este equipo, editor) son ~85 µs menos por semana; el reloj no lo
distingue aquí (el equipo compartido varió ±10 % entre corridas: `test_rendimiento` dio 2,02 y 2,03 ms con carga 3 en 4 núcleos).

Para medir con y sin la extensión: `SIM_SIN_NATIVO=1 godot --headless --path . -s tests/test_rendimiento.gd` (sin) y la misma orden sin
la variable (con; requiere `bash tools/nativo/compilar.sh linux template_debug`).

### Eventos de la semana en C++ (rama `r10-eventos`, 15-dic-2026, `NucleoEventos`)

Medido antes de portar (copia del árbol con `Time.get_ticks_usec()` alrededor de cada parte de `MotorEventos.procesar_semana`, 12 partidas
reproducidas, 2.405 semanas, µs por semana con la instrumentación incluida; el total del paso era ~330–350):

| Parte del paso de eventos | µs/semana | Dónde está el costo |
|---|---|---|
| Cupo compartido (`RitmoEventos.cupo`) | ~100 | avance de las 86 agendas del elenco ~44 (de eso, el mapa de relaciones ~9: `estado.decisiones.hash()`), apertura del cupo ~38 (casi todo `aplicar_evento`), cuentas del cupo ~11 |
| `aplicar_evento` (0,8 por semana) | ~55 | `mazo.incorporar` ~17 y `mazo.por_hecho` ~14 (módulo de cartas), votación ~5, historial del director ~5 |
| Debates (`debate.eventos_semana`) y cadena nacional (`cadena.eventos_semana`) | ~31 + ~31 | lectores del registro (otros módulos) |
| Consecuencias pendientes | ~24 | `fx.aplicar_efecto` al vencer (0,6 por semana); el recorrido para ver si vence algo, ~3 |
| Cumbres, elecciones vecinas, Ley de Presupuestos, informe económico | ~17 + 11 + 9 + 7 | otros módulos |
| Índice del catálogo (`_indice`, ~2 ms una vez por motor) y tablas de las agendas (~0,6 ms) | ~10 + ~4 | se arman al crear la partida; en la reproducción se reparten entre sus semanas |
| Recorrido de los ~114 eventos programados para ver cuáles caen en la semana | ~7 | |

Portado a C++ (`nativo/src/nucleo_eventos.*`), con el resultado idéntico: el avance semanal de las agendas, la elección de la agenda más
madura cuando se abre el cupo, las cuentas del cupo (fichas, silencio, probabilidad y orden de las fuentes), el recorrido de los
programados y el de lo pendiente. El sorteo con el RNG de la partida, `aplicar_evento` y las llamadas a otros módulos siguen en GDScript.

| Medición (este equipo) | Antes (`r10-cpp`) | Después (`r10-eventos`) | Cambio |
|---|---|---|---|
| Instrucciones, 3 partidas (524 semanas), con la extensión | 4,704 G | 4,585–4,592 G | **−2,4 a −2,5 %** |
| Instrucciones por semana, con la extensión | 8,98 M | 8,75–8,76 M | −0,22 M |
| Lo mismo por la ruta GDScript (`SIM_SIN_NATIVO=1`; no debe cambiar) | 5,205–5,211 G | 5,213–5,220 G | +0,1 % (ruido de ±0,1 % entre corridas) |
| Paso de eventos por semana (instrumentado, 3 corridas alternadas) | ~344 µs (GDScript) | ~302 µs (C++) | −12 % |
| Avance de las agendas por semana (dentro del anterior) | ~46 µs | ~37 µs | (≈ 4 µs son el `hash()` de las decisiones, que sigue) |
| Reproducir 12 partidas, mejor de 3, alternando (equipo cargado por otros 3 agentes) | 2,47 y 2,40 ms/sem | 2,37 y 2,15 ms/sem | −4 a −10 % (no concluyente) |

**Por qué no rinde más:** en godot-cpp leer un `Dictionary` con clave de texto cuesta casi lo mismo que en GDScript (la primera versión del
avance de las agendas, con las mismas lecturas que GDScript, tardaba ~20 µs en C++ contra ~17 en GDScript). Solo rindió **dejar de leer**:
el avance de cada agenda se guarda en C++ (un espejo que se vuelve a leer cuando cambia el diccionario o cuando `disparar`/`empujar`
escriben), los indicadores que comparten los tipos de agenda se leen una vez por semana y la relación con cada personaje se vuelve a leer
solo cuando sube `RelacionesActores.version`. El resto del costo del paso está en lo que hacen los demás módulos (`aplicar_evento`, debates,
cadena, cumbres, consecuencias) y en leer el estado, que vive en diccionarios de GDScript. Ver la propuesta de diseño en `docs/NATIVO.md ›
Próximos candidatos` (líneas de los eventos).

`test_rendimiento` en este equipo, mientras otros agentes compilaban: base 2,04 y 2,25 ms; con los eventos en C++ 2,36 y 2,14 ms. Con
esa carga la variación entre corridas (±10 %) es mayor que lo que ahorra el puerto (~2,5 % de instrucciones): para comparar vale callgrind.
### Reparto de la semana fuera de cartas, eventos, prensa, redes y personajes (agente «leyes», rama `r10-leyes`)

Perfil instrumentado (12 partidas reproducidas, 2.405 semanas, editor, con prensa y tendencia nativas; cada cifra incluye lo que llama y
el costo de la medición, ±15 % por la carga del equipo). Las partes de los otros tres agentes (cartas jugadas ~360, eventos ~310,
personajes ~190, voces ~85 µs) no se repiten aquí.

| Parte (µs por semana) | GDScript | Qué se hizo |
|---|---|---|
| Proyectos de ley que se votan (`cartas.resolver_proyectos`) | ~61 | No: la mayor parte es ejecutar los efectos de la carta aprobada (cartas); `MotorLegal.votar` ~19 y arma el diccionario que leen otros |
| Empresas del Estado (`empresas.amanecer`) | ~47–53 | No: repartido en cuatro clases (ver `docs/NATIVO.md › Próximos candidatos`) |
| Aprobación regional (`regiones.aplicar_delta`, ~11 llamadas) | ~45–51 | Se portó y se descartó: más lento (~65) por el costo de cada cruce (`docs/NATIVO.md`) |
| Economía (`economia.amanecer`) | ~45 | **C++** (`NucleoEconomia`): ~23,5 |
| Tensiones con los vecinos (`exterior.amanecer`) + cumbres | ~41–46 + 15 | **C++** el recorrido de tensiones (`NucleoExterior`): ~30 |
| Dinámica del amanecer (ancla, luna de miel, `regiones.revertir`, regeneraciones) | ~43 | No: son llamadas a `fx` (efectos), que siguen en GDScript |
| Jefes de instituciones (`autoridades.amanecer`) | ~42 | Lector del registro con agendas del elenco: con personajes |
| Obras (`obras.avanzar`) | ~41 | No: el costo está en las obras que terminan (efectos, metas, líneas de Metro); el avance de cada obra es barato |
| Logros (`logros.amanecer`) | ~35–40 | No: ya compilado en arreglos; lo que queda son llamadas a otros módulos |
| Debate televisado (`debate.eventos_semana`) | ~31–37 | No: ~9 es `intermedias.proxima()` (arma fechas ISO cada semana) y ~8 el índice del registro |
| Cadena nacional (`cadena.eventos_semana`) | ~31–33 | No: la mitad es el índice del registro (`IndiceRegistro.al_dia`, ~15, lo paga el primer lector de la semana) |

Propuestas de diseño (no hechas): (1) **índice del registro en C++** antes que sus lectores, coordinado con personajes y voces, que también lo
leen; (2) en el debate, guardar el turno de las intermedias mientras no cambia (hoy `proxima()` arma dos fechas ISO por semana; mismo
resultado, cambio de GDScript); (3) la aprobación regional y `MotorEfectos` juntos en C++, con la aprobación por región guardada en el
objeto nativo y volcada a `estado.aprobacion_regional` solo al leerla (como ya hace `Regiones` con su arreglo de trabajo).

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

## Ronda 10: personajes y voces regionales en C++ (15-dic-2026, rama `r10-personajes`)

Mismo encargo y mismas reglas que la sección de la ronda 10 de arriba: resultado idéntico (`tests/test_nativo.gd` compara además, byte a
byte cada semana, `estado.extra["personajes"]`, `personajes_arcos`, `voz_regional` y la aprobación por región; oro y `test_determinismo`
pasan con y sin la extensión). Dos núcleos nuevos con el patrón de `docs/NATIVO.md`: `NucleoPersonajes` y `NucleoVoz`.

| Medición (este equipo, 4 núcleos compartidos con otros agentes) | Todo GDScript | Prensa y tendencia en C++ (antes) | + personajes y voces en C++ |
|---|---|---|---|
| Instrucciones, 3 partidas reproducidas (524 semanas), callgrind | 5,215 G | 4,713 G | **4,399 G** (−6,7 % y −15,5 %) |
| Instrucciones por semana | 9,95 M | 8,99 M | 8,40 M |
| `test_rendimiento`, turno medio (2 corridas alternadas, equipo cargado) | 2,10 y 1,99 ms | — | 1,80 y 1,77 ms |
| `ProfundidadPersonajes.amanecer` por semana (12 partidas, editor, equipo cargado) | ~230 µs | ~230 µs | ~150–157 µs (−33 %) |
| `VozRegional.amanecer` por semana (ídem; incluye delegados) | ~100 µs | ~100 µs | ~74–79 µs (−23 %) |

Las cifras en µs se midieron con el equipo cargado (≈1,5 veces las de un equipo libre; en la tabla de la ronda 9 la profundidad figuraba con
~150 µs y las voces con ~55); la proporción es lo que vale. El tope de `test_rendimiento` (1,4 ms) sigue sin alcanzarse.

**Qué quedó en GDScript y por qué** (medido por parte, ruta nativa, µs por semana con el equipo cargado):

- Lectura del registro de personajes en C++: ~41 (antes ~88). El resto es leer y escribir los diccionarios del estado vivo (cada lectura con
  clave de texto cuesta ~300–600 instrucciones también en C++: se hashea la clave) y las llamadas de vuelta a GDScript para lo que toca
  otros módulos (salida de un ministro, sorteo del arco de escándalo, titular de un área la primera vez por gabinete, crear una ficha viva).
- Pase de deriva: ~17 en C++ (antes ~44) más ~5 de preparación en GDScript (señales, constantes de cada personaje, guardadas por elenco).
- Arcos: la búsqueda va en C++; abrir y resolver un arco (efectos, textos con `LineasPersonajes`, registro, salida del gabinete) siguen en
  GDScript: ~10 por semana en promedio, pero solo las semanas en que se abre uno.
- `elenco` y la creación de fichas vivas (~13): casi todo es la primera semana de cada gobierno, cuando se crean las ~50 fichas.
- Delegados presidenciales (~40 por semana, dentro de las voces): `DelegadosPresidenciales.calidad` pide `ProfundidadPersonajes.estado_de`
  de delegados que no tienen ficha viva, y eso arma una ficha nueva (`_nuevo`: ficha base y afinidad) en cada llamada; además
  `AgendasElenco.empujar` recorre todas las agendas. **Propuesta de diseño** (no hecha: cambia la ruta GDScript): guardar la calidad de
  cada delegado sin ficha viva por (id, ideología del partido) y un índice pid → agendas en `AgendasElenco`; ambas dan el mismo resultado.
- Crisis de gabinete (~40) y jefes de instituciones (~45) no se portaron: la mitad de su costo es ponerse al día con el índice del registro
  (`IndiceRegistro.al_dia`, que paga el primer lector de la semana) y el resto son llamadas a otros módulos (`fx`, agendas, consecuencias),
  sin un bucle que leer en C++.

## Interfaz (22-dic-2026, rama `wt/optimiza`): sitio para más animaciones

Solo presentación (`game/`); `sim/` y `data/` no cambian, así que el tiempo por semana es el mismo. Mínimos de 3 rondas alternadas
(antes y después), `tests/medir_interfaz.gd`, 4 núcleos compartidos: las diferencias de menos de ~10 % son ruido.

| Medición | Antes | Después |
|---|---|---|
| Armar «Congreso» y pintar 2 cuadros | 88,2 ms | 65,6 ms (−26 %) |
| Armar «Gabinete» | 37,9 ms | 27,5 ms (−27 %) |
| Gabinete › Coalición | 42,5 ms | 24,1 ms (−43 %) |
| Gabinete › Internos | 41,5 ms | 24,2 ms (−42 %) |
| Gabinete › Equipo | 26,2 ms | 15,8 ms (−40 %) |
| Gabinete › Remover / Nombramientos / Cambio | 36,4 / 25,5 / 29,1 ms | 27,3 / 19,2 / 23,6 ms |
| Comité | 10,5 ms | 8,5 ms (−19 %) |
| Nación, telón, refrescar el día, elegir carta o región, pantalla del día | — | sin diferencia clara |
| Mapa con las 16 regiones latiendo: CPU de render por cuadro (mediana de 5 rondas) | 3,4 ms | 2,5 ms |
| Ídem: GDScript por repintado de la capa viva | ~54 µs | ~16 µs |
| 800 retratos nuevos (tandas de 100) | ~125 ms por tanda | ~70 ms por tanda |

- **Etiquetas con ajuste de línea** (`Tema.etiqueta`): nacían de ancho 0 y Godot las partía letra por letra antes de recibir su ancho real.
  Nacen con un ancho provisional que el contenedor reemplaza. Quien mide su alto al entrar (burbujas de `DialogoPersonaje` y
  `AvisoPersonaje`, `RanuraTecnologia`, la franja de Nación) lo quita con `offset_right = 0.0`: sin eso la burbuja cambiaba 12 px.
- **Regiones que laten** (`TrazoTendencia`): una malla por color; el latido mueve grosor (sombreador) y opacidad. Las llamadas de dibujo no bajan.
- **Retratos** (`PersonajePixel`): una textura por cara y gesto, compartida; el vaivén ya no la recalcula.

Comprobado: 42.733 controles con la misma posición, tamaño y número de líneas (4 altos y letras, vertical y horizontal) y capturas con reloj
fijo iguales, salvo ±1 nivel de color en los contornos que laten y 1 px en «Cerrar» de los créditos (la hoja ahora entra ya con su alto).

**Descartado por no rendir:** ancho provisional en botones, compartir cajas de estilo en botones, guardar en memoria las preferencias del
tutorial (~0,4 ms por panel) y separar las anclas del mapa (~0,02 ms por repintado).
## R14: unión con main y rendimiento (23-dic-2026, rama `r14-profundidad`)

Encargo del integrador: el trabajo «nativo» del PR #263 falló en `test_rendimiento` (turno medio 2,00 ms, peor 2,11 ms, reproducir 456 ms); meta ≤ 1,8 ms y ≤ 360 ms en las mismas condiciones, con el mismo resultado.

**Cómo se midió.** El tiempo real de este equipo (4 núcleos compartidos) variaba ±40 % entre corridas iguales de `test_rendimiento`. Se contaron instrucciones con `valgrind --tool=callgrind --instr-atstart=no`: un script juega una partida nueva unas semanas (como `test_rendimiento`, que crea una antes de cada guardado), avisa y espera; un ciclo de shell enciende el conteo (`callgrind_control -i on`), el script reproduce el guardado, avisa y el ciclo lo apaga; 3 reproducciones por guardado (la prueba toma la mediana de 3). Los guardados son los de `test_rendimiento` (semillas 100 y 101, 208 semanas de gobierno), guardados en JSON con su huella para comprobar que cada reproducción da lo mismo. Para ubicar el costo: copia del proyecto en `/tmp` con cada función de `sim/` envuelta por una medición (total y propio, descontando el costo de la envoltura) y otra copia que solo envuelve las funciones de entrada de cada módulo (`amanecer`, `eventos_semana`…), con menos distorsión.

| Instrucciones por semana reproducida (2 guardados × 3) | M |
|---|---|
| main (390fcae, sus partidas) | 10,6 |
| r14 antes de unir (ae68238, sus partidas) | 12,1 |
| r14 unida con main (607960d) | 13,8 |
| r14 con estas optimizaciones (mismas partidas que la unida) | **13,4 (−3,2 %)** |

Qué se hizo (todo con huellas idénticas, con y sin la extensión): tabla del Congreso sin lecturas repetidas, ecos con memoria con conteo por categoría y búsqueda binaria, `de_ministerio` con mapa por gabinete, presión de los choques en un recorrido, muro de redes compilado y compartido entre motores (hasta 3 compilaciones por identidad de los datos), `ReglasVigentes` sin hash cuando las fuentes no cambiaron, y menos trabajo repetido en el rival y el ciclo económico.

Lo que queda (µs por semana, perfil liviano): cartas jugadas ~340 (≈4 por semana), `MotorRedes.foto` ~175 (antes de R1, ~47: arma el muro cada semana para no repetir plantillas), personajes ~130 y prensa ~95 (ya en C++ casi todo), módulos de r14 ~550 en total (facciones ~100, tabla ~170, choques ~130, Banco Central ~75, rival ~60, casos ~25, movilizaciones ~20). Candidatos a C++ con el patrón de `docs/NATIVO.md`: la elección del muro (`MotorRedes._elegir`: el sorteo usa `RandomNumberGenerator`, que el C++ puede llamar igual) y el recorrido semanal de las facciones; cada uno ronda el 2 %.

### R14: segunda vuelta (umbrales relativos y rendimiento, 23-dic-2026)

Encargo del integrador: turno medio ≤ 1,8 ms en el trabajo «nativo» de CI (≈ 11,5 M instrucciones por semana), con huellas idénticas con y sin `SIM_SIN_NATIVO=1`. Mismo método que arriba (callgrind solo durante las reproducciones, 2 guardados de 208 semanas × 3), pero con partidas nuevas: las de arriba ya no sirven porque la recalibración del equilibrio (docs/DECISIONES.md › R14-equilibrio relativo) cambió las partidas del bot.

| Instrucciones por semana reproducida (mismas partidas) | M |
|---|---|
| r14 con los umbrales relativos (998e76c) | 12,73 |
| + elección del muro en C++ (`NucleoTendencia.elegir_muro`, versión 2) | 12,60 (−1,1 %) |
| + rival (una pasada por lo nuevo del registro, promesas pendientes en caché) y facciones (configuración y escaños leídos una vez, díscolos sin arreglos por facción) | 12,45 |
| + Banco Central y tabla del Congreso (configuración leída una vez) | 12,42 |
| + muro: ministro de la cartera por un mapa de candidatos ordenados (antes: recorrer el gabinete), combinaciones de cartas por el índice del registro (antes: recorrer el registro hacia atrás) | **12,25 (−3,8 %)** |

Cachés nuevas (no son estado; se rehacen si cambia lo que miran): `RivalNemesis._pendientes` (la lista de promesas, su largo, la última y `MotorEfectos.marcadas`, que cuenta las que marca `marcar_cumplida`, el único lugar del motor que las marca); `MotorRedes._afin` (el catálogo de ministros, que solo crece: `EntrevistasGabinete.inyectar` no reemplaza ids). Lo que cuesta cada módulo de r14 por llamada (callgrind, semana 150): facciones ~320 mil instrucciones antes de esta vuelta, Banco Central ~230 mil, rival ~260 mil, tabla ~120 mil; muro completo (`MotorRedes.foto`) ~300 mil. Sin facciones, tabla, Banco Central y rival la semana bajaría un 10,8 % (ablación).

**No alcanza la meta.** 12,25 M está ~6 % sobre los ~11,5 M pedidos; con la proporción de la corrida fallida daría ≈ 2,0 ms en ese equipo de CI (en el límite del tope). Lo que queda se reparte en decenas de funciones de 1 a 3 µs que se llaman muchas veces por semana (`ReglasVigentes._todas` ~13 veces, `semana_abs` ~34, `registrar_accion` ~12, `sumar_ind` ~14) y en el costo de leer y escribir los diccionarios del estado; no queda un bucle grande. Candidatos siguientes: pasar a C++ el recorrido semanal de las facciones y del Banco Central (cada uno ~2 %), contar las promesas pendientes una vez por semana para todos los lectores (logros, cadena, evolución: ~1 %; hoy varias pruebas marcan promesas a mano, así que la caché tendría que ser explícita) y que los módulos reciban la semana en vez de pedirla.


## R18: La Moneda de noche (23-dic-2026, rama `r18-noche`)

Tope del encargo: el turno no sube más de 0,05 ms. Mismo método que §R14 (callgrind solo durante las reproducciones; guardados 1 y 3 de `test_rendimiento`, 208 semanas cada uno, 3 reproducciones; base `c99d5a3`): base 19,34 G instrucciones (15,5 M por semana), noche apagada en `leyes.json` 19,36 G, noche elegida al amanecer 22,62 G (+2,6 M por semana: cada elección recorría el gabinete una vez por tipo de ministro), con una sola pasada por el gabinete 19,65 G (+0,23 M), y **elegida solo cuando la interfaz la pide** (`NocheMoneda.oferta()`, caché por semana fuera del estado) **19,40 G: +47 mil por semana (+0,3 %), ≈ 0,008 ms** con la proporción del CI. El replay aplica la respuesta guardada sin volver a elegir.

## R20: catálogo de la agenda y pasos semanales sin trabajo repetido (24-dic-2026)

Encargo del dueño: «Optimiza el motor». Solo optimización: mismas reglas, mismo balance y mismas huellas, con y sin la extensión nativa.

- **Catálogo de leyes** (`CatalogoAgenda.armar`): la probabilidad, las urgencias, el costo, la disponibilidad por categoría y la sugerencia
  se calculan una vez por tipo de ley o por categoría, y no por cada una de las ~1.100 leyes. El bot legislador pasa de 26-29 ms a ~7,7 ms por
  semana y `test_balance` termina en 200 s en una máquina donde antes no terminaba en 900 s. Comparado byte a byte con main: ~51.000 fichas.
- **Pasos semanales**: salidas tempranas cuando no hay nada nuevo (coalición sin aliados, reglas sin fuentes, relaciones sin decisiones nuevas,
  tabla del Congreso, facciones, redes, exigencia, rival) y menos diccionarios intermedios.
- **Trampa:** la semana absoluta retrocede al pasar de campaña a gobierno (de 8 a 1). Ninguna caché puede suponer que solo sube.
- **Comparar bien:** el árbol de referencia necesita la extensión nativa compilada (`nativo/nucleo.gdextension` y `.godot/extension_list.cfg`);
  sin ella corre en GDScript y cualquier cambio parece una mejora.
- **La huella no basta:** no cubre los textos (`ultimos_eventos`, memoria de los personajes). Para dar por idéntico un cambio hay que comparar el
  volcado de todo el estado y de los campos públicos del motor, en vivo y reproduciendo, también en partidas con coalición y asesores.
- **Personajes, exterior, veto e intermedias:** cerca de −4 % de sus archivos. Lo que queda está repartido en cientos de funciones de 1 a 5 µs que
  hacen trabajo real cada semana: otra vuelta de retoques rinde poco.

## R21: abrir la hoja Ciencia (24-dic-2026)

Pedido del dueño: «aligera a menos de los 55». El árbol de tecnologías de la vuelta visual subió la apertura de 54–57 a 109–116 ms
(`tests/medir_interfaz.gd`, «armar gabinete › ciencia», con 2 cuadros). Esta medición se hizo en un equipo más lento, así que los
milisegundos se comparan entre sí y no con los de arriba:

| Versión (mismo equipo, alternadas) | Llamada | Con 2 cuadros | Objetos nuevos |
|---|---|---|---|
| Hoja simple, antes del árbol (`605508ec`) | 33–34 ms | 73–75 ms | 524 |
| Árbol, `722ec145` | 40 ms | 150–156 ms | 676 |
| Árbol, este cambio | 20–21 ms | 62–65 ms | 438 |

Llevado al equipo de la primera medición son unos 45–49 ms. El panel con la hoja vacía ya cuesta 33 ms en el equipo lento.

- **Doble acomodo.** La barra de deslizar aparecía después de medir el árbol: se ubicaba y se dibujaba con 334 px y otra vez con 326.
  Ahora la barra está siempre (el árbol siempre es más alto que la vista).
- **Reparto repetido.** Filas, columnas y rutas dependen solo del catálogo, pero se rehacían por cada letra que se probaba (≈ 9 ms cada
  vez). `TrazadoTecnologias` guarda el reparto y la última ubicación.
- **Menos nodos.** `NodoTecnologia` y las cabeceras de rama dibujan su texto; antes eran 68 etiquetas y cinco grupos de controles.
- **Solo lo que se ve.** Los nodos de más abajo se dibujan al acercarse el deslizamiento (300 px antes); la prueba del árbol comprueba
  que ninguno se vea vacío.
- **Glosario.** Los términos hallados en cada texto se guardan: sirve a todas las hojas.
- **Probado y descartado:** que los nodos de más abajo entren al árbol en los cuadros siguientes; cada entrada reordena la hoja y en total
  salía más caro.
