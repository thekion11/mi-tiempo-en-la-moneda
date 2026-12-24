# Extensión nativa de la simulación (C++ con GDExtension)

Decisión del dueño (15-dic-2026): a la pregunta «¿Cómo bajo el cálculo de cada semana de 2 ms a menos de 1 ms?» (opciones «Cada 2
semanas / Reescribir en C++ / Todavía no») respondió «Reescribir en C++». CLAUDE.md §3 ya lo permitía: «C++ solo vía GDExtension en
bucles con cuello de botella comprobado». Registro en `docs/DECISIONES.md` §R10-CPP; mediciones en `docs/RENDIMIENTO.md`.

## Qué es

Algunos cálculos semanales caros de `sim/` tienen una **ruta nativa** en C++ (carpeta `nativo/`) que da **exactamente** el mismo
resultado que su ruta GDScript (mismos bits en cada `double`, mismos hashes, mismos diccionarios). La ruta GDScript sigue siendo la
referencia y la única en web y en cualquier plataforma sin binario. Nada del guardado, la huella ni la interfaz cambia.

| Pieza | Qué hace |
|---|---|
| `nativo/SConstruct` | Compila `nativo/src/*.cpp` con godot-cpp (API de Godot 4.7), `-ffp-contract=off` y sin `-ffast-math` |
| `nativo/src/aritmetica.h` | `clampf`, `minf`, `absf`, `snappedf`, `posmod` y FNV-1a idénticos a los de GDScript / `sim/huella.gd` |
| `nativo/src/nucleo_prensa.*` | Clase `NucleoPrensa`: prensa y encuestas (primer núcleo portado) |
| `nativo/src/nucleo_tendencia.*` | Clase `NucleoTendencia`: tendencia del día de las redes (segundo núcleo, mismo patrón) |
| `nativo/src/nucleo_mazo.*` | Clase `NucleoMazo`: robar, revisar la mano y descartar al cerrar la semana (`sim/mazo_nativo.gd` le responde lo que vive en otros módulos) |
| `nativo/src/nucleo_mazo_reponer.cpp` | `NucleoMazo`: reponer el mazo (sorteo de cartas reales y barajado con el `RandomNumberGenerator` de la partida), incorporar cartas y la carta que trae un hecho (ronda «recorte») |
| `nativo/src/nucleo_regiones.*` | Clase `NucleoRegiones`: recorridos de la aprobación por región (`Regiones.aplicar_delta` y `revertir`) |
| `nativo/src/nucleo_personajes.*` | Clase `NucleoPersonajes`: lectura del registro, pase de deriva, ánimo y búsqueda de arcos de los personajes (`sim/personajes_nativo.gd`) |
| `nativo/src/nucleo_voz.*` | Clase `NucleoVoz`: pase de las voces regionales (`sim/voz_nativo.gd`) |
| `nativo/src/nucleo_economia.*` | Clase `NucleoEconomia`: paso semanal de los indicadores económicos (`MotorEconomia.amanecer`) |
| `nativo/src/nucleo_exterior.*` | Clase `NucleoExterior`: tensiones con los vecinos (recorrido de `MotorExterior.amanecer`) |
| `nativo/nucleo.gdextension.plantilla` | Se copia a `nativo/nucleo.gdextension` solo cuando se compila alguna biblioteca |
| `sim/nativo.gd` | `Nativo.disponible(clase)` / `Nativo.crear(clase)`: se decide una vez por proceso |
| `tests/test_nativo.gd` | Mismas partidas con y sin la ruta nativa: prensa, encuestas, tendencia e indicadores iguales byte a byte cada semana |
| `tools/nativo/obtener_godot_cpp.sh` | Descarga godot-cpp fijado por etiqueta **y** commit |
| `tools/nativo/compilar.sh` | Compila y deja la biblioteca en `nativo/bin/` (donde la busca Godot) |
| `nativo/src/nucleo_eventos.*` | Clase `NucleoEventos`: eventos de la semana (avance y elección de las agendas del elenco, cuentas del cupo compartido, programados y pendientes); tercer núcleo |

### Cuándo se usa la ruta nativa

`Nativo.disponible("NucleoPrensa")` es verdadero solo si: (1) Godot cargó la biblioteca de esta plataforma (la clase existe en
`ClassDB`), (2) su `version()` es la que `sim/nativo.gd › VERSIONES` espera (un binario viejo se ignora), (3) no hay
`SIM_SIN_NATIVO=1` en el entorno y (4) `Nativo.forzar_gdscript` es falso. Además, si `configurar()` encuentra datos que no sabe tratar,
devuelve falso y ese motor sigue por GDScript. Sin `nativo/nucleo.gdextension` Godot no intenta cargar nada: no hay errores en la consola.

## Compilar

```
pip install scons                                   # una vez
bash tools/nativo/compilar.sh                        # Linux: template_debug (editor y pruebas) y template_release
bash tools/nativo/compilar.sh linux template_debug   # solo la del editor
bash tools/nativo/compilar.sh windows template_release -- use_mingw=yes   # desde Linux con MinGW (en Windows, MSVC: sin «-- use_mingw=yes»)
bash tools/nativo/compilar.sh android template_debug template_release -- arch=arm64   # con ANDROID_HOME y el NDK 28.1.13356709
godot --headless --path . --import                   # registra la extensión
```

La primera compilación de godot-cpp tarda unos 4 minutos con 4 núcleos; después solo se recompila `nativo/src/`. Para volver a la ruta
GDScript basta con borrar `nativo/nucleo.gdextension` (o correr con `SIM_SIN_NATIVO=1`).

### godot-cpp: versión y cómo entra al repo

- **godot-cpp 10.0.1-stable, commit `7d69bf214ce5f4bd2a75ce9047f606bdd536e679`, `api_version=4.7`.** Desde la serie 10.x godot-cpp se
  versiona aparte de Godot y trae las API de 4.3 a 4.8; se compila contra 4.7 porque es la versión del proyecto (una extensión hecha para
  4.7 funciona en 4.7.x y siguientes, no en anteriores; `compatibility_minimum = "4.7"`). La rama `godot-4.5-stable` también serviría
  (4.5 funciona en 4.7), pero no usaría la API de 4.7.
- **Descarga fijada por script, no submódulo.** La extensión es opcional: un submódulo obligaría a cada clon y a cada flujo de CI
  existente (Android, Windows, el agente autónomo) a pedir `submodules: true` aunque no compile C++, y un `git clone` sin submódulos deja
  una carpeta vacía que confunde. El script descarga la etiqueta, **comprueba el commit** (si la etiqueta se moviera, falla) y marca la
  carpeta con `.gdignore` para que Godot no escanee sus JSON. `nativo/godot-cpp/` está en `.gitignore`.

### Binarios: no se suben al repo

Los genera el CI de cada plataforma y van dentro de su paquete; en local se compilan con `tools/nativo/compilar.sh`. Pesan ~350 KB (Linux)
y ~1,3 MB (Windows con la biblioteca de C++ enlazada estática), pero cambian con cada cambio de `nativo/src/` y de godot-cpp: subirlos
llenaría el historial y arriesgaría un binario desfasado (por eso además se exige la versión).

| Plataforma | Binario | Dónde se compila | Notas |
|---|---|---|---|
| Linux x86_64 | `template_debug`, `template_release` | `ci.yml › nativo` (debug) y en local | El trabajo «nativo» corre `test_nativo`, oro, determinismo, instantánea, `test_rendimiento` y la comparación de velocidad con main (`tools/comparar_velocidad.py`, bloqueante) con la extensión |
| Windows x86_64 | `template_release` (MSVC) | `windows.yml` | La DLL va al lado del `.exe`, en el instalador (`presidente.iss`) y en el portable. Verificada aquí con MinGW |
| Android arm64 | `template_debug`, `template_release` (NDK 28.1) | `android.yml` | Va dentro del APK (`lib/arm64-v8a`) |
| Web | — (ruta GDScript) | — | Ver abajo |

En Android y Windows el paso de compilación es **no bloqueante** (`continue-on-error`): si falla, no se genera `nucleo.gdextension` y el
paquete sale con la ruta GDScript; si la exportación con la extensión fallara, el flujo borra `nucleo.gdextension` y exporta sin ella.

**Web queda con la ruta GDScript.** Cargar una GDExtension en web exige las plantillas *dlink* (con soporte de módulos laterales de
WebAssembly), distintas de las `web_nothreads` con que se sube el juego a itch.io: más peso, otra configuración del servidor y riesgo
para la exportación que ya funciona. El preset «Web» excluye `nativo/*`: comprobado que la exportación no lleva ni la extensión ni su
entrada en `extension_list.cfg`, sin avisos. El resultado es el mismo; solo es algo más lenta.

## Reglas para que el resultado sea idéntico

1. **Mismo orden de operaciones en `double`.** GDScript calcula cada operación por separado: `a + b + c` es `(a + b) + c`;
   `x * y / z` es `(x * y) / z`. Copiar la expresión tal cual, sin «simplificar». Sin FMA (`-ffp-contract=off`: clang lo activa por
   omisión en ARM) ni `-ffast-math`.
2. **Las funciones de Godot, no las de la biblioteca estándar:** `snappedf(x, p) = floor(x / p + 0.5) * p`; `clampf`, `minf` y `maxf` son
   comparaciones (no `std::min`, que con `-0.0` o NaN puede elegir distinto); `posmod` de enteros. Están en `aritmetica.h`; si hace falta
   otra (p. ej. `lerpf`, `roundf`), copiarla de `core/math/math_funcs.h` de Godot 4.7 y agregar su caso a `test_nativo`.
3. **Hashes:** `Huella.fnv32` = FNV-1a sobre los bytes UTF-8; `"%d" % n` se escribe en decimal con signo (`fnv32_mas_int`). Componer el
   texto en el mismo orden (`"%d:%s:encuesta"` = int, `:`, texto, `:encuesta`).
4. **Diccionarios iguales:** mismas claves (siempre `String`, no `StringName`), **en el mismo orden de inserción**, y los mismos tipos de
   valor (`int` donde GDScript guarda `int`, `float` donde guarda `float`). La huella redondea a 8 decimales, por eso `test_nativo`
   compara con `var_to_bytes` (los bits exactos), no solo la huella.
5. **Mismo orden de recorrido:** los diccionarios de Godot conservan el orden de inserción; recorrer en ese orden.
6. **Sin azar del motor dentro de C++.** Si la parte portada consume `RandomNumberGenerator` de la partida, pasarle el número ya sorteado
   desde GDScript o dejar ese paso en GDScript.

## Patrón para portar un módulo (para que otros agentes porten en paralelo)

1. **Medir primero.** µs por semana de la parte a portar (copia del árbol en `/tmp` con `Time.get_ticks_usec()` alrededor de la llamada,
   como `docs/RENDIMIENTO.md › Cómo medir`) e instrucciones con callgrind. Si no pasa de ~40 µs por semana, no vale la pena.
2. **Elegir el corte:** una función que lea mucho y escriba poco, llamada una o dos veces por semana. Pocas llamadas desde GDScript: cada
   cruce cuesta ~0,5 µs más la conversión de los argumentos. Lo que llama a otros módulos (efectos, `fx.sumar_ind`, sorteos) se queda en
   GDScript: la función nativa **devuelve** lo que hay que aplicar (como `NucleoPrensa.amanecer` devuelve la resta de aprobación).
3. **Compilar la configuración una vez** (`configurar(...)`) a estructuras de C++ (vectores, índices enteros): leer un `Dictionary` con
   clave `String` cuesta en C++ casi lo mismo que en GDScript (~450–700 instrucciones: hay que hashear el texto), así que la ganancia
   está en no volver a leer `leyes.json` cada semana.
4. **Dentro del cálculo, evitar diccionarios intermedios y textos temporales:** usar `struct`s y armar los `Dictionary` solo para lo que
   queda en el estado (en la prensa, solo los 5 hechos que quedan en la edición, no todos los leídos); comparar tipos como enteros
   (mapear el texto a un código con **una** búsqueda), nunca `texto == "literal"` (crea un `String` cada vez); claves como miembros
   `Variant` creados en el constructor (no `static`: se destruirían después de cerrar Godot).
5. **El estado sigue en `estado.extra`** (se guarda, se hashea y la interfaz lo lee): la función nativa recibe esos `Dictionary`/`Array` y
   los modifica en su lugar (son referencias compartidas). Los `Packed*Array` son copia-al-escribir: si C++ los cambia, devolverlos.
6. **Clase nueva:** `nativo/src/nucleo_<modulo>.{h,cpp}` con `version()`, registrarla en `registro.cpp` y agregar su versión en
   `sim/nativo.gd › VERSIONES` (subirla en ambos lados cada vez que cambie la interfaz o el cálculo).
7. **En GDScript:** en el módulo, `_nat = Nativo.crear("NucleoX")` la primera vez que se necesita (por motor), `configurar`, y una rama
   `if _nat != null: …; return` al inicio de la función. **La ruta GDScript no se toca** salvo para extraer en funciones lo que ambas rutas
   comparten (en la prensa: `_sesgo_afinidad` y `_relacion_viva`).
8. **Prueba:** agregar a `tests/test_nativo.gd` la comparación byte a byte del estado que escribe el módulo, semana a semana, con
   `Nativo.forzar_gdscript` en verdadero y en falso; comprobar que la prueba **falla** si se altera una cifra en 1e-12 (así se hizo con
   las encuestas). Correr además las de oro, `test_determinismo` y la prueba propia del módulo con y sin `SIM_SIN_NATIVO=1`.
9. **Medir después** y anotar la fila en `docs/RENDIMIENTO.md`.

Varias clases pueden convivir en la misma biblioteca (`nativo/src/`), así que agentes en paralelo solo comparten `registro.cpp` y
`sim/nativo.gd › VERSIONES` (una línea cada uno: conflicto trivial).

### Próximos candidatos (de más a menos conveniente)

| Módulo | µs/semana (GDScript) | Comentario |
|---|---|---|
| ~~Tendencia de redes~~ (`sim/tendencia_redes.gd › semana`) | ~45 → ~30 | **Hecho** (`NucleoTendencia`): sirve de ejemplo corto del patrón |
| ~~Elección del muro de redes~~ (`sim/motor_redes.gd › _elegir`) | ~1 % de las instrucciones | **Hecho** (`NucleoTendencia.elegir_muro`, versión 2, r14): sortea con el mismo `RandomNumberGenerator`; si habría que ordenar las publicaciones viejas (casi nunca) devuelve null y sigue GDScript con la misma semilla |
| ~~Voces regionales~~ (`sim/voz_regional.gd › _pase`) | ~55 | **Hecho** (`NucleoVoz`) salvo delegados y declaraciones (ver `docs/RENDIMIENTO.md › Ronda 10: personajes y voces`) |
| ~~Personajes con profundidad~~ (`hechos_personajes.gd`, `deriva_personajes.gd`, `arcos_personajes.gd › _buscar`) | ~150 → ~100 | **Hecho** (`NucleoPersonajes`): lo que toca otros módulos se pide de vuelta a GDScript con `Object.call` (ver abajo) |
| Cadena nacional y debates | ~45 | Lectores del registro por tipo |
| ~~Mazo y mano~~ (`motor_mazo.gd`) y ~~aprobación regional~~ (`regiones.gd`) | ~0,4 M + ~0,35 M instr. | **Hecho** (`NucleoMazo`, `NucleoRegiones`): −0,39 M instrucciones por semana |
| Resto de jugar una carta (`motor_cartas.gd`) | ~1,4 M instr. | Repartido: relación con actores (~53 mil instr. por consulta), `MotorGabinete.titular` (~13 mil), registro de acciones (~9 mil por acción, ~13 por semana), economía (~19 mil por carta), `fichas.de` (~12 mil). Portarlo exige mantener en C++ el estado caliente (indicadores, gabinete, relaciones) en vez de leer diccionarios con clave de texto |
| Eventos de la semana (`motor_eventos.procesar_semana`) | ~240 | Es un orquestador de ~15 módulos: se porta módulo por módulo, no como una pieza |
| ~~Economía~~ (`MotorEconomia.amanecer`) | ~45 → ~23 | **Hecho** (`NucleoEconomia`): usa el `RandomNumberGenerator` de Godot desde C++ (mismos números) |
| ~~Tensiones con los vecinos~~ (`MotorExterior.amanecer`) | ~46 → ~30 | **Hecho** (`NucleoExterior`): la caché del líder de cada vecino se arma en GDScript y se pasa |
| Índice del registro (`IndiceRegistro.al_dia`) | ~15 | Lo paga el primer lector de cada semana (debate, cadena, crisis de gabinete, jefes de instituciones, voces): portarlo antes que a sus lectores |
| Empresas del Estado (`MotorEmpresas.amanecer`) | ~50 | Repartido en `EmpresasPartes`, la curva, el rendimiento y `EmpresasPropiedad`: portar el grupo, no una función |

**Eventos de la semana, hecho en parte (`NucleoEventos`, rama `r10-eventos`):** se portó el cálculo propio del paso (agendas del elenco,
cupo compartido, programados y pendientes): −0,22 M instrucciones por semana (−2,5 %). Lo que queda del paso (~240 µs sin instrumentar) es
de otros módulos o de leer el estado: `aplicar_evento` llama a `mazo.incorporar` y `mazo.por_hecho` (~31 µs por semana, módulo de cartas),
debates y cadena nacional (~30 µs cada uno, lectores del registro), cumbres (~17), consecuencias pendientes (`fx.aplicar_efecto`, ~22) y el
índice del catálogo (~2 ms por motor). Lección para los demás puertos: en godot-cpp un `Dictionary` con clave de texto cuesta lo mismo que
en GDScript; solo rinde **no leerlo** (espejos en C++ que se invalidan por identidad del diccionario o por un contador de versión).
Propuestas de diseño (cambian el código, no el resultado): (1) un contador de versión en `EstadoSimulacion` para `decisiones` y
`eventos_ocurridos` (escritos solo por métodos del estado), con el que `RelacionesActores` dejaría de hacer `decisiones.hash()` 3–4 veces
por semana (~15 µs) y las agendas dejarían de preguntar `eventos_ocurridos.has` por cada una; (2) el avance de las agendas y el cupo
guardados en C++ y copiados a `estado.extra` solo al guardar o tomar la instantánea; (3) el índice del catálogo compartido entre motores
de la misma partida de datos (hoy cada reproducción lo arma de nuevo).

### Un núcleo configurado se comparte entre motores (ronda «recorte», 15-dic-2026)

Configurar un núcleo compila los índices del catálogo y las secciones de leyes (~2 ms en mazo y en personajes). Las reproducciones de
guardados usan las secciones de leyes sin copiar (`Partida.leyes_motor`), así que dos motores con los mismos datos tienen las mismas
secciones (`is_same`). `MazoNativo` y `PersonajesNativo` guardan en una variable `static` las dos últimas configuraciones (la de las
reproducciones y la del último motor con leyes propias) y reutilizan el núcleo si coinciden; **nunca reconfiguran un núcleo compartido**
(otro motor podría estar usándolo): crean uno nuevo. Lo que depende del motor se rehace al cambiar de motor: `NucleoMazo` compara la
instancia del estado de cada llamada (`de_motor`: cachés de disponibilidad y cartas por id de ese motor, `MazoNativo._pid`) y
`NucleoPersonajes.reiniciar()` olvida titulares y fichas de hacienda cuando lo usa otra `ProfundidadPersonajes` (metadato `motor`).

## Por qué portar un módulo no basta para llegar a 1 ms

La semana cuesta ~9,9 M de instrucciones repartidas en ~60 módulos (el más caro ronda el 15 %). Portar la prensa y la tendencia ahorró ~0,95 M (−9,6 %).
Como el estado vive en diccionarios con claves de texto, el código nativo que los lee sigue pagando el hash de cada clave: en código de
diccionarios C++ rinde ~2 a 3 veces GDScript, no 10. Para bajar de 2 a menos de 1 ms habría que portar la mayor parte de `sim/` y, sobre
todo, guardar el estado caliente (indicadores, regiones, mano, personajes) en estructuras nativas que se sincronicen con `estado.extra`
solo al guardar. Es un trabajo de varias rondas; esta deja la base, el patrón y la prueba de equivalencia listos.

## Llamar de vuelta a GDScript desde un núcleo (personajes)

`NucleoPersonajes.leer` recorre el registro en C++, pero algunas acciones tocan otros módulos (la renuncia de un ministro llama a
`ProfundidadPersonajes.salida`, que aplica hechos a sus aliados; un escándalo sortea su arco; un personaje sin ficha viva necesita
`estado_de(id, true)`). En vez de devolver una lista y aplicarla después (cambiaría el orden en la memoria de cada personaje), el núcleo
recibe los objetos (`prof`, `gab`, `arcos`) y llama al método de GDScript **en el mismo punto del recorrido** (`Object::call`). Cada
llamada cuesta unas 30.000 instrucciones (lo que haga la función de GDScript más el cruce), así que solo vale para lo raro; lo frecuente
se guarda en C++ con la misma clave que usa GDScript (titular de cada área por gabinete, ¿es de hacienda? por id). Los sorteos enteros
(`ArcosPersonajes._azar`) se hacen con `uint64_t`: GDScript multiplica en `int64` y se desborda igual, y solo quedan los 32 bits bajos
(`test_nativo` lo compara con 3.000 casos). Para medir dentro del núcleo con callgrind, enlazar la biblioteca sin `-s` (la orden de enlace se
ve con `scons verbose=yes -n`) para que tenga nombres de función.
### Un cruce por llamada no rinde: medición con `Regiones` (agente «leyes», 15-dic-2026)

Se probó portar los recorridos de `Regiones.aplicar_delta` y `Regiones.revertir` (16 regiones, ~11 llamadas por semana: cada cambio de
aprobación). Resultado idéntico, pero **más lento**: ~50 → ~65 µs por semana. Cada cruce desde GDScript a un método nativo con 9 argumentos
(`Object.call` sin tipo, conversión de cada argumento, copia al escribir del `PackedFloat64Array` y el `Array` de vuelta) cuesta más que el
recorrido de 16 regiones en GDScript (~3 µs). Se descartó. Regla: **portar pasos semanales con un solo cruce**, no funciones auxiliares muy
llamadas; para estas, la única salida es que sus llamadores también sean nativos (p. ej. `MotorEfectos` completo con la aprobación regional
guardada en C++), o sea, el estado caliente nativo que describe la sección anterior.
