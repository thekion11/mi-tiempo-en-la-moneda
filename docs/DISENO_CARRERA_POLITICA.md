# Modo «Carrera desde cero» — diseño (22-dic-2026)

> Pedido de Mario (22-dic-2026), cita literal: «la idea de la carrera politica para que el jugador empiece realmente desde cero siendo un modo unico, empezar desde mayor de edad, sacar carreras, estudiar y de hay postular a cargos publicos o trabajar en el sector privado, generando una verdadera historia».

## 1. La idea en una frase

Partes a los **18 años**, recién salido del liceo, sin nada. Estudias (o no), trabajas en el sector privado o en el público, militas en un partido o eres independiente, armas tu red de contactos y tu reputación, ganas (o pierdes) elecciones locales y, **desde los 35 años**, puedes postular a La Moneda. Al llegar a la candidatura presidencial se juega la **partida de siempre** (campaña y mandato), con tu historia a cuestas.

Todo es ficticio (personas, comunas, montos, rivales, votos) **salvo las instituciones y las reglas**, que son las reales de Chile.

## 2. Cómo se juega (versión 1, ya en la rama `r15-carrera`)

**Dónde está:** Nueva partida → «¿Cómo entras a la política?» → tarjeta dorada **«Modo carrera: desde los 18 años»**.

**Inicio:** tu nombre, tu región y tu familia (ingresos bajos, clase media o acomodada). La familia decide tus ahorros, tu red inicial y si puedes optar a la gratuidad.

**Paso del tiempo:**

| Etapa | Un turno es | Qué decides |
|---|---|---|
| Vida civil | 1 semestre | Foco del semestre + estudios, trabajo, partido, candidaturas |
| Campaña local | 1 semana (4 semanas) | Una acción por semana |
| Cargo local (concejal, alcalde) | 1 semestre | Foco del cargo (fiscalizar, obras, seguridad…) |
| Presidencia | 1 semana | La partida de siempre (etapa previa, campaña y 208 semanas de gobierno) |

**Tus números (0 a 100):** reputación, red de contactos, bienestar, apoyo de tu partido (si militas) y gestión (si tienes cargo). Además ahorros y deuda en millones de pesos ilustrativos.

**Estudios:** 9 carreras en universidad, instituto profesional o centro de formación técnica, cada una con duración en semestres y arancel. Financiamiento: paga tu familia (solo acomodada), **gratuidad** (familias de ingresos bajos y medios; Ley 21.091: 60 % de menores ingresos, duración nominal), crédito estudiantil o tus ahorros. Notas de **1,0 a 7,0** cada semestre; apruebas con 4,0; con promedio 6,0 desde el segundo semestre una beca paga el arancel; si repruebas más de tres semestres pierdes la carrera. El título abre trabajos profesionales.

**Trabajo:** 10 empleos en los sectores privado, público y social (vendedor, honorarios en la municipalidad, dirigente vecinal, emprendimiento, técnico, funcionario, profesional en empresa o ministerio, periodista, docente). Sueldo por semestre, algo de red y reputación. Ser alcalde es de dedicación exclusiva: dejas tu trabajo.

**Militancia:** puedes entrar a uno de los 15 partidos ficticios o seguir independiente. Militar da «apoyo del partido» para ser nominado; el independiente necesita red de contactos para reunir firmas.

**Foco del semestre:** estudiar a fondo, militancia, hacer contactos, voluntariado, redes sociales (rápido pero con riesgo de polémica), trabajo extra o descansar.

**Eventos de vida (17):** beca de intercambio, foto de fiesta, familiar enfermo, recortes en el trabajo, una mentora, pareja e hijos, crisis económica, oferta tentadora lejos de tu región, la prensa pregunta por tu financiamiento, reconocimiento comunitario, accidente, crisis en tu partido, pelea en el concejo, temporal en la comuna, auditoría de Contraloría, protesta por un basural. Cada uno con dos opciones y consecuencias; **cada decisión queda escrita en «Tu historia»**.

**Elecciones locales:** municipales cada 4 años (inscripción en el primer semestre del año, elección en el segundo), presidencial un año después. Concejal: necesitas superar un umbral de votos (ilustrativo, cerca de 10 %). Alcalde: **mayoría simple** contra un rival. La campaña son 4 semanas: puerta a puerta, redes, debate en radio, propaganda pagada o alianzas. Ganar sube reputación, red y apoyo del partido; ser concejal ayuda a ser alcalde; la gestión en el cargo ayuda a la reelección.

**Salto a La Moneda:** desde los 35 años, en el semestre de inscripción presidencial, eliges cómo: con tu partido (necesitas su apoyo), como independiente (firmas) o fundando tu propio partido (mucha red y reputación). Pasas a la pantalla del partido de siempre (test ideológico o confirmar posturas) y empieza la partida presidencial con:
- tu **personaje** armado desde la vida (formación por tu título, oficio por el trabajo que más hiciste, trayectoria política por tu cargo más alto, 2 rasgos según lo que más hiciste),
- un **bono acotado** de aprobación (±3) y de capital político (±4) según tu reputación, tu red y tu cargo,
- la vida resumida en `partido.vida` (edad, títulos, cargos, región).

## 3. Cargos reales y requisitos (fuentes en `data/fuentes.json`)

| Cargo | Edad mínima | Requisitos y periodo | Fuente | En el juego |
|---|---|---|---|---|
| Concejal | 18 | Ciudadano con derecho a sufragio, enseñanza media, 2 años de residencia en la región, situación militar al día; 4 años; hasta 2 reelecciones sucesivas | Ley 18.695 art. 73; Ley 21.238 | **Jugable** |
| Alcalde | 18 | Lo del concejal + enseñanza media; mayoría simple; 4 años; hasta 2 reelecciones | Ley 18.695 art. 57; Ley 21.238 | **Jugable** |
| Consejero regional | 18 | Ciudadano, mayor de edad, enseñanza media, 2 años de residencia | Ley 19.175 art. 31 | Fase 2 |
| Gobernador regional | 18 | Ciudadano, enseñanza media, 2 años de residencia; gana quien supera el 40 % o la segunda votación | Ley 19.175 art. 23 bis; CPR art. 111 | Fase 2 |
| Diputado | 21 | Enseñanza media, 2 años de residencia en la región; hasta 2 reelecciones | CPR art. 48; Ley 21.238 | Fase 2 |
| Senador | 35 | Enseñanza media; 8 años; 1 reelección | CPR art. 50; Ley 21.238 | Fase 2 |
| Ministro | 21 | Chileno, requisitos de ingreso a la Administración Pública; **nombramiento** del Presidente | CPR art. 34 | Fase 3 |
| Presidente | 35 | Nacionalidad chilena (art. 10 n.º 1 o 2), ciudadano con derecho a sufragio; 4 años sin reelección inmediata | CPR art. 25 | **Jugable** (partida de siempre) |

Los artículos 25, 34, 48 y 50 se leyeron en el texto de la Constitución actualizado al 7-oct-2025 (copia oficial de la Cámara); los de las leyes 18.695 y 19.175 en su texto refundido (iura.cl, que reproduce Ley Chile). La Ley 21.238 y la Ley 21.091 quedan marcadas «por contrastar con el texto vigente» en `data/fuentes.json`. Simplificaciones: todos los personajes ya terminaron la enseñanza media y viven en su región desde siempre (cumplen residencia); no se modelan inhabilidades, primarias (Ley 20.640) ni el número real de firmas.

## 4. Qué se guarda

Archivo propio por ranura (`user://carrera.json`, `carrera_2.json`…): **semilla, inicio (nombre, región, familia), huella de `data/carrera_vida.json` y la lista de decisiones** (8 tipos: semestre, estudiar, trabajo, afiliar, decisión, postular, campaña, presidencial). Al abrir se reproduce exacto (misma semilla + mismas decisiones = misma vida). «Continuar» del menú lo abre. Una partida nueva (de cualquier tipo) lo reemplaza. Al empezar la partida presidencial el archivo de la carrera se borra y la vida pasa al partido de la partida de siempre, que se guarda como siempre.

## 5. Plan por fases

| Fase | Contenido | Estado |
|---|---|---|
| **1 (hecha)** | Inicio a los 18, estudios con notas y financiamiento, 10 trabajos, militancia, 7 focos, 17 eventos, concejal y alcalde con campaña de 4 semanas, cargo con focos propios y reelección, salto a presidente con personaje y bonos, historia, guardado reproducible, 390 px, inglés completo | Rama `r15-carrera` |
| 2 | Consejero regional, gobernador (segunda votación del 40 %), diputado y senador (lista y D'Hondt simplificado, reusar `eleccion_parlamentaria`), primarias (Ley 20.640), más eventos por etapa (25 a 40), segunda carrera o postgrado, cambio de región con residencia de 2 años | Por hacer |
| 3 | Ministro por nombramiento (reusar el gabinete: un presidente ficticio te llama según tu red y tu partido), jefatura de servicio (Alta Dirección Pública), partido propio con estructura (`partido_estructura`), contactos con nombre (figuras ficticias con vínculo) | Por hacer |
| 4 | Volver a la carrera tras el mandato (senador, expresidente, legado con `legado_carrera`), logros del modo carrera, tutorial propio, arte de las escenas de vida | Por hacer |
| Enganche | Las épocas históricas y «jugar como» figuras reales fallecidas son del hilo del editor de escenarios: la carrera podrá partir en otra época leyendo un campo `epoca` del inicio (calendario y cargos de ese tiempo). No incluido aquí. | Del hilo del editor |

## 6. Dónde está el código

`data/carrera_vida.json` (todo número y texto), `sim/carrera_vida.gd` (vida civil), `sim/carrera_politica.gd` (cargos, campaña, elección, presidencia), `sim/carrera_guardado.gd` (validación y reproducción), `game/pantallas/pantalla_carrera.gd`, `game/componentes/carrera_hojas.gd`, `carrera_textos.gd` y `flujo_carrera.gd`; pruebas `tests/test_carrera_vida.gd` y `tests/test_carrera_ui.gd`.
