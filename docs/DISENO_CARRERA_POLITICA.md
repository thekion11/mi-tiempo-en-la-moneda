# Modo «Carrera desde cero» — diseño (22-dic-2026; fases 2 y 3 el mismo día)

> Pedido de Mario (22-dic-2026), cita literal: «la idea de la carrera politica para que el jugador empiece realmente desde cero siendo un modo unico, empezar desde mayor de edad, sacar carreras, estudiar y de hay postular a cargos publicos o trabajar en el sector privado, generando una verdadera historia». Después, el mismo día: «sube el nivel, busca mas mejoras posibles, las 4 tareas a full» (fase 2, §8). En la ronda de la fase 3 (§9): «tenemos que mejorar todo el juego mucho mas , mas profundidad, accesibilidad, jugabilidad y mas mecanicas, contenido» y «tambien profunidzar en mecanicas».

## 1. La idea en una frase

Partes a los **18 años**, recién salido del liceo, sin nada. Estudias (o no), trabajas en el sector privado o en el público, militas en un partido o eres independiente, armas tu red de contactos (personas con nombre) y tu reputación, te ganas un rival que te sigue toda la vida, ganas (o pierdes) elecciones locales, regionales y al Congreso y, **desde los 35 años**, puedes postular a La Moneda. Al llegar a la candidatura presidencial se juega la **partida de siempre** (campaña y mandato), con tu historia a cuestas.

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
| Concejal | 18 | Ciudadano con derecho a sufragio, enseñanza media, 2 años de residencia en la región, situación militar al día; 4 años; hasta 2 reelecciones sucesivas; concejo de 6, 8 o 10 según electores, elegido por listas | Ley 18.695 arts. 72, 73 y 121; Ley 21.238 | **Jugable** (por listas desde la fase 3) |
| Alcalde | 18 | Lo del concejal + enseñanza media; mayoría simple; 4 años; hasta 2 reelecciones | Ley 18.695 art. 57; Ley 21.238 | **Jugable** |
| Consejero regional | 18 | Ciudadano, mayor de edad, enseñanza media, 2 años de residencia; listas en la provincia; 2 reelecciones | Ley 19.175 art. 31; Ley 21.238 | **Jugable** (fase 2) |
| Gobernador regional | 18 | Ciudadano, enseñanza media, 2 años de residencia; gana quien supera el 40 % o la segunda vuelta; 1 reelección | Ley 19.175 art. 23 bis; CPR art. 111 | **Jugable** (fase 2) |
| Diputado | 21 | Enseñanza media, 2 años de residencia en la región; listas con D'Hondt en el distrito; hasta 2 reelecciones; inhabilidad del art. 57 | CPR arts. 48 y 57; Ley 20.840; Ley 21.238 | **Jugable** (fase 2) |
| Senador | 35 | Enseñanza media; 8 años; 1 reelección; la región vota una elección sí y otra no; inhabilidad del art. 57 | CPR arts. 50 y 57; Ley 21.238 | **Jugable** (fase 2) |
| Subsecretario | — | Colaborador directo del ministro; **nombramiento** y remoción a voluntad del Presidente | CPR art. 32 n.º 7 | **Jugable** (fase 3) |
| Ministro | 21 | Chileno, requisitos de ingreso a la Administración Pública; **nombramiento** del Presidente; la Cámara puede citarlo (interpelación) | CPR arts. 32 n.º 7, 34 y 52 n.º 1 b | **Jugable** (fase 3) |
| Jefe de servicio | — | Concurso del Sistema de Alta Dirección Pública: análisis curricular, nómina y elección de la autoridad; convenio de desempeño | Ley 19.882 | **Jugable** (fase 3) |
| Presidente | 35 | Nacionalidad chilena (art. 10 n.º 1 o 2), ciudadano con derecho a sufragio; 4 años sin reelección inmediata | CPR art. 25 | **Jugable** (partida de siempre) |

Los artículos 25, 34, 48 y 50 se leyeron en el texto de la Constitución actualizado al 7-oct-2025 (copia oficial de la Cámara); los de las leyes 18.695 y 19.175 en su texto refundido en iura.cl, que reproduce Ley Chile. **Verificación (fase 2, 22-dic-2026):** bcn.cl, leychile.cl e iura.cl no estuvieron al alcance del agente (la red del entorno los rechaza), así que la Ley 21.238 y la Ley 21.091 siguen «por contrastar», y las fichas de las leyes 18.695 y 19.175 pasaron a `verificado_contra_texto: false` (se leyeron en iura.cl, no en bcn.cl). Las tres fuentes nuevas (`cpr_art57_inhabilidades`, `cpr_art111_gobernador`, `ley_20640_art18_nominacion`) también quedan sin verificar. Fase 3: seis fuentes nuevas (`cpr_art32_nombramientos`, `cpr_art52_fiscalizacion`, `ley_18575_art56_inhabilidad`, `ley_20880_probidad`, `ley_20720_insolvencia`, `ley_18695_concejo_listas`), todas con `verificado_contra_texto: false` por la misma razón: bcn.cl y leychile.cl no estuvieron al alcance. Simplificaciones: todos los personajes ya terminaron la enseñanza media; no se modela el número real de firmas ni otras inhabilidades que las del art. 57 para el Congreso.

## 4. Qué se guarda

Archivo propio por ranura (`user://carrera.json`, `carrera_2.json`…): **semilla, inicio (nombre, región, familia), huella de `data/carrera_vida.json` y la lista de decisiones** (14 tipos desde la fase 2, versión 2: semestre, estudiar, trabajo, afiliar, decisión, postular, campaña, presidencial, mudarse, renunciar, primaria, votar, comisión y proyecto; **21 desde la fase 3, versión 3**: más nombramiento, interpelación, concurso de Alta Dirección Pública, empresa, elección interna, fundar partido y retirarse; mudarse guarda también el distrito). Un guardado de versión 1 o 2 no se reproduce con la versión 3 (se descarta con aviso, como cualquier guardado incompatible). Al abrir se reproduce exacto (misma semilla + mismas decisiones = misma vida). «Continuar» del menú lo abre. Una partida nueva (de cualquier tipo) lo reemplaza. Al empezar la partida presidencial el archivo de la carrera se borra y la vida pasa al partido de la partida de siempre, que se guarda como siempre.

## 5. Plan por fases

| Fase | Contenido | Estado |
|---|---|---|
| **1 (hecha)** | Inicio a los 18, estudios con notas y financiamiento, 10 trabajos, militancia, 7 focos, 17 eventos, concejal y alcalde con campaña de 4 semanas, cargo con focos propios y reelección, salto a presidente con personaje y bonos, historia, guardado reproducible, 390 px, inglés completo | Rama `r15-carrera` |
| **2 (hecha)** | Consejero regional, gobernador (segunda vuelta del 40 %), diputado y senador (listas con D'Hondt de `EleccionParlamentaria`), primarias (Ley 20.640), inhabilidad del art. 57, red de contactos con nombre, rival, 28 eventos nuevos que se recuerdan (45 en total), votaciones en sala, comisión y moción, proyecto regional, magíster, cambio de región con residencia de 2 años, historia por capítulos | Rama `r15-carrera` (§8) |
| **3 (hecha)** | Gobiernos ficticios con presidente de un bloque; subsecretario y ministro por nombramiento (oferta, focos, proyecto del ministerio, interpelación, salida por confianza, ajuste o crisis); jefatura de servicio por concurso de Alta Dirección Pública; ascensos, emprendimiento y puertas giratorias; vicepresidencia y presidencia del partido por elección interna; partido propio con firmas; retiro con epílogo y 24 logros de la vida; herencia en la partida presidencial; concejal por listas; distritos al mudarte | Rama `r15c-carrera` (§9) |
| 4 | Volver a la carrera tras el mandato (senador vitalicio no existe desde 2005: exsenador, expresidente activo), arte de las escenas de vida, «jugar» el gabinete desde dentro con decisiones semanales | Por hacer (el tutorial, hecho: `carrera_guia.gd`, 29-dic-2026) |
| Enganche | Las épocas históricas y «jugar como» figuras reales fallecidas son del hilo del editor de escenarios: la carrera podrá partir en otra época leyendo un campo `epoca` del inicio (calendario y cargos de ese tiempo). No incluido aquí. | Del hilo del editor |

## 6. Dónde está el código

`data/carrera_vida.json` (todo número y texto), `sim/carrera_vida.gd` (vida civil), `sim/carrera_politica.gd` (requisitos, primarias, campaña, elección, renuncia), `sim/carrera_listas.gd` (listas con D'Hondt y segunda vuelta), `sim/carrera_red.gd` (contactos, desgaste, residencia, rival), `sim/carrera_eventos.gd` (sorteo y decisiones), `sim/carrera_mandato.gd` (Congreso y gobierno regional), `sim/carrera_presidencia.gd` (salto a la partida de siempre), `sim/carrera_guardado.gd` (validación y reproducción), `game/pantallas/pantalla_carrera.gd`, `game/componentes/carrera_tarjetas.gd`, `carrera_hojas.gd`, `carrera_hojas_cargo.gd`, `carrera_textos.gd`, `carrera_historia.gd` y `flujo_carrera.gd`; pruebas `tests/test_carrera_vida.gd`, `tests/test_carrera_fase2.gd` y `tests/test_carrera_ui.gd`; capturas `tests/captura_carrera.gd` y `tests/captura_carrera_fase2.gd`. Fase 3: `sim/carrera_gobierno.gd` (gobiernos, ofertas, gestión, interpelación, salida), `sim/carrera_adp.gd`, `sim/carrera_privado.gd`, `sim/carrera_partido.gd`, `sim/carrera_epilogo.gd`, `sim/carrera_herencia.gd`, `sim/carrera_ciclo.gd` (enganche de todo eso al semestre); `game/componentes/carrera_tarjetas_vida.gd`, `carrera_hojas_vida.gd` y `carrera_historia3.gd`; prueba `tests/test_carrera_fase3.gd`; capturas `tests/captura_carrera_fase3.gd`.

## 8. Fase 2 (22-dic-2026): la política de verdad

**Elecciones con su sistema real** (fuentes en `data/fuentes.json`; votos, listas y rivales ilustrativos):

| Cargo | Cuándo | Cómo se gana en el juego |
|---|---|---|
| Concejal | Municipales | Umbral de votos (ilustrativo, 11,5 %) |
| Alcalde | Municipales | Mayoría simple contra el rival principal (más fuerte si es *tu* rival) |
| Consejero regional | Municipales y regionales (juntas desde 2024) | Lista contra 3 listas rivales, D'Hondt en tu provincia (4 a 8 escaños ilustrativos) y, dentro de la lista, entran los más votados |
| Gobernador regional | Municipales y regionales | 4 candidaturas; gana quien llega al 40 %; si nadie, **segunda vuelta** de 2 semanas entre los dos primeros (art. 111) |
| Diputado | Presidencial y parlamentarias | Lista en tu **distrito real** (28 distritos y sus escaños de la Ley 20.840), D'Hondt y puesto dentro de la lista |
| Senador | Presidencial y parlamentarias | Lista en tu región (sus senadores reales), solo si a tu región le toca renovar (mitades alternadas como en `leyes.json › congreso_electo`) |

**Tu lista:** si militas, el pacto de tu partido ficticio (su tamaño en la Cámara × 2,2 y un bono en su región fuerte); si no, una lista de independientes. Tu fuerza personal (reputación, red, campaña, contactos, arraigo y ser titular) arrastra votos a la lista y decide tu puesto entre tus compañeros (hasta un candidato más que escaños, Ley 18.700 art. 4).

**Requisitos nuevos que sí se cumplen:** 2 años de residencia en la región (concejal, alcalde, consejero, gobernador y diputado; senador no), **inhabilidad del art. 57**: quien fue alcalde, concejal, consejero o gobernador regional dentro del año anterior no puede ir al Congreso (hay que **renunciar** a tiempo: a más tardar el primer semestre del año de las municipales), primarias perdidas, mitad del Senado y límites de reelección.

**Primarias (Ley 20.640):** si tu partido no te nomina directo (te falta apoyo) pero tienes al menos la mitad del que pide, vas a primarias (alcalde, gobernador, diputado, senador y Presidente). Ganarla inscribe la candidatura; perderla te deja fuera de ese cargo en esa elección. Un operador de partido cercano suma.

**Red de contactos con nombre** (personas ficticias): mentoría (baja el apoyo que necesitas para la nominación), dirigente social (rinde en lo local y se pierde si te mudas), empresario (aportes legales a tus campañas… y favores que pide), periodista (suma votos y amortigua los golpes a tu reputación), operador de partido (primarias y listas) y académico (Congreso y región). Cada uno tiene un **vínculo** de 0 a 100 que baja cada semestre si no lo cultivas («Hacer contactos»); lo que suman en cada elección tiene tope y se ve en la campaña («Tu red suma…»). Llegan por tu foco, tu trabajo, tu título y tus decisiones. Hasta 8.

**Desgaste:** la reputación sobre 30, la red y el apoyo del partido se pierden de a poco si no se cuidan. **Lastres:** las marcas abiertas (aporte irregular, nepotismo, viaje pagado por un gremio, guerra sucia, la foto que pediste borrar) restan votos hasta que se aclaran.

**Rival de generación:** aparece con tu primera candidatura, de otro partido ficticio, con nombre; compite contigo en alcaldía, gobernación y listas; si le ganas se debilita, si te gana se fortalece y se queda con el cargo. Tiene eventos propios (dossier, tregua).

**Eventos (45, 28 nuevos):** familia (padres mayores, el colegio de tus hijos, una conversación pendiente, separación), salud (agotamiento, un aviso del corazón), dinero (herencia, el amigo en apuros que vuelve, la inversión «segura»), ética (el aporte sin boleta que llega a la fiscalía, el pariente contratado que llega a Contraloría, el viaje pagado que sale a la luz, la foto que vuelve), mentores (te ven pasta, «no te apures», tu mentor en problemas), rival, mudanza (afuerino) y de cada cargo (emergencia hídrica, reparto del FNDR, acusación constitucional, la bancada pasa la cuenta). **Las decisiones dejan marcas que abren eventos años después**, y los textos nombran a tus contactos y a tu rival.

**En el cargo (2 a 4 focos por semestre):** consejero (fondos para tu provincia, fiscalizar, comisiones); gobernador (empujar tu proyecto, negociar con el consejo, atraer inversión, gira) con un **proyecto emblemático** (8 posibles: hospital, agua rural, tren regional…) que se inaugura al completar su avance, más rápido con el **consejo regional** a favor; diputado y senador (legislar tu moción, fiscalizar, semana distrital, trabajo de bancada) con una **votación en sala cada semestre** (16 proyectos genéricos: a favor, en contra o abstención; tu bancada vota según la ideología de tu partido; ir contra ella cuesta apoyo y dos veces te marca como díscolo) y una **comisión** que acelera tu **moción**, que puede llegar a ser ley.

**Cambio de región:** cuesta plata y bienestar, conservas el 60 % de la red, pierdes los contactos locales y el trabajo y el plazo de residencia parte de cero. No se puede con un cargo electo.

**Magíster en políticas públicas** (pide un título profesional) y contacto académico al titularte.

**«Tu historia»:** resumen de la vida (títulos, cargos, leyes, obras, votos, contactos, rival) y hechos por capítulos de edad (los años de formación, los primeros pasos, la madurez política, la trayectoria, el legado).

**Balance (bots de `tests/test_carrera_fase2.gd`, 40 vidas por camino):** diputado se logra en 40 de 40 vidas, casi siempre a los 31 (56 % de las candidaturas a diputado se ganan); senador en 31 de 40, entre los 35 y los 63 (32 %); gobernador en 40 de 40, entre los 26 y los 50 (49 %). Concejal sigue siendo la puerta fácil (39 de 40); en la fase 3 pasa a listas y deja de serlo (§9).

**Salto a la presidencia:** gobernador cuenta como trayectoria «de terreno» (alcalde), diputado y senador como «diputado»; bonos por cargo: consejero 1,0, gobernador 2,5, diputado 2,0, senador 3,0 (tope ±3 igual que antes).


## 9. Fase 3 (22-dic-2026): el Estado por dentro, la empresa, el partido y el final de la vida

**Gobiernos ficticios.** Cada elección presidencial de tu vida (cada 4 años, la primera a tus 20) elige a un **presidente ficticio** con nombre, partido y bloque (Bloque de la Aurora 45 %, Frente del Roble 30 %, Bloque del Faro 25 %; con 60 % de probabilidad el bloque cambia). Su **aprobación** parte en 56 y baja de a poco con ruido. Todo sale de la semilla: misma vida, mismos presidentes. Los políticos reales no aparecen.

**Subsecretario y ministro (por nombramiento, CPR art. 32 n.º 7).** No se postula: al asumir cada gobierno y en el ajuste de gabinete de mitad de periodo, La Moneda te puede llamar. Cuenta tu **perfil para el gobierno** (reputación, red, apoyo del partido, cargos y títulos, tu mentor y tu operador, ser del bloque, haber sido díscolo, tus marcas abiertas y presidir tu partido). Desde 50 te pueden ofrecer una subsecretaría (60 %), desde 70 un ministerio (35 %); si militas en la oposición es casi imposible, y como independiente solo con un perfil muy bueno. La oferta llega como tarjeta dorada («Te llama … desde La Moneda»): aceptas (dedicación exclusiva: dejas tu trabajo o tu cargo) o rechazas (cuesta apoyo del partido). Hay 12 carteras reales; la cartera se elige por afinidad con tu título.
- **En el cargo:** focos propios (la agenda del ministerio, gestión, coordinación, Congreso, terreno). El ministro empuja un **proyecto de ley del ministerio** que puede llegar a ser ley; la **confianza de La Moneda** sube y baja con tu gestión.
- **Interpelación (CPR art. 52 n.º 1 b):** un tercio de los diputados te cita a la sala (12 % por semestre, más si tu gestión es baja). Respondes con datos (rinde si tu gestión es buena), contraatacas (tu partido lo celebra; si sale mal, sale muy mal) o reconoces errores (seguro, pero La Moneda lo anota).
- **Salida:** si la confianza baja de 30 te pueden pedir la renuncia; en el ajuste puedes salir si tu gestión es floja; en una crisis (aprobación bajo 32) el gabinete se renueva; con el gobierno nuevo te vas. Ser ministro o subsecretario inhabilita para el Congreso igual que el art. 57.

**Alta Dirección Pública (Ley 19.882), sin militancia.** Tres concursos abiertos por semestre en 9 servicios reales (Superintendencia de Salud, Sernac, Sernapesca, SAG, Fonasa, INE, Junaeb, Dirección del Trabajo, Sence). Pide 6 semestres de experiencia profesional. Tu **puntaje de mérito** (títulos, experiencia, reputación, gestión, cargos, con ruido) debe llegar a 68 para quedar en la **nómina**; luego la autoridad elige (45 %, algo más si eres de su bloque). Como jefe de servicio cumples un **convenio de desempeño**: si al final de tu periodo estás bajo 55 no te renuevan. Bots: 15 % de las postulaciones se ganan; con paciencia 40 de 40 perfiles técnicos llegan a dirigir un servicio.

**Sector privado más profundo.** Ascensos por desempeño (jefatura y gerencia, o su par en lo público y lo social) tras 6 y 8 semestres en cada nivel, con sueldo ×1,4 y ×1,9. **Emprendimiento**: tu empresa crece si inviertes tus ahorros (micro → pequeña 4 M, → mediana 12 M, → grande 30 M; 30 % de éxito más tu red y reputación), tiene crisis propias y se **vende** (25, 80 o 200 M ilustrativos; la micro no se vende). Tres trabajos nuevos: director en una empresa del sector que fiscalizabas, consultor de asuntos públicos (lobby) e investigación en un centro de estudios.

**Puertas giratorias con costo real.** Quien deja un cargo que fiscaliza un sector (ministro, subsecretario o jefe de un servicio regulador) **no puede** trabajar para empresas fiscalizadas por su organismo hasta seis meses después (Ley 18.575 art. 56, `ley_18575_art56_inhabilidad`). Después es legal pero queda la marca «puerta giratoria» (−6 de reputación), que abre eventos (la prensa revisa tu paso al directorio, el conflicto de interés sale a la luz) y un esqueleto en la partida presidencial. El lobby sin registro (Ley 20.730) es otra marca; la declaración de intereses (Ley 20.880) aparece en los eventos.

**Dentro del partido (Ley 18.603).** Elección interna cada dos años, en el segundo semestre. **Vicepresidencia** (2 años de militancia y 40 de apoyo) y **presidencia** (4 años y 60 de apoyo); votan los militantes: cuentan tu apoyo, tu red, tu reputación, tu operador y haber estado en la directiva, con ruido. La vicepresidencia baja en 8 el apoyo que necesitas para que te nominen; la presidencia lo baja en 20 y suma votos a tu lista. Bots: 8 de 20 militantes llegan a presidir su partido.

**Partido propio.** Desde los 25, con red 55 y reputación 45, pagas 3 M y eliges **nombre, sigla y orientación** (de izquierda a derecha: decide cómo vota tu bancada). Juntas firmas semestre a semestre (más rápido con el foco «Juntar firmas para tu partido») hasta 100; entonces el Servel lo inscribe, lo presides y tu lista pesa según tu reputación, tus leyes y tus cargos (2 a 25 escaños ilustrativos en el cálculo de listas). La crisis de tu partido no aparece si el partido es tuyo.

**Retiro, epílogo y logros de la vida.** Desde la hoja **Retiro** te retiras cuando quieras (no hay vuelta atrás). La vida termina con un **epílogo** con destino (13 posibles: expresidente, exministro, senador de larga trayectoria, alcalde recordado, figura de partido, servidor público, empresario, «una vida que también cuenta»…) y **24 logros de la vida** (con cartón, primer escaño, al gabinete, por mérito, de la micro a la grande, el duelo de tu generación, hoja limpia, todo terreno, hasta La Moneda, mandato cumplido; algunos secretos, como la puerta giratoria). Quedan en la colección (menú › Finales y logros, sección aparte de los logros de gobierno, que no cambian). Si llegas a la presidencia, la pantalla final de la partida suma la sección de tu vida con el destino según cómo terminó el gobierno (mandato cumplido → expresidente; caída → «Presidente por un tiempo»). Con trucos activos no se registran logros.

**Herencia en la partida presidencial (reproducible).** Al inscribir la candidatura la vida queda escrita en el partido de la partida (`partido.personaje` y `partido.vida`, que se guardan con ella; los datos de la carrera pueden cambiar sin romper partidas): tus contactos (mentor, empresario, periodista, operador) pasan a ser las **figuras de tu entorno** con su nombre y un vínculo según cuánto los cultivaste; tus **marcas abiertas** (aporte sin boleta, pariente contratado, viaje pagado, guerra sucia, foto borrada, puerta giratoria, lobby sin registro) son **esqueletos en el clóset** que pueden salir en el gobierno; tu reputación es la reputación inicial de tu personaje; tu **rival de generación** es tu contendor en el debate televisado (más fuerte si te ganó a menudo); presidir tu partido suma cohesión inicial; ministro y subsecretario cuentan como trayectoria «ministro» (bono 3,0 y 1,5; jefe de servicio 1,0). La partida de siempre sin carrera no cambia: las pruebas de oro, determinismo y la partida de muestra dan el mismo resultado que antes.

**Arreglos.** **Concejal por listas** (Ley 18.695): el concejo tiene 6, 8 o 10 concejales según la comuna, se reparten con D'Hondt entre tu lista y las rivales y, dentro de la lista, entran los más votados (antes era un umbral fijo y el bot ganaba en 39 de 40 vidas). Ahora se gana **51 % de las candidaturas** a concejal (40 de 79 en 40 vidas); la mayoría de las vidas llega igual, pero después de perder alguna. **Distrito al mudarte**: al cambiar de región eliges distrito entre los reales de esa región (Valparaíso: 6 y 7; Santiago: 8 a 14…), y dentro de tu región puedes cambiar de distrito a mitad de costo sin perder tu residencia.

**Balance (bots de `tests/test_carrera_fase3.gd`, 40 vidas por camino):** militantes del bloque más grande que aceptan ofertas: subsecretario 23 de 40, ministro 23 de 40, 57 interpelaciones; perfiles técnicos sin militar: 40 de 40 dirigen un servicio, con 87 concursos ganados de 575 (15 %); sector privado: gerencia 15 de 20, empresa mediana o grande 18 de 20; partido: presidencia 8 de 20; el fundador inscribe su partido. Cifras ilustrativas; los números están en `data/carrera_vida.json` (gobierno, adp, ascensos, empresa, puertas, partido_interno, partido_propio, logros, epilogo, herencia, concejo).

**Fuentes nuevas** (todas `verificado_contra_texto: false`, bcn.cl y leychile.cl no estuvieron al alcance): CPR art. 32 n.º 7 (nombramientos), CPR art. 52 n.º 1 b (interpelación), Ley 18.575 art. 56 (inhabilidad post-cargo), Ley 20.880 (probidad e intereses), Ley 20.720 (insolvencia, para la crisis de tu empresa) y Ley 18.695 (concejo por listas). Las de la Alta Dirección Pública (Ley 19.882), lobby (Ley 20.730) y partidos (Ley 18.603) ya estaban en `data/fuentes.json`.
