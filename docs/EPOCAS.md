# Motor de épocas (Fase 6 del editor de escenarios)

Pedido del dueño (22-dic-2026, `docs/DECISIONES.md` §FD): «me gustaría poder vivir también cada gobierno de Chile incluso siendo colonia», con personajes reales solo si murieron hace al menos 5 años. Este documento describe el **primer bloque** (datos y escenario por gobierno), lo que falta y una propuesta para lo que sigue.

## Qué hay hoy

### Datos: `data/epocas/`
- 13 paquetes `<id>.json` (Colonia 1541 a Transición 1990-2030): **79 gobiernos, 488 eventos**, y `indice.json` (épocas, gobiernos y la configuración con que se arman los escenarios).
- Los genera `tools/importar_epocas.py` desde el dataset de épocas (13 archivos `epoca_*.json` con su `FORMATO.md`, en la carpeta del proyecto fuera del repositorio; no se edita a mano). El paquete guarda solo lo que el juego necesita: época (id, título, período, resumen, régimen con los totales de escaños), y por gobierno: fechas, cómo llegó, gobernante, bandos en forma de `coalicion.json` (ideología, posición, escaños o `peso_pct`, categorías y ministerios pedidos, región, líder), figuras utilizables, eventos (fecha, título, descripción, categoría, tipo, opciones con `texto` y `efectos` como los de `data/eventos.json`, lo que pasó, fuente y la marca `sensible` de 17 eventos), rival histórico y fuentes.
- **Fuera de `Datos.cargar_todo` y de la huella**: agregar o regenerar épocas no cambia la huella ni descarta guardados (`tests/test_epocas.gd` y `tests/test_formato_guardado.gd` lo comprueban). `sim/epoca.gd` los lee aparte, con caché.

### Personas reales (corte 2026-12-22)
Regla del dueño: con nombre solo quien murió el 2021-12-22 o antes. El importador:
- Arma un registro de todas las entradas de persona de los 13 archivos. Una persona es **utilizable** solo si *todas* sus entradas dicen `utilizable: true` y ninguna fecha de muerte conocida pasa del corte (una fecha parcial de 2021 no basta). Las 41 entradas con `utilizable: null` son grupos (Cabildo, lonkos, Real Audiencia) o personas sin nombre: nunca se usan como nombre de persona.
- **Gobernantes** no utilizables (8: de 1994 a 2026) pasan a «Presidente de la República (2000-2006)» con el cargo que trae la fuente. Su gobierno y sus bandos cambian de id (`gob_presidencia_2000`, `pdc_2000`) para que ningún id lleve el apellido.
- **Líderes** de bando (46), **figuras clave** (51) y **contrincantes** (12) no utilizables se omiten. El estilo del presidente real se conserva, con la descripción neutra en lugar del nombre.
- **Menciones en texto libre**: se buscan por nombre completo, nombres + primer apellido, primer nombre + primer apellido y los dos apellidos (`tools/epocas_comun.py › patrones_de`), y por una lista curada de apellidos que nombran a la persona aunque vayan solos (Bachelet, Kast, Stange, Büchi…; `tools/epocas_neutros.json › apellidos_sueltos`). Una forma que es parte del nombre de una persona utilizable no se veta: «Eduardo Frei» (Frei Montalva), «Arturo Alessandri» (Alessandri Palma) y «Edmundo Pérez» (Pérez Zujovic) solo se detectan con el nombre completo. Las **22 frases** de la fuente que nombran a personas no utilizables se **reescribieron a mano** (`epocas_neutros.json › textos`, se aplican solo si la frase de la fuente es idéntica); si una fuente nueva trae otra, se reemplaza la mención por «(nombre omitido)» y se avisa. Hoy: 0 reemplazos automáticos.
- Tres personas vivas que la fuente nombra sin ficha de persona (un ministro de Educación de 2013, el juez español de 1998 y un candidato de 1989) se agregaron a mano (`personas_extra`). **Límite conocido**: una persona viva que el texto nombre y que no esté en la fuente ni en esa lista no se detecta. Se revisaron a ojo los nombres propios de los textos de 1958 en adelante.
- **Fuentes**: 20 títulos de fuente con el nombre de una persona no utilizable (reseñas de la BCN, un archivo presidencial) quedan con «(nombre omitido)», la URL recortada al sitio (`url_recortada: true`) y un id neutro.
- `tools/epocas_no_utilizables.json` (generado; fuera del paquete del juego) guarda las formas vetadas para revisar sin la fuente.

### Revisión: `python3 tools/importar_epocas.py --verificar`
Corre en el CI (junto a `validar_escenarios.py`) y en `tools/run_all_tests.sh`. Falla si: un texto o un id nombra a una persona no utilizable; una categoría, indicador, ministerio, región o tipo de evento no existe en el juego (se leen de `data/`, no se copian); una sigla no calza con `data/escenarios/reglas.json` o se repite en un gobierno; un delta pasa de ±8; un evento o gobierno apunta a una fuente que no está; el índice no coincide con los archivos. Incluye pruebas negativas propias (11 errores inyectados).

### Escenario por gobierno: `sim/epoca.gd`
`Epoca.indice()`, `Epoca.cargar(id)`, `Epoca.gobierno(epoca, gob_id)`, `Epoca.epoca_de(gob_id)` y `Epoca.a_escenario(datos, epoca, gob_id, nombres_reales := true)`, que arma un escenario **del formato que ya existe** (`docs/ESCENARIOS.md`, versión 1, sin campos nuevos ni cambio de guardado):
- `partidos.quitar`: los 15 partidos del juego. `partidos.agregar`: los bandos del gobierno, cada uno `basado_en` el partido del juego de ideología más cercana (distancia en `eco` e `inst`; empate, el primero de `data/coalicion.json`), con nombre, sigla, `alias_bloque` según la posición (Gobierno, Oposición, Dividido), ideología, región bastión y `lider_nombre` (el líder si es utilizable; si no, «Jefatura de bancada PDC»).
- **Escaños**: se escalan a los totales de `data/coalicion.json` (44 senadores y 149 diputados) por **resto mayor** (empates por orden). Peso de cada bando en la Cámara: sus escaños si más de la mitad de los bandos los trae (el que no trae queda en 0, como las Fuerzas Armadas de 1990); si no, `peso_pct`; si tampoco, partes iguales. El Senado usa sus escaños con la misma regla y, si no alcanza, los pesos de la Cámara. En la Colonia, la Independencia y el régimen militar no hay escaños: la influencia estimada (`peso_pct`) se convierte en escaños del juego y la descripción del escenario lo dice.
- **Máximo 20 partidos**: se quedan los 19 de más peso en la Cámara y el resto se une en «Otros bandos» (pesos sumados, ideología promedio ponderada). Hoy ningún gobierno pasa de 15 bandos.
- **Mínimo 2**: los dos gobiernos de 1910 (Fernández Albano y Figueroa Larraín) traen un solo bando («Congreso de 1909»); se suma «Independientes y fuerzas sin bancada» con 0 escaños (peso en `indice.json › escenario.generico.peso`).
- Siglas corregidas si no calzan con el patrón y sin repetir (cambia el final por un número); nombres de más de 40 caracteres cortados en una palabra (sin dejar un paréntesis abierto) y sin repetir; textos sin las marcas prohibidas.
- Id del escenario `ep_<gobierno>`, título «Patricio Aylwin Azócar (1990-1994)», autor y descripción desde `indice.json › escenario`, `ficcion: false`.
- `nombres_reales` (por omisión `true`): con `false`, «Bancada 3 (Oposición)» y sigla «B3». Nunca afecta a personas: los nombres de personas ya vienen filtrados.
- Determinista: sin azar ni reloj. `tests/test_epocas.gd` comprueba que los 79 gobiernos, con y sin nombres reales, pasan `Escenario.errores(esc, datos)`, suman exactamente 44/149, no repiten id y no nombran a nadie no utilizable, y juega 6 semanas el gobierno de 1990 con `Bots` (misma partida dos veces y guardado que se reproduce igual).

Uso hoy: `partido["escenario"] = Epoca.a_escenario(datos, Epoca.cargar("transicion_1990_hoy"), "gob_aylwin_1990")` antes de `Partida.crear`. La partida corre en 2025-2026, con el calendario, los eventos, las cartas y la economía de hoy: solo cambian los partidos y el Congreso.

## Lo que falta (no está en este bloque)
1. **Calendario y fechas** de la época (inicio del mandato, duración, elecciones).
2. **Eventos de la época como cartas jugables** (hoy solo están en el paquete).
3. **Congreso del tamaño de la época** y reglas de quórum de cada Constitución (1833, 1925, 1980); épocas sin Congreso.
4. **Economía** de la época (indicadores iniciales, inflación histórica).
5. Modos **«jugar como»** un personaje real fallecido y **«enfrentar al presidente real»**.
6. Que la **posición** (gobierno, oposición) tenga efecto: hoy solo da el `alias_bloque`, que es de presentación; el apoyo al jugador sale de la afinidad ideológica (`MotorCoalicion.afinidad`).
7. Pantalla para elegir época y gobierno.

## Propuesta para lo que sigue (según el código actual)

**0. Enlace escenario-época.** Agregar al formato de escenario (versión 2) un campo raíz opcional `"epoca": {"id", "gobierno"}`: `Escenario.RAIZ`, `tools/validar_escenarios.py › RAIZ` y `Escenario.forma_valida` (que usa `ValidarGuardado`). Un guardado con ese campo no lo abre una versión anterior: subir `ValidarGuardado.VERSION` a 21 y regenerar `tests/oro/formato_guardado.json`. Con el enlace, `Escenario.aplicar` (que ya trabaja sobre una copia de `datos`) puede leer el paquete y cambiar las secciones de abajo **en la copia**, así la huella no cambia y el replay vuelve a aplicar lo mismo.

**1. Calendario.** Las fechas viven en `data/leyes.json › calendario` (`fecha_inicio_campana`, `fecha_primera_vuelta`, `fecha_segunda_vuelta`, `fecha_inicio_mandato`) y la duración en `hemiciclo.duracion_mandato_dias` (1.460). Las leen `DirectorEventos.mes_actual`, `MotorIntermedias`, `MotorLeyPresupuestos`, `Plebiscito`, `MotorExterior` y `EleccionesVecinas`. Propuesta: en la copia, `fecha_inicio_mandato = gobierno.desde`, duración = días entre `desde` y `hasta` (los mandatos de 5, 6 y 8 años y los interinatos de semanas), campaña desde `gobierno.eleccion.fecha` cuando la hay. Apagar en épocas las secciones con fechas de hoy: `intermedias` (2028), elecciones vecinas y ley de presupuestos con años de hoy, o reescribirlas por época. Cuidado: varios módulos guardan la fecha base en caché (`DirectorEventos._mes_base`).

**2. Eventos como cartas.** El motor toma `datos["eventos"]` (`data/eventos.json` + `juego_eventos_reales.json`) con `tipo` programado (por `dia_objetivo`), aleatorio o cadena, `etapa`, `familia`, `opciones` (`texto`, `efectos` con los mismos `ind`) y `efectos_base`. Cada evento de época se convierte así: `tipo: "programado"`, `dia_objetivo` = días entre `gobierno.desde` y `fecha` (con `fecha_aproximada`, el medio del mes o del año), `etapa: "gobierno"`, `familia` = `categoria`, `opciones` igual, `votacion: null`, `fuente: "epocas#<fuente>"` y `lo_que_paso` como texto de cierre. En la copia, el catálogo de eventos de una época = sus eventos + los eventos genéricos sin fecha (sacar los reales de 2025-2026). **Ojo**: `MotorEventos._indice` reusa el índice si el catálogo tiene el mismo tamaño (`_n_catalogo`); con catálogos distintos hay que indexar por identidad o por huella del catálogo. Los 17 eventos `sensible` (régimen militar y transición) piden una decisión de presentación del dueño. Las **cartas** tienen años de disponibilidad (`IndicesCartas`); en una época anterior a 2025 casi ninguna aplica: hace falta un mazo por época (o cartas genéricas por categoría) antes de abrir las épocas al jugador.

**3. Congreso.** Los totales están en `leyes.hemiciclo.total_senadores` / `total_diputados` y los usan `MotorLegal` (votos mínimos de cada `tipos_ley`), `MotorEventos`, `MotorCoalicion`, `EleccionParlamentaria` y `AutoridadesEstado`. Propuesta: en la copia, los totales de `regimen.escanos_total_*` de la época (cuando no son null) y `Epoca.a_escenario` escalando a esos totales en vez de 44/149; `Escenario.errores` ya mide contra `hemiciclo`, así que debe validar contra la copia. `congreso_electo` (D'Hondt con los distritos de hoy) se apaga en épocas. Para épocas sin Congreso (Colonia, juntas, régimen militar) solo `decreto_supremo` (`requiere_votacion: false`); las reglas de quórum de 1833 y 1925 son datos nuevos con fuente.

**4. Economía.** `MotorEconomia` parte de `leyes.economia.indicadores` (13, valores de hoy). El paquete trae `contexto_economico` por gobierno y, en 35 gobiernos de 1860 a 1958, `inflacion_anual` (IPC de Wagner y Díaz): se puede sembrar la inflación inicial y su serie; el resto, sin datos verificados, conviene mostrarlo como contexto escrito y ocultar el informe trimestral en épocas anteriores a 1960.

**5. Modos.** *Jugar como*: el jugador entra al bando del gobernante (`gobernante` y su bando ya están en el paquete; afiliación «entrar a un partido» con ese bando) y empieza en el gobierno, lo que necesita el «inicio en el gobierno» de la Fase 4; con un gobernante utilizable, su nombre; si no, el del jugador. *Enfrentar al presidente real*: empezar en campaña cuando el gobierno trae `eleccion` (9 gobiernos de la transición y varios de antes) con el presidente real como rival principal; `rival_historico.presidente_real.estilo` da el tono de sus textos y el indicador `rival` (que ya usan los efectos) su fuerza. *Cambiar la historia*: al terminar el gobierno se puede seguir con el siguiente de la época (el juego ya es infinito, §CN).

**6. Posición con efecto.** Al aplicar el escenario, la satisfacción inicial de la coalición podría partir más alta en los bandos «gobierno» del bando del jugador y más baja en «oposición» (`MotorCoalicion`), con el peso en `data/leyes.json`.

## Decisiones pendientes del dueño
- **Nombres reales de partidos.** Los partidos históricos son instituciones reales y varios siguen existiendo (PDC, PS, RN, UDI, PPD, PC, PR desde 1990; algunos desde el siglo XIX). El juego de hoy usa réplicas ficticias para los partidos actuales. `Epoca.a_escenario` trae `nombres_reales` (por omisión `true`, como pide el dataset) y la alternativa genérica («Bancada 3 (Oposición)»). Falta que el dueño decida qué usar por omisión, y si conviene un corte por fecha (por ejemplo, nombres reales solo para partidos que ya no existen).
- **Personas al límite**: Renán Fuentealba (murió el 1-oct-2021) y Rafael Moreno (muerte informada en junio de 2021) son utilizables por pocos meses de diferencia.
- **Eventos sensibles** (17, derechos humanos): cómo se presentan.
- **Figuras con nombre como líder de un bando militar** (Pinochet como líder de «Fuerzas Armadas» en 1990-1998): cumple la regla de los 5 años; confirmar que se quiere así.

## Comandos
```
python3 tools/importar_epocas.py                # regenera data/epocas/ desde el dataset (carpeta fija o --fuente CARPETA) y verifica
python3 tools/importar_epocas.py --verificar    # solo revisa lo generado (CI)
tools/correr_prueba.sh 900 /tmp/ep.log godot --headless --path . -s tests/test_epocas.gd
```
