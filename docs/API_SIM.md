# API de `sim/` (generado)

Índice de las funciones públicas de `sim/` con su documentación. Generado con `python3 tools/generar_api.py`; no editar a mano. Visión de conjunto y dependencias: `docs/ARQUITECTURA_SIM.md`.

## `ActaLegado` (`sim/acta_legado.gd`)

- `static armar(m: MotorTurno) -> Dictionary` — Acta del gobierno que está cerrando (etapa fin_mandato o crisis). {} en cualquier otra etapa.
- `static guardar(m: MotorTurno) -> void` — Anota el acta del gobierno que se cierra (si es un gobierno) en estado.extra.actas_legado. Lo llama MotorMandato al seguir la carrera.
- `static ultima(estado: EstadoSimulacion) -> Dictionary` — Acta del último gobierno cerrado de la carrera ({} si no hay).
- `static obras_por_region(acta: Dictionary) -> Dictionary` — {región: obras terminadas} de un acta (para el mapa y las obras recordadas).

## `AgendasElenco` (`sim/agendas_elenco.gd`)

- `cargar(elenco: Variant) -> void` — Lee el elenco y suma al catálogo de eventos del motor uno por cada agenda con tipo conocido (sin sección en leyes, no suma nada).
- `static nombre_corto(nombre: String) -> String` — Nombre para los títulos: sin el segundo apellido (cuatro palabras o más, o tres sin tratamiento como «Don»).
- `personaje(id: String) -> Dictionary` — Ficha de un personaje del elenco ampliado ({} si no existe).
- `evento_de(evento_id: String) -> Dictionary` — Evento armado de una agenda ({} si el id no es de una agenda).
- `agendas() -> Array[Dictionary]` — [{evento, pid, tipo, avance, umbral, disparada}] de todas las agendas (para la interfaz y las pruebas).
- `eventos_semana(ocurridos: Array) -> Array[Dictionary]` — Avanza las agendas y, si hay cupo y ninguna otra decisión esta semana, dispara la más madura (avanzar + disparar).
- `avanzar() -> void` — Cada semana de gobierno (sim/ritmo_eventos.gd la llama aunque esa semana no haya cupo): avanza las agendas aún no disparadas.
- `disparar(ocurridos: Array, empuje := false) -> Array[Dictionary]` — Con el cupo de la semana (sim/ritmo_eventos.gd): si hay cupo propio y ninguna otra decisión esta semana, dispara la agenda más madura.
- `empujar(pid: String, tipo: String, puntos: int) -> bool` — Suma `puntos` al avance de la agenda `tipo` del personaje (tipos con «empuje», avance 0: los mueven AutoridadesEstado y
- `linea(pid: String, situacion: String, sal: String = "") -> String` — Una línea del banco `situacion` del personaje, elegida con la semilla y `sal` (misma partida, misma línea). "" si no hay.
- `reaccion(evento_id: String, idx: int) -> Dictionary` — Lo que dice el personaje tras tu respuesta a su agenda: {quien, cargo, grupo, retrato, texto, emocion, gesto} ({} si no es una agenda).

## `AgendasEventos` (`sim/agendas_eventos.gd`)

- `static armar(_ag: AgendasElenco, personajes: Array, cfg: Dictionary) -> Array` — [eventos (en el orden del archivo), agendas [{evento, pid, tipo}]] del elenco `personajes` con la sección `cfg`.

## `AmbicionPromesas` (`sim/ambicion_promesas.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — balance que antes). Cifras en data/leyes.json › promesas_ambicion. La elección es una entrada «ext» del módulo «cmpd».
- `static nivel(m: MotorTurno) -> String` — Ambición vigente para las promesas nuevas.
- `static mult_aprobacion(m: MotorTurno) -> float` — Cuánto rinde en aprobación una promesa nueva (1 sin la sección).
- `static peso_pendientes(m: MotorTurno) -> float` — Promesas pendientes contadas con el costo de su ambición (una mediana pesa 1; sin la sección, el número de pendientes).
- `static fijar(m: MotorTurno, n: String) -> Dictionary` — Cambia la ambición de las promesas que vienen. Solo en campaña y con un nivel conocido.

## `AnalisisLinea` (`sim/analisis_linea.gd`)

- `metros(a: Vector2, b: Vector2) -> float` — Distancia en metros entre dos puntos del plano.
- `static puntos_de(lista: Array) -> PackedVector2Array` — Lista [[x, y], …] del guardado o de los datos como puntos.
- `red(propias: Array) -> Dictionary` — La red con que se compara una línea nueva: la real más las líneas del jugador (abiertas o en obras) y sus ampliaciones. Se arma una vez
- `calles() -> RedCalles` — La red de calles, armada la primera vez que se pide un recorrido.
- `static simplificar(pts: PackedVector2Array, tol: float) -> PackedVector2Array` — Douglas-Peucker: quita los puntos a menos de `tol` de la recta entre los que quedan.
- `recorrido(ps: PackedVector2Array, modo: String) -> Dictionary` — Une las estaciones en orden, con las curvas que ese tipo puede tomar: {tramos: [puntos por tramo, sin curvas], pts, km, km_tramos, expro,
- `analizar(ps: PackedVector2Array, modo: String, la_red: Dictionary, propia: String = "") -> Dictionary` — Todo lo que se puede saber de la línea antes de aprobarla. `propia`: la línea que se amplía (no cuenta como combinación ni superposición).
- `caben(a: Dictionary, cap_hora: float) -> void` — Viajes al día según cuánta gente cabe en la hora punta: con más demanda que cupo, el resto se queda abajo.
- `rechazo(expro: int) -> String` — Cuánto se oponen los vecinos a esas expropiaciones.
- `sube_cerro(a: Dictionary) -> bool` — ¿Pasa por arriba de un cerro un tipo que va en la superficie, o deja ahí una estación (desde donde otra línea o una ampliación seguiría)?
- `a_quien(ps: PackedVector2Array, modo: String, cubre: PackedFloat32Array) -> Dictionary` — A quién le sirve, para pintarlo en el mapa: {celda: Vector2(habitantes sin otra estación cerca, habitantes que ya tenían)}.
- `comuna_en(q: Vector2) -> int` — Índice de la comuna de ese punto en geo › comunas; -1 fuera de todas.
- `tramo_de(pts: PackedVector2Array, est: PackedVector2Array, p: Vector2) -> int` — Entre qué estaciones seguidas queda un punto del recorrido: 0 es entre la primera y la segunda.
- `atrae(p: Vector2, radio: float, cubre: PackedFloat32Array) -> float` — Viajes al día que saldrían de una estación ahí, contando solo a quien no tiene otra cerca.
- `cruces_de(pts: PackedVector2Array) -> Array` — Dónde ese recorrido cruza el río, en orden: [[tramo entre dos puntos, lugar]…].
- `juicio(a: Dictionary) -> Dictionary` — Nota y observaciones (JuicioLinea.juzgar) de un análisis que ya trae el costo final.
- `referencia(modo: String) -> Dictionary` — La obra real con que se compara el costo por km de ese modo.

## `ArcosPersonajes` (`sim/arcos_personajes.gd`)

- `marcar_escandalo(id: String) -> void` — Un escándalo del ministro (al jugar o delegar una carta) deja su arco de escándalo por abrir.
- `pendiente() -> Dictionary` — Arco abierto esperando tu respuesta: {id, pj, arco, vence, ops} o {}.
- `vividos(id: String) -> Array` — Arcos que el personaje ya vivió en este gobierno.
- `amanecer(buscar: bool) -> void` — Cada semana vence el arco abierto si pasó su plazo (opción por defecto); con `buscar` (semanas de pase) abre uno nuevo si toca.
- `eventos_semana() -> Array[Dictionary]` — Avisos abiertos esta semana; se entregan una vez.
- `decidir(evento_id: String, idx: int) -> Dictionary` — Tu respuesta a un arco abierto: aplica la opción y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta a un arco.

## `AutoridadesEstado` (`sim/autoridades_estado.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › autoridades_estado ({} si no existe: el módulo queda apagado).
- `jefes() -> Array[Dictionary]` — Fichas del elenco ampliado de los jefes de instituciones (grupo «instituciones»), en el orden del archivo.
- `jefe_de(institucion: String) -> Dictionary` — Ficha del jefe de una institución de data/instituciones.json ({} si el elenco no trae uno).
- `vestir(r: Dictionary) -> void` — Evento de agenda ya armado (AgendasElenco.disparar): si nombraste a otra persona al frente de la institución del jefe
- `titulo(evt: Dictionary) -> String` — Título del evento de agenda con el nombre de quien hoy encabeza la institución (el del catálogo si sigue el del elenco). Lo usa
- `vestir_reaccion(re: Dictionary, sit: String) -> void` — La reacción tras tu respuesta (AgendasElenco.reaccion) también la dice quien nombraste, con la línea de voz_nombrado › reaccion.
- `frase(cr: Dictionary) -> String` — Lo que dice quien nombraste (Nombramientos.cara): la frase de su ficha de la quina o, por perfil, la de voz_nombrado › frases.
- `amanecer() -> void` — Cada `cada_semanas` de gobierno, desde `semana_minima`: lee el registro nuevo y empuja las agendas de las reglas que se cumplen.
- `vista() -> Array[Dictionary]` — Solo salida, para la vista «Instituciones»: [{id, nombre, rol, institucion, retrato, animo, relacion, lealtad, competencia, rasgo,
- `cifras() -> Dictionary` — Solo salida: la escala real del Estado que modela la partida, contada desde los datos (para la vista «Instituciones» y las

## `AvisosAsesores` (`sim/avisos_asesores.gd`)

- `pendientes() -> Array[Dictionary]` — Todos los proyectos propios que merecen aviso, el más urgente primero: [{tipo, texto, accion, idx|carta_id, peso}].
- `de_la_semana() -> Array[Dictionary]` — Avisos de esta semana (hasta el tope), cada uno con el asesor que lo da: [{asesor, texto, tipo, ...}]. Vacío sin asesores.

## `BalanceCampana` (`sim/balance_campana.gd`)

- `static filas(m: MotorTurno) -> Array[Dictionary]` — En orden: {tipo, sem, region, puntos, en_region, mal, tope, id, titulo, opcion, propia}. `tipo`: «spot», «terreno», «debate», «maquinaria»,
- `static total(m: MotorTurno) -> float` — Lo que tu campaña dejó para el día de la elección (el mismo número de la pantalla).
- `static extremos(m: MotorTurno) -> Dictionary` — {mejor, peor} entre lo que decidiste en la campaña. «mejor» falta si nada sumó votos; «peor», si hiciste una sola cosa y sumó; {} si nada.

## `Bancadas` (`sim/bancadas.gd`)

- `cfg() -> Dictionary` — leyes.json › bancadas ({} si no hay sección).
- `activo() -> bool` — ¿Hay bancadas negociables en esta partida?
- `oferta(id: String) -> Dictionary` — Definición de una oferta ({} si no existe).
- `memoria(bid: String) -> Dictionary` — Lo que una bancada recuerda de ti: {conf, ap (apetito vigente), rotas, ok}. Solo lectura.
- `cupo_libre(oferta_id: String) -> int` — Cargos de ese tipo que aún puedes repartir en este gobierno (-1 = sin cupo: obras y cambios).
- `usar_cupo(oferta_id: String, n: int) -> int` — Gasta hasta `n` cargos de un tipo (la coalición los usa al ceder cupos regionales); devuelve cuántos gastó.
- `lista() -> Array[Dictionary]` — Bancadas de hoy (sin la propia): [{id, sigla, nombre, aliado, rencor, lider, region}] en el orden de los datos.
- `static repartir(total: int, pesos: Array) -> Array[int]` — Reparte `total` en enteros proporcionales a `pesos` (resto mayor; empates por orden).
- `inclinacion(bid: String, categoria: String) -> float` — Cuánto se inclina una bancada a votar contigo en un proyecto de esa categoría (-1 a 1, se suma al apoyo base). Solo lectura.
- `proyeccion(carta_id: String, camara: bool) -> Dictionary` — Votos esperados por bancada en una cámara para un proyecto en trámite (sin azar): {total, minimo, si, propios, filas:
- `asientos_de(bs: Array[Dictionary], camara: bool, resto: int) -> Array[int]` — Escaños de cada bancada de `bs` en una cámara: los `resto` que no son tuyos, en proporción a sus escaños en los datos.
- `proyecto(carta_id: String) -> Dictionary` — Proyecto en trámite de esa carta (agenda legislativa o ley de la mano), o {}.
- `recargo(p: Dictionary) -> float` — Fracción de cada cámara que la urgencia le resta al proyecto (solo los de la agenda llevan urgencia).
- `negociables() -> Array[Dictionary]` — Proyectos que todavía van a votación: [{carta_id, titulo, camara (la próxima que vota)}]. Solo lectura.
- `costos(oferta_id: String, bid: String) -> Dictionary` — Costo de una oferta a esa bancada, con su apetito: {capital, cohesion, aprobacion, fiscal} (positivos = lo que pierdes).
- `ganancia(carta_id: String, bid: String, oferta_id: String) -> Array[int]` — Votos que ganarías con esa oferta: [diputados, senadores]. Solo lectura.
- `verificar(carta_id: String, bid: String, oferta_id: String) -> Dictionary` — ¿Se puede hacer esa oferta ahora? {ok, costos, ganancia} o {ok: false, razon}.
- `negociar(carta_id: String, bid: String, oferta_id: String) -> Dictionary` — Hace la oferta: paga sus costos, suma los votos al proyecto y deja la promesa o el cargo. {ok, ganancia, costos} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «bancadas».
- `promesas() -> Array` — Obras prometidas aún vigentes: [{b, region, vence, costo, carta}]. Solo lectura.
- `amanecer() -> void` — Cada semana de gobierno (solo si hay promesas): las obras que vencen se pagan de la caja o se rompen.
- `eventos_semana() -> Array[Dictionary]` — Paso 2 (tienen fecha): un aviso por cada obra prometida que venció esta semana, dicho por la jefatura de esa bancada.
- `static nombre_region(_m: MotorTurno, id: String) -> String` — Nombre legible de una región ("su región" si no existe).
- `personaje(bid: String) -> Dictionary` — Jefatura de una bancada para la cabecera de un evento: {id, nombre, rol, grupo, retrato}.

## `BancoCentral` (`sim/banco_central.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › banco_central ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Hay Banco Central con decisiones en esta partida? Solo en gobierno, con el módulo encendido y la economía cargada.
- `estado() -> Dictionary` — Estado del módulo (solo lectura: {} si aún no empezó).
- `sesgo() -> float` — Sesgo del Consejo de −1 (palomas) a 1 (halcones): el promedio de sus perfiles.
- `neutral() -> float` — Tasa neutral: la media de la tasa en la economía (leyes.json › economia › indicadores).
- `semanas_para_reunion() -> int` — Semanas que faltan para la próxima decisión de tasa (con el informe trimestral).
- `paso_regla() -> float` — Cambio de tasa que decidiría hoy el Consejo (múltiplo del paso, acotado; sin la presión): solo lectura.
- `paso_con_presion(paso: float) -> float` — La presión pública en curso: un Consejo de palomas cede un paso; uno técnico o halcón sube otro para mostrar su independencia.
- `verificar(accion: String, perfil: String = "") -> Dictionary` — ¿Se puede `accion` (reunion, presion, ancla, nombrar) ahora? {ok, razon}.
- `decidir(accion: String, perfil: String = "") -> Dictionary` — Reunión reservada, presión pública, ancla fiscal o nombrar consejero (entrada «ext»). {ok, razon, ...}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo.
- `prob_senado() -> float` — Probabilidad (0 a 1) de que el Senado dé su acuerdo al consejero que propongas hoy (sin azar).
- `amanecer() -> void` — Cada semana de gobierno: gasto de la semana → expectativas → inflación; ancla fiscal; efecto de la tasa; reunión de tasa con el

## `BitacoraLegado` (`sim/bitacora_legado.gd`)

- `static foto(m: MotorTurno) -> Dictionary` — Valores de hoy de los indicadores del estado que el informe sigue (y de los índices sociales que estén en el estado).
- `static amanecer(m: MotorTurno) -> void` — Cada semana de gobierno: al asumir abre la bitácora del periodo; cada `cada_semanas` anota una foto.
- `static informe(m: MotorTurno) -> Dictionary` — {indices: [{id, nombre, unidad, area, bueno_si_sube, inicio, fin, serie, suben y bajan: [{origen, delta, veces}]}], areas: {area: [ids de carta]},

## `CadenaNacional` (`sim/cadena_nacional.gd`)

- `cfg() -> Dictionary` — leyes.json › cadena_debates › cadena ({} si no hay sección o está apagada).
- `activo() -> bool` — ¿Hay cadena nacional en esta partida?
- `tema(id: String) -> Dictionary` — Datos de un tema ({} si no existe).
- `tono(id: String) -> Dictionary` — Datos de un tono ({} si no existe).
- `cierre(id: String) -> Dictionary` — Datos de un cierre ({} si no existe).
- `oportunidad() -> Dictionary` — Cadena ofrecida por el país y aún vigente: {motivo, ref, sem, vence} ({} si no hay).
- `motivo() -> String` — «propia» o el motivo de la oportunidad vigente («crisis», «cuenta_publica», «ley»).
- `espera() -> int` — Semanas que faltan para poder pedir una cadena propia (0 = ya se puede).
- `temas() -> Array[Dictionary]` — Temas que se pueden elegir ahora: los generales y los del motivo vigente (primero estos).
- `verificar() -> Dictionary` — ¿Se puede hablar en cadena nacional ahora? {ok, motivo, costo, gratis} o {ok: false, razon[, semanas]}.
- `fatiga() -> float` — Multiplicador por cadenas recientes: fatiga^n con n las cadenas de las últimas ventana_fatiga semanas.
- `vista(tema_id: String, tono_id: String, cierre_id: String) -> Dictionary` — Lo que se espera del discurso antes de darlo: {ok, aprob, riesgo, mal, sectores: {sector: delta}, efectos, regiones: {perfil: extra}}
- `emitir(tema_id: String, tono_id: String, cierre_id: String) -> Dictionary` — Da el discurso: {ok, salio_mal, delta, motivo, cambios: [{sector, nombre, delta, antes, despues}], reacciones, regiones} o
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «cadena».
- `eventos_semana(ocurridos: Array) -> Array[Dictionary]` — Paso 2 del turno (al final): si esta semana hubo una crisis, la Cuenta Pública o una promesa hecha ley, el país te ofrece la

## `CampanaDecisiones` (`sim/campana_decisiones.gd`)

- `cfg() -> Dictionary` — Verdadero si la campaña de la ronda 9 tiene datos.
- `activo() -> bool` — Verdadero si la campaña de la ronda 9 tiene datos.
- `sumar(fuente: String, nacional: float, region := "", regional := 0.0) -> Dictionary` — Suma huella (con topes). Devuelve lo que de verdad sumó: {nac, reg}.
- `nacional() -> float` — Huella por región de la campaña en curso.
- `regional() -> Dictionary` — Huella por región de la campaña en curso.
- `equivalente_nacional() -> float` — La huella regional llevada a puntos nacionales (ponderada por población).
- `aprobacion_con_huella(apr: Dictionary) -> Dictionary` — Aprobación regional para la elección con la huella de cada región sumada (copia; la del estado no cambia).
- `ajuste_voto() -> float` — Lo que se suma al voto nacional el día de la elección: huella nacional + peso del rival + dificultad de la campaña.
- `ajuste_encuesta() -> float` — La encuesta ya refleja la huella (nacional y regional) y el rival.
- `voto_dificultad() -> float` — Puntos de voto de la dificultad en la campaña (campana_r9.dificultad_campana; 0 si la dificultad no trae).
- `historial() -> Array` — Lo que dejó huella en esta campaña, en orden.
- `rival() -> Dictionary` — Rival de esta campaña: uno de campana_r9.rivales elegido con la semilla y el ciclo ({} si no hay lista). §R15c: si vienes del modo
- `fondo_factor() -> float` — Independiente: menos presupuesto de campaña (sin la caja de un partido).
- `factor_visita(region: String) -> float` — Rendimiento de una visita a la región: baja si repites región.
- `bono_lista(region: String) -> float` — Más rinde el terreno donde inscribiste una lista parlamentaria en la etapa previa.
- `riesgo_terreno(accion: Dictionary, region: String) -> float` — Probabilidad de que la acción salga mal (0 si no tiene riesgo; el acto solo en una región donde te va mal).
- `previa_terreno(accion: Dictionary, region: String) -> Dictionary` — Lo que dejaría la acción (para la interfaz, solo lectura): {huella, riesgo, visitas, lista}.
- `al_terreno(accion: Dictionary, region: String) -> Dictionary` — Después de aplicar la acción: decide si salió mal (azar propio), suma la huella y deja la decisión de la semana siguiente.
- `al_spot(aprob: float, mal: bool) -> Dictionary` — El spot deja parte de lo que movió la aprobación como huella nacional (el que salió mal también la deja, en contra).
- `al_debate(delta_aprob: float) -> Dictionary` — Recuerda el resultado del debate como huella hasta la elección.
- `eventos_semana() -> Array[Dictionary]` — Avisos con decisión de la semana: la consecuencia de una acción de terreno (programada la semana anterior) o, al empezar la segunda
- `pendiente() -> Dictionary` — Decisión de campaña que espera respuesta ({} si no hay).
- `decidir(evento_id: String, idx: int) -> Dictionary` — Respuesta a la decisión de campaña pendiente (mismo formato que MotorEventos.decidir). Entrada «ext» del módulo «cmpd».
- `ambicion(nivel: String) -> Dictionary` — §R13: ambición de las promesas que vienen (AmbicionPromesas). Entrada «ext» del módulo «cmpd».
- `reproducir(ent: Dictionary) -> void` — Rehace una decisión de campaña (o la ambición de las promesas) al cargar el historial.

## `CargoRegional` (`sim/cargo_regional.gd`)

- `static fecha(m: MotorTurno) -> String` — Fecha ISO de la semana en curso de la partida.
- `static gobernador(textos: Dictionary, fem: bool, fecha_iso: String) -> String` — «Gobernador regional de {region}» o el cargo de antes que rija en `fecha_iso` (ISO); antes de 1990, siempre en masculino.
- `static nombra(textos: Dictionary, fecha_iso: String) -> String` — Quién pone al que encabeza la región en `fecha_iso`: «corona», «transicion» o «presidente»; "" con el gobernador electo.
- `static gobernador_electo(textos: Dictionary, fecha_iso: String) -> bool` — true desde que la región la encabeza el gobernador regional electo (o si los datos no traen cargos de antes).
- `static personas_de_hoy(textos: Dictionary, fecha_iso: String) -> bool` — true si la ficha de la región puede mostrar a los personajes de hoy (delegado, alcaldes, declaraciones) en `fecha_iso`.

## `CarreraAdp` (`sim/carrera_adp.gd`)

- `static servicio(v: CarreraVida, id: String) -> Dictionary` — Ficha de un servicio del catálogo ({} si no existe).
- `static abiertos(v: CarreraVida) -> Array` — Ids de los servicios con concurso abierto este semestre (fijos para esta semilla y este semestre).
- `static requisitos(v: CarreraVida, id: String) -> Dictionary` — {ok, razon}: ¿puede postular hoy a ese concurso?
- `static postular(v: CarreraVida, id: String) -> Dictionary` — Postula al concurso; se resuelve al cerrar el semestre.
- `static merito(v: CarreraVida, con_ruido: bool) -> float` — Puntaje de mérito del concurso: títulos, magíster, experiencia, gestión, cargos y reputación (no cuenta la militancia).
- `static al_cerrar(v: CarreraVida) -> void` — Cierre del semestre: se resuelve el concurso (nómina y elección de la autoridad) y se decide la renovación del jefe de servicio.
- `static al_iniciar_semestre(v: CarreraVida) -> void` — Al empezar el semestre: el convenio se exige de nuevo; si va mal o cambia el gobierno a otro bloque, te pueden pedir la renuncia.
- `static foco(v: CarreraVida, m: Dictionary, tipo: String) -> void` — El foco del semestre suma al cumplimiento del convenio de desempeño.

## `CarreraCiclo` (`sim/carrera_ciclo.gd`)

- `static estado_inicial() -> Dictionary` — Claves de la fase 3 en `st` de una vida nueva.
- `static bloqueo(v: CarreraVida) -> String` — Decisión de la fase 3 que impide avanzar ("" si no hay).
- `static al_cerrar(v: CarreraVida, foco: String) -> void` — Antes de pasar al semestre siguiente.
- `static al_abrir(v: CarreraVida) -> void` — Al empezar el semestre nuevo (después de que terminan los cargos vencidos).
- `static focos(v: CarreraVida, base: Dictionary) -> Dictionary` — Los focos del semestre: mientras fundas tu partido se suma «juntar firmas» (data › partido_propio › foco); si la vida empezó

## `CarreraEpilogo` (`sim/carrera_epilogo.gd`)

- `static retirarse(v: CarreraVida) -> Dictionary` — Te retiras de la vida pública cuando quieras (sin campaña ni decisiones pendientes): la vida termina con su epílogo.
- `static resumen(v: CarreraVida) -> Dictionary` — Resumen de la vida para el epílogo, los logros y la partida presidencial (solo datos, sin textos).
- `static cumple(req: Dictionary, vida: Dictionary) -> bool` — ¿El resumen de la vida cumple los requisitos de un logro o de un destino del epílogo?
- `static logros(vida: Dictionary, cat: Dictionary) -> Array[String]` — Ids de los logros de la vida que cumple el resumen (en el orden de data › logros).
- `static destino(vida: Dictionary, cat: Dictionary) -> Dictionary` — El destino del epílogo: el primero de data › epilogo › destinos cuyos requisitos se cumplen.
- `static con_gobierno(vida: Dictionary, etapa: String) -> Dictionary` — El resumen de la vida con el final de la partida presidencial: ganaste si llegaste a gobernar; «mandato», cómo terminó.

## `CarreraEventos` (`sim/carrera_eventos.gd`)

- `static sortear(v: CarreraVida) -> void` — Con la probabilidad del semestre, deja pendiente un evento no visto cuya condición se cumple.
- `static cumple(v: CarreraVida, c: Dictionary) -> bool` — ¿El personaje cumple la condición `cuando` de un evento?
- `static nombres(v: CarreraVida) -> Dictionary` — Nombres para rellenar los textos con {mentor}, {empresario}, {periodista}, {dirigente}, {operador}, {academico} y {rival}.
- `static decidir(v: CarreraVida, id_evento: String, idx: int) -> Dictionary` — Resuelve el evento pendiente con la opción `idx`: efectos, marcas, contactos, rival y una línea en la historia.

## `CarreraFamilia` (`sim/carrera_familia.gd`)

- `static estado_inicial() -> Dictionary` — `st.familia` de una vida nueva.
- `static reglas(v: CarreraVida) -> int` — Con qué reglas se sortean los eventos de esta vida.
- `static persona(v: CarreraVida, rol: String) -> Dictionary` — {nombre, fem} de un rol (pareja, hijo, madre o amistad) para esta semilla, exista ya o no. La madre es siempre mujer; el resto, según
- `static nombres(v: CarreraVida) -> Dictionary` — {pareja}, {hijo} y {madre} para los textos: los guardados en el estado; si aún no están, los que tocarían.
- `static edad_hijo(v: CarreraVida) -> int` — Años de tu hija o hijo (-1 si no hay).
- `static cumple(v: CarreraVida, c: Dictionary) -> bool` — Condiciones «hijo_edad_min» y «hijo_edad_max» de un evento (vidas con las reglas de antes: no se mira, sortean lo mismo que siempre).
- `static al_decidir(v: CarreraVida, que: String, t: int) -> void` — Lo que una decisión del semestre `t` cambia en tu familia (clave «familia» de la opción).
- `static valida(f: Variant) -> bool` — ¿`f` tiene la forma de st.familia? Una copia dañada se rehace desde «Tu historia» (CarreraMoneda.armar).
- `static de_siempre(v: CarreraVida, t0: int) -> void` — Gobernaste sin haber jugado la Carrera: al volver a tu vida sigue la familia que te esperaba en La Moneda (data › familia › de_siempre),
- `static rehacer(v: CarreraVida) -> void` — Arma `st.familia` desde «Tu historia»: para una vida que vuelve de La Moneda y se copió antes de que existiera esta clave.
- `static herencia(v: CarreraVida) -> Dictionary` — Lo que va a partido.vida.familia al inscribir la candidatura presidencial: {roles: {pareja, hijo, madre, amistad: {nombre, fem[, edad]}},

## `CarreraGobierno` (`sim/carrera_gobierno.gd`)

- `static ciclo(v: CarreraVida, t: int = -1) -> int` — Índice del gobierno ficticio que gobierna en el semestre `t` (−1: el que ya estaba cuando cumpliste 18).
- `static inicio(v: CarreraVida, k: int) -> int` — Semestre en que asume el gobierno `k` (el primero del año siguiente a su elección).
- `static fin(v: CarreraVida, k: int) -> int` — Último semestre del gobierno `k`.
- `static bloque(v: CarreraVida, k: int) -> String` — Bloque del gobierno `k`: cada elección sigue el mismo o cambia (data › gobierno › cambio_bloque), con pesos por bloque.
- `static presidente(v: CarreraVida) -> Dictionary` — {nombre, bloque, partido, k}: presidente ficticio del gobierno de hoy.
- `static presidente_de(v: CarreraVida, k: int) -> Dictionary` — {nombre, bloque, partido, k}: presidente ficticio del gobierno `k`; su partido es el más grande del bloque.
- `static afinidad(v: CarreraVida) -> String` — «mismo» si militas en un partido del bloque de gobierno de hoy, «otro» si en uno de otro bloque, «independiente» si no.
- `static aprobacion(v: CarreraVida, t: int = -1) -> float` — Aprobación ilustrativa del gobierno de turno: parte alta y se desgasta, con ruido por semestre.
- `static puntaje(v: CarreraVida) -> float` — Qué tanto le sirves al gobierno de turno (0 a 100 aprox.): reputación, red, partido y bloque, títulos, cargos y contactos.
- `static cartera(v: CarreraVida, k: int) -> String` — Ministerio que te ofrecerían: el que más calza con tus títulos y tu comisión (empate: azar fijo de este gobierno).
- `static ficha_cartera(v: CarreraVida, id: String) -> Dictionary` — Ficha de un ministerio del catálogo ({} si no existe).
- `static al_iniciar_semestre(v: CarreraVida) -> void` — Al empezar el semestre: gestión del cargo (respaldo, salida, interpelación) y, al asumir o en el ajuste, la oferta del gobierno.
- `static responder(v: CarreraVida, respuesta: String) -> Dictionary` — Acepta o rechaza la oferta del gobierno. Aceptar: dejas tu cargo electo (art. 58 y 59 para parlamentarios) y tu trabajo.
- `static dejar_cargo(v: CarreraVida) -> void` — Deja el cargo actual (sin crónica): queda como ex cargo (inhabilidades) y, si fiscalizaba un sector, corre la de la Ley 18.575.
- `static salir(v: CarreraVida, motivo: String) -> void` — El Presidente te pide la renuncia (baja confianza, ajuste de gabinete o crisis): dejas el cargo con costo de reputación.
- `static foco(v: CarreraVida, m: Dictionary, tipo: String) -> void` — Consecuencias del foco del semestre en un ministerio o subsecretaría: agenda, respaldo del Presidente o negociación.
- `static resultado_interpelacion(v: CarreraVida, opcion: String) -> bool` — ¿Esa respuesta sale bien? Depende de tu gestión o tu reputación y del azar fijo de este semestre.
- `static interpelar(v: CarreraVida, opcion: String) -> Dictionary` — Respuesta a la interpelación: aplica el resultado (reputación, partido y respaldo del Presidente) y lo anota en la historia.

## `CarreraGuardado` (`sim/carrera_guardado.gd`)

- `static entrada_valida(e: Variant) -> bool` — ¿La entrada tiene un tipo conocido y sus claves con el tipo esperado?
- `static valido(g: Variant) -> bool` — ¿El guardado tiene versión conocida, semilla entera, inicio con textos y entradas válidas?
- `static reproducir(cat: Dictionary, partidos: Array, g: Dictionary, liceo: Dictionary = {}, estricto: bool = false) -> CarreraVida` — Reconstruye la vida exacta desde semilla + inicio + entradas (null si el guardado no es válido). `partidos`: los mismos ids

## `CarreraHerencia` (`sim/carrera_herencia.gd`)

- `static personaje(v: CarreraVida) -> Dictionary` — Extras para partido.personaje: relaciones, nombres y papeles de las figuras, pasado (ids y definiciones) y reputación inicial.
- `static rival(v: CarreraVida) -> Dictionary` — Tu rival de generación como contendor presidencial: nombre, partido y competencia según su fuerza ({} si nunca apareció).
- `static cohesion(v: CarreraVida) -> float` — Cohesión inicial que suma tu liderazgo partidario (el mayor entre vicepresidencia, presidencia y fundador).
- `static puntos_habilidad(v: CarreraVida, leyes: Dictionary) -> int` — Puntos de habilidad que deja la vida: por el título más alto, más el cargo o el trabajo más alto (el que dé más), hasta
- `static al_crear(m: MotorTurno) -> void` — Al crear la partida (y al reproducirla): fija en el árbol los puntos que trae la Carrera, con el tope vigente. Sin ellos no hace nada.
- `static aplicar(partido: Dictionary, res: Dictionary) -> void` — Escribe la herencia en el partido de la partida: extras del personaje (si lo hay) y cohesión inicial (acotada a 0..100).

## `CarreraLiceo` (`sim/carrera_liceo.gd`)

- `static iniciar(v: CarreraVida, cat_liceo: Dictionary) -> void` — Vida que parte a los 14: estado del liceo con las cualidades de partida (más las del origen familiar); el tipo de liceo se elige después.
- `static desde_liceo(v: CarreraVida) -> bool` — ¿La vida empezó en el liceo (aunque ya tenga 18)?
- `static en_liceo(v: CarreraVida) -> bool` — ¿La vida está todavía en la etapa del liceo (menor de 18)?
- `static azar(v: CarreraVida, clave: String) -> float` — Número en [0, 1) fijo para esta semilla, este semestre del liceo y esta clave.
- `static curso(v: CarreraVida) -> int` — Curso de enseñanza media (1 a 4).
- `static edad(v: CarreraVida) -> int` — Edad durante el liceo (14 a 17; la infancia tiene la edad de su escena).
- `static cualidad(v: CarreraVida, c: String) -> float` — Valor actual de una cualidad (estudio, voz, barrio o carácter), 0..100.
- `static sumar(v: CarreraVida, ef: Dictionary) -> void` — Efectos del liceo: cualidades con el freno suave (desde 70 lo que ganas vale la mitad), nota del semestre, bienestar y ahorros.
- `static cronica(v: CarreraVida, k: String, a: String, b: String, marca: bool = false) -> void` — Hecho del liceo en «Tu historia», con su edad («e»): el capítulo «Antes de los 18».
- `static pendiente(v: CarreraVida) -> String` — Lo que falta decidir antes de cerrar el semestre: tipo, infancia, evento, pregunta, ceal, paes o graduacion ("" si nada).
- `static elegir_tipo(v: CarreraVida, tipo: String) -> Dictionary` — Tipo de liceo («ch» científico-humanista o «tp» técnico-profesional); abre la primera escena de la infancia.
- `static escena(v: CarreraVida) -> Dictionary` — La escena pendiente: una de la infancia o la situación del semestre ({} si no hay).
- `static decidir(v: CarreraVida, id: String, idx: int) -> Dictionary` — Elige la opción `idx` de la escena de infancia o de la situación del semestre: efectos, marca y crónica.
- `static focos(v: CarreraVida) -> Dictionary` — Focos del semestre en el liceo (el preuniversitario, desde su curso mínimo).
- `static cerrar_semestre(v: CarreraVida, foco: String) -> Dictionary` — Cierra el semestre con su foco: efectos, nota del semestre (libreta), reforzamiento de verano y el semestre siguiente o la graduación.
- `static promedio(v: CarreraVida) -> float` — Promedio de notas del liceo (con un decimal; 0 si aún no hay notas).
- `static graduar(v: CarreraVida, idx: int) -> Dictionary` — La graduación (cómo la cierras: discurso, gracias o foto) y el paso a los 18: conversiones, focos, contactos y la Carrera de siempre.
- `static conversiones(v: CarreraVida) -> Dictionary` — Lo que te llevas a los 18 desde tus cuatro puntajes (reputación, red, ahorros, nota en la educación superior y aguante).
- `static nota_adulta(v: CarreraVida, inst: Dictionary) -> float` — Ajuste de las notas de la educación superior que dejó el liceo (Estudio; liceo técnico en carreras técnicas).
- `static al_afiliar(v: CarreraVida) -> void` — Si estuviste en una juventud política, tu primera afiliación parte con apoyo del partido.
- `static al_resumen(v: CarreraVida, r: Dictionary) -> void` — Claves del resumen de la vida para los logros del liceo (solo si la vida empezó en el liceo).

## `CarreraLiceoPaes` (`sim/carrera_liceo_paes.gd`)

- `static pregunta(v: CarreraVida, id: String) -> Dictionary` — Ficha de una pregunta ({} si no existe).
- `static sortear_clase(v: CarreraVida) -> String` — La pregunta en clase del semestre (de matemática, historia, ciencias o ciudadanía); queda usada para el resto de la vida.
- `static responder(v: CarreraVida, id: String, idx: int) -> Dictionary` — Responde la pregunta en clase o una de la PAES con la opción `idx` (−1: que responda otra persona / resolver según tu preparación).
- `static fuerza(v: CarreraVida, propuesta: String, gesto: String) -> float` — Fuerza de tu lista: base + Voz + Barrio + lo que suma tu propuesta + lo que suma el último día de campaña.
- `static votos(v: CarreraVida, diferencia: float) -> float` — Porcentaje de votos que se muestra: 50 + 0,8 × diferencia de fuerza, entre 12 y 88.
- `static estimado(v: CarreraVida, propuesta: String, gesto: String) -> float` — Lo que dicen los pasillos antes de votar: tus votos contra un rival promedio.
- `static ceal(v: CarreraVida, rol: String, propuesta: String, gesto: String) -> Dictionary` — Elección del centro de estudiantes: encabezas una lista (con propuesta y gesto), apoyas a otra o solo votas.
- `static rendir(v: CarreraVida, electiva: String) -> Dictionary` — Empieza la PAES con su electiva («historia» o «ciencias»): un texto de Lectora con sus tres preguntas, tres de Matemática 1 y tres de la electiva.
- `static prueba_de(v: CarreraVida, id: String) -> String` — A qué prueba de la PAES pertenece una pregunta (lectora, m1 o electiva).
- `static preparacion(v: CarreraVida) -> float` — Preparación para la PAES (0,10 a 1): notas, Estudio, preuniversitario (hasta dos semestres) y tipo de liceo.
- `static puntaje(v: CarreraVida, aciertos: float, prep: float) -> int` — Puntaje de una prueba: 100 + 900 × (0,42 × aciertos/3 + 0,58 × preparación), de 100 a 1.000.
- `static nem(v: CarreraVida) -> float` — Tus notas en la escala de postulación: 4,0 vale 458 y 7,0 vale 1.000.
- `static minimo_ok(v: CarreraVida) -> bool` — ¿Alcanza para postular a una universidad? Promedio de 458 entre Lectora y Matemática 1, o promedio de notas de 6,5 o más.
- `static falta_corte(v: CarreraVida, carrera: String) -> int` — Puntos que faltan para el corte de esa carrera (0 si alcanza o si no tiene corte).
- `static vigente(v: CarreraVida) -> bool` — ¿El puntaje sigue vigente? Dura cuatro semestres desde que lo rendiste.
- `static requisito_estudiar(v: CarreraVida, carrera: String, institucion: String) -> String` — Razón por la que la PAES no deja entrar a esa carrera en la universidad ("" si puede, o si la vida empezó a los 18).
- `static focos_adulto(v: CarreraVida, base: Dictionary) -> Dictionary` — Con 18 o más, si la vida empezó en el liceo y no estás estudiando: el foco «Preparar la PAES otra vez».
- `static al_cerrar_adulto(v: CarreraVida, foco: String) -> void` — Al cerrar un semestre con «Preparar la PAES otra vez»: la rindes de nuevo (según tu preparación) y te quedas con el mejor puntaje.

## `CarreraListas` (`sim/carrera_listas.gd`)

- `static distritos(v: CarreraVida, region: String) -> Array` — [[número, escaños], …] de los distritos de una región (Ley 20.840).
- `static distrito(v: CarreraVida) -> Array` — [número, escaños] del distrito donde vives: el que elegiste al mudarte o, si no, uno fijo para esta semilla y esta región.
- `static concejales(v: CarreraVida) -> int` — Concejales de tu comuna (6, 8 o 10 según sus electores, Ley 18.695): comuna ficticia, fija para tu región y tu distrito.
- `static escanos(v: CarreraVida, cargo: String) -> int` — Escaños en juego en tu territorio: distrito (diputado), región (senador) o circunscripción provincial (consejero).
- `static renueva_senado(v: CarreraVida, a: int) -> bool` — ¿Tu región elige senadores en la elección presidencial y parlamentaria del año `a` de la carrera? (Mitades alternadas.)
- `static base_lista(v: CarreraVida) -> float` — Votos de partida de tu lista: el pacto de tu partido según su tamaño (y su región fuerte) o una lista de independientes.
- `static fuerza(v: CarreraVida, cargo: String, con_ruido: bool) -> float` — Tu fuerza personal de 0 a 100 dentro de la lista: reputación, red, campaña, contactos y arraigo, y ser titular.
- `static calcular(v: CarreraVida, cargo: String, con_ruido: bool) -> Dictionary` — Resultado (o proyección sin ruido) de una elección por listas: % de tu lista, escaños por D'Hondt, tu puesto en la lista.
- `static primera_vuelta(v: CarreraVida, con_ruido: bool) -> Dictionary` — Primera vuelta de gobernador: tú, tu rival principal y otras dos candidaturas, en % de los votos válidos.
- `static segunda_vuelta(v: CarreraVida, con_ruido: bool) -> float` — Tu % en la segunda vuelta: parte de la diferencia de la primera y suma lo que hagas en las semanas que quedan.

## `CarreraMandato` (`sim/carrera_mandato.gd`)

- `static iniciar(v: CarreraVida, cargo: String) -> void` — Estado nuevo del mandato al asumir un cargo (comisión y moción en el Congreso; consejo y proyecto en el gobierno regional).
- `static en_congreso(v: CarreraVida) -> bool` — ¿Ejerce de diputado o senador?
- `static foco(v: CarreraVida, f: Dictionary) -> void` — Consecuencias propias del foco del semestre (moción, proyecto regional, consejo); el consejo regional se enfría solo.
- `static proyecto(v: CarreraVida, id: String) -> Dictionary` — Ficha de un proyecto regional ({} si no existe).
- `static al_iniciar_semestre(v: CarreraVida) -> void` — En el Congreso, cada semestre llega a la sala un proyecto que hay que votar (primero los que aún no votaste).
- `static ley(v: CarreraVida, id: String) -> Dictionary` — Ficha de una votación de sala ({} si no existe).
- `static bancada(v: CarreraVida, id: String) -> String` — Cómo vota la bancada de tu partido ficticio («a_favor» o «en_contra»; "" si eres independiente o no hay ficha del partido).
- `static efectos_voto(v: CarreraVida, id: String, voto: String) -> Dictionary` — Lo que cuesta o rinde cada voto: apoyo del partido (seguir o no a la bancada), reputación (según lo popular del proyecto)
- `static votar(v: CarreraVida, id: String, voto: String) -> Dictionary` — Vota el proyecto que está en sala. Votar contra tu bancada más de una vez te marca como díscolo (la bancada lo recuerda).
- `static elegir_comision(v: CarreraVida, id: String) -> Dictionary` — Integra una comisión del Congreso (cambiarla reinicia tu moción).
- `static elegir_proyecto(v: CarreraVida, id: String) -> Dictionary` — Elige el proyecto regional emblemático (cambiarlo pierde el avance).

## `CarreraMoneda` (`sim/carrera_moneda.gd`)

- `static ofrece(m: MotorTurno) -> bool` — ¿Se ofrece volver a la Carrera? Tras un gobierno cerrado, fuera del modo historia y de los escenarios, con la sección en los datos.
- `static copia(v: CarreraVida) -> Dictionary` — Lo que guarda partido.vida.estado al inscribir la candidatura presidencial: semilla, inicio (sin la salida anterior, que ya está
- `static desde_motor(m: MotorTurno) -> Dictionary` — {semilla, inicio}: con qué se crea la vida al dejar La Moneda (CarreraVida.crear); inicio.moneda lleva la salida. Solo lee el estado.
- `static salida_valida(mon: Dictionary) -> bool` — ¿La salida de un guardado tiene la forma que espera `armar`? (CarreraGuardado.valido la revisa antes de reproducir.)
- `static canonico(x: Variant) -> Variant` — La salida tal como vuelve de un guardado JSON (números enteros como int): la vida creada en memoria y la reproducida son idénticas.
- `static armar(v: CarreraVida) -> void` — Lo llama CarreraVida.crear con inicio.moneda: parte de la copia de la vida (o de una armada desde el personaje), limpia el fin y la
- `static bloque_propio(v: CarreraVida, eco: float, inst: float) -> String` — Tu sector en la Carrera: el bloque de tu partido o, si no tiene uno de gobierno, el del partido más cercano a tu ideología.
- `static bloque_fijo(v: CarreraVida, k: int) -> String` — Bloque fijado para el gobierno `k` por una salida de La Moneda ("" si no hay).
- `static activa(v: CarreraVida) -> bool` — ¿Esta vida volvió de La Moneda?
- `static suspendida(v: CarreraVida) -> bool` — ¿La dieta está suspendida? Con un cargo (todos se pagan con fondos públicos) o un trabajo del sector público que no sea docencia.
- `static dieta(v: CarreraVida) -> float` — Dieta de expresidente de este semestre (millones ilustrativos): el sueldo del cargo de referencia; 0 sin ella o suspendida.
- `static previo(v: CarreraVida) -> Dictionary` — Lo que pasa a la próxima partida presidencial: {carrera: filas del legado, reforma: {vigente, version}} ({} si nunca saliste).
- `static al_crear(m: MotorTurno) -> void` — Partida presidencial que viene de una vida que ya pasó por La Moneda (partido.previo): hereda el legado acumulado (estado.carrera)
- `static proximas(v: CarreraVida) -> Dictionary` — Semestres que faltan para inscribirte: {municipal, presidencial} (0 si es este semestre).

## `CarreraPartido` (`sim/carrera_partido.gd`)

- `static inscrito(v: CarreraVida) -> bool` — ¿Tu partido propio ya está inscrito?
- `static fundando(v: CarreraVida) -> bool` — ¿Estás juntando firmas para tu partido?
- `static ficha(v: CarreraVida) -> Dictionary` — Ficha de tu partido propio con el formato de data/coalicion.json (ideología, escaños ilustrativos y región fuerte).
- `static al_afiliar(v: CarreraVida) -> void` — Al cambiar de partido: la antigüedad parte de cero y pierdes tus cargos partidarios.
- `static interna_abierta(v: CarreraVida) -> bool` — ¿Este semestre hay elección interna en los partidos? (Segundo semestre, cada dos años.)
- `static requisitos(v: CarreraVida, cargo: String) -> Dictionary` — {ok, razon}: ¿puede competir hoy por ese cargo de su partido?
- `static competir(v: CarreraVida, cargo: String) -> Dictionary` — Elección interna: votan los militantes (tu apoyo, tu red, tu reputación, un operador cercano y haber sido de la directiva).
- `static requisitos_fundar(v: CarreraVida) -> String` — Razón por la que aún no puede fundar su partido ("" si puede).
- `static fundar(v: CarreraVida, nombre: String, sigla: String, orientacion: String) -> Dictionary` — Empieza a juntar firmas para tu partido (nombre, sigla y orientación tuyos); se inscribe al llegar a la meta de firmas.
- `static al_cerrar(v: CarreraVida, foco: String) -> void` — Cierre del semestre: firmas para tu partido (con tu red y, si es tu foco, mucho más) y piso de apoyo de la presidencia.
- `static al_iniciar_semestre(v: CarreraVida) -> void` — El cargo partidario dura hasta la siguiente elección interna: si no lo vuelves a ganar, lo pierdes.
- `static nominacion(v: CarreraVida) -> float` — Cuánto baja el apoyo que necesitas para que tu partido te nomine por tu cargo en la directiva.
- `static bono_lista(v: CarreraVida) -> float` — Votos que suma a tu lista presidir tu partido.

## `CarreraPolitica` (`sim/carrera_politica.gd`)

- `static es_anio_eleccion(v: CarreraVida, tipo: String, a: int) -> bool` — ¿El año `a` de la carrera tiene elección de ese tipo («municipal» o «presidencial»)?
- `static inscripcion_abierta(v: CarreraVida, tipo: String) -> bool` — ¿Este semestre es el de inscripción de candidaturas de ese tipo de elección?
- `static proxima_inscripcion(v: CarreraVida, tipo: String) -> int` — Semestre (t) de la próxima inscripción de ese tipo, desde el actual inclusive.
- `static en_campana(v: CarreraVida) -> bool` — ¿Hay una candidatura cuya elección es este semestre? (Bloquea avanzar hasta jugar las semanas.)
- `static requisitos(v: CarreraVida, cargo: String, via: String = "") -> Dictionary` — {ok, razon}: ¿puede inscribir esta candidatura ahora? `via` solo para la presidencia: «partido», «independiente» o «propio».
- `static inhabilitado(v: CarreraVida, t_eleccion: int) -> bool` — Art. 57 de la Constitución: ¿fue (o es) autoridad local o regional dentro del año anterior a la elección?
- `static apoyo_requerido(v: CarreraVida, c: Dictionary) -> float` — Apoyo del partido que pide la nominación directa; una mentoría cercana lo rebaja.
- `static postular(v: CarreraVida, cargo: String) -> Dictionary` — Inscribe una candidatura (no presidencial); la campaña se juega en el semestre de la elección.
- `static primaria(v: CarreraVida, cargo: String) -> Dictionary` — Primaria legal (Ley 20.640) cuando el partido no te nomina directo pero tienes al menos la mitad del apoyo que pide. Ganarla
- `static campana(v: CarreraVida, accion: String) -> Dictionary` — Una semana de campaña con una acción; en la última semana se vota (en la segunda vuelta, sus propias semanas).
- `static semanas(v: CarreraVida) -> int` — Semanas de la vuelta en curso (la segunda vuelta de gobernador tiene las suyas).
- `static modo(v: CarreraVida, cargo: String) -> String` — Sistema electoral del cargo: «umbral», «mayoria», «balotaje» o «lista».
- `static voto(v: CarreraVida, cargo: String, con_ruido: bool) -> float` — Porcentaje de votos del jugador en elecciones uninominales (sin ruido: la proyección que ve en campaña).
- `static meta(v: CarreraVida, cargo: String, con_ruido: bool) -> float` — Lo que hay que superar: el umbral de un escaño de concejal o el voto del rival principal a alcalde (más fuerte si es tu rival).
- `static al_cambiar_semestre(v: CarreraVida) -> void` — Al pasar de semestre: el cargo termina si pasó su periodo sin reelección.
- `static renunciar(v: CarreraVida) -> Dictionary` — Renuncia al cargo que ejerces (por ejemplo, un año antes de ir al Congreso, por la inhabilidad del art. 57).

## `CarreraPresidencia` (`sim/carrera_presidencia.gd`)

- `static ir_a_presidencia(v: CarreraVida, via: String) -> Dictionary` — Inscribe la candidatura presidencial (35 años al día de la elección, art. 25 de la Constitución) y cierra la vida civil:
- `static cerrar(v: CarreraVida, via: String) -> void` — Cierra la vida civil con la candidatura presidencial inscrita (directa o tras ganar la primaria).
- `static cargo_mayor(v: CarreraVida) -> String` — El cargo más alto que ejerció ("" si ninguno), según data › orden_cargos.
- `static resumen_presidencial(v: CarreraVida, leyes: Dictionary) -> Dictionary` — Lo que la carrera deja a la partida presidencial: afiliación y partido, personaje (biografía por etapas, rasgos y estilo para
- `static aplicar_a_partido(partido: Dictionary, resumen: Dictionary) -> void` — Suma los bonos de la carrera (y el del legado si ya gobernaste, §R23) a los indicadores iniciales del partido (acotados a 0..100) y

## `CarreraPrivado` (`sim/carrera_privado.gd`)

- `static requisito(v: CarreraVida, w: Dictionary) -> String` — Razón propia de la fase 3 por la que no puede tomar ese trabajo ("" si puede): puerta giratoria, red mínima o cargo previo.
- `static al_tomar(v: CarreraVida, id: String) -> void` — Al cambiar de trabajo: el ascenso parte de cero, el emprendimiento se cierra si lo dejas, y una puerta giratoria o el lobby
- `static al_dejar_cargo(v: CarreraVida) -> void` — Al dejar un cargo que fiscaliza un sector (un ministerio o un servicio): corre la inhabilidad de la puerta giratoria.
- `static nivel_nombre(v: CarreraVida) -> String` — Nombre de tu nivel en el trabajo actual («Gerencia», «Jefatura de división»…; "" si es el inicial o no hay ascensos).
- `static al_cerrar(v: CarreraVida, foco: String) -> void` — Cierre del semestre: experiencia, ascenso y sueldo extra por nivel, y lo que rinde tu empresa.
- `static empresa(v: CarreraVida, accion: String) -> Dictionary` — Tu emprendimiento: «crecer» (inviertes tus ahorros; puede salir bien o mal) o «vender» (cobras su valor y dejas de emprender).

## `CarreraRed` (`sim/carrera_red.gd`)

- `static nombre_persona(v: CarreraVida, clave: String) -> String` — Nombre ficticio fijo para esta semilla y esta clave (lista de nombres × lista de apellidos).
- `static tipo_al_azar(v: CarreraVida, clave: String) -> String` — Un tipo de contacto elegido con el azar del semestre (orden alfabético de data › contactos › tipos).
- `static agregar(v: CarreraVida, tipo: String) -> Dictionary` — Suma un contacto con nombre («*» = tipo al azar). Con la libreta llena se pierde el de menor vínculo.
- `static contacto(v: CarreraVida, tipo: String) -> Dictionary` — El contacto de ese tipo con más vínculo ({} si no hay).
- `static quitar(v: CarreraVida, tipo: String) -> void` — Pierde el contacto más cercano de ese tipo (queda en la historia).
- `static cambiar_vinculo(v: CarreraVida, tipo: String, delta: float) -> void` — Sube o baja el vínculo con el contacto más cercano de ese tipo (0..100).
- `static al_semestre(v: CarreraVida, foco: String, f: Dictionary) -> void` — Cierre del semestre: desgaste de reputación, red y apoyo; vínculos que bajan (o suben si cultivas); contactos nuevos por
- `static bono(v: CarreraVida, cargo: String) -> float` — Votos extra (puntos porcentuales) en una elección a ese cargo: contactos (con tope) + arraigo − lastres del pasado.
- `static detalle(v: CarreraVida, cargo: String) -> Array` — [{nombre, tipo, valor}] de lo que aporta cada contacto en una elección a ese cargo (sin el tope).
- `static lastre(v: CarreraVida) -> float` — Votos que restan las marcas del pasado que siguen abiertas (aporte irregular, nepotismo…).
- `static anios_residencia(v: CarreraVida, t: int = -1) -> float` — Años viviendo en la región actual al semestre `t` (por defecto, el actual).
- `static arraigo(v: CarreraVida) -> float` — Votos que da llevar años en la región (con tope).
- `static residencia_ok(v: CarreraVida, t_eleccion: int) -> bool` — ¿Tendrá los años de residencia que pide la ley el día de la elección?
- `static mudarse(v: CarreraVida, region: String, distrito: int = 0) -> Dictionary` — Cambio de región de residencia: cuesta plata y bienestar, conserva parte de la red, pierde los contactos locales y el
- `static crear_rival(v: CarreraVida) -> void` — Con tu primera candidatura aparece un rival de tu generación, de otro partido ficticio.
- `static presion(v: CarreraVida, modo: String) -> float` — Votos que el rival le resta a tu elección (o le suma al rival), según su fuerza y el tipo de elección.
- `static duelo(v: CarreraVida, gano: bool, cargo: String) -> void` — Después de una elección en que compitió el rival: su fuerza baja si le ganaste y sube si te ganó (y se queda con el cargo).
- `static ajustar_rival(v: CarreraVida, delta: float) -> void` — Cambia la fuerza del rival (decisiones de eventos).

## `CarreraVida` (`sim/carrera_vida.gd`)

- `static crear(p_cat: Dictionary, p_partidos: Array, p_semilla: int, p_inicio: Dictionary, p_liceo: Dictionary = {}) -> CarreraVida` — Vida nueva a los 18 años: nombre acortado, región y origen familiar (bajos, medios o altos; uno desconocido cae en «medios»).
- `edad(t: int = -1) -> int` — Edad en años cumplidos en el semestre `t` (por defecto, el actual).
- `anio(t: int = -1) -> int` — Año de la carrera (0 = el año en que cumples 18).
- `semestre_anio() -> int` — 0 = primer semestre (marzo a julio, inscripción de candidaturas); 1 = segundo (agosto a diciembre, elecciones).
- `azar(clave: String) -> float` — Número en [0, 1) fijo para esta semilla, este semestre y esta clave (no consume ningún generador).
- `terminada() -> bool` — ¿La vida ya terminó (salto a la presidencia o retiro)?
- `estudiando() -> bool` — ¿Está cursando una carrera?
- `nivel_titulo() -> String` — Mayor título obtenido: «ninguno», «tecnico» o «profesional» (orden de data › niveles).
- `tiene_titulo_de(carrera: String) -> bool` — ¿Se tituló de esa carrera?
- `carrera(id: String) -> Dictionary` — Ficha de una carrera del catálogo ({} si no existe).
- `trabajo(id: String) -> Dictionary` — Ficha de un trabajo del catálogo ({} si no existe).
- `region() -> String` — Región donde vive hoy (cambia con CarreraRed.mudarse).
- `info_partido(id: String) -> Dictionary` — Ficha del partido ficticio ({} si no se pasaron fichas o no existe); «propio»: tu partido (CarreraPartido.ficha).
- `evento(id: String) -> Dictionary` — Ficha de un evento de vida ({} si no existe).
- `promedio() -> float` — Promedio de notas de la carrera en curso (0 si aún no hay notas).
- `focos_validos() -> Dictionary` — Focos que se pueden elegir este semestre: los del cargo si ejerces uno con focos propios; si no, los de la vida civil.
- `bloqueo() -> String` — Razón que impide avanzar o decidir (vacía si no hay): vida terminada, decisión pendiente o campaña en curso.
- `avanzar_semestre(foco: String) -> Dictionary` — Cierra el semestre con su foco: estudios y notas, sueldo y gastos, cargo, eventos de vida y salto al siguiente.
- `estudiar(id_carrera: String, institucion: String, pago: String) -> Dictionary` — Matrícula en una carrera, institución y financiamiento (gratuidad solo con un origen que la permite; «familia» solo si la familia paga).
- `pago_disponible(pago: String) -> bool` — ¿Ese financiamiento está al alcance de este personaje?
- `requisito_trabajo(id: String) -> String` — Razón por la que no puede tomar ese trabajo ("" si puede).
- `tomar_trabajo(id: String) -> Dictionary` — Toma un trabajo del catálogo o, con "", renuncia al actual.
- `afiliar(id_partido: String) -> Dictionary` — Milita en un partido ficticio o, con "", pasa a independiente (pierde el apoyo acumulado en el partido).
- `decidir(id_evento: String, idx: int) -> Dictionary` — Resuelve el evento de vida pendiente con la opción `idx` (CarreraEventos.decidir).
- `cerrada() -> String` — Razón por la que la vida no admite acciones de adulto: «fin» (terminó) o «etapa_liceo» (aún en el liceo); "" si las admite.
- `aplicar(ef: Dictionary) -> void` — Efectos de la política (campaña, resultado de una elección): mismas reglas que los de la vida civil.
- `cronica(k: String, a: String, b: String, nombres: Dictionary = {}) -> void` — Agrega un hecho a «Tu historia» (lo redacta la interfaz con su plantilla por tipo `k`); `nombres` guarda quiénes eran
- `anotar(tipo: String, datos: Dictionary) -> void` — Entrada de una acción política válida (CarreraPolitica); los tipos están en CarreraGuardado.ENTRADAS.
- `exportar(huella: String) -> Dictionary` — Guardado por eventos: versión, semilla, inicio, huella de data/carrera_vida.json y entradas.

## `CasosCorrupcion` (`sim/casos_corrupcion.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › casos_corrupcion ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
- `abierto() -> Dictionary` — Caso abierto: {id, min, slot, caso, medio, pj, origen, desde, pend, vence, inv, fin} (más la culpa oculta) o {}.
- `azar(sem: int, sal: int) -> float` — Sorteo determinista 0..1 de la semilla, la semana y `sal` (Huella.mezcla32; sin tocar el RNG del motor).
- `amanecer() -> void` — Cada semana de gobierno (después de la profundidad de personajes): seguimientos que vencen, la semana del caso abierto o, si no hay,
- `puede_caer(id: String) -> bool` — ¿Puede abrirse un caso sobre este ministro? (en el gabinete, sin arco de escándalo abierto ni vivido en este gobierno)
- `prob_semanal() -> float` — Probabilidad de un caso por sorteo esta semana: la suma del riesgo de escándalo de los ministros que pueden caer, por un factor, con tope.
- `prob_culpa(id: String, origen: String) -> float` — Probabilidad (oculta) de que el ministro sea responsable: base más su riesgo de escándalo, más si viene de un escándalo, por su rasgo.
- `efectos_opcion(opcion: String) -> Array` — Efectos inmediatos de una opción (lo que muestra la carta).
- `riesgo_opcion(opcion: String, act: Dictionary) -> Dictionary` — Lo que puede salir mal, con la probabilidad a priori de que sea responsable (no la culpa oculta): defenderlo y que vuelvan las
- `eventos_semana() -> Array[Dictionary]` — Avisos de la semana (caso que se abre, resultados y seguimientos); se entregan una vez.
- `decidir(evento_id: String, idx: int) -> Dictionary` — Tu respuesta al caso abierto (índice en OPCIONES): la aplica y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta a un caso.

## `CasosTextos` (`sim/casos_textos.gd`)

- `static nombre_caso(n: int, es: bool = false) -> String` — Nombre ficticio del caso número `n` de la partida.
- `static medio(n: int, es: bool = false) -> String` — Nombre de un medio ficticio de data/prensa.json (o el genérico de los textos); `es`: del original en español.
- `static periodista(m: MotorTurno, n: int) -> Dictionary` — Periodista del elenco ampliado que destapa el caso: {id, nombre, cargo, rol}.
- `static valores(m: MotorTurno, act: Dictionary, es: bool = false) -> Dictionary` — Valores de los textos de un caso: {caso, medio, cargo (el ministerio)}; `es`: del original en español.
- `static ref_limpio(m: MotorTurno, act: Dictionary) -> String` — Titular corto para la prensa cuando la investigación no halla responsabilidad («Caso X: sin responsables en el Ministerio de …»).
- `static ministro(m: MotorTurno, act: Dictionary, animo: String) -> Dictionary` — Lo que la escena muestra de quien dirige el ministerio del caso: {id, nombre, cargo, partido, rol, animo}.
- `static evento(m: MotorTurno, cc: CasosCorrupcion, act: Dictionary) -> Dictionary` — Aviso con decisión del caso abierto `act` (CasosCorrupcion.abierto()).
- `static resultado(m: MotorTurno, act: Dictionary, como: String) -> Dictionary` — Aviso sin decisión: el resultado de la auditoría o la comisión («limpio» o «culpable»).
- `static seguimiento(m: MotorTurno, s: Dictionary) -> Dictionary` — Aviso sin decisión: pruebas nuevas («reaparece») o el caso se archiva («archiva_def», «archiva_sac»).

## `CatalogoAgenda` (`sim/catalogo_agenda.gd`)

- `armar(_m: MotorTurno, categoria: String = "") -> Array[Dictionary]` — Catálogo de proyectos que el gobierno puede presentar ahora (gabinete, ventana, etapa y quórum), aunque no estén en la mano.

## `CharlaPersonajes` (`sim/charla_personajes.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — Sección leyes.json › personajes_profundidad › charla ({} si no existe: no hay respuestas).
- `static verificar(m: MotorTurno, id: String, tono: String) -> Dictionary` — ¿Se puede responder ahora a `id` con `tono`? {ok, razon}: sin_charla, etapa, tono_invalido, sin_personaje o ya_hablaron.
- `static puede(m: MotorTurno, id: String) -> bool` — ¿Acepta hoy una respuesta de charla? (cualquier tono).
- `static veces(m: MotorTurno, id: String, tono: String) -> float` — Multiplicador del hecho según el ánimo del personaje antes de responder (charla › ajuste; 1 si falta).
- `static efecto(m: MotorTurno, id: String, tono: String) -> Dictionary` — Vista previa de la respuesta: {relacion, lealtad, humor} que sumaría hoy (con su rasgo y su ánimo). Solo lectura.
- `static responder(m: MotorTurno, id: String, tono: String) -> Dictionary` — Respuesta del jugador en la charla: la registra (entrada «ext») y aplica su efecto. {ok, razon, tono, animo_antes, animo, relacion}.
- `static aplicar(m: MotorTurno, id: String, tono: String) -> Dictionary` — Aplica la respuesta sin registrarla (la usan responder y el replay). Sin recuerdo en la memoria: la charla es cotidiana.
- `static reproducir(m: MotorTurno, ent: Dictionary) -> void` — Replay de una entrada «ext» de charla (si hoy se puede, como al jugarla).

## `ChoquesMinistros` (`sim/choques_ministros.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › choques_ministros ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
- `pendiente() -> Dictionary` — Choque abierto esperando tu respuesta: {id, a, b, slot_a, slot_b, tipo, duro, vence} o {}.
- `amanecer() -> void` — Cada semana de gobierno: presión de la aprobación baja sobre los ministros y vencimiento del choque abierto (se deja pasar). El sorteo
- `abrir_semana(ocurridos: Array) -> Array[Dictionary]` — Paso 2 del turno de gobierno, antes de lo opcional del cupo del ritmo (sim/ritmo_eventos.gd): sortea un choque nuevo; si sale en una
- `probabilidad() -> float` — Probabilidad de que se abra un choque esta semana: base, más por cada punto de aprobación bajo el umbral, por más partidos en el
- `partido_de(id: String) -> String` — Partido de un ministro del gabinete: el aliado dueño de la cuota de su ministerio; si no, el de su ficha («independiente» o "").
- `partidos_en_gabinete() -> int` — Partidos distintos con ministros en el gabinete (sin contar independientes).
- `distintos(a: String, b: String, pm: Dictionary = {}) -> bool` — ¿Los dos ministros responden a partidos distintos? (`pm`: el mapa de _partidos() si ya se armó)
- `es_duro(a: String, b: String) -> bool` — Choque duro: aprobación bajo `umbral_duro(false)`, o bajo `umbral_duro(true)` si son de partidos distintos.
- `umbral_duro(partidos: bool) -> float` — Aprobación bajo la que un choque es duro (`duro › rel` o `rel_partidos`: puntos bajo el equilibrio, EquilibrioAprobacion).
- `azar(_m: MotorTurno, sem: int, sal: int) -> float` — Sorteo determinista 0..1 de la semilla, la semana y `sal` (Huella.mezcla32; sin tocar el RNG del motor).
- `candidatos() -> Dictionary` — La pareja de cada tipo de choque posible ahora: {tipo: [a, b]} (solo los tipos que tienen pareja).
- `elegir_par(sem: int) -> Dictionary` — Tipo y pareja del choque de esta semana (sorteo ponderado por `tipos › peso`, más si la pareja es de partidos distintos): {tipo, a, b}
- `efectos_opcion(opcion: String, duro: bool) -> Array` — Efectos en los indicadores de una opción («respaldar_a», «respaldar_b», «mediar», «sacar», «pasar»): si el choque es duro, lo malo
- `eventos_semana() -> Array[Dictionary]` — Avisos de la semana (choque abierto, portazos y salidas); se entregan una vez.
- `decidir(evento_id: String, idx: int) -> Dictionary` — Tu respuesta al choque abierto (índice en OPCIONES): aplica la opción y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta a un choque.

## `ChoquesTextos` (`sim/choques_textos.gd`)

- `static sigla(m: MotorTurno, pid: String) -> String` — Sigla del partido (aliado de la coalición o tu propio partido); "" si es independiente o no se conoce.
- `static lado(m: MotorTurno, ch: ChoquesMinistros, id: String, slot: String, linea: String) -> Dictionary` — Lo que la escena muestra de un ministro: {id, nombre, cargo, partido, rol, animo, linea}.
- `static evento(m: MotorTurno, ch: ChoquesMinistros, p: Dictionary) -> Dictionary` — Aviso con decisión del choque abierto `p` (ChoquesMinistros.pendiente()).
- `static portazo(m: MotorTurno, id: String, slot: String, ren: Dictionary) -> Dictionary` — Aviso: el ministro que perdió un choque duro renuncia.
- `static sacados(m: MotorTurno, p: Dictionary, na: String, nb: String) -> Dictionary` — Aviso: sacaste a los dos del gabinete.

## `CoalicionTension` (`sim/coalicion_tension.gd`)

- `cfg() -> Dictionary` — leyes.json › coalicion › tension ({} si no hay o está apagada).
- `rencor(id: String) -> float` — 1 recién rota la coalición con ese partido; baja a 0 en semanas_rencor semanas. 0 si nunca rompió. Solo lectura.
- `umbral(id: String) -> float` — Satisfacción bajo la cual ese socio amenaza: sube con el apetito que le diste.
- `amenaza(id: String) -> Dictionary` — Ultimátum vigente de un socio: {mot, sem, vence} o {}.
- `carta_jugada(c: Dictionary, pide: bool) -> void` — Una carta de una categoría que el socio pide (true) o rechaza (false): mueve su rumbo.
- `amanecer() -> void` — Cada semana de gobierno (desde MotorCoalicion.amanecer): decae el rumbo, vencen los ultimátums y nacen los nuevos.
- `al_romper(id: String) -> void` — Llamada por MotorCoalicion.salir cuando un socio rompe enojado: aprobación, rencor y aviso.
- `respuestas(id: String) -> Array[Dictionary]` — Respuestas posibles al ultimátum de un socio: [{id, titulo, detalle, ok, razon, prob}]. Solo lectura.
- `prob(id: String, resp: String) -> float` — Probabilidad de que la respuesta resulte (1 salvo «negociar», que depende de su afinidad).
- `verificar(id: String, resp: String) -> Dictionary` — ¿Se puede responder así ahora? {ok} o {ok: false, razon}.
- `responder(id: String, resp: String) -> Dictionary` — Responde el ultimátum: {ok, resulto, satisfaccion} o {ok: false, razon}.
- `ex_aliados() -> Array[Dictionary]` — Partidos que rompieron contigo: [{id, rencor, puede, costo}] (puede = ya admite reconciliación). Solo lectura.
- `costo_reconciliar(id: String) -> float` — Capital que cuesta reconciliarse: más mientras más fresco el rencor.
- `bloquea_union(id: String) -> bool` — Un partido con rencor no vuelve con una invitación simple: hay que reconciliarse.
- `verificar_reconciliar(id: String) -> Dictionary` — ¿Se puede pedir la reconciliación ahora? {ok} o {ok: false, razon[, costo]}.
- `reconciliar(id: String) -> Dictionary` — Vuelve un ex socio: paga capital y entra con satisfacción baja. {ok} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «coal».
- `eventos_semana() -> Array[Dictionary]` — Paso 2 (urgentes, gastan ficha del ritmo): un aviso por cada ultimátum nuevo y cada ruptura de la semana, dicho por la jefatura de su bancada.

## `ColaEmpresas` (`sim/cola_empresas.gd`)

- `cfg() -> Dictionary` — Configuración de la cola ({} si los datos no la traen).
- `cola_de(id: String) -> Array` — Decisiones en espera de una empresa, en orden ([] si no hay).
- `total() -> int` — Decisiones en espera en todas las empresas.
- `verificar_encolar(id: String, accion: String, _b: String) -> Dictionary` — ¿Se puede poner `accion` (con parámetro `b`) en la cola de la empresa `id`? {ok} o {ok:false, razon}.
- `encolar(id: String, accion: String, b: String = "") -> Dictionary` — Anota una decisión en la cola de la empresa y la registra en el guardado. {ok, texto} o {ok:false, razon}.
- `quitar(id: String, k: int) -> Dictionary` — Saca de la cola la decisión número `k` (desde 0) de la empresa; se registra en el guardado.
- `reproducir(ent: Dictionary) -> bool` — Replay de «encolar» y «desencolar»; true si la entrada era de la cola.
- `amanecer() -> void` — Al amanecer de cada semana de gobierno: ejecuta la primera decisión de cada cola si ya se puede; descarta las que esperaron demasiado.
- `static nombre_accion(accion: String, b: String) -> String` — Nombre corto de una decisión para la cola.

## `ConexionesLinea` (`sim/conexiones_linea.gd`)

- `static combinaciones(an: AnalisisLinea, ps: PackedVector2Array, est: Array, propia: String) -> Dictionary` — Estaciones existentes a menos de combina_m de las nuevas: {lista: [{i, n, l, m, p}], lineas: [ids]}.
- `static perdidas(an: AnalisisLinea, ps: PackedVector2Array, tramos: Array[PackedVector2Array], est: Array, ya: Array, propia: String) -> Array` — Líneas con las que no combina aunque pasa a menos de lejos_combinacion_m de una estación suya: [{n, p, l: líneas que sumaría, m: a cuánto
- `static superpuesta(an: AnalisisLinea, pts: PackedVector2Array, paso: Dictionary) -> Dictionary` — Parte del recorrido que corre pegada a otra línea, con cuál, cuánto con esa sola y por dónde. Cruzarla o llegar a una combinación no

## `ConsecuenciasGabinete` (`sim/consecuencias_gabinete.gd`)

- `static aprobacion(c: Dictionary, n: int, con_crisis: bool) -> float` — Puntos de aprobación por cambiar `n` ministerios (con o sin crisis abierta).
- `static reaccion(m: MotorTurno, c: Dictionary, sale: String) -> String` — Qué hace el ministro que sale: «oposicion», «critico» o "" (se retira en silencio), según su ficha viva.
- `static previa(m: MotorTurno, mod: CrisisGabinete, st: Dictionary) -> Dictionary` — Lo que costaría confirmar el cambio en curso: {n, capital, aprobacion, cohesion}.
- `static aplicar(m: MotorTurno, mod: CrisisGabinete, st: Dictionary) -> Dictionary` — Confirma el cambio en curso (ver la cabecera). Devuelve {ok, cambios: [{slot, sale, entra, reaccion}], aprobacion, cohesion, capital}.
- `static semana(m: MotorTurno, st: Dictionary, sem: int) -> void` — Efectos semanales: luna de miel de los ministros nuevos (decae hasta su fin; con tope) y goteo de los que critican o se pasaron a la

## `ConstruccionEstatal` (`sim/construccion_estatal.gd`)

- `cfg() -> Dictionary` — Configuración ({} si los datos no la traen).
- `bono() -> Dictionary` — {velocidad, calidad, obras_extra, empresas: [nombres]}: lo que aportan hoy las constructoras del Estado.
- `bono_obras() -> Dictionary` — Lo que MotorObras usa al avanzar las obras (solo en gobierno): {velocidad, calidad}.
- `obras_extra() -> int` — Obras simultáneas adicionales sin recargo de riesgo (0 fuera del gobierno).

## `CrisisGabinete` (`sim/crisis_gabinete.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › crisis_gabinete ({} si no existe).
- `estado() -> Dictionary` — Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
- `crisis() -> Dictionary` — Crisis abierta: {motivo (aprobacion|escandalos|intermedias), desde, vence} o {}.
- `cambio() -> Dictionary` — Cambio de gabinete en curso: {slots, ternas: {slot: [ids]}, preguntas: {id: [pregunta]}, elegidos: {slot: id}} o {}.
- `verificar(accion: String, a: String, b: String) -> Dictionary` — ¿Se puede? accion «abrir» (a = ministerios separados por coma), «preguntar» (a = «ministerio|candidato», b = pregunta), «elegir»
- `abrir(slots: Array) -> Dictionary` — Abre un cambio de gabinete con esos ministerios (ids de cargo, p. ej. «min_hacienda»): arma la terna de cada uno.
- `preguntar(slot: String, candidato: String, pregunta: String) -> Dictionary` — Hace una pregunta (prioridades, lealtad, experiencia o polemicas) a un candidato de la terna; devuelve además la respuesta.
- `elegir(slot: String, candidato: String) -> Dictionary` — Elige al candidato de la terna para ese ministerio ("" deja al ministro actual).
- `confirmar() -> Dictionary` — Asumen los elegidos y se aplican las consecuencias: {ok, cambios: [{slot, sale, entra, reaccion}], aprobacion, cohesion}.
- `cancelar() -> Dictionary` — Cierra el cambio en curso sin nombrar a nadie (la crisis, si hay, sigue corriendo).
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo crisis_gab.
- `amanecer() -> void` — Cada semana de gobierno: lee escándalos y renuncias nuevos, abre o vence la crisis, aplica su presión, la luna de miel de los
- `cerrar_crisis(sem: int) -> void` — La cierra un cambio confirmado (lo llama ConsecuenciasGabinete): empieza el enfriamiento.
- `anunciar(ev: Dictionary) -> void` — Suma un aviso a los de la próxima entrega (lo usa ConsecuenciasGabinete para los que salen).
- `eventos_semana() -> Array[Dictionary]` — Avisos de la semana (crisis abierta o vencida, ministros que salieron y se pasan a la oposición o critican); se entregan una vez.
- `entrevista(slot: String, candidato: String) -> Array[Dictionary]` — Respuestas ya dadas por el candidato en el cambio en curso (en el orden en que se preguntaron).
- `quedan_preguntas(candidato: String) -> int` — Preguntas que aún se le pueden hacer a ese candidato en el cambio en curso.
- `semanas_restantes() -> int` — Semanas que quedan de la crisis abierta (-1 si no hay).
- `previa() -> Dictionary` — Lo que costaría confirmar ahora el cambio en curso: {n, capital, aprobacion, cohesion} (sin aplicar nada).

## `CrisisLargas` (`sim/crisis_largas.gd`)

- `static sumar(d: Dictionary, base: String) -> void` — Al cargar los datos: suma los capítulos al catálogo y pone los enlaces en las opciones que no llevaban cadena.
- `static enteras(datos: Dictionary, fuera: Array) -> void` — Si a `fuera` (eventos que una época quita) le toca un capítulo de una crisis, suma los demás: ninguna queda a medias.
- `static en_cupo(m: MotorTurno) -> Array[Dictionary]` — Con el cupo opcional de la semana abierto (RitmoEventos._abrir_cupo): si toca, parte una crisis larga que este gobierno aún no vive.
- `static rama(m: MotorTurno, por_id: Dictionary, id: String) -> Dictionary` — Evento que llega de verdad: el pedido o la primera de sus `ramas` cuya condición se cumple hoy; {} si esa rama trae evento "" (no llega).
- `static crisis_de(m: MotorTurno, id: String) -> Dictionary` — Crisis a la que pertenece ese evento ({nombre, inicio, eventos}) o {}.
- `static capitulo(m: MotorTurno, id: String, res: Dictionary) -> void` — Anota en la hoja del evento qué crisis sigue y qué capítulo es (cuántos vinieron antes desde que empezó). El primero no lo dice.

## `CuentaPublica` (`sim/cuenta_publica.gd`)

- `cfg() -> Dictionary` — leyes.json › discursos › cuenta_publica ({} si no hay sección o está apagada).
- `activo() -> bool` — ¿Hay Cuenta Pública con anuncios en esta partida? (necesita la cadena nacional).
- `st() -> Dictionary` — Estado del módulo (se crea vacío al primer uso).
- `disponible() -> bool` — ¿Toca armar ahora la Cuenta Pública? (la cadena de la Cuenta está ofrecida y vigente).
- `medida(id: String) -> Dictionary` — Datos numéricos de una medida del Ejecutivo ({} si no existe).
- `credibilidad() -> float` — Multiplicador de los anuncios por lo cumplido e incumplido de las Cuentas anteriores de este gobierno.
- `opciones() -> Array[Dictionary]` — Anuncios posibles ahora: [{id, tipo, ref, nombre, region, aprob, semanas, prob, avance, fiscal}] (leyes, obras, promesas y medidas;
- `verificar(ids: Array, _tono_id: String, cierre_id: String) -> Dictionary` — ¿Se puede dar la Cuenta Pública con estos anuncios? {ok, motivo, costo, gratis} o {ok: false, razon}.
- `vista(ids: Array, tono_id: String, cierre_id: String) -> Dictionary` — Lo que se espera del discurso: la vista de la cadena (tema «balance») con los anuncios sumados: {ok, aprob, riesgo, mal, sectores,
- `emitir(ids: Array, tono_id: String, cierre_id: String) -> Dictionary` — Da la Cuenta Pública: el resultado de la cadena ({ok, salio_mal, delta, cambios, reacciones…}) más {anuncios, cred, compromisos},
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «cuenta».
- `compromisos(solo_abiertos := false) -> Array` — Compromisos de las Cuentas de este gobierno: [{k, ref, nombre, reg, vence, est}] (est: abierto, cumplido o incumplido).
- `plazo() -> int` — Semanas de plazo de un anuncio dado ahora: hasta la próxima Cuenta (plazo_semanas) o el fin del mandato, lo que llegue antes.
- `resueltos_semana() -> Array` — Compromisos de este gobierno que se cumplieron o incumplieron en esta semana: [{k, ref, nombre, est, …}] (ronda 14).
- `por_vencer(semanas: int) -> Array` — Compromisos abiertos de este gobierno cuyo plazo vence en `semanas` o menos: [{k, ref, nombre, vence, …}] (la prensa pregunta).
- `incumplidos() -> int` — Anuncios de la Cuenta Pública incumplidos en este gobierno (la prensa ya no te cree igual: más riesgo en el punto de prensa).
- `amanecer() -> void` — Amanecer de gobierno: revisa los compromisos abiertos (ley aprobada o caída, obra terminada, promesa cumplida, plazo vencido) y aplica

## `Datos` (`sim/datos.gd`)

- `static leer_json(ruta: String) -> Variant` — Lee un archivo JSON y devuelve su contenido (Variant); null si no existe o no se puede leer.
- `static por_id(lista: Array, id: String) -> Dictionary` — Primer elemento de la lista cuyo «id» es igual a id; {} si no hay ninguno.
- `static cargar_todo(base: String = "res://data/") -> Dictionary` — Carga todos los catálogos de data/ (cartas, eventos, leyes, ministros, regiones…) y arma los índices compartidos de solo lectura.
- `static huella(d: Dictionary) -> String` — SHA-256 de los datos que afectan al resultado de la simulación. Un guardado solo es reproducible con la misma huella.
- `static clave_archivos(base: String = "res://data/") -> String` — SHA-256 nativo (milisegundos) de los archivos de los que sale `cargar_todo`: identifica una versión exacta de los datos.
- `static huella_rapida(d: Dictionary, cache: String = "user://huella_datos.json", base: String = "res://data/") -> String` — Igual que `huella(d)` para datos recién cargados, pero la primera vez la guarda junto a la clave de los archivos: los arranques

## `DatosAntes` (`sim/datos_antes.gd`)

- `static para(datos: Dictionary, partido: Dictionary) -> Dictionary` — Los datos de la partida: los mismos si es de hoy; si trae la marca de una versión anterior, con los cambios de después deshechos.
- `static aplicar(x: Variant, p: Dictionary) -> Variant` — `x` (diccionario o lista de objetos con id) con el parche aplicado: una copia que comparte lo que no cambia.
- `static diferencia(hoy: Variant, antes: Variant) -> Dictionary` — Parche que lleva de `hoy` a `antes` ({} si son iguales, sin contar notas ni textos). Lo usan tools/generar_antes.gd y su prueba.
- `static igual(a: Variant, b: Variant) -> bool` — ¿Valen lo mismo? (5 y 5.0 son iguales: así vienen del JSON.)

## `DebateMemoria` (`sim/debate_memoria.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — Datos de las preguntas ({} si no están: el debate queda con sus temas fijos).
- `static hecho(m: MotorTurno, id: String) -> Dictionary` — Textos y notas de una situación ({} si no existe).
- `static elegir(m: MotorTurno, motivo: String, sem: int, usados: Array) -> Dictionary` — Rondas de memoria del debate que se abre: {"0": {h, ref, op, n}, …} con tipos distintos y sin repetir lo ya preguntado. Anota en
- `static pregunta(m: MotorTurno, x: Dictionary, debate_id: String) -> String` — Pregunta de la moderadora, con lo que hiciste puesto.
- `static ataque(m: MotorTurno, x: Dictionary, estilo: String) -> String` — Lo que dice el rival, según el tipo de hecho y su estilo.
- `static respuesta(m: MotorTurno, x: Dictionary, tono: String) -> String` — Lo que dices tú con ese tono sobre el hecho `x`, con sus marcas llenas.
- `static nota(m: MotorTurno, x: Dictionary, tono: String, por_estilo: float) -> float` — Puntos de un tono en una ronda de memoria: cuánto calza con lo que pasó, más parte de la lectura del ataque.
- `static remate(m: MotorTurno, veredicto: String, clave: String) -> String` — Lo que contesta el rival al final de la ronda ("" sin datos).
- `static publico(m: MotorTurno, pts: float) -> float` — Parte del público que está contigo (0 a 100) con los puntos que llevas; -1 sin datos.

## `DebatePresupuestos` (`sim/debate_presupuestos.gd`)

- `registro(anio: int) -> Dictionary` — Debate de ese año ({orientacion, modo, reparto, apoyo, semana_ini, resp, votada}) o {} si no se abrió.
- `abierto(anio: int) -> bool` — true si el proyecto de ese año está en debate (ingresado y aún sin votar).
- `actual() -> Dictionary` — Debate abierto de la ventana en curso, o {}.
- `minimo(id: String) -> float` — Piso de una partida: la mayor entre minimo_partida y piso_fraccion de su base (gasto comprometido por ley, ilustrativo).
- `static total(reparto: Dictionary) -> int` — Suma del reparto en puntos (100 = justo en el marco fiscal de la orientación).
- `reparto_de(modo: String, orientacion: String) -> Dictionary` — Reparto inicial (partida -> % del gasto, suma 100) de un modo: «automatico» sigue la orientación; «recomendado» parte de la base y suma
- `demanda(anio: int, semana: int) -> Dictionary` — Demanda del debate de esa semana: {id, partida, nombre, texto, titular, ceder, mantener}.
- `demanda_pendiente() -> Dictionary` — Demanda de esta semana aún sin responder, o {}.
- `prob_aprobacion() -> float` — Probabilidad de despacho (la cámara más difícil) con el apoyo ganado hasta ahora (para la interfaz).
- `verificar(accion: String, a: String, b: String) -> Dictionary` — ¿Se puede hacer ahora? {ok} o {ok:false, razon}. Acciones: abrir (a = orientación, b = modo), mover (de b hacia a), ajustar (a = partida,
- `decidir(accion: String, a: String = "", b: String = "") -> Dictionary` — Ejecuta una acción del debate y la registra («ext», módulo «lpd»). {ok, ...} o {ok:false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo lpd.
- `recortes_congreso(r: Dictionary, prob: float) -> Dictionary` — Art. 67 CPR: el Congreso solo puede reducir gastos. Con el despacho probable bajo el umbral, la comisión mixta recorta puntos (de a «paso»)
- `amanecer() -> void` — Si el plazo llega a su última semana (o ya cerró) con el debate abierto, el Congreso vota solo.

## `DebateTelevisado` (`sim/debate_televisado.gd`)

- `cfg() -> Dictionary` — leyes.json › cadena_debates › debate ({} si no hay sección o está apagada).
- `pendiente() -> Dictionary` — Debate abierto y aún en plazo ({} si no hay): {id, motivo, ref, rival, temas, sem, vence, ronda, pts, tonos, etapa}.
- `tema(id: String) -> Dictionary` — Datos de un tema del debate ({} si no existe).
- `tono(id: String) -> Dictionary` — Datos de un tono de respuesta ({} si no existe).
- `rival() -> Dictionary` — Rival del debate pendiente: {id ("" si no es del elenco), nombre, cargo, rasgo, competencia} ({} sin debate).
- `estilo(p: Dictionary, ronda: int) -> String` — Estilo del ataque del rival en esa ronda (con la semilla; su rasgo lo inclina a uno).
- `ronda_actual() -> Dictionary` — Lo que muestra la ronda en curso: {ronda, rondas, tema, titulo, pregunta, ataque, estilo, pista, opciones: [{tono, texto, respuesta}]}
- `memoria(p: Dictionary, r: int) -> Dictionary` — Hecho de tu partida por el que pregunta la ronda `r` ({} si es de tema fijo): {h, ref, op, n}.
- `verificar(tono_id: String) -> Dictionary` — ¿Se puede responder ahora con ese tono? {ok} o {ok: false, razon}.
- `responder(tono_id: String) -> Dictionary` — Responde la ronda en curso: {ok, ronda, puntos, veredicto (bien|parejo|mal), fin, resultado (al final)} o {ok: false, razon}.
- `rechazar() -> Dictionary` — Rechaza el debate antes de empezar: {ok, delta} o {ok: false, razon}. Cuesta menos que la silla vacía.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «debate».
- `eventos_semana(ocurridos: Array) -> Array[Dictionary]` — Paso 2 del turno (al final): vence el debate que quedó sin terminar (silla vacía o rondas abandonadas) y abre uno nuevo si toca

## `DecisionesLinea` (`sim/decisiones_linea.gd`)

- `static lista(l: LineasLibres) -> Array` — Las decisiones que puede pedir una línea al presentarla, como están en data/lineas_libres.json.
- `static opcion(l: LineasLibres, dec: Dictionary, id: String) -> Dictionary` — La opción elegida para esa decisión; la primera si no se eligió o no existe.
- `static cupo(l: LineasLibres, dec: Dictionary) -> float` — Cuánta gente cabe en cada vehículo con lo elegido, frente a lo normal (1).
- `static limpias(l: LineasLibres, dec: Variant, modo: String) -> Dictionary` — Solo las elecciones que existen, sirven a ese tipo de línea y cambian algo (la primera opción no se guarda).
- `static que_tocan(l: LineasLibres, a: Dictionary, cuantas_lleva: int) -> Array` — Las decisiones que pide este trazado, en orden: [{…la decisión, opciones: las que sirven, datos: para el texto}]. Primero las que nacen del
- `static aplicar(l: LineasLibres, a: Dictionary, dec: Dictionary) -> void` — Cambia el análisis con lo elegido. `a` ya trae costo, plazo y rechazo de base.
- `static anotar(e: EstadoSimulacion, l: LineasLibres, id: String, p: Dictionary, a: Dictionary) -> void` — Al aprobar: deja escrito lo que queda pendiente, y da por cumplidas las promesas a las comunas donde esta línea para.
- `static cuota(l: LineasLibres, a: Dictionary, lu: Dictionary) -> float` — Puntos de caja de cada cuota: lo que no se pagó al aprobar, con su recargo, en partes iguales. `lu`: el `luego` de la opción.
- `static semana(m: MotorTurno) -> void` — Al cerrar la semana de gobierno: cobra las cuotas que vencen y las promesas que no se cumplieron. No toca lo guardado: escribe una lista nueva.
- `static pendientes(m: MotorTurno, id: String) -> Array` — Lo que esa línea todavía debe: cuotas y promesas, para mostrarlo en su ficha.

## `DelegadosPresidenciales` (`sim/delegados.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › delegados ({} si no existe: el módulo queda apagado).
- `cargar(personajes: Array) -> void` — Lee los delegados del elenco ampliado (grupo «delegados»).
- `activo() -> bool` — ¿Hay delegados en los datos y sección activa en leyes.json?
- `delegado(region: String) -> String` — Id del delegado en ejercicio en la región ("" si no hay).
- `region_de(id: String) -> String` — Región donde ejerce hoy el delegado `id` ("" si no está en ejercicio).
- `candidatos(region: String) -> Array[String]` — Quienes puedes nombrar en la región: los delegados que no ejercen hoy en ninguna región (en el orden del elenco).
- `espera(region: String) -> int` — Semanas que faltan para poder cambiar otra vez al delegado de la región (0 = ya se puede).
- `verificar(region: String, id: String) -> Dictionary` — ¿Se puede nombrar a `id` en `region` ahora? {ok, razon}.
- `nombrar(region: String, id: String) -> Dictionary` — Nombras a `id` delegado presidencial de `region` (remueves al que estaba). Se guarda como entrada «ext».
- `reproducir(ent: Dictionary) -> void` — Replay de un nombramiento.
- `calidad(id: String) -> float` — Calidad del delegado (−1 a 1): competencia y lealtad vivas respecto de `centro` (50), con los pesos de leyes.json › delegados.
- `pase(s_voz: Dictionary) -> void` — Lo llama VozRegional al final de su pase (gobierno): aprobación regional, cooperación con las obras, fricción o puente con el
- `vista(region: String) -> Dictionary` — Solo salida, para la ficha de la región: {delegado: {id, nombre, rol, retrato, perfil_cargo, animo, relacion, lealtad, competencia,

## `DerivaPersonajes` (`sim/deriva_personajes.gd`)

- `objetivo(_m: MotorTurno, id: String, b: Dictionary) -> float` — Lealtad hacia la que tiende el personaje: su base más su afinidad con tu ideología (memoria por personaje mientras no cambie tu
- `static paso(k: float, n: int) -> float` — Fracción que avanza en `n` semanas una deriva semanal de fracción `k`.
- `pase(_m: MotorTurno, n: int) -> void` — Pase de `n` semanas sobre todo el elenco (derivas semanales compuestas en n semanas) y los hechos cotidianos acumulados.

## `DesafioSemanal` (`sim/desafio_semanal.gd`)

- `static dias_civiles(y: int, m: int, d: int) -> int` — Días desde el 1-ene-1970 de una fecha del calendario gregoriano (algoritmo de H. Hinnant; vale para años negativos).
- `static fecha_civil(dias: int) -> Vector3i` — Inversa de `dias_civiles`: (año, mes, día) del día número `dias` desde el 1-ene-1970.
- `static semana_iso(y: int, m: int, d: int) -> Dictionary` — Semana ISO 8601 de una fecha: {anio, semana, clave «2026-W51», lunes y domingo «AAAA-MM-DD»}. La semana es de lunes a
- `static desfase_chile(unix: int, hora: Dictionary) -> int` — Desfase en segundos de la hora de Chile continental en el instante `unix` (UTC): verano o invierno según leyes.json ›
- `static semana_de_unix(unix: int, hora: Dictionary) -> Dictionary` — Semana ISO de la fecha civil en Chile en el instante `unix`: cambia el lunes a las 00:00 de Chile.
- `static semana_de_hoy(hora: Dictionary = {}) -> Dictionary` — Semana del desafío de hoy: la de la fecha en Chile (con `hora` de leyes.json) o, sin ella, la de la fecha UTC.
- `static segundos_al_cambio(unix: int, hora: Dictionary) -> int` — Segundos que faltan para el próximo lunes a las 00:00 de Chile (el cambio de desafío).
- `static semana_de_clave(clave: String) -> Dictionary` — La semana ISO de una clave «2026-W52» ({} si no tiene esa forma).
- `static semana_vecina(clave: String, delta: int) -> String` — Clave de la semana `delta` semanas antes (negativo) o después de `clave` ("" si la clave no es válida).
- `static numero_semana(clave: String) -> int` — Número correlativo de la semana (semanas desde 1970): semanas seguidas dan números seguidos (rotación y racha).
- `static fnv32(s: String) -> int` — FNV-1a de 32 bits sobre los bytes UTF-8: igual en todas las plataformas y versiones (no depende de String.hash()).
- `static semilla(clave: String) -> int` — Semilla de la partida del desafío de la semana `clave` (en el rango de las semillas normales: menos de 2.000.000.000).
- `static condiciones(clave: String, leyes: Dictionary, regiones: Array, ideologia: Dictionary) -> Dictionary` — Condiciones de partida de la semana `clave`, iguales para todos: modificador, dificultad, región bastión, habilidad,
- `static escenario(cond: Dictionary, datos: Dictionary) -> Dictionary` — Escenario de partida de la semana (entrada de la rotación): uno de data/escenarios (tipo «juego») o un gobierno de data/epocas
- `static partido(cond: Dictionary, datos: Dictionary) -> Dictionary` — Partido inicial del desafío: el de un partido propio con las condiciones de la semana y el modificador ya aplicado a los
- `static crisis_de_la_semana(cond: Dictionary, datos: Dictionary, esc: Dictionary) -> Dictionary` — La crisis central del desafío ({tipo, semana}) con un tipo que cabe en la fecha de esa semana del escenario: en un gobierno de época,
- `static crisis_programada(partido_ini: Dictionary) -> Dictionary` — Crisis central de un desafío ({tipo, semana} de gobierno), leída del partido guardado; {} sin desafío o sin crisis.
- `static aplicar_choque(motor: MotorTurno, partido_ini: Dictionary) -> void` — Empuje único a la economía de una partida de desafío (p. ej. «Cobre a la baja»), leído del partido guardado: sin desafío,
- `static al_asumir(motor: MotorTurno) -> void` — Aprobación que el modificador quita (o da) a una partida que empieza en el gobierno («Asumes cuesta arriba»), leída del partido
- `static empujar(motor: MotorTurno, eco: Variant) -> void` — Suma a la economía los deltas {id: número} (desafío de la semana y modo historia) y deja el primer punto de la serie con el
- `static modificador(leyes: Dictionary, id: String) -> Dictionary` — Modificador `id` de leyes.json › desafio_semanal (para mostrar su nombre); {} si no existe.
- `static verificador(clave: String, puntaje: int, huella: String) -> String` — Código corto (8 cifras hexadecimales) que une semana, puntaje y huella de la partida: un resultado copiado a mano con un
- `static texto_rango(info: Dictionary) -> String` — «del 14 al 20 de diciembre de 2026» (o «del 28 de diciembre de 2026 al 3 de enero de 2027») para una semana de `semana_iso`.

## `DesafioVerificar` (`sim/desafio_verificar.gd`)

- `static huella_partido(partido: Dictionary) -> String` — Huella corta del partido inicial (con su escenario): dos copias del juego con los mismos datos y reglas del desafío la calculan igual.
- `static partido_de_semana(clave: String, datos: Dictionary) -> Dictionary` — El partido con que empieza el desafío de la semana `clave`, tal como lo arma la interfaz al tocar «Jugar el desafío».
- `static carga(motor: MotorTurno, datos: Dictionary, huella_datos: String) -> Dictionary` — Lo que lleva el código de una partida de desafío terminada ({} si no es un desafío).
- `static sin_textos(entradas: Array) -> Array` — Copia de las entradas sin lo que escribió el jugador: el único texto libre del guardado son los nombres de una línea de Metro
- `static con_textos(entradas: Array) -> bool` — ¿Alguna entrada trae un nombre escrito por el jugador? (si no, la partida sin textos es la misma y no hay que reproducirla)
- `static validar(datos: Dictionary, c: Variant, huella_datos: String, semana: String = "") -> Dictionary` — {ok, motivo, resumen}: motivo es uno de RAZONES (vacía si ok). Con `semana` exige que el resultado sea de esa semana.
- `static resumen(motor: MotorTurno) -> Dictionary` — Lo que se cuenta de una partida de desafío terminada: semana, escenario, puntaje, final, indicadores clave, la crisis (calidad y

## `Desenlaces` (`sim/desenlaces.gd`)

- `static textos() -> Dictionary` — Textos de data/desenlaces.json ({} si falta): finales, hechos, personas, legado, destinos y logros.
- `static activo(leyes: Dictionary) -> bool` — ¿Hay catálogo de finales nuevo (leyes.json › desenlaces y sus textos)? Sin él, MotorMandato usa la lista clásica de finales.
- `static catalogo(leyes: Dictionary) -> Array[Dictionary]` — Finales en el orden de evaluación, con su título y pista: [{id, motivo, titulo, pista}] (para la galería de la colección).
- `static desde_periodo(reg: Array) -> int` — Índice del registro de acciones donde empieza el periodo en curso (después del último «periodo_nuevo»; 0 si no hay).
- `static leyes_del_periodo(m: MotorTurno) -> Array[String]` — Cartas aprobadas como ley en el gobierno del periodo en curso, sin repetir, en el orden en que se aprobaron.
- `static emergencias(m: MotorTurno) -> Dictionary` — Eventos que cuentan como emergencia (leyes.json › desenlaces › emergencias): los de las familias listadas, los de id con uno de los
- `static resumen(m: MotorTurno) -> Dictionary` — Ejes del periodo recién cerrado (o en curso), con números y nombres para el relato. Campos numéricos: aprobacion, fiscal, ahorro (caja más FEES), cohesion,
- `static hubo_campana(m: MotorTurno) -> bool` — ¿El periodo en curso pasó por una campaña, la única etapa donde se hacen promesas (MotorCartas)? No en el modo historia, en el segundo
- `static cumple(cond: Dictionary, r: Dictionary, cfg_legado: Dictionary) -> bool` — ¿El resumen `r` cumple todas las condiciones? campo_min y campo_max sobre números; motivo y otros textos por igualdad; carta_ejecutada;
- `static elegir(r: Dictionary, leyes: Dictionary) -> String` — Final de leyes.json › desenlaces › lista que el resumen cumple ("" si ninguno: no debería pasar). Derrota y caída: el primero de
- `static secundario(r: Dictionary, leyes: Dictionary) -> String` — Línea secundaria del epílogo (repaso 29-dic, G-G1): el primer final `secundario` de la lista que el resumen cumple, o "". La
- `static calcular(m: MotorTurno) -> Dictionary` — Final del periodo con su relato: {id, titulo, texto (primer párrafo), parrafos, destinos: [{id, nombre, cargo, texto}], tramo, resumen,

## `DiasRed` (`sim/dias_red.gd`)

- `cfg() -> Dictionary` — data/dias_red.json, dentro de leyes ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} si todavía no hay).
- `abierto() -> Dictionary` — El día que espera respuesta: {id, lin, sem, datos, linea} o {} si no hay.
- `sin_responder() -> Dictionary` — El día que se cerró solo esta semana porque nadie respondió: {id, lin, sem, ap, datos}, o {}.
- `historia(linea: String) -> Dictionary` — Cómo le ha ido a esa línea en sus días difíciles: {total, bien}.
- `amanecer() -> void` — Cada semana de gobierno: se cierra el día sin respuesta y, si toca, llega uno nuevo. Sin líneas propias no hace nada.
- `prever(k: int) -> Dictionary` — Lo que implica la opción `k` hoy: {puede, razon, caja (puntos, negativo = gasto), reserva (vehículos que pide), libres (los que tienes),
- `como_llego() -> Dictionary` — La línea con la frecuencia y el horario que tenía cuando llegó el día: cambiarlos esa misma semana no arregla lo que ya pasó.
- `sin_respuesta() -> float` — Lo que baja la aprobación de la región si no respondes.
- `personas() -> int` — Cuánta gente toca el día que está abierto (una parte de los viajes del día).
- `decidir(k: int) -> Dictionary` — Tu respuesta al día abierto: {ok, bien, texto, ap, caja} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta.

## `DirectorEventos` (`sim/director_eventos.gd`)

- `exportar_memoria() -> Dictionary` — Historial incremental tal como está (para la instantánea): reconstruirlo desde `eventos_ocurridos` no da lo mismo cuando las semanas de la campaña y del gobierno se mezclan.
- `importar_memoria(d: Dictionary) -> void` — Restaura el historial exportado con `exportar_memoria`.
- `reconstruir() -> void` — Tras restaurar una instantánea: rehace el historial incremental del director a partir de lo ocurrido (es lo mismo que fue acumulando aplicar_evento).
- `descansado(evt: Dictionary) -> bool` — El evento puede salir hoy sin romper los descansos: ni él ni su familia hace poco y, si pide decidir, ninguna decisión al azar reciente.
- `mes_actual() -> int` — Mes del calendario (1 a 12) de la semana en curso: desde el ciclo 2 hay un solo reloj; en el ciclo 1 la campaña y el gobierno tienen su fecha base.
- `es_menor(evt: Dictionary) -> bool` — Aviso breve (no pantalla completa): evento aleatorio informativo, sin votación, cuyos efectos suman a lo más `umbral_menor`.
- `elegir_evento(grupo: Dictionary) -> Dictionary` — Elige el evento aleatorio de la semana (o {} si no ocurre ninguno) respetando descansos, estaciones y el ritmo de decisiones del año.
- `elegir_en_cupo(grupo: Dictionary) -> Dictionary` — En gobierno, con el cupo compartido abierto (sim/ritmo_eventos.gd ya tiró la probabilidad de la semana): sortea el evento al azar,
- `elegir_reserva(grupo: Dictionary, familia: String, mult_raiz: float) -> Dictionary` — Cupo propio de la reserva (sim/ritmo_eventos.gd › reserva): un evento de `familia`, con los descansos por evento, por familia y entre
- `static abre_cadena(evt: Dictionary) -> bool` — El evento tiene alguna opción que encadena otro evento.
- `registrar(evt: Dictionary, ahora: int) -> void` — Llamado por aplicar_evento: deja constancia de que el evento ocurrió esta semana.

## `EcosMemoria` (`sim/ecos_memoria.gd`)

- `titulo(origen: String) -> String` — «Consecuencia: «Título de la carta o evento»» en vez del mismo título genérico 260 veces por mandato (revisión 16-dic, E14).
- `texto(p: Dictionary) -> String` — Texto del aviso de la consecuencia diferida `p` (un pendiente de carta que vence ahora), con memoria de las veces anteriores.

## `EjecucionPresupuesto` (`sim/ejecucion_presupuesto.gd`)

- `vigente() -> Dictionary` — Ejecución del presupuesto en curso o por empezar: {anio, desde, hasta, eco} o {} si no hay.
- `aplicar_ley(anio: int, r: Dictionary) -> Dictionary` — Aplica las consecuencias del reparto final `r` (con los recortes del Congreso ya descontados) y deja programada la ejecución del año.
- `amanecer() -> void` — Paso semanal (gobierno): durante el año de vigencia, cada deriva_cada_semanas semanas, empuja los indicadores de cada sector.

## `EleccionFijada` (`sim/eleccion_fijada.gd`)

- `static resolver(fijar: String, ronda: int, electo: bool, balotaje: bool) -> Array` — [electo, balotaje, fijada]: lo votado o, con `fijar` («electo», «balotaje» solo en 1ª vuelta, «derrota»), ese resultado.
- `static registrar(estado: EstadoSimulacion, fijar: String, fijada: bool, accion: Dictionary) -> void` — Anota la acción «eleccion_presidencial» (con «fijada» solo si se impuso un resultado) y la entrada «eleccion» del guardado.
- `static nota(detalle: Dictionary) -> String` — Anotación del hito de una elección cuyo resultado se conservó de la versión anterior ("" si no).

## `EleccionParlamentaria` (`sim/eleccion_parlamentaria.gd`)

- `static dhondt(votos: Array, escanos: int) -> Array[int]` — Escaños por lista con el método D'Hondt (cocientes votos / 1, 2, 3...). Empates: gana la lista de índice menor.
- `static grupo_senado(ciclo: int) -> String` — Mitad del Senado que se renueva en la elección de este ciclo de la carrera.
- `static diputados_del_ciclo(cfg: Dictionary, ciclo: int) -> Dictionary` — Escaños por región que rigen en la elección de este ciclo: los de la Ley 20.840 (2017 a 2025) y, desde el ciclo
- `static calcular(filas: Array, cfg: Dictionary, ciclo: int, escanos_afiliacion: int, total_senadores: int, previo: Dictionary = {}, listas: Dictionary = {}, semilla: int = 0) -> Dictionary` — `filas`: detalle por región de VotoRegional.calcular ({id, voto}). `previo`: resultado anterior (sus senadores no renovados se conservan).
- `static con_distritos(ce: Dictionary, catalogo: Dictionary) -> Dictionary` — congreso_electo con la fila distritos_electorales de leyes.json (etapa 6, §EC); igual que ce si no existe o está inactiva.
- `static distritos_de(cfg: Dictionary, region: String) -> Array` — Distritos reales de la región (leyes.json › distritos_electorales), en orden de número; [] si no hay datos por distrito.
- `static ruido_distrito(numero: int, ciclo: int, puntos: float) -> float` — Desvío ILUSTRATIVO del voto del distrito respecto del regional: determinista (solo depende del distrito y del ciclo; no usa el azar de la partida).
- `static por_distritos(cfg: Dictionary, ciclo: int, region: String, voto_region: float, cupos: int, aportes: Array = []) -> Array` — Reparto de los diputados de la región distrito por distrito. Voto del distrito = voto regional + ruido centrado (el promedio ponderado

## `EleccionesVecinas` (`sim/elecciones_vecinas.gd`)

- `afin(el: Dictionary) -> bool` — Resultado ficticio y determinista: ¿gana un gobierno afín a Chile?
- `delta_relacion(iso: String) -> float` — Lo que las elecciones ya ocurridas de ese país suman a la relación con Chile (0 fuera de gobierno o sin elecciones).
- `eventos_semana() -> Array[Dictionary]` — Noticias de las elecciones vecinas que caen en la semana que se procesa (para la lista de MotorEventos y el noticiero).

## `EmpresasEpisodios` (`sim/empresas_episodios.gd`)

- `cfg() -> Dictionary` — Configuración de los episodios ({} si los datos no la traen).
- `abiertos() -> Dictionary` — Solo salida: {id: {t, desde}} de los episodios sin resolver (copia).
- `de(id: String) -> Dictionary` — Episodio abierto de una empresa ({} si no tiene).
- `vence(id: String) -> int` — Semana en que el episodio abierto de la empresa se aplica solo como «ignorar» (-1 si no hay episodio).
- `abrir(id: String, tipo: String) -> void` — Abre un episodio `tipo` en la empresa si los datos lo traen y no tiene otro abierto.
- `verificar(id: String, opcion: String) -> Dictionary` — ¿Se puede resolver el episodio de la empresa `id` con `opcion`? {ok} o {ok:false, razon}.
- `resolver(id: String, opcion: String) -> String` — Aplica la opción elegida (ya verificada), cierra el episodio y devuelve su texto.
- `amanecer() -> void` — Los episodios vencidos se aplican como «ignorar» (en orden de id, determinista).
- `empleo(id: String, clave: String) -> void` — Aprobación por empleo en las regiones de la empresa (empleo_regional › clave), repartida entre ellas.
- `regional(id: String, v: float) -> void` — Suma `v` de aprobación repartida entre las regiones donde opera la empresa (nada si no tiene foco regional).

## `EmpresasPartes` (`sim/empresas_partes.gd`)

- `partes(me: MotorEmpresas, _m: MotorTurno) -> Dictionary` — {precio, gestion} por semana de las empresas de `me` (= MotorEmpresas._partes): mismo cálculo que resultado_anual por empresa, con las tablas leídas una vez.

## `EmpresasPropiedad` (`sim/empresas_propiedad.gd`)

- `cfg() -> Dictionary` — Cifras de propiedad ({} si leyes.json no las trae).
- `modelo_de(id: String) -> String` — Modelo de gestión elegido para la empresa ("" si conserva el de partida).
- `resultado_modelo(id: String) -> float` — Fracción de |resultado base| que el modelo suma al año (0 sin modelo).
- `vigentes(base: Array) -> Array` — Catálogo real sin las cerradas ni las vendidas del todo (las vendidas en parte quedan como «parcial» con su parte) más las creadas.
- `flujo_perdido_anual(base: Array) -> float` — Resultado base anual de las empresas reales vendidas o cerradas que ya no llega a la caja (en la caja de partida sí estaba).
- `n_creadas() -> int` — Empresas creadas en la partida (también las ya vendidas o cerradas).
- `limite_creadas() -> int` — Empresas que se pueden crear en la carrera (§DU): creadas_por_gobierno por cada gobierno, el actual y los cerrados (acumulable).
- `costo_crear(modelo: String) -> float` — Caja fiscal que cuesta crear una empresa con ese modelo (el socio privado de la mixta pone parte); sube con cada empresa ya creada.
- `venta(e: Dictionary, b: String) -> float` — Ingreso único por privatizar («parcial» o «total») la parte que hoy tiene el Estado: múltiplo × resultado de hoy, con piso.
- `indemnizacion(e: Dictionary) -> float` — Costo fiscal de cerrar la empresa (indemnizaciones por su dotación).
- `verificar(accion: String, a: String, b: String) -> Dictionary` — crear (a = sector, b = modelo), privatizar (a = id, b = parcial|total), cerrar (a = id) o modelo (a = id, b = modelo).
- `aplicar(accion: String, a: String, b: String) -> String` — Aplica una acción ya verificada (la registra MotorEmpresas). Devuelve el texto para el jugador.
- `periodo() -> void` — Cada periodo: aprobación de cada modelo y, en el Estado empresario, posibles críticas por competir con privados (azar sembrado).
- `verificar_retiros(retiros: Variant) -> Dictionary` — ¿Sirve este reparto de retiros {id: porcentaje} para la Ley de Presupuestos? Solo empresas vigentes de control total y
- `fijar_retiros_ley(anio: int, retiros: Variant) -> Dictionary` — Gancho de V3-10 para la Ley de Presupuestos (sim/motor_ley_presupuestos.gd): fija el retiro de utilidades {id: porcentaje} del
- `retiro_anual() -> void` — V3-10 autónomo: en la última semana del plazo de la Ley de Presupuestos, si esa ley no fijó los retiros del año, el directorio
- `retiro_fijado(anio: int) -> String` — Quién fijó los retiros de ese año: "ley", "directorio" o "" si nadie todavía.
- `sector_de_carta(carta_id: String) -> String` — Sector del catálogo que crea esta carta de ley ("" si la carta no crea una empresa).
- `existe(sector: String) -> bool` — ¿Ya hay una empresa vigente de ese sector creada en la partida? (las del catálogo real con el mismo nombre también cuentan)
- `carta_repetida(carta_id: String) -> bool` — §FB (dueño: «hay proyectos de ley que crean empresas del estado aun estas ya habiendo siendo creada»): true si la carta crea una empresa que ya existe.
- `crear_por_ley(carta_id: String) -> String` — La ley de la carta ya se aprobó y se pagó: crea la empresa (modelo de la ley, sin volver a cobrar). Si ya existía, la capitaliza.

## `EncargosMinistros` (`sim/encargos_ministros.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › encargos_ministros ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Sección activa en leyes.json? En una época histórica se apaga, como la hoja de ruta: los encargos nombran instituciones de hoy
- `de_ministro(ministro_id: String) -> Dictionary` — El encargo propio del ministro (según su ministerio) con el remate de su estilo: {titulo, texto, efectos, estilo, remate}; {} si no tiene.
- `espera(ministro_id: String) -> int` — Semanas que faltan para que el ministro pueda volver a hacer su encargo (0 = ya puede).
- `verificar(ministro_id: String) -> Dictionary` — ¿Puede el ministro hacer su encargo ahora? {ok, razon}.
- `disponibles() -> Array[String]` — Ministros del gabinete que pueden hacer su encargo ahora, en el orden del gabinete.
- `prob_fallo(ministro_id: String) -> float` — Probabilidad de que el encargo salga mal (la de una carta de su propia área).
- `encargar(ministro_id: String) -> Dictionary` — El ministro hace su encargo propio. Se guarda como entrada «ext».
- `reproducir(ent: Dictionary) -> void` — Replay de un encargo.

## `Encuestadoras` (`sim/encuestadoras.gd`)

- `publicadas() -> Array` — Todas las encuestas guardadas, de la más antigua a la más reciente (solo lectura).
- `de(enc_id: String) -> Array` — Encuestas de una encuestadora, de la más antigua a la más reciente.
- `ultimas() -> Dictionary` — Última encuesta de cada encuestadora que ya publicó: {id: encuesta}.
- `toca(enc: Dictionary, sem: int) -> bool` — ¿Publica esta encuestadora en la semana `sem`? (cadencia y desfase).
- `ruido(sem: int, enc_id: String, k: int) -> float` — Error de muestreo entre -1 y 1 de la medición `k` (0 = aprobación, 1.. = temas en su orden) de una encuestadora en una semana.
- `reales() -> Dictionary` — Aprobación verdadera de cada tema {id: x}: aprobación general + sesgo del tema + desvío de sus indicadores desde su valor inicial (con
- `medir(enc: Dictionary, real: float, r: float) -> float` — Lo que publica la encuestadora sobre un valor verdadero con un error `r` (-1 a 1): efecto de casa + r × su ruido, entre 0 y 100, con un decimal.
- `publicar(sem: int) -> void` — Publica las encuestas que tocan esta semana (las llama MotorPrensa al final de su amanecer). La aprobación verdadera por tema se

## `Encuestas` (`sim/encuestas.gd`)

- `static registrar(m: MotorTurno) -> void` — Anota la encuesta de la semana (intención de voto, margen, umbral, rival, regiones débiles) sin usar el azar de la partida.

## `EntrevistasCampana` (`sim/entrevistas_campana.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — Sección entrevistas_campana de leyes.json ({} si no está: no hay entrevistas).
- `static toca(m: MotorTurno, hechos: Dictionary) -> bool` — ¿Corresponde una entrevista esta semana (o quedó una atrasada)? Solo en la primera vuelta de la campaña.
- `static pendiente_nueva(m: MotorTurno, hechos: Dictionary, desde: int) -> Dictionary` — Arma la entrevista que toca y la marca en `hechos`: {tipo, region:"", desde, id:"", medio, tema}. El tema no se repite en la campaña.
- `static opciones(m: MotorTurno, p: Dictionary) -> Array` — Respuestas de la entrevista pendiente con su huella ajustada al medio (premio o castigo al estilo) y su riesgo: lo que resuelve
- `static evento(m: MotorTurno, p: Dictionary, rival: String) -> Dictionary` — Título (el medio y lo que premia) y descripción (la pregunta, con el nombre del rival si va); las opciones las arma quien llama.

## `EntrevistasGabinete` (`sim/entrevistas_gabinete.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — Sección leyes.json › crisis_gabinete ({} si no existe: el módulo queda apagado).
- `static del_elenco(m: MotorTurno, slot: String) -> Dictionary` — Figura del elenco ampliado que calza con ese ministerio: {ministerio, id, estilo, bono_ejecucion, riesgo_escandalo, reduccion_costo_pa}
- `static terna(m: MotorTurno, slot: String) -> Array[String]` — Candidatos para reemplazar al ministro de `slot`: los de data/ministros.json para ese cargo (por id) y la figura del elenco que calza,
- `static es_del_elenco(m: MotorTurno, id: String) -> bool` — ¿Es una figura del elenco ampliado (aún no nombrada o ya inyectada en el catálogo)?
- `static datos(m: MotorTurno, slot: String, id: String) -> Dictionary` — Ficha completa del candidato (para la entrevista y las pruebas; la interfaz solo muestra lo que se reveló): {id, nombre, cargo, estilo,
- `static nivel(m: MotorTurno, d: Dictionary, pregunta: String) -> String` — Nivel que deja ver la pregunta: «alta» (fortaleza), «media», «baja» (riesgo), «rota» (lealtad de alguien que ya sacaste) o «aliado»
- `static responder(m: MotorTurno, slot: String, id: String, pregunta: String) -> Dictionary` — Respuesta a una pregunta: {pregunta, texto_pregunta, nivel, respuesta, fortaleza, riesgo, revela}. La respuesta sale del banco de
- `static resumen(respuestas: Array) -> String` — «Técnica sólida, pero choca con el partido»: fortalezas y riesgos de lo ya preguntado en una línea ("" si aún no se sabe nada).
- `static minuscula_inicial(s: String) -> String` — Una pieza en medio de la frase: solo su primera letra va en minúscula («Choca con RN» -> «choca con RN»); el resto, con sus siglas
- `static inyectar(m: MotorTurno, slot: String, id: String) -> void` — Una figura del elenco nombrada ministra entra al catálogo de ministros de este motor con su id y los números de
- `static reinyectar(m: MotorTurno) -> void` — Repone en el catálogo a las figuras del elenco nombradas en la partida (al restaurar una instantánea, que no rehace las entradas).

## `Epoca` (`sim/epoca.gd`)

- `static indice() -> Dictionary` — Índice de épocas y gobiernos (data/epocas/indice.json) con la configuración del escenario; {} si no está.
- `static cargar(id: String) -> Dictionary` — Paquete de una época por su id («transicion_1990_hoy»); {} si no existe en el índice.
- `static gobierno(epoca: Dictionary, gob_id: String) -> Dictionary` — Gobierno de la época por su id; {} si no está.
- `static epoca_de(gob_id: String) -> Dictionary` — Paquete de la época que contiene el gobierno `gob_id` (recorre el índice); {} si ninguna lo tiene.
- `static a_escenario(datos: Dictionary, epoca: Dictionary, gob_id: String, nombres_reales := true) -> Dictionary` — Escenario (formato de docs/ESCENARIOS.md) para el gobierno `gob_id` de `epoca`; {} si el gobierno no existe.
- `static genericos_fuera(datos: Dictionary, cfg: Dictionary, anio: int, anios := 0) -> Array` — Ids de los eventos del juego cuyo «desde» (indice.json › escenario.eventos_genericos, copia de la clasificación curada) es posterior a
- `static cartas_fuera(datos: Dictionary, cfg: Dictionary, anio: int, eventos_fuera: Array, pozos_propias: Array = [], sin_congreso := false) -> Array` — Ids de las cartas del juego que no entran en un gobierno que empieza en `anio`, en el orden del catálogo: las de «desde» posterior
- `static anios_mandato(g: Dictionary) -> int` — Años cumplidos entre el inicio y el fin del gobierno (1990-03-11 a 1994-03-11: 4; 1994 a 2000: 6), con fechas parciales tal cual.

## `EpocaBandoListas` (`sim/epoca_bando_listas.gd`)

- `static de(datos: Dictionary, b: Dictionary) -> Dictionary` — Las listas del bando `b` que vienen como Array, sin repetir y solo con ids que el juego tiene (EscenarioListas.ids_lista); las demás no

## `EpocaCascara` (`sim/epoca_cascara.gd`)

- `static ausentes(datos: Dictionary, cfg: Dictionary, anio: int) -> Array` — Cargos del juego que no existían al empezar un gobierno de `anio`, en el orden de data/ministros.json.
- `static eventos_fuera(datos: Dictionary, cfg: Dictionary, anio: int) -> Array` — Eventos del juego de un ministro cuyo cargo no existía («evt_min_educacion» antes de 1927): salen del catálogo con quitar_eventos.
- `static campo(datos: Dictionary, cfg: Dictionary, _g: Dictionary, anio: int, sin_congreso: bool) -> Dictionary` — El campo «cascara» del gobierno `g` que empieza en `anio` ({} si no cambia nada).
- `static calendario(datos: Dictionary, cfg: Dictionary, g: Dictionary, inicio: String) -> Dictionary` — El campo «calendario» de un gobierno de época: su inicio y su fin real (al menos min_semanas; con un final histórico evitable,
- `static finales(dl: Dictionary, cfg: Dictionary, g: Dictionary, inicio: String, r: Dictionary) -> Array` — Los finales históricos del gobierno, con la fecha pasada a la semana del mandato que la contiene (`dl`: datos con el calendario).

## `EpocaDesignados` (`sim/epoca_designados.gd`)

- `static en_fecha(cfg: Dictionary, fecha: String) -> Dictionary` — {designados, vitalicios, total} en ejercicio el día `fecha` (AAAA-MM-DD; desde ≤ fecha < hasta). `cfg` es indice.json › escenario.
- `static separar(cfg: Dictionary, g: Dictionary, bandos: Array) -> int` — Saca de los bandos del gobierno `g` los senadores no electos y los agrega como bandos propios (al final, con la ideología y la
- `static electos(bandos: Array, pesos: Array) -> Array` — Pesos del Senado con los bandos no electos en 0 (los electos se reparten los escaños de los partidos sin ellos).
- `static fijar(bandos: Array, esc_sen: Array) -> void` — Escaños fijos de los bandos no electos (los suyos, sin escalar).
- `static campo(bandos: Array, agregar: Array, camaras: Dictionary, n: int) -> void` — `congreso.institucionales` del escenario: cuántos y los ids de sus partidos. Nada si no hay o si el Senado es el de hoy.

## `EpocaEconomia` (`sim/epoca_economia.gd`)

- `static campo(datos: Dictionary, epoca: Dictionary, g: Dictionary, cfg_esc: Dictionary, r: Dictionary, anio: int) -> Dictionary` — Campo «economia» del escenario del gobierno `g` que empieza el año `anio` ({} si no hay datos).

## `EpocaEventos` (`sim/epoca_eventos.gd`)

- `static eventos(datos: Dictionary, epoca: Dictionary, g: Dictionary, cfg: Dictionary, r: Dictionary) -> Array` — Eventos del escenario para el gobierno `g` de `epoca`, en el formato de EscenarioEventos. `cfg` = indice.json › escenario.
- `static fechas_fijas(datos: Dictionary, cfg: Dictionary, inicio: String, fuera: Array) -> Array` — Eventos genéricos anclados a una fecha civil (indice.json › escenario.eventos_genericos.fecha_fija, copia de la clasificación curada de
- `static desde_el_fin(datos: Dictionary, dl: Dictionary, cfg: Dictionary, mover: Dictionary, quitar: Array) -> void` — Eventos que se cuentan desde el fin del mandato (indice.json › escenario.eventos_genericos.desde_el_fin; repaso conjunto 2, R1 · E6):
- `static en_curso(dl: Dictionary, cfg: Dictionary, inicio: String, mover: Dictionary, quitar: Array, otros: Array) -> void` — Eventos al azar «en_curso» (indice.json › escenario.eventos_genericos.en_curso; repaso conjunto 2, R1): si el gobierno empieza antes
- `static fuera(ev: Dictionary, g: Dictionary, corte: String) -> bool` — ¿Queda fuera de los eventos del escenario? Resultado sin verificar, o fecha (su último día posible) posterior a `corte` ("" = sin corte).

## `EpocaFiguras` (`sim/epoca_figuras.gd`)

- `static todo() -> Dictionary` — data/epocas/figuras.json ({} si falta o está dañado).
- `static tipos() -> Array` — [[id, etiqueta]] en el orden en que se agrupan en la interfaz.
- `static de_gobierno(gob_id: String) -> Array` — Figuras jugables en el gobierno `gob_id`, agrupadas por tipo (orden de tipos) y, dentro, en el orden del archivo:
- `static partido_de(esc: Dictionary, bando: String) -> String` — Id, dentro del escenario de Epoca.a_escenario, del bando `bando` del paquete ("" si no quedó en el escenario).
- `static opciones(datos: Dictionary, epoca: Dictionary, gob_id: String, esc: Dictionary) -> Array` — Lo que ofrece «Jugar como…» en el gobierno: cada figura de de_gobierno cuyo bando está en el escenario `esc`, con `partido` y
- `static con_figura(esc: Dictionary, op: Dictionary) -> Dictionary` — Copia del escenario para jugar como la figura `op` (una de opciones): desde la campaña, con `jugador` y, si lo trae, `rival`.
- `static por_epoca() -> Array` — Para la vista «Personajes»: [{epoca: {id, titulo}, figuras: [{figura, nombre, nacimiento, fallecimiento, resena, fuente,
- `static vida(f: Dictionary) -> String` — «1908-1973» (los años de nacimiento y muerte; «?» si no se sabe cuándo nació).

## `EpocaLegitimidad` (`sim/epoca_legitimidad.gd`)

- `static campo(datos: Dictionary, epoca: Dictionary, g: Dictionary, cfg: Dictionary, r: Dictionary) -> Dictionary` — El campo «legitimidad» para el gobierno `g` de `epoca` ({} si su régimen no se mide por legitimidad).

## `EpocaMecanica` (`sim/epoca_mecanica.gd`)

- `static aplicar(datos: Dictionary, g: Dictionary, cfg: Dictionary, r: Dictionary, esc: Dictionary) -> void` — Agrega a `esc` el medidor del gobierno `g` (si la colección trae uno) y ajusta sus eventos y su economía.

## `EpocaModos` (`sim/epoca_modos.gd`)

- `static partido_gobernante(esc: Dictionary, g: Dictionary) -> String` — Id, dentro del escenario, del bando del gobernante ("" si el gobierno no trae bando o el bando no quedó en el escenario).
- `static info(datos: Dictionary, epoca: Dictionary, gob_id: String, esc: Dictionary) -> Dictionary` — Modos que ofrece el gobierno `gob_id` para su escenario `esc` (el de Epoca.a_escenario): {jugar_como: {nombre ("" si no es
- `static sin_notas(t: String) -> String` — El estilo sin las oraciones que son notas del dataset sobre la regla de personas («Murió en 2024: utilizable desde 2029.»): nunca
- `static con_modo(esc: Dictionary, modo: String, inf: Dictionary) -> Dictionary` — Copia del escenario con el modo elegido: «jugar_como» empieza en el gobierno con `jugador`; «enfrentar» empieza en la campaña (sin
- `static historia_siguiente(datos: Dictionary, epoca: Dictionary, g: Dictionary) -> String` — Lo que vino después en la historia real, como texto para el escenario ("" sin un gobierno siguiente ni «en curso»).
- `static siguiente(g: Dictionary) -> Dictionary` — El primer gobierno del índice que empieza cuando `g` termina (con la tolerancia de escenario.modos.tolerancia_dias):
- `static gobierno_siguiente(gob_id: String) -> String` — Id del gobierno que sigue a `gob_id` en la historia real (siguiente); "" si no hay (hoy) o `gob_id` no es de las épocas.
- `static gobierno_del_escenario(esc_id: String) -> String` — Id del gobierno de las épocas cuyo escenario (Epoca.a_escenario) lleva el id `esc_id`; "" si ninguno (un escenario de la comunidad,
- `static de_epoca(esc: Variant) -> bool` — true si `esc` es el escenario de un gobierno de las épocas (por su id: gobierno_del_escenario).

## `EpocaPropias` (`sim/epoca_propias.gd`)

- `static anio(v: Variant) -> int` — Año de un límite «desde»/«hasta»: el número, o los cuatro primeros dígitos de una fecha AAAA-MM-DD.
- `static ventana(x: Dictionary, g: Dictionary, ce: Dictionary) -> Array` — [primer día, último día] (días desde 1970) en que la entrada `x` vale para el gobierno `g` (ver la cabecera); [] si no lo toca.
- `static cartas(datos: Dictionary, cfg: Dictionary, g: Dictionary, r: Dictionary) -> Array` — Cartas propias para el gobierno `g`: copias de las de indice.json › escenario.propias.cartas cuya ventana no está vacía, en el orden
- `static eventos(datos: Dictionary, cfg: Dictionary, g: Dictionary, inicio: String, hechos: Array, r: Dictionary) -> Array` — Eventos genéricos de la época para el gobierno `g` (ver la cabecera): copias con id, tipo, etapa y día; `hechos` son los eventos que

## `EpocaRamas` (`sim/epoca_ramas.gd`)

- `static aplicar(cfg: Dictionary, evs: Array, r: Dictionary) -> Array` — Copia de `evs` con las ramas de cfg › ramas (ver la cabecera).

## `EpocaRecorte` (`sim/epoca_recorte.gd`)

- `static recortar(bandos: Array, cam: Array, sen: Array, maximo: int, cfg: Dictionary) -> Array` — Con más bandos que el máximo de partidos se quedan los de más peso en la Cámara (empates por orden) y el resto se une en «Otros

## `EquilibrioAprobacion` (`sim/equilibrio_aprobacion.gd`)

- `static nivel(leyes: Dictionary) -> float` — Aprobación de equilibrio del juego: el ancla base de la dinámica semanal más lo medido sobre ella.
- `static umbral(leyes: Dictionary, rel: Variant) -> float` — Umbral absoluto de aprobación para un umbral relativo `rel` (puntos sobre el equilibrio; negativo = bajo el equilibrio).

## `Escenario` (`sim/escenario.gd`)

- `static reglas(datos: Dictionary = {}) -> Dictionary` — Límites del formato (data/escenarios/reglas.json): los de `datos` si Datos.cargar_todo los trajo; si no, los del disco (una vez).
- `static hay(esc: Variant) -> bool` — true si `esc` es un escenario no vacío (un partido sin escenario guarda {} o nada).
- `static en_blanco(s: String) -> bool` — true si el texto no tiene nada visible: vacío o solo caracteres de código 32 o menor y espacios de Unicode (ESPACIOS). Misma regla en
- `static forma_valida(esc: Variant) -> bool` — Revisión estructural sin los catálogos (la usa ValidarGuardado): objeto, formato y versión conocidos, solo claves conocidas y tamaño.
- `static errores(esc: Variant, datos: Dictionary, politica := true) -> Array[String]` — Lista de errores en español (vacía si el escenario se puede jugar). Revisa forma, textos, ids, sumas de escaños y partidos finales.
- `static catalogo_partidos(datos: Dictionary, e: Dictionary) -> Array` — Partidos de la partida con el escenario `e` aplicado (copia; `datos` no cambia). Supone el escenario ya validado. Lo usa el editor
- `static aplicar(datos: Dictionary, esc: Variant) -> Dictionary` — Datos con el escenario aplicado: copia de primer nivel de `datos` con coalición, ministros, voces regionales, eventos y cartas copiados y cambiados.

## `EscenarioApoyo` (`sim/escenario_apoyo.gd`)

- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, final: Array, out: Array[String]) -> void` — Ids que son partidos del escenario y puntos con los que la satisfacción inicial queda entre 0 y 100.
- `static marcar(final: Array, e: Dictionary) -> void` — Pone MARCA en las copias de `final` que nombra el escenario (ya validado).
- `static de(partido: Dictionary) -> float` — Puntos de apoyo inicial del partido del catálogo (0 sin escenario o sin la marca).
- `static de_bandos(cfg: Dictionary, gob_id: String, bandos: Array, partidos: Array) -> Dictionary` — El campo para un escenario de época (Epoca.a_escenario): puntos por partido según la posición de su bando (`partidos[i]` se armó

## `EscenarioBloques` (`sim/escenario_bloques.gd`)

- `static marcar(final: Array, e: Dictionary) -> void` — Marca con CAMPO los partidos de `final` (copias) cuyo bloque declaró el escenario `e` y que tienen al menos un compañero.
- `static hay(partidos: Variant) -> bool` — true si algún partido del catálogo (lista o diccionario id -> partido) pertenece a un bloque declarado.
- `static bloques(partidos: Array) -> Dictionary` — alias -> [siglas] de los bloques declarados (para el editor y la ficha), en el orden del catálogo.
- `static factores(partidos: Dictionary, coalicion: Dictionary, pacto: Array) -> Dictionary` — id -> fracción (0 a 1) de sus escaños que vota con el gobierno. Los aliados votan según su satisfacción, como siempre; los de un

## `EscenarioCalendario` (`sim/escenario_calendario.gd`)

- `static hay(e: Dictionary) -> bool` — true si el escenario trae un calendario propio.
- `static otro_tiempo(esc: Variant) -> bool` — ¿La partida empieza en otra fecha que la del juego? Los sistemas con textos de hoy (indultos §IN, cartas §VC) no aparecen ahí.
- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static dias(iso: String) -> int` — Días desde el 1-ene-1970 de una fecha AAAA-MM-DD (negativos antes de 1970).
- `static iso(n: int) -> String` — Fecha AAAA-MM-DD del día `n` desde el 1-ene-1970.
- `static fecha_valida(v: Variant) -> bool` — ¿Es una fecha AAAA-MM-DD que existe? (el 30 de febrero no: al ida y vuelta cambia).
- `static correr(fecha: String, n: int) -> String` — La fecha `n` días después (o antes, con `n` negativo).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores del campo `calendario` (ver la cabecera: seguridad siempre; política con `politica`).
- `static dias_mandato(e: Dictionary, leyes_juego: Dictionary) -> int` — Días del mandato con el calendario del escenario: semanas enteras hasta `fin_mandato` (hacia arriba) o los del juego.
- `static datos_con(datos: Dictionary, e: Dictionary) -> Dictionary` — `datos` con las leyes del calendario del escenario (copia de primer nivel), para medir días y semanas contra su mandato; `datos`
- `static leyes(leyes_juego: Dictionary, e: Dictionary) -> Dictionary` — Leyes con el calendario del escenario (supone el escenario ya validado): copia de primer nivel con las secciones que cambian copiadas.

## `EscenarioCamaras` (`sim/escenario_camaras.gd`)

- `static hay(e: Dictionary) -> bool` — true si el escenario cambia el Congreso (tamaño propio o sin Congreso).
- `static es_sin(e: Dictionary) -> bool` — true si el escenario no tiene Congreso (se gobierna por decreto).
- `static sin_congreso(leyes: Dictionary) -> bool` — true si las leyes de la partida (catalogo_leyes) son las de un escenario sin Congreso.
- `static forma_valida(e: Dictionary) -> bool` — Tipos de los campos (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, out: Array[String]) -> void` — Errores de `congreso` y `sin_congreso` (seguridad; no dependen de reglas.json).
- `static valido(e: Dictionary, datos: Dictionary) -> bool` — true si `congreso` y `sin_congreso` no tienen errores (o no están).
- `static datos_con(datos: Dictionary, e: Dictionary) -> Dictionary` — `datos` con el hemiciclo del escenario (copia de los niveles que cambian), para medir los escaños de los partidos contra el
- `static partidos(total_partidos: int, total_hoy: int, total_epoca: int) -> int` — Escaños que reparten los partidos en una cámara de `total_epoca`: la misma fracción que hoy (los partidos del juego suman 44 de 50
- `static totales_partidos(datos: Dictionary, e: Dictionary) -> Dictionary` — {senado, camara}: escaños que reparten los partidos del escenario (los del juego en una partida normal o sin `congreso`).
- `static leyes(l: Dictionary, e: Dictionary) -> Dictionary` — Leyes de la partida con el Congreso del escenario (copia; `l` no cambia). Sin los campos, las mismas leyes.
- `static institucionales(hc: Dictionary) -> int` — Senadores no electos de la partida (0 en una partida normal y fuera de 1990-2006).
- `static es_institucional(hc: Dictionary, partido_id: String) -> bool` — true si el partido es un bloque de senadores no electos (no entra a la coalición).
- `static firmes(votos: int, hc: Dictionary, camara: String = "senadores") -> int` — Votos firmes de un evento de los datos (votos_firmes_base, pensados para el Senado de hoy) en la cámara de la partida: llevados a la
- `static eventos_con_congreso(datos: Dictionary) -> Array` — Ids de los eventos del juego que solo tienen sentido con un Congreso (en el orden del catálogo): acusaciones constitucionales
- `static de_epoca(datos: Dictionary, cfg: Dictionary, epoca: Dictionary, g: Dictionary) -> Dictionary` — Campos del Congreso para un gobierno de una época: {"sin_congreso": true} si la época o el gobierno no tienen Congreso

## `EscenarioCartas` (`sim/escenario_cartas.gd`)

- `static campo(e: Dictionary) -> String` — Campo del mazo que trae el escenario: CONSERVAR, CAMPO o "" (ninguno; con los dos, CAMPO: errores lo rechaza).
- `static hay(e: Dictionary) -> bool` — true si el escenario cambia el mazo: quita cartas, trae una lista blanca (aunque traiga todas) o trae cartas propias.
- `static forma_valida(e: Dictionary) -> bool` — Tipo de los campos y que no vengan los dos (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, out: Array[String], extra: Array = []) -> void` — Errores del mazo (seguridad, sin reglas.json): un solo campo, lista de ids de cartas del juego, sin repetir, a lo más tantos como
- `static libre(c: Dictionary) -> bool` — ¿Carta de uso libre que siempre puede volver a la mano? No única (= FichasCartas: sin «unica», ley, obra, propuesta del Comité ni
- `static faltan(datos: Dictionary, quitar: Array, extra: Array = []) -> Array` — Pozos bajo el piso tras quitar `quitar`: [[año (0 = oposición), cartas que quedan, mínimo]], en orden (años y luego la oposición).
- `static quitadas(datos: Dictionary, e: Dictionary) -> Array` — Ids de las cartas del juego que el escenario deja fuera (con cualquiera de los dos campos), en el orden del catálogo.
- `static lista_corta(datos: Dictionary, quitar: Array) -> Array` — [campo, lista] más corta para quitar `quitar` (ids del juego, sin repetir): [CAMPO, quitar] o [CONSERVAR, las demás en el orden del
- `static reservar(datos: Dictionary, quitar: Array, desde: Dictionary, extra: Array = [], fijas: Dictionary = {}) -> Array` — `quitar` sin las cartas que hacen falta para el piso: para el primer pozo corto, las cartas quitadas de ese pozo de «desde» menor (las
- `static temas(datos: Dictionary, e: Dictionary) -> Dictionary` — Temas (categorías) de las cartas que pueden circular en el gobierno con el escenario `e`: las del juego que deja su mazo y las
- `static armar(datos: Dictionary, e: Dictionary) -> Array` — [cartas, índices] de la partida con el escenario (supone el escenario ya validado): copia de la lista sin las quitadas (o solo con

## `EscenarioCartasPropias` (`sim/escenario_cartas_propias.gd`)

- `static hay(e: Dictionary) -> bool` — true si el escenario trae cartas propias.
- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static cotas(datos: Dictionary) -> Dictionary` — Lo que permite el catálogo del juego: ids, categorías, el mayor |delta| por costo, indicador y alcance (en efectos, riesgo y diferido;
- `static clave(costo: int, ind: String, alcance: String) -> String` — Clave de `cotas`: costo, indicador («» para la campaña) y alcance («» si el efecto no lo trae).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores de `cartas` (ver la cabecera) y, después, los del mazo (EscenarioCartas.errores), con las cartas propias válidas contando
- `static cartas(e: Dictionary) -> Array` — Cartas propias del escenario en el formato completo del catálogo (supone el escenario ya validado), en su orden. Se reutiliza la
- `static pozos(e: Dictionary, leyes: Dictionary) -> Array` — Pozos del piso del mazo a los que suma cada carta propia (EscenarioCartas._pozos): las de uso libre de las categorías de cualquier

## `EscenarioCascara` (`sim/escenario_cascara.gd`)

- `static de(esc: Variant) -> Dictionary` — El campo `cascara` del escenario ({} si no lo trae o no es un objeto).
- `static oculto(esc: Variant, clave: String) -> bool` — ¿El escenario oculta este sistema de hoy? (lo consulta Desbloqueos.visible).
- `static regiones_fuera(esc: Variant) -> Array` — Ids de las regiones fuera del territorio de la época ([] sin el campo).
- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores del campo `cascara` (ver la cabecera: seguridad siempre; política con `politica`).
- `static aplicar(d: Dictionary, datos: Dictionary, e: Dictionary) -> void` — Aplica la cáscara sobre `d`, la copia de primer nivel de Escenario.aplicar (supone el escenario validado): ministros, leyes del
- `static corto(mi: Dictionary, slot: String) -> String` — Nombre corto del cargo de un ministro: el de la época si la cáscara lo puso en la copia («Guerra y Marina»), si no "".

## `EscenarioCongreso` (`sim/escenario_congreso.gd`)

- `static hay(e: Dictionary) -> bool` — true si el escenario trae fuerza por región (Congreso «elegido»).
- `static errores(e: Dictionary, final: Array, datos: Dictionary, politica: bool) -> Array[String]` — Forma de `fuerza_regional`: regiones del juego, partidos del escenario y números de 0 a 100. Con `politica`, además, cada
- `static resultado(datos: Dictionary, final: Array, fz: Dictionary, e: Dictionary = {}) -> Dictionary` — {partido_id: {"senado": n, "camara": n}} con la fuerza por región. `final` es el catálogo del escenario ya armado; `e`, el escenario
- `static restos_mayores(pesos: Array, total: int) -> Array[int]` — Reparte `total` en proporción a `pesos` (enteros) con el método de restos mayores. Empates: el índice menor.
- `static aplicar(datos: Dictionary, final: Array, fz: Dictionary, e: Dictionary = {}) -> void` — Pone en el catálogo `final` los escaños que da la fuerza por región.

## `EscenarioEconomia` (`sim/escenario_economia.gd`)

- `static hay(e: Dictionary) -> bool` — true si el escenario trae una economía propia.
- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores del campo `economia` (ver la cabecera: seguridad siempre; política con `politica`).
- `static techo(d: Dictionary) -> float` — Máximo de un indicador para un escenario: su «max» de data/leyes.json o, si no lo trae (crecimiento, listas de espera), un techo de
- `static techo_libre(d: Dictionary) -> float` — El techo de seguridad de techo() sin mirar «max»: hasta ahí puede llegar el «max» propio de un escenario (inflación: 103).
- `static leyes(leyes_juego: Dictionary, e: Dictionary) -> Dictionary` — Leyes con la economía del escenario (supone el escenario ya validado): copia de primer nivel con `economia`, su lista de indicadores

## `EscenarioEventos` (`sim/escenario_eventos.gd`)

- `static hay(e: Dictionary) -> bool` — true si el escenario cambia el catálogo de eventos (trae eventos o quita los reales de hoy).
- `static forma_valida(e: Dictionary) -> bool` — Tipos de los cuatro campos (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores de `eventos`, `quitar_eventos_reales`, `quitar_eventos` y `mover_eventos` (ver la cabecera: seguridad siempre; política con `politica`).
- `static meta_valida(m: Variant) -> bool` — `meta` = {"fecha_real": AAAA-MM-DD, AAAA-MM, AAAA o AAAA/AAAA} y, si la fecha es aproximada, "fecha_aproximada": true (épocas).
- `static dias_etapa(leyes: Dictionary, etapa: String) -> int` — Días de una etapa, el tope de «dia_objetivo» (el día vuelve a 1 al empezar cada etapa): la previa (etapa_previa.semanas), la campaña
- `static de_escenario(id: String) -> bool` — ¿Es un evento propio de un escenario? Sus ids («esc_» + lo que quiera el autor) no disparan las mecánicas que buscan palabras en el id
- `static para_partido(esc: Variant, partido: Dictionary, leyes: Dictionary) -> Variant` — El escenario con que se arma el motor de `partido` (Partida.crear e Instantanea.restaurar): en la partida corta, a_corta; si no, el mismo.
- `static a_corta(e: Dictionary, leyes: Dictionary) -> Dictionary` — Partida corta (MotorMandato.es_corta: leyes.partida_corta.semanas_gobierno): copia del escenario con los días de sus eventos de
- `static catalogo(datos: Dictionary, e: Dictionary) -> Array` — Catálogo de eventos de la partida con el escenario (supone el escenario ya validado): los del juego (sin los de fecha real de hoy si

## `EscenarioFinales` (`sim/escenario_finales.gd`)

- `static de(esc: Variant) -> Array` — La lista de finales del escenario ([] si no la trae).
- `static por_id(esc: Variant, id: String) -> Dictionary` — El final con ese id ({} si no está).
- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores del campo `finales`; `datos` con el calendario del escenario aplicado (las semanas se miden contra su mandato).
- `static elegido(m: MotorTurno, f: Dictionary) -> bool` — ¿Elegiste una de las opciones que llevan a este final? (al_elegir; las decisiones quedan en estado.decisiones).
- `static semana_de(m: MotorTurno, f: Dictionary) -> int` — Semana del mandato en que se decide el final; en la partida corta, comprimida como los hechos (EscenarioEventos.a_corta).
- `static decidir(m: MotorTurno) -> void` — Al empezar la semana (amanecer, antes de sus eventos): decide los finales «al_amanecer» de esta semana; evaluar aplica lo decidido.
- `static evaluar(m: MotorTurno) -> void` — Al cerrar la semana de un final (solo gobierno y solo el primer periodo, el de la época): termina el gobierno como en la historia si
- `static historico(m: MotorTurno) -> Dictionary` — El final histórico con que terminó el periodo ({} si no terminó así).
- `static evitados(m: MotorTurno) -> Array` — Los finales que el jugador evitó en esta partida (en el orden del escenario).

## `EscenarioLegitimidad` (`sim/escenario_legitimidad.gd`)

- `static de(esc: Variant) -> Dictionary` — El campo `legitimidad` del escenario ({} si no lo trae o no es un objeto).
- `static hay(esc: Variant) -> bool` — true si el escenario se mide por legitimidad (rótulo, presiones y sin celebración).
- `static epilogo(esc: Variant) -> String` — Lo que vino después, en tono de memoria, para la pantalla final ("" si no lo trae).
- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores del campo `legitimidad` (ver la cabecera: seguridad siempre; política con `politica`).
- `static activas(esc: Variant, semana: int) -> Array` — [[puntos, texto], …] que restan esta semana del mandato: la deriva y cada presión con desde ≤ semana ≤ hasta (supone el campo validado).
- `amanecer() -> void` — Presión de la semana (solo gobierno y solo el primer periodo, el de la época): cada una resta sus puntos con su texto como motivo.

## `EscenarioListas` (`sim/escenario_listas.gd`)

- `static ids_lista(datos: Dictionary, campo: String) -> Dictionary` — Ids válidos para una de LISTAS: ministerios (cargos) de data/ministros.json, o categorías de las cartas y de los partidos del juego.

## `EscenarioMedidor` (`sim/escenario_medidor.gd`)

- `static de(esc: Variant) -> Dictionary` — El campo `medidor` del escenario ({} si no lo trae).
- `static forma_valida(e: Dictionary) -> bool` — ¿El campo, si está, es un objeto? (Escenario.forma_valida, antes de mirar el detalle).
- `static errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores del campo (ver la cabecera: seguridad siempre; política con `politica`).
- `valor() -> float` — Valor actual del medidor (-1 si la partida no tiene uno).
- `amanecer() -> void` — Paso semanal (solo gobierno y primer periodo): decisiones de la semana pasada, deriva, tramos y votación (ver la cabecera).
- `eventos_semana() -> Array[Dictionary]` — Paso 2: los avisos que dejó el amanecer (tramo nuevo, censura o votación). Se entregan una vez.

## `EscenarioModos` (`sim/escenario_modos.gd`)

- `static jugador(esc: Variant) -> Dictionary` — El campo `jugador` del escenario ({} si no lo trae).
- `static rival(esc: Variant) -> Dictionary` — El campo `rival` del escenario ({} si no lo trae).
- `static nombre_en(esc: Variant) -> String` — `jugador.nombre` del escenario ("" si no trae uno o está en blanco, Escenario.en_blanco: se usa el tuyo).
- `static nombre_jugador(partido: Dictionary) -> String` — Nombre con que juegas por el escenario del partido ("" si no trae uno: se usa el tuyo).
- `static cargo_en(esc: Variant) -> String` — `jugador.cargo` ("" si no lo trae: el gobernante o un escenario sin figura).
- `static resena_en(esc: Variant) -> String` — `jugador.resena` ("" si no la trae).
- `static historia(esc: Variant) -> String` — Lo que vino después en la historia real ("" si el escenario no lo trae).
- `static forma_valida(e: Dictionary) -> bool` — Tipos de los campos (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, final: Array, r: Dictionary, out: Array[String], politica: bool) -> void` — Errores de los tres campos con el catálogo final del escenario (ver la cabecera).
- `static leyes(leyes_d: Dictionary, e: Dictionary, final: Array) -> Dictionary` — Leyes con el rival del escenario como rival de la campaña (copia de las secciones que cambian; supone el escenario validado).

## `EscenarioRamas` (`sim/escenario_ramas.gd`)

- `static errores(e: Dictionary, datos: Dictionary, out: Array[String]) -> void` — Errores de las ramas del escenario `e` (ver la cabecera), agregados a `out`.

## `EscenarioRuta` (`sim/escenario_ruta.gd`)

- `static forma_valida(e: Dictionary) -> bool` — Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static caminos(cfg: Dictionary) -> Array[String]` — Ids de los caminos que se excluyen, en el orden de los datos (hoja_de_ruta de leyes.json).
- `static errores(e: Dictionary, datos: Dictionary, out: Array[String], politica: bool) -> void` — Errores del campo (ver la cabecera: seguridad siempre; con `politica`, además, que no venga en una época).
- `static inicial(m: MotorTurno, cfg: Dictionary) -> String` — Camino con que parte el árbol del gobierno en curso: el del escenario en el primer gobierno, si existe; si no, "" (elige el jugador).

## `EstacionesIdentidad` (`sim/estaciones_identidad.gd`)

- `cfg() -> Dictionary` — data/estaciones_identidad.json, dentro de leyes ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} si todavía no hay).
- `elegido(lin: String, i: int) -> Dictionary` — Lo elegido para esa estación: {m: id del mural, c: id del comercio, a: id del acceso}; sin la clave, lo de siempre.
- `de_estacion(lin: String, i: int) -> Dictionary` — Todo lo que se ve en esa estación: {i, nombre, abierta, mural, comercio, acceso (ids; "" si no tiene), marca: id del imprevisto que dejó
- `de_linea(lin: String) -> Array[Dictionary]` — de_estacion() de cada estación de la línea, en orden.
- `indices(lin: String) -> Array[int]` — Números de sus estaciones, de una punta a la otra, con las de una ampliación en obras: siguen después de la última o, si crece por el
- `abierta(lin: String, i: int) -> bool` — ¿Ya funciona esa estación?
- `opcion(parte: String, id: String) -> Dictionary` — La ficha de esa opción (mural «barrio», comercio «cafe»…); {} si no existe.
- `aporta(lin: String) -> Dictionary` — Lo que suman las estaciones abiertas a la semana de esa línea: {atrae: parte de viajes de más, ingreso, ap}. Lo lee RedMetro.
- `static correr(e: EstadoSimulacion, lin: String, suma: int) -> void` — Se agregaron `suma` estaciones antes de la primera: lo elegido en cada una sigue en la suya.
- `amanecer() -> void` — Cada semana de gobierno: la región celebra las estaciones con identidad que acaban de abrir.
- `al_anio(lin: String, parte: String, id: String) -> Dictionary` — Lo que deja esa opción en un año si toda la línea la tiene y ya funciona completa: {caja, ap: aprobación en la región, sin rendimiento}.
- `pierde_al_anio(lin: String, i: int, parte: String, id: String) -> Dictionary` — Lo que deja de ganar la línea en un año, ya completa, si en esa estación cambias lo que hay por `id`: {caja, ap, atrae: parte de los viajes} (0 si no se pierde).
- `faltan(lin: String, parte: String) -> Array[int]` — Estaciones de esa línea que todavía no tienen esa parte.
- `prever(donde: String, que: String) -> Dictionary` — Lo que pasa si pones `que` («m:barrio») en `donde` («P1:2», o «P1»: todas las que no tienen esa parte): {puede, razon, caja (negativo),
- `decidir(donde: String, que: String) -> Dictionary` — Pone esa parte en la estación (o en todas las que no la tienen): {ok, caja, ap, estaciones} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una decisión.

## `EstadoSimulacion` (`sim/estado_simulacion.gd`)

- `configurar(p_semilla: int, p_dias_turno: int = 7, p_leyes: Dictionary = {}) -> void` — Deja el estado en blanco para una partida nueva con su semilla, días por turno y leyes.
- `static normalizar(v: Variant) -> Variant` — Redondea a 6 decimales los números del partido: el guardado en JSON los reproduce exactamente (replay idéntico).
- `registrar_accion(tipo: String, detalle: Dictionary, propio := false) -> void` — Agrega al registro de acciones (para la interfaz y los resúmenes) una acción ya ocurrida; no entra al guardado. `propio`: el detalle es un diccionario nuevo que nadie más guarda (no se copia, §EX).
- `registrar_entrada(tipo: String, datos: Dictionary, propio := false) -> void` — Agrega al historial del guardado una decisión del jugador (tipo + datos); es lo único que se reproduce al cargar. `propio`: como en registrar_accion.
- `ind(nombre: String) -> float` — Valor actual de un indicador (aprobación, capital, cohesión, fiscal…); 0 si no existe.
- `promesas_pendientes() -> Array[Dictionary]` — Promesas de campaña que aún no se cumplen (la meta de legado del gobierno).
- `eleccion_pendiente(semanas_campana: int) -> bool` — true si terminó la campaña (o la segunda vuelta) y toca votar la elección presidencial.
- `exportar_resumen() -> Dictionary` — Resumen legible del estado para la interfaz y los informes (ver ResumenEstado).
- `calcular_huella() -> String` — Huella SHA del estado completo: dos partidas iguales dan la misma huella (pruebas de oro y replay).
- `exportar_guardado(huella_datos: String = "") -> Dictionary` — Guardado por eventos: semilla, partido, historial de entradas y huella de los datos con que se jugó.
- `exportar_json(huella_datos: String = "") -> String` — Igual que JSON.stringify(exportar_guardado()), pero cada entrada se serializa una sola vez (el juego guarda en cada acción: reescribir ~2.000 entradas costaba ~6 ms).

## `EtapaPrevia` (`sim/etapa_previa.gd`)

- `cfg() -> Dictionary` — Fila data/leyes.json › etapa_previa ({} si no existe).
- `iniciar() -> void` — Al aplicar el partido: si el partido pide la etapa previa (partida nueva desde la interfaz) y está activa, la partida empieza en ella.
- `corta() -> bool` — true en la etapa previa corta antes de una campaña que no es la primera (PreviaCiclos): sin fechas fijas del Servel de 2025.
- `hay_previa() -> bool` — true si este periodo de la carrera tuvo (o tiene) etapa previa: sus candidaturas son las inscritas y no las automáticas.
- `semana_partido() -> bool` — true si la partida tiene la semana del partido (§ER): una semana jugable al principio de la etapa, antes de las semanas electorales.
- `es_semana_partido() -> bool` — true durante la semana del partido (semana 1 de la etapa previa de una partida con la marca).
- `semanas() -> int` — Semanas de la etapa previa (leyes.json › etapa_previa › semanas), más la semana del partido si la hay; la corta (PreviaCiclos) las suyas.
- `fecha_inicio() -> String` — Primer día de la etapa: fecha_inicio, o dias antes con la semana del partido (20-jul-2025). Mismo fin y mismo cierre de inscripción.
- `static inicio(c: Dictionary, con_semana_partido: bool) -> String` — Fecha ISO de inicio de la etapa previa según los datos y la marca de la partida (la usan también Barras y el director de eventos).
- `ultima_semana_inscripcion() -> int` — Semana de la etapa (1..semanas) que contiene la fecha de cierre de la inscripción (18-ago-2025 → semana 4; 5 con la semana del partido).
- `inscripcion_abierta() -> bool` — true mientras se puede inscribir: etapa previa en curso hasta la semana que contiene el cierre del Servel.
- `cupo_max(region: String) -> int` — Tope legal de candidaturas en la región: escaños a elegir + 1 por cada distrito (art. 4 de la Ley 18.700). 0 si la región no existe.
- `regiones() -> Array` — Ids de las regiones con diputados en la elección de este ciclo.
- `lista(region: String) -> Dictionary` — Candidaturas inscritas en la región: {(_ref.get_ref() as MotorTurno), h} (mujeres y hombres); vacío si no hay.
- `verificar(region: String, mujeres: int, hombres: int) -> Dictionary` — {ok} o {ok: false, razon} sin cambiar nada: etapa, cierre, región y tope legal.
- `inscribir(region: String, mujeres: int, hombres: int) -> Dictionary` — Inscribe (o reemplaza) la lista de la región; 0 y 0 la retira. Gratis en movimientos; solo hasta el cierre del Servel.
- `lista_completa(region: String) -> Dictionary` — Propuesta de lista completa para la región con alternancia de sexos: {(_ref.get_ref() as MotorTurno), h} (mitad y mitad; el impar va a mujeres).
- `inscribir_todas() -> int` — Atajo de la interfaz: inscribe una lista completa en cada región que aún no tiene. Devuelve cuántas inscribió.
- `cuota() -> Dictionary` — Cuota de género nacional del partido: {total, mujeres, hombres, ok}. Con 0 candidaturas no hay incumplimiento (tampoco escaños).
- `regiones_sin_inscribir() -> Array[String]` — Regiones que aún no tienen candidaturas inscritas.
- `jugar_carta(carta: Dictionary, region_id: String) -> Dictionary` — Carta jugada en la etapa previa: se presenta como preparación de la lista en la región elegida (o el bastión). Sin promesa.
- `amanecer() -> void` — Amanecer de cada semana de la etapa previa desde la segunda (§R12-aprobacion): lo ganado vuelve reversion_semanal hacia la base del partido y el
- `tras_cerrar() -> void` — Después de avanzar el turno: cierra la inscripción al pasar la fecha del Servel (verifica la cuota) y, al completar las semanas, abre la campaña.
- `bono(region: String) -> float` — Puntos de voto que suma la lista de la región: lista completa (proporcional a los cupos llenados) + preparación con cartas.
- `bono_estimado(region: String) -> float` — Como bono, pero en una región sin lista estima el de una lista completa (para la proyección de ListasParlamentarias).
- `listas_para_eleccion() -> Dictionary` — {region: {cupos, bono}} para EleccionParlamentaria.calcular; {} = candidaturas automáticas (sin etapa previa en este periodo).
- `pacto() -> Array[String]` — Ids de los partidos ficticios (data/coalicion.json) con que vas en lista común; vacío si no hay pacto.
- `distancia(id: String) -> float` — Distancia ideológica entre tu partido y el aliado (suma de diferencias en los dos ejes, 0 a 4).
- `aporte(id: String) -> float` — Puntos de voto que el aliado suma a la lista común en cada región (ilustrativo: proporcional a sus diputados).
- `verificar_pacto(id: String, firmar: bool) -> Dictionary` — {ok} o {ok: false, razon}: solo en la etapa previa hasta el cierre de inscripción, con partidos afines y un tope de aliados.
- `pactar(id: String, firmar: bool) -> Dictionary` — Firma (o deja) una lista común con un partido ficticio. Sin costo en movimientos; se registra la entrada «pacto».
- `delegada() -> bool` — true si la secretaría general arma y mantiene las listas (diputados y senadores) en vez del jugador.
- `penalizacion_delegada() -> float` — Puntos de voto que se pierden por región con las listas delegadas (menos cuidado en la calidad de los candidatos, ilustrativo);
- `verificar_listas(accion: String) -> Dictionary` — {ok} o {ok: false, razon} para «plan», «delegar» o «retomar»: solo con la inscripción abierta.
- `listas(accion: String) -> Dictionary` — Plan recomendado de un toque («plan»), delegar las listas en la secretaría general («delegar», aplica el plan ahora y en cada
- `vista() -> Dictionary` — Resumen para la interfaz: semana, cierre, cuota y regiones sin inscribir.

## `EvolucionPersonaje` (`sim/evolucion_personaje.gd`)

- `experiencia() -> int` — Experiencia ganada en toda la carrera (gobiernos completos + hechos de cada gobierno, con tope por gobierno). 0 sin personaje propio.
- `disponible() -> int` — Experiencia que aún puedes gastar (cambios de estilo entre gobiernos).
- `exp_gobierno() -> int` — Experiencia del gobierno en curso según lo vivido hasta ahora (acotada a tope_por_gobierno).
- `semanas_sin_tropiezo() -> int` — Semanas de la carrera desde que salió a la luz el último esqueleto (o desde el inicio).
- `madurado() -> bool` — ¿Los rasgos ya maduraron (su contra se atenúa)?
- `factor_contra() -> float` — Multiplicador del contra de los rasgos: factor_contra_madurado si maduraron, 1 si no.
- `amanecer() -> void` — Cada semana de gobierno: anota crisis superadas, escándalos sobrevividos y la experiencia del gobierno en curso.
- `verificar_cambio(nuevo: String) -> Dictionary` — ¿Se puede cambiar al estilo `nuevo` entre gobiernos? Una vez por periodo, pagando experiencia. En gobierno se usa MotorPersonaje.
- `cambiar_estilo(nuevo: String) -> Dictionary` — Cambia el estilo entre gobiernos pagando experiencia (entrada «ext», módulo «evolucion»). {ok} o {ok:false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo evolucion.

## `ExigenciaGobierno` (`sim/exigencia_gobierno.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › exigencia ({} si no existe: el módulo queda apagado).
- `regla(clave: String, defecto: Variant) -> Variant` — Regla de la dificultad de la partida (leyes.json › dificultad › niveles › <nivel> › reglas › clave) o `defecto`.
- `static regla_de(leyes: Dictionary, estado: EstadoSimulacion, clave: String, defecto: Variant) -> Variant` — Igual que regla(), para quien solo tiene las leyes y el estado (MotorLegal).
- `amanecer() -> void` — Paso semanal de gobierno (después del FEES): ciclo, choques, estrés fiscal y regla de ahorro; deja los avisos de la semana.
- `premiar_agenda(finales: Array[Dictionary]) -> Array[Dictionary]` — §R7: cada ley de la agenda legislativa que se promulga devuelve capital político (agenda › capital_al_promulgar): sacar adelante
- `eventos_semana() -> Array[Dictionary]` — Avisos de la semana: choque externo, recorte obligado, crisis de deuda y aviso del legado (sin decisión; con fecha, no gastan fichas).

## `Expresidente` (`sim/expresidente.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › expresidente ({} si no existe: la etapa no se ofrece).
- `estado() -> Dictionary` — Estado de la etapa de este periodo ({} si no empezó).
- `disponible() -> bool` — ¿Se ofrece la etapa? Tras un gobierno cerrado (completo o caído), fuera del modo historia y con la sección en los datos.
- `terminada() -> bool` — ¿Ya elegiste qué ser? (la etapa quedó cerrada).
- `esqueletos() -> Array[String]` — Lo que puede abrir una investigación: caso abierto, gobierno caído, caja en rojo y un rival fuerte.
- `iniciar() -> Dictionary` — Abre la etapa (o la retoma si ya estaba abierta). Lee el estado final: reputación = aprobación, influencia = capital político.
- `caminos() -> Array[String]` — Caminos abiertos este trimestre (la investigación solo con esqueletos y mientras no se cierre).
- `candidatos() -> Array[Dictionary]` — Sucesores posibles: hasta 3 ministros de tu gabinete (su lealtad contigo pesa) y alguien del partido. [{id, nombre, piso}]
- `pide_cierre() -> String` — Camino cuya decisión de cierre espera antes del próximo trimestre («» si ninguno).
- `azar(sal: String) -> float` — Sorteo determinista 0..1 de la semilla, el ciclo, el trimestre y `sal` (sin tocar el RNG del motor).
- `enfocar(camino: String, sucesor: String = "") -> Dictionary` — Juega un trimestre con ese foco (`sucesor`: a quién bendices la primera vez que eliges apoyar a un sucesor).
- `cerrar_camino(opcion: String) -> Dictionary` — Decisión de cierre del camino pendiente (sucesor: campana / silencio; memorias: todo / prudencia; investigación: colaborar / defenderse).
- `destinos() -> Array[Dictionary]` — Qué puedes ser al dejar La Moneda, con lo que hiciste: [{id, nombre, texto, ok, falta}] en el orden de los datos.
- `elegir_destino(id: String) -> Dictionary` — Cierra la etapa con qué ser al dejar La Moneda (solo tras los 8 trimestres y sin cierres pendientes).
- `a_carrera() -> bool` — ¿Elegiste buscar otro cargo público? (la Carrera sigue desde la pantalla del epílogo, FlujoCarrera.desde_moneda).
- `vuelve() -> bool` — ¿Elegiste volver a competir? (la carrera sigue desde la pantalla del epílogo).
- `noticia(t: int) -> Dictionary` — Qué hizo el nuevo gobierno con lo tuyo en el trimestre `t`: {texto, ley, obra} (texto de leyes.json › expresidente › noticias, con
- `epilogo() -> Dictionary` — {titulo, lineas}: qué quedó de ti (el camino que más trabajaste y cómo cerró cada uno).
- `static entrada_carrera(e: EstadoSimulacion, previa: String) -> Dictionary` — Fila de estado.carrera al seguir la carrera (= la de MotorMandato), con el aporte de la etapa de expresidente si la jugaste.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» de la etapa.

## `FaccionesPartido` (`sim/facciones_partido.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › facciones ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Hay facciones en esta partida? Solo en gobierno, con el módulo encendido y escaños propios en un Congreso que funcione (en una época sin Congreso, como la Colonia o el régimen militar, no hay bancada que se divida).
- `static escanos_propios(e: EstadoSimulacion, leyes: Dictionary) -> PackedInt32Array` — Escaños de tu propio partido [diputados, senadores], sin los socios del pacto ni de la coalición.
- `static discolos(e: EstadoSimulacion, camara: int) -> int` — Díscolos de tu bancada en una cámara (0 diputados, 1 senadores) que hoy no se cuentan como tuyos (MotorLegal); 0 fuera del gobierno.
- `estado() -> Dictionary` — Estado del módulo (solo lectura: {} si aún no empezó).
- `lado() -> String` — Núcleo ideológico de tu partido para la facción doctrinaria: «izquierda» (eje económico < 0) o «derecha».
- `gustos(i: int) -> Dictionary` — Categorías de cartas que suben ({gusta}) o bajan ({disgusta}) la lealtad de la facción `i`.
- `escanos(i: int) -> PackedInt32Array` — Escaños de la facción `i` [diputados, senadores] (su peso sobre tus escaños propios; la última se queda con el resto).
- `discolos_de(i: int) -> PackedInt32Array` — Díscolos de la facción `i` hoy [diputados, senadores]: crecen a medida que su lealtad baja del umbral (todos si rompió).
- `lista() -> Array[Dictionary]` — Para la interfaz: [{id, l, escanos, discolos, quiebre, temor, dem, gusta, disgusta, puede: {accion: razon}}] (solo lectura).
- `total_discolos() -> PackedInt32Array` — Díscolos de toda tu bancada [diputados, senadores] (lo que hoy resta MotorLegal).
- `verificar(id: String, accion: String) -> Dictionary` — ¿Se puede hacer `accion` con la facción `id` ahora? {ok, razon}.
- `decidir(id: String, accion: String) -> Dictionary` — Escuchar, dar un cargo, disciplinar o reconciliar (entrada «ext»). {ok, razon, lealtad}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo.
- `amanecer() -> void` — Cada semana de gobierno: lee lo nuevo del registro, mueve la lealtad de cada facción, revisa demandas y quiebres y recalcula los díscolos.
- `nombre(i: int, es: bool = false) -> String` — Nombre de la facción `i` (texto de data/lineas_personajes.json › facciones › nombres; `es`: el original, para el registro).
- `lider(i: int) -> Dictionary` — Líder ficticio de la facción `i`: {nombre, genero}, sorteado con la semilla en leyes.json › facciones › lideres (la misma persona toda la carrera). Son de hoy: en una época anterior a 1990 (FinEpoca.antigua) el ala va sin nombre («»).

## `FalloSuprema` (`sim/fallo_suprema.gd`)

- `static es_decreto(c: Dictionary, cfg: Dictionary) -> bool` — Carta que rige por decreto y que un tribunal puede dejar sin efecto: sin ley, propuesta ni obra, con efectos, y no es un acto
- `static medir(m: MotorTurno, carta: Dictionary, region: String, ejecutar: Callable) -> void` — MotorCartas, al dictar una carta sin ley ni propuesta: la ejecuta y, si es un decreto y hay un fallo de la Suprema en espera, guarda
- `static objetivo(m: MotorTurno, nom: Nombramientos, cfg: Dictionary) -> Dictionary` — Lo que el fallo detendría hoy: {tipo: «decreto» u «obra», carta, nombre, obra (id), region, rec (lo medido)} o {} si nada.
- `static detener(m: MotorTurno, nom: Nombramientos, obj: Dictionary, cfg: Dictionary) -> Array` — Aplica el fallo: el decreto deja de regir (devuelve parte de lo que ganaste, sin sus efectos a futuro) o la obra se detiene.

## `FichaLinea` (`sim/ficha_linea.gd`)

- `static color(id: String) -> String` — Color de la línea del jugador con ese id («P7» es la séptima). Desde la 25 se repiten.
- `static de(m: MotorTurno, id: String) -> Dictionary` — La ficha de esa línea: {version, id, nombre, info (libre · comite · real), color, modo, vehiculo, trazado: [[x, y]…], niveles: [{desde: índice

## `FichasCartas` (`sim/fichas_cartas.gd`)

- `de(carta: Dictionary) -> Array` — Ficha de la carta (la compila la primera vez que se juega o se consulta).

## `FichasPersonajes` (`sim/fichas_personajes.gd`)

- `static ampliado() -> Array` — Personajes de data/elenco_ampliado.json › personajes ([] si el archivo no existe o no trae la lista).
- `static entorno() -> Dictionary` — Figuras de data/figuras_entorno.json por id: quien preside cada partido de la coalición («coalicion:<partido>»), la directiva de tu
- `static figura(m: MotorTurno, id: String) -> Dictionary` — Figura de entorno() con sus textos (rol, rasgo, bio, líneas) llenados con los partidos de la partida de `m` (NombresPartido);
- `static lineas() -> Dictionary` — Bancos de líneas de diálogo (data/lineas_personajes.json); {} si falta. Solo presentación: no entra en la huella.
- `static lineas_es() -> Dictionary` — Los mismos bancos de líneas en español, sin la copia traducida: para los textos que entran al estado (la «ref» de un hecho en
- `static eje(valor: Variant) -> Dictionary` — Ideología como {eco, inst} en −1..1: acepta un diccionario {eco, inst}, un número 0..100 (eje económico) o uno en −1..1.
- `static a_cien(eco: float) -> float` — Eje económico −1..1 en la escala 0 (izquierda) a 100 (derecha) de la ficha.
- `static base(m: MotorTurno, id: String) -> Dictionary` — Ficha base de un personaje: {id, tipo (ministro|asesor|otro), nombre, cargo, grupo, categoria, rasgo, lealtad, ambicion, competencia,
- `static rasgo_de(texto: String, leal: float, amb: float, comp: float, cfg: Dictionary) -> String` — Rasgo de juego de un personaje del elenco ampliado: el id si ya es uno («leal»…); si no, por palabras de su descripción
- `static afinidad(perfil: Dictionary, partido: Dictionary, distancia_max: float) -> float` — 1 = piensa como tu partido; 0 = a la distancia máxima o más (ejes eco/inst).
- `static aliados(a: Dictionary, b: Dictionary, distancia: float) -> bool` — ¿Son aliados dos personajes? Piensan parecido (perfil a menos de `distancia`).
- `static agendas() -> Dictionary` — Índice invertido de las agendas del elenco ampliado: {clave (categoría o id de carta): [[id del personaje, ±1], …]} (ver
- `static postura_agenda(agenda: Variant, carta: Dictionary) -> int` — +1 si la carta va con la agenda del personaje, −1 si va en contra, 0 si no le toca. Acepta textos («salud», «carta_id»,

## `FinEpoca` (`sim/fin_epoca.gd`)

- `static de_epoca(m: MotorTurno) -> bool` — ¿La partida es un gobierno de las épocas? (escenario con el id «ep_…»).
- `static antigua(m: MotorTurno) -> bool` — ¿Gobierno de época anterior al Chile de hoy? (empieza antes de desenlaces › epoca_hoy_desde).
- `static termina(m: MotorTurno) -> bool` — ¿La partida termina aquí? Un final histórico de la época (golpe, guerra civil, renuncia): no hay carrera que seguir.
- `static fuera_del_elenco(m: MotorTurno) -> Dictionary` — Personajes del elenco ampliado que la cáscara de la época quita (su institución aún no existía): {id: true}.

## `FocoSemana` (`sim/foco_semana.gd`)

- `cfg() -> Dictionary` — leyes.json › foco_semana ({} si no existe).
- `activo() -> bool` — ¿Hay foco en esta partida? En gobierno, con la sección encendida y la prensa activa (los temas son los de sus encuestas).
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} si aún no hay foco).
- `elegido() -> String` — Tema elegido esta semana («» si todavía no).
- `ofrecido() -> bool` — ¿Se puede elegir el foco ahora? En gobierno, si esta semana no hay decisiones en pantalla (eventos con opciones ni sala de crisis) y
- `temas() -> Array[Dictionary]` — Los temas que se pueden elegir con su aprobación de hoy: [{id, categoria, valor, peor}] en el orden de las encuestas (solo lectura).
- `sugerido() -> String` — El tema peor evaluado hoy (lo que más preocupa); en empate, el primero en el orden de las encuestas.
- `verificar(tema: String, estricto: bool = true) -> Dictionary` — ¿Se puede elegir ese tema? {ok} o {ok: false, razon}. Sin `estricto` (al reproducir) no mira los eventos de la semana.
- `elegir(tema: String) -> Dictionary` — Pone el foco de la semana en ese tema y lo registra («ext», módulo «foco»). {ok, acierto, peor} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «foco».
- `amanecer() -> void` — Cada semana de gobierno: si el foco de la semana pasada no fue lo que más preocupaba, suma descuido; al llegar a `semanas_descuido`
- `descuido() -> int` — Semanas seguidas en que tu foco no fue lo que más preocupaba (para el aviso de la asistente).

## `FondoEstabilizacion` (`sim/fondo_estabilizacion.gd`)

- `cfg() -> Dictionary` — Configuración del fondo ({} si los datos no la traen).
- `monto() -> float` — Puntos de fiscal guardados en el fondo.
- `amanecer() -> void` — Paso semanal en gobierno: excedente de la semana al fondo, rendimiento, rescate de la caja y efecto en aprobación y deuda.
- `resumen() -> Dictionary` — Para la UI: {activo, nombre, sigla, monto, rescates, ultimo_rescate, ultimo_deposito, rescate_bajo}.

## `FrenoDelegacion` (`sim/freno_delegacion.gd`)

- `static razon(m: MotorTurno, f: Array) -> String` — "" si el ministro puede ejecutar la carta (ficha compilada `f`, ver FichasCartas); si no, la razón ("capacidad_obras" o
- `static de_carta(m: MotorTurno, carta: Dictionary) -> String` — Lo mismo, desde la carta (la interfaz y los bots no tienen la ficha a mano).

## `GabineteVistas` (`sim/gabinete_vistas.gd`)

- `static pendiente_confirmar(g: MotorGabinete) -> bool` — Solo salida: true en la transición, o sea recién ganada la elección (turno 1 de gobierno) y sin nombrar gabinete desde la votación. La pantalla del gabinete
- `static efecto_semanal_de(g: MotorGabinete, ids: Array) -> Dictionary` — Solo salida (no cambia el estado): efecto semanal que daría este gabinete por estilos y afinidad, {indicador: delta}; lo mismo que aplica `amanecer`.
- `static ficha_candidato(g: MotorGabinete, id: String) -> Dictionary` — Solo salida: lo que el motor sabe de un candidato para mostrarlo (alias, cartera, estilo, afinidad 0 a 1 con tu partido, ahorro y bono, riesgo
- `static efecto_de_nombrar(g: MotorGabinete, id: String) -> Dictionary` — Solo salida: cómo cambiaría el efecto semanal del gabinete si nombraras a `id` (reemplaza al que ocupe su ministerio, o se suma si está vacío): {indicador: diferencia por semana}.
- `static bloqueo(g: MotorGabinete, carta: Dictionary) -> Dictionary` — Única regla de disponibilidad: {} si la carta circula; si no, {"codigo": gabinete|anio_desde|anio_hasta|evento|fiscal|meta, "valor": ...}.

## `GeneradorPartido` (`sim/generador_partido.gd`)

- `static calcular_ejes(respuestas: Array) -> Vector2` — Ejes ideológicos (económico, institucional) a partir de las respuestas del test.
- `static perfil_para(eco: float, inst: float, catalogo: Dictionary) -> String` — Perfil 2D mostrado en vivo en la franja crema. Primer perfil que calza; si ninguno, arquetipo por eje económico.
- `static arquetipo_para(eco: float, catalogo: Dictionary) -> String` — Arquetipo de partido (texto del catálogo de ideología) para un eje económico dado.
- `static escanos_para(eco: float, inst: float) -> int` — Escaños propios según la distancia al centro; los números viven en data/ideologia.json › escanos.
- `static construir_partido_afiliado(afiliacion: String, base: Dictionary, nombre: String, sigla: String, region_bastion: String, respuestas: Array[Dictionary], catalogo_ideologia: Dictionary, cfg: Dictionary, tope_senado: int = 0) -> Dictionary` — Partido según la afiliación (PR-01): propio, independiente o existente (base = partido de data/coalicion.json). Todo número viene de cfg (leyes.json "afiliacion").
- `static escanos_existente(base: Dictionary, op: Dictionary, tope_senado: int = 0) -> int` — Escaños propios de quien entra a un partido: su bancada del Senado por escanos_mult (al menos escanos_min) y, con `tope_senado` > 0,
- `static con_tope_senado(partido: Dictionary, total_senadores: int) -> Dictionary` — El partido con sus escaños propios topados en el Senado de la partida (copia solo si cambia: una partida normal recibe el mismo).
- `static aplicar_habilidad(partido: Dictionary, habilidad: String, color: String, cfg: Dictionary) -> void` — PR-16/PR-15: la habilidad suma a los indicadores iniciales (datos en leyes.json «habilidades»); el color es solo apariencia (debe estar en la paleta).
- `static aplicar_personalizacion(partido: Dictionary, simbolo: String, lema: String, base_social: String, cfg: Dictionary) -> void` — §CU: símbolo y lema del partido (solo apariencia; el lema se limpia y se acorta) y base social, que suma a los indicadores iniciales
- `static construir_partido( nombre: String, sigla: String, region_bastion: String, respuestas: Array[Dictionary], catalogo_ideologia: Dictionary ) -> Dictionary` — Arma el diccionario del partido del jugador (ejes, perfil, escaños, indicadores iniciales) desde su nombre, región y respuestas.

## `GestionesExteriores` (`sim/gestiones_exteriores.gd`)

- `invalidar() -> void` — Se rehacen las gestiones en la próxima consulta (cambió el país de una carta ya registrada).
- `gestiones(_m: MotorTurno) -> Dictionary` — = el recorrido de todo el registro de MotorEventos.gestiones_exteriores, revisando solo lo nuevo. Solo lectura para quien la pide.
- `eventos_de(cat: Array, iso: String) -> Array` — Eventos «vecino» del catálogo con ese país: [[id, relacion_delta], ...] en el orden del catálogo (índice armado una vez por catálogo).

## `GirasRegionales` (`sim/giras_regionales.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › giras ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
- `activa() -> Dictionary` — La gira en curso: {regs, semanas, hechas, pend, sem} o {} si estás en Santiago.
- `recargo_carta(carta: Dictionary) -> int` — Movimientos extra de una carta mientras estás de gira: las que van al Congreso (requisitos › ley) cuestan más.
- `factor(n: int) -> float` — Cuánto rinde cada región según cuántas recorres (1, 2 o 3).
- `pendientes_semana(n: int) -> float` — Pendientes que se acumulan en Santiago por cada semana de gira con `n` regiones.
- `vista_previa(regs: Array, semanas: int) -> Dictionary` — Lo que costaría y daría una gira (solo lectura): {aprob_region, aprob_total, relacion, internos, recargo, pendientes, capital, cohesion}.
- `verificar(regs: Array, semanas: int) -> Dictionary` — ¿Se puede partir de gira ahora a esas regiones por esas semanas? {ok, razon}.
- `semanas_para_poder() -> int` — Semanas que faltan para poder partir de nuevo (0 si ya se puede o hay una gira en curso).
- `iniciar(regs: Array, semanas: int) -> Dictionary` — Parte de gira (entrada «ext»): esta semana ya cuenta como la primera fuera.
- `volver() -> Dictionary` — Vuelve antes a Santiago (entrada «ext»): se pagan los pendientes acumulados hasta hoy.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo.
- `amanecer() -> void` — Cada semana de gobierno: sigue la gira (otra semana fuera) o vuelve si ya se cumplieron las semanas; un periodo nuevo la corta sin costo.

## `GlosasPresupuesto` (`sim/glosas_presupuesto.gd`)

- `cfg() -> Dictionary` — leyes.json › glosas ({} si no existe: sin glosas).
- `ofertas() -> Array[Dictionary]` — Glosas que piden hoy las bancadas: [{bancada, sigla, nombre, aliado, lider, tipo, partida, nombre_partida, region, nombre_region, apoyo,
- `verificar(accion: String, bid: String) -> Dictionary` — ¿Se puede responder ahora? {ok, oferta} o {ok: false, razon}. Acciones: «aceptar» o «rechazar».
- `decidir(accion: String, bid: String) -> Dictionary` — Acepta o rechaza la glosa de esa bancada y lo registra («ext», módulo «glosa»). {ok, ...} o {ok: false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «glosa».
- `al_votar(anio: int) -> Array[Dictionary]` — Lo llama DebatePresupuestos al votar la ley de ese año: cada glosa regional aceptada se cumple (aprobación en su región y confianza

## `GrafoTrazado` (`sim/grafo_trazado.gd`)

- `cargar(d: Dictionary) -> void` — Carga el grafo urbano (nodos y aristas) y prepara posiciones y adyacencias.
- `listo() -> bool` — true si el grafo tiene nodos cargados.
- `demanda() -> Dictionary` — Habitantes, destinos y red real por zona (data/geo/demanda_santiago.json), para analizar las líneas libres; {} si los datos no la traen.
- `calles() -> Dictionary` — Red de calles mayores para trazar líneas libres (data/geo/calles_santiago.json); {} si los datos no la traen.
- `nodo_cercano(p: Vector2) -> String` — Id del nodo del grafo más cercano a un punto del mapa.
- `ruta(origen: String, destino: String) -> Array[String]` — Camino de menor peso (longitud × costo + expropiaciones). Dijkstra con montículo binario; desempate determinista por orden de inserción.
- `evaluar(estaciones: Array) -> Dictionary` — Métricas del trazado que une las estaciones en orden: longitud, índice de costo, expropiaciones, ríos y nodos recorridos.
- `estaciones_base(variante: Dictionary) -> Array` — Estaciones de una variante del Comité: las propias o las derivadas de su trazado.
- `estaciones_de(trazado: Array) -> Array[String]` — Ajusta (snap) los vértices de un trazado precalculado a los nodos más cercanos, sin repetir consecutivos.
- `estaciones_validas(estaciones: Array) -> bool` — true si las estaciones existen en el grafo, son consecutivas distintas y su número está en el rango permitido.
- `variante_modificada(base: Dictionary, estaciones: Array, ritmo: float, cobertura: float) -> Dictionary` — Variante propia: métricas de la base escaladas por la razón entre el trazado nuevo y el de la base (mismo modo constructivo).
- `advertencias(v: Dictionary, prop: Dictionary, traducir := func(x: String) -> String` — Corrector de Realismo del trazado: nunca un "no" seco; propone lo que alcanza a pagarse o ceder plazo. `traducir`: cada frase antes de llenarla.

## `HabilidadMaestria` (`sim/habilidad_maestria.gd`)

- `cumple(cond: Dictionary) -> bool` — ¿Se cumple ahora una condición de la habilidad oculta o de un req_cond?
- `ramas_con_nivel(nivel: int) -> int` — Ramas principales (negociación, comunicación, gestión, hacienda) con algún nodo comprado de ese nivel o más.
- `revelada() -> bool` — ¿Ya se reveló la habilidad oculta en esta carrera?
- `senales() -> Dictionary` — {cumplidas, total}: cuántas condiciones de la habilidad oculta se cumplen ahora (la interfaz muestra solo la cuenta, no cuáles).
- `amanecer() -> void` — Cada semana de gobierno (desde MotorHabilidades.amanecer): revela la habilidad oculta si se cumplen todas sus condiciones.
- `eventos_semana() -> Array[Dictionary]` — Aviso breve de la semana en que se reveló la habilidad oculta (sin decisión; no gasta fichas del ritmo).
- `poderes() -> Array[Dictionary]` — Poderes de los nodos comprados: [{id (del nodo), nombre, texto, costo, recarga, semanas (para volver), activo (semanas de efecto que quedan)}].
- `recarga_restante(id: String) -> int` — Semanas que faltan para volver a usar el poder del nodo `id` (0 = listo).
- `verificar_poder(id: String) -> Dictionary` — ¿Se puede usar ahora el poder del nodo `id`? {ok, costo} o {ok:false, razon}.
- `usar_poder(id: String) -> Dictionary` — Usa el poder del nodo `id`: cobra movimientos, aplica sus efectos y lo deja en recarga. {ok} o {ok:false, razon} sin cambiar nada.
- `reglas_temporales() -> Array` — Reglas de los poderes que siguen en efecto (para ReglasVigentes): [{clave: valor}].
- `firma_temporales() -> Array` — Ids de los poderes con reglas en efecto (para la caché de ReglasVigentes).
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» (módulo habilidad, accion «poder»).

## `HechosPersonajes` (`sim/hechos_personajes.gd`)

- `static titulo(_m: MotorTurno, carta_id: String) -> String` — Título de una carta (su id si no está en el catálogo).
- `static leer(p: ProfundidadPersonajes, _m: MotorTurno, con_promesas: bool) -> void` — Aplica los hechos de las acciones nuevas del registro (desde el cursor guardado), juntos por personaje y tipo de hecho (con las

## `HechosPrensa` (`sim/hechos_prensa.gd`)

- `static con_prensa(e: EstadoSimulacion, detalle: Dictionary, prensa: String, ref: String) -> Dictionary` — El detalle de una acción con su tipo de hecho y su titular corto («prensa» y «ref», que leen leer() y el núcleo C++). Una partida
- `static leer(m: MotorTurno, desde: int, cats: Dictionary) -> Array[Dictionary]` — Hechos de las acciones de gobierno del registro desde `desde`. `cats` recibe {categoría: cartas jugadas}. Los hechos sin nombre

## `HojaDeRuta` (`sim/hoja_de_ruta.gd`)

- `hay() -> bool` — Época histórica (escenario importado de data/epocas o con su propio calendario): la hoja de ruta se apaga.
- `historico() -> bool` — Época histórica (escenario importado de data/epocas o con su propio calendario): la hoja de ruta se apaga.
- `abierta() -> bool` — Gobernando y desde la semana de apertura.
- `paso(id: String) -> Dictionary` — Ids de los caminos («camino») o de las ramas abiertas («rama»), en el orden de los datos.
- `caminos(tipo: String) -> Array[String]` — Ids de los caminos («camino») o de las ramas abiertas («rama»), en el orden de los datos.
- `pasos_de(camino_id: String) -> Array` — Ids del camino o rama, por nivel.
- `camino() -> String` — Camino elegido en este gobierno ("" si aún no).
- `activo() -> String` — Paso en curso ("" si ninguno).
- `espera() -> int` — Semanas sin avanzar que quedan tras cambiar de camino.
- `hechos() -> Array` — Pasos terminados en este gobierno que dan sus reglas.
- `perdidos() -> Array` — Pasos terminados del camino que dejaste (sin reglas).
- `avance(id: String) -> int` — Semanas avanzadas del paso.
- `total_semanas(id: String) -> int` — Semanas que toma el paso (fijadas al empezar).
- `semanas_restantes(id: String) -> int` — Semanas que le faltan al paso.
- `cambios_restantes() -> int` — Cambios de camino que quedan.
- `sin_capital() -> bool` — Caminos cuya huella sigue en este gobierno (terminados en un gobierno anterior).
- `huellas() -> Array[String]` — Caminos cuya huella sigue en este gobierno (terminados en un gobierno anterior).
- `distancia(camino_id: String) -> float` — Distancia entre los ejes de tu partido y los del camino (las ramas no tienen ejes: 0).
- `afinidad(camino_id: String) -> String` — «cerca» (pasos más cortos), «lejos» (cada paso cuesta cohesión) o "".
- `duracion(id: String) -> int` — Semanas que toma el paso para este partido (con la afinidad); el adelantado se ve en el avance inicial.
- `estado_de(id: String) -> String` — «hecho», «perdido» (de un camino que dejaste), «en_curso», «sin_capital», «detenido» (con avance, sin correr), «disponible»,
- `faltan(id: String) -> Array[Dictionary]` — Lo que falta para empezar el paso, para la interfaz: {tipo: "semana", valor} | {tipo: "paso", ids: [...]} | {tipo: "pide", campo, valor, actual}.
- `adelantado(id: String) -> bool` — ¿Parte por la mitad?
- `verificar_inicio(id: String) -> Dictionary` — ¿Se puede empezar (o retomar) el paso ahora? {ok} o {ok: false, razon[, falta]}.
- `iniciar(id: String) -> Dictionary` — Empieza (o retoma) un paso. Si otro corría, queda detenido con su avance. El primer paso de un camino cierra los otros tres.
- `pausar() -> Dictionary` — Detiene el paso en curso sin perder lo avanzado (deja de cobrar capital).
- `verificar_cambio(nuevo: String) -> Dictionary` — ¿Se puede cambiar al camino `nuevo` ahora? {ok} o {ok: false, razon}.
- `cambiar(nuevo: String) -> Dictionary` — Cambia de camino (una vez por gobierno): cuesta capital y cohesión, unas semanas sin avanzar, y los pasos del camino viejo dejan de dar sus reglas.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo ruta.
- `amanecer() -> void` — Cada semana de gobierno: una resta y una comparación (o nada si no hay paso). Nunca recorre el catálogo ni lee el resumen.
- `eventos_semana() -> Array[Dictionary]` — Titulares de los pasos que terminaron en el amanecer de esta semana: avisos menores (la cinta del noticiero), no pantallas.
- `fuentes_reglas() -> Array` — Para ReglasVigentes: reglas de los pasos hechos en este gobierno y huellas de gobiernos anteriores.

## `Huella` (`sim/huella.gd`)

- `static texto(v: Variant) -> String` — Representación textual estable (claves ordenadas) de cualquier valor, para hashear sin depender del orden de los diccionarios.
- `static sha(v: Variant) -> String` — SHA-256 del texto estable de un valor.
- `static fnv32(texto: String) -> int` — FNV-1a de 32 bits sobre UTF-8: valor fijo en todas las versiones de Godot (hash() no lo garantiza).
- `static fnv32_mas(h: int, texto: String) -> int` — Sigue un FNV-1a de 32 bits con los bytes de `texto`: fnv32_mas(fnv32(a), b) == fnv32(a + b) (sirve para guardar el prefijo fijo de una semilla).
- `static fnv32_gd(h: int, texto: String) -> int` — = fnv32_mas en GDScript (la referencia; la única en web o sin binario).
- `static mezcla32(x: int) -> int` — Mezcla final de 32 bits (tipo murmur): reparte bien los bits de un FNV cuyas entradas solo difieren al final (desempates justos).

## `ImprevistosObra` (`sim/imprevistos_obra.gd`)

- `cfg() -> Dictionary` — data/imprevistos_obra.json, dentro de leyes ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} si todavía no hay).
- `abierto() -> Dictionary` — El imprevisto que espera respuesta: {id, ob, lin, est, sem, datos, linea, obra} o {} si no hay.
- `faltan() -> int` — Semanas que te quedan para responder el que está abierto antes de que decida el equipo.
- `resuelto_solo() -> Dictionary` — El que esta semana resolvió el equipo porque no respondiste: {id, lin, s, datos}, o {}.
- `de_linea(lin: String) -> Dictionary` — Lo que pasó en la obra de esa línea: {total, semanas, marcas: [{id, est: índice de la estación, texto (sin traducir), abierta}]}.
- `amanecer() -> void` — Cada semana de gobierno: se celebra lo que conservaron las estaciones que abren, el equipo resuelve lo que no respondiste y, si toca, llega un
- `static correr(e: EstadoSimulacion, lin: String, suma: int) -> void` — Se agregaron `suma` estaciones antes de la primera: cada imprevisto sigue en la suya (los de la ampliación venían contados hacia atrás).
- `static nombre_estacion(ln: Dictionary, i: int) -> String` — Nombre de esa estación, también si es de una ampliación en obras: sigue después de la última o, si crece por el inicio, va en negativo.
- `por_donde(_m: MotorTurno, ln: Dictionary) -> Array` — Por dónde va la obra: subterranea, superficie o elevada (una mixta tiene dos).
- `static region_barrio(_m: MotorTurno, prop: String) -> String` — La región del barrio que opina: las estaciones del tren a Valparaíso que se ven están en Santiago.
- `prever(k: int) -> Dictionary` — Lo que implica la opción `k`: {puede, razon, caja (puntos, negativo = gasto), semanas (que se detiene), prob_mal (0 a 1; -1 si no hay azar),
- `decidir(k: int) -> Dictionary` — Tu respuesta al imprevisto abierto: {ok, bien, texto, ap, caja, semanas, marca: lo que conserva la estación, sin traducir, o ""} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta.

## `IndiceEventos` (`sim/indice_eventos.gd`)

- `static armar(ev: MotorEventos, cat: Array[Dictionary]) -> void` — Deja en `ev` los índices de `cat` (el catálogo del motor), armados o compartidos con el último motor que los armó.

## `IndiceRegistro` (`sim/indice_registro.gd`)

- `al_dia(reg: Array) -> IndiceRegistro` — Indexa las acciones agregadas desde la última consulta (o todo de nuevo si el registro cambió por otra vía). Devuelve el índice,
- `de(tipo: String) -> Array` — Posiciones de las acciones de ese tipo, de menor a mayor, según el último al_dia (solo lectura; vale hasta la próxima acción).
- `posiciones(reg: Array, tipo: String) -> Array` — = al_dia(reg).de(tipo).
- `static desde_pos(lista: Array, desde: int) -> int` — Primer índice de `lista` (posiciones ordenadas) cuya posición es ≥ `desde`.

## `IndicesCartas` (`sim/indices_cartas.gd`)

- `static clave(v: Variant) -> String` — Normaliza un valor de disponibilidad (los enteros float como 3.0 se vuelven «3») para usarlo como clave de índice.
- `static tipo_real(c: Dictionary) -> bool` — true si la carta corresponde a un proyecto, ley o reforma real (por el tipo en su meta).
- `static construir(cartas: Array) -> IndicesCartas` — Construye los índices de solo lectura del catálogo de cartas (por id, reales, diseñadas y por condición de disponibilidad).
- `ids_con(clave_disp: String, valor: Variant, solo_no_reales: bool) -> Array[String]` — = MotorMazo.ids_con_disponibilidad: ids de las cartas ligadas a esa condición (sin las reales si `solo_no_reales`), en el orden
- `que_abren(prop_id: String, catalogo: Array) -> Array[String]` — Ids de las cartas que abren la propuesta del Comité, en el orden del catálogo. Usa el índice si el catálogo es el indexado

## `IndicesVista` (`sim/indices_vista.gd`)

- `static definicion(m: MotorTurno, id: String) -> Dictionary` — {nombre, unidad, decimales, bueno_si_sube, tipo}: tipo "nucleo", "economia" o "social"; {} si el id no existe.
- `static sembrados(m: MotorTurno) -> Dictionary` — Indicadores de la economía con cifra de la época que trae el escenario ({id: true}). Los de `sin_empuje` (data/epocas/indice.json ›
- `static secciones(m: MotorTurno) -> Array` — Secciones del panel con sus ids visibles: [{id, nombre, texto, ids}], sin las que quedan vacías.
- `static visibles(m: MotorTurno) -> Array` — Ids de todos los indicadores que el apartado muestra en esta partida, en el orden de sus secciones.
- `static serie(m: MotorTurno, id: String) -> PackedVector2Array` — Puntos (semana del mandato, valor) desde el inicio del gobierno en curso hasta hoy. La economía usa su serie trimestral; los índices
- `static resumen(m: MotorTurno, mi: MotorIndices, n: int) -> Dictionary` — Ver MotorIndices.resumen_mandato.

## `Indultos` (`sim/indultos.gd`)

- `cfg() -> Dictionary` — data/indultos.json, dentro de leyes ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} si todavía no hay).
- `activo() -> bool` — ¿Llegan carpetas en esta partida? (en gobierno y con las leyes de hoy: no en los gobiernos de época)
- `azar(sal: String) -> float` — Azar propio de 0 a 1 con la semilla y `sal`.
- `ficha(id: String, segunda: bool) -> Dictionary` — Los datos de una carpeta (caso o segunda decisión).
- `abierta() -> Dictionary` — La carpeta que espera respuesta: {id, seg, sem, vence, quedan, datos} o {} si no hay.
- `cerradas() -> Array[Dictionary]` — Las carpetas ya respondidas, de la más nueva a la más antigua: [{id, seg, op, sem, fil, fin, datos}]. `op` -1: quedó en estudio.
- `sin_cerrar() -> Array[Dictionary]` — Las carpetas que el fin del gobierno dejó a medias, para el informe final: [{id, seg, titulo, tipo, texto}].
- `amanecer() -> void` — Cada semana de gobierno: vence la carpeta abierta, llegan los epílogos y, si toca, una carpeta nueva. Casi siempre son tres comparaciones.
- `decidir(op: int) -> Dictionary` — Tu respuesta a la carpeta abierta: {ok, ahora, efectos, filtrada, semanas, sigue} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta.
- `leer() -> void` — La persona abrió las carpetas cerradas: los epílogos dejan de contar como nuevos. Solo presentación (no cambia la partida ni el replay).
- `sin_leer() -> int` — Epílogos que llegaron y la persona todavía no abre.

## `InformeEconomia` (`sim/informe_economia.gd`)

- `static ampliar(eco: MotorEconomia, cfg: Dictionary, base: Dictionary, valores: Variant = null, fiscal: Variant = null) -> Dictionary` — Devuelve las secciones extra del informe: {resumen: [{tema, estado, plantilla, cifras}], tabla: [{id, nombre, unidad, decimales, rangos}],

## `InicioEscenario` (`sim/inicio_escenario.gd`)

- `static es_gobierno(esc: Variant) -> bool` — true si el escenario empieza en el gobierno.
- `static forma_valida(e: Dictionary) -> bool` — Tipos de los campos de inicio (la usa Escenario.forma_valida, que no tiene los catálogos).
- `static errores(e: Dictionary, datos: Dictionary, final: Array, out: Array[String]) -> void` — Errores de los campos de inicio (seguridad: tipos, ids y sumas de escaños con el catálogo final del escenario).
- `static sin_etapa_previa(partido: Dictionary) -> Dictionary` — Partido de una partida que empieza en el gobierno: sin etapa previa ni semana del partido (no hay campaña que preparar).
- `static aplicar(motor: MotorTurno, esc: Variant) -> void` — Después de aplicar el partido y antes del primer turno (Partida.crear): gabinete sugerido e inicio en el gobierno.

## `Instantanea` (`sim/instantanea.gd`)

- `static esquema() -> Dictionary` — Nombre y tipo de cada variable de EstadoSimulacion tal como la arma el juego ahora: una instantánea de una versión con otros campos no se usa.
- `static tomar(motor: MotorTurno, huella_datos: String, sha_guardado: String) -> PackedByteArray` — Estado completo del motor serializado y comprimido (~50 KB). Solo lee; no cambia la partida.
- `static leer(bytes: PackedByteArray) -> Dictionary` — Instantánea decodificada, o {} si está vacía o dañada.
- `static es_completa(d: Dictionary) -> bool` — Estructura mínima para restaurar (una instantánea con huella y SHA válidos pero sin sus partes se ignora en vez de fallar).
- `static vale_para(d: Dictionary, huella_datos: String, sha_guardado: String) -> bool` — true si la instantánea es completa y coincide con la huella de datos y el SHA del guardado actuales.
- `static restaurar(datos: Dictionary, semilla: int, d: Dictionary) -> MotorTurno` — Mismo motor que daría reproducir el historial, sin simularlo.

## `InstitucionesNuevas` (`sim/instituciones_nuevas.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — leyes.json › instituciones › nuevas ({} si no existe).
- `static activo(m: MotorTurno, nom: Nombramientos) -> bool` — ¿Corren los eventos de las instituciones nuevas? (con Congreso y desde el año de la quina)
- `static evento_def(m: MotorTurno, tipo: String) -> Dictionary` — Definición de un evento de institución nueva ({} si no existe).
- `static ventanas(m: MotorTurno) -> PackedInt32Array` — Semanas del mandato con un evento fijo, como [inicio, fin) (para el atajo de Nombramientos.amanecer).
- `static pendiente(nom: Nombramientos) -> Dictionary` — El evento que espera tu respuesta ({} si no hay).
- `static semana(m: MotorTurno, nom: Nombramientos, sg: int) -> void` — Los eventos fijos de esta semana del mandato (uno a la vez) y el que venció sin respuesta.
- `static al_iniciar_obra(m: MotorTurno, nom: Nombramientos, carta: Dictionary, region: String) -> void` — Lo llama Nombramientos.al_dictar al jugar una carta con obra: un reclamo ante el Tribunal Ambiental, a veces (con tope por gobierno).
- `static al_aprobar_linea(m: MotorTurno, nom: Nombramientos, obra: Dictionary) -> void` — Lo mismo para una línea del Comité o trazada a mano (Metro, tren, corredor), que no nace de una carta.
- `static ternados(m: MotorTurno, ev: Dictionary, k: int) -> Array[String]` — Los tres nombres de la terna número `k` de la carrera ([] si el evento no lleva nombres): ternas seguidas toman tríos seguidos de la
- `static jueces(nom: Nombramientos) -> Array` — A quiénes nombraste en las Cortes de Apelaciones: [{id, k (número de terna), region, op, sem (de su fallo), bien (si ya falló)}].
- `static fallos(m: MotorTurno, nom: Nombramientos, sem: int) -> void` — Los fallos de esta semana: según a quién elegiste, salen bien o mal, y se sienten sobre todo en su región.
- `static espera_fallo(nom: Nombramientos) -> bool` — ¿Hay un fallo del Tribunal Ambiental por llegar?
- `static evento_pendiente(m: MotorTurno, nom: Nombramientos) -> Dictionary` — El evento que espera tu respuesta, armado para la pestaña de instituciones ({} si no hay).
- `static verificar(nom: Nombramientos, m: MotorTurno, evento_id: String, idx: int) -> Dictionary` — ¿Se puede responder ese evento con esa opción? {ok} o {ok:false, razon}.
- `static decidir(m: MotorTurno, nom: Nombramientos, idx: int) -> Dictionary` — Tu respuesta (ya verificada y registrada por NombramientosSenado.actuar).

## `Jefaturas` (`sim/jefaturas.gd`)

- `static cargo(m: MotorTurno, id: String) -> Dictionary` — Definición del cargo ({id, institucion, cargo, propone, quorum, cita, semanas, verificado}) o {} si no existe.
- `static perfil(m: MotorTurno, id: String) -> Dictionary` — Perfil de candidato ({id, nombre, bono_votos, efectos}) o {} si no existe.
- `static ventana(m: MotorTurno, id: String) -> Dictionary` — Vacante abierta hoy: {abierta, inicio_abs, quedan} (inicio en semanas absolutas; quedan = semanas que le restan, contando esta).
- `static existe(m: MotorTurno, c: Dictionary, w: int) -> bool` — ¿Existe el cargo en la semana `w` del mandato? Su «desde» (año) contra el año de esa semana: no hay Fiscal Nacional antes de 1999,
- `static nombrado(m: MotorTurno, id: String) -> bool` — ¿Ya se nombró a alguien en la vacante abierta hoy?
- `static prob(m: MotorTurno, id: String, perfil_id: String) -> float` — Probabilidad (0 a 1) de que el Senado apruebe a un candidato de ese perfil hoy. Solo lectura.
- `static bono_reglas(m: MotorTurno, c: Dictionary) -> int` — §R8: votos extra que deja la reforma de nombramientos judiciales para los cargos del Poder Judicial y la Fiscalía.
- `static verificar(m: MotorTurno, id: String, perfil_id: String) -> Dictionary` — ¿Se puede proponer ahora? {ok, costo} o {ok:false, razon}.
- `static proponer(m: MotorTurno, id: String, perfil_id: String) -> Dictionary` — Propone un candidato del perfil elegido y el Senado vota con el quórum real del cargo. Aprobado, aplica los efectos del perfil;
- `static panel(m: MotorTurno) -> Array[Dictionary]` — Solo lectura para la interfaz: [{id, cargo, institucion, propone, cita, verificado, abierta, quedan, nombrado, perfil, probs: {perfil: p}}].

## `JefaturasNombres` (`sim/jefaturas_nombres.gd`)

- `static lista(m: MotorTurno) -> Array` — La lista de nombres ([] si los datos no la traen).
- `static ocupados(m: MotorTurno) -> Dictionary` — Nombres que hoy tienen un cargo: los guardados por Jefaturas (también quien está en el cargo que se va a llenar) y los de la quina.
- `static elegir(m: MotorTurno, cid: String, sem: int) -> Dictionary` — {nombre, fem} para quien se nombra en `cid` la semana `sem` ({} sin lista): el primero libre desde el índice de la huella.
- `static de(m: MotorTurno, cid: String) -> Dictionary` — {nombre, fem} de quien nombraste por perfil en `cid` ({} si nadie). Un estado anterior a este repaso, sin nombre: se elige como al nombrar.
- `static cargo(c: Dictionary, fem: bool) -> String` — El cargo como se nombra a la persona: «Contralora General de la República» si es mujer y el cargo trae su forma femenina.

## `JuicioLinea` (`sim/juicio_linea.gd`)

- `static juzgar(a: Dictionary, mo: Dictionary, ver: Dictionary, sube_cerro: bool) -> Dictionary` — {nota, cruda: la misma sin topes ni redondeo, usd_viaje, partes: [{clave, baja}] de la que más baja a la que menos, obs: [{clave, tono, …}] de la más urgente a la menos}.

## `LegadoCarrera` (`sim/legado_carrera.gd`)

- `static tramo(entrada: Dictionary, cfg: Dictionary) -> Dictionary` — Tramo de un periodo cerrado: {id, nombre, bono}. {} si no fue un gobierno (una derrota electoral no deja legado).
- `static resumen(carrera: Array, cfg: Dictionary) -> Dictionary` — {gobiernos, puntaje_total, mejor, bono, nivel, filas: [{ciclo, nombre, puntaje, bono}]}: `bono` es la aprobación con que parte tu próxima
- `static alcanza(entrada: Dictionary, minimo: String, cfg: Dictionary) -> bool` — ¿El periodo cerrado `entrada` ({resultado, puntaje}) llega al tramo `minimo` (id de cfg.tramos) o a uno mejor? Lo usan los epílogos

## `LegadoGobierno` (`sim/legado_gobierno.gd`)

- `static tramo_anterior(estado: EstadoSimulacion, leyes: Dictionary) -> String` — Id del tramo del último gobierno cerrado de la carrera ("" si no hubo ninguno: primer gobierno o solo derrotas electorales).
- `static bono_ancla(estado: EstadoSimulacion, leyes: Dictionary) -> float` — Puntos que se suman al ancla de aprobación en cada semana de gobierno por el tramo del gobierno anterior (0 en el primero).
- `static sello_de(estado: EstadoSimulacion, ciclo: int, leyes: Dictionary) -> String` — Sello elegido para el gobierno que viene después del gobierno del ciclo `ciclo` (el de defecto si no se eligió).
- `static ciclo_para_sello(m: MotorTurno) -> int` — Ciclo del gobierno cuyo sello se puede elegir ahora (-1 si ninguno): el que acaba de cerrar sin caer, o el último cerrado mientras no
- `static elegir_sello(m: MotorTurno, id: String) -> Dictionary` — Elige el sello para tu próximo gobierno. {ok} o {ok: false, razon}.
- `static reproducir(m: MotorTurno, ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo legado.
- `static al_asumir(m: MotorTurno) -> void` — Al asumir un gobierno: anota la deuda con que parte y, si hay un gobierno anterior en la carrera, lo que hereda de él (deuda que se
- `static reglas_activas(m: MotorTurno) -> Dictionary` — Reglas del sello heredado, solo durante el gobierno (ReglasVigentes las suma a las demás fuentes).
- `static amanecer(m: MotorTurno) -> void` — Cada semana de las primeras memoria_actores.semanas del gobierno: los aliados y enemigos que dejaste en tu gobierno anterior te
- `static holgura_deuda(m: MotorTurno, umbral: float) -> float` — Puntos de deuda (% del PIB) que el riesgo país no cobra en este gobierno: la fracción del tramo anterior de la deuda heredada sobre el umbral.
- `static ancla_semana(m: MotorTurno) -> float` — Bono del ancla de esta semana de gobierno, anotado en los motivos (ancla × reversión: lo que sube la aprobación por él).

## `LiberarMotor` (`sim/liberar_motor.gd`)

- `static liberar(motor: RefCounted) -> void` — Corta los ciclos motor ↔ sub-motores (y el Callable de los pisos regionales) para que Godot libere la partida; el motor no se puede usar después.

## `LineasJugador` (`sim/lineas_jugador.gd`)

- `static registrar(_m: MotorTurno, prop: Dictionary, prop_id: String, variante: Dictionary, variante_id: String, custom: Dictionary, nombres: Dictionary, id_linea: String) -> void` — La línea aprobada (variante A/B/C o trazado propio) queda en el estado como línea del jugador: se dibuja en el mapa
- `static base_de(variante: Dictionary, custom: Dictionary) -> Dictionary` — La variante contra la que se mide un trazado propio. En las partidas de antes del 29-dic-2026, con las estaciones que tenía entonces
- `static limpiar_nombre(texto: String, maximo: int) -> String` — Nombre elegido por el jugador: sin saltos ni caracteres de control, espacios colapsados y con largo máximo.
- `static nombres_limpios(nombres: Dictionary) -> Dictionary` — Nombres de la línea y sus estaciones, limpios y con largo máximo.
- `static parte_que_alcanza(prop: Dictionary, variante: Dictionary, leyes: Dictionary) -> float` — Qué parte de una variante del Comité alcanza a pagar la caja (0 a 1): por ella se multiplican sus efectos. Su plazo no (dias_de_obra).
- `static dias_de_obra(e: EstadoSimulacion, variante: Dictionary, parte: float, leyes: Dictionary) -> int` — Días de obra de una variante del Comité. Su plazo es de calendario y se cumple entero aunque la caja no alcance a pagarla completa: la

## `LineasLibres` (`sim/lineas_libres.gd`)

- `cfg() -> Dictionary` — data/lineas_libres.json ({} si no está: el módulo queda apagado).
- `activo() -> bool` — ¿Se puede construir libremente en esta partida? No en las épocas históricas ni sin el mapa de Santiago.
- `mapa() -> AnalisisLinea` — El analizador de recorridos, compartido entre partidas con los mismos datos.
- `modo_de(ln: Dictionary) -> String` — Modo de una línea del jugador: el elegido en las libres, el de su variante en las del Comité («» si no es de Gran Santiago).
- `modo_comite(prop: String, variante: String) -> String` — Con qué tipo de línea se construye una variante del Comité, también las que siguen fuera del plano de Santiago.
- `trazado_comite(prop: String, variante: String, estaciones: Array) -> Array` — El recorrido de una línea del Comité por esas estaciones (ids del grafo), dibujado igual que una línea propia: por las calles y con las curvas de
- `propias() -> Array` — Las líneas del jugador dentro de Gran Santiago, con su modo, como las lee AnalisisLinea.red.
- `linea(id: String) -> Dictionary` — La línea propia de Gran Santiago con ese id; {} si no hay.
- `ampliables() -> Array` — Líneas propias ya abiertas y sin otra ampliación en obras: las que se pueden extender desde una punta.
- `en_obras() -> int` — Líneas y ampliaciones propias en construcción ahora.
- `static obras_aparte(e: EstadoSimulacion) -> int` — Obras de líneas libres en curso. No ocupan los equipos de obras del Estado (dinamica.max_obras_concurrentes): las llevan las empresas de
- `static obras_menores(e: EstadoSimulacion, desde: int) -> int` — Obras de líneas libres terminadas (desde ese lugar de la lista) que no suman al puntaje ni a los logros: las chicas se juntan hasta
- `static son_de_metro(e: EstadoSimulacion) -> int` — Líneas del jugador que cuentan como de Metro para finales y logros: las del Comité y las libres de metro o en viaducto ya abiertas.
- `static ajustar(p: Vector2) -> Vector2` — Posición como se guarda: dentro del plano y en enteros de 1/10000, para que el JSON no la altere.
- `plan_limpio(plan: Dictionary) -> Dictionary` — El plan con las posiciones como se guardan y, si amplía una línea, con su punta como primera estación. {} si no se entiende.
- `estudiar(plan: Dictionary) -> Dictionary` — Análisis completo antes de aprobar: lo de AnalisisLinea.analizar más ritmo, recargo por obras simultáneas, puntos de la caja, riesgo,
- `verificar(plan: Dictionary) -> Dictionary` — ¿Se puede aprobar el plan ahora? {ok, razon, …}; si se puede, trae en `estudio` el análisis y en `plan` el plan limpio.
- `aprobar(plan: Dictionary, nombres: Dictionary = {}) -> Dictionary` — Aprueba la línea (o la ampliación) y abre su obra: {ok, razon, linea, dias, estudio}. Queda en el guardado como entrada «ext».
- `reproducir(ent: Dictionary) -> void` — Replay de una línea aprobada.
- `static unir_ampliacion(e: EstadoSimulacion, obra: Dictionary) -> void` — Al terminar la obra de una ampliación, sus estaciones y su recorrido pasan a ser parte de la línea (sim/motor_obras.gd).

## `LineasPersonajes` (`sim/lineas_personajes.gd`)

- `static emocion_de(animo: String) -> String` — Emoción para PersonajePixel a partir del ánimo de la ficha («contento» → «feliz»; los demás igual).
- `static rol_de(f: Dictionary) -> String` — Rol de PersonajePixel (su accesorio) según quién es: Hacienda, vocería, oposición, prensa, partido o ministro.
- `static nombre_arco(tipo: String, es: bool = false) -> String` — Nombre corto del arco para los motivos («el escándalo», «la renuncia»…); `es`: del original en español (para el estado).
- `static texto_opcion(tipo: String, oid: String) -> String` — Texto de la carta de una opción de arco.
- `static texto(m: MotorTurno, id: String, situacion: String, vars: Dictionary = {}) -> String` — Línea del personaje para una situación (saludo, delegacion_bien, delegacion_mal, consulta, crisis, sin_caja, ley_aprobada,
- `static recuerdo(m: MotorTurno, id: String) -> String` — Línea de memoria: el personaje menciona una decisión tuya que recuerda (la más reciente que va con su ánimo). "" si no recuerda nada.
- `static rasgo(m: MotorTurno, id: String) -> String` — Frase que muestra el rasgo del personaje (leal, ambicioso, técnico, polémico, conciliador, filtrador).
- `static linea(m: MotorTurno, id: String, situacion: String, vars: Dictionary = {}) -> Dictionary` — Línea lista para DialogoPersonaje/AvisoPersonaje: {quien, rol, cargo, texto, emocion, animo}. {} si no hay texto.
- `static armar(m: MotorTurno, id: String, t: String) -> Dictionary` — Envuelve un texto dicho por el personaje `id` con su nombre, cargo, rol y emoción ({} si el texto está vacío).
- `static charla(m: MotorTurno, id: String) -> Array` — Una o dos líneas de conversación: lo que recuerda de ti (si recuerda algo reciente) o su saludo según el ánimo; a veces, su rasgo.
- `static evento_arco(m: MotorTurno, tipo: String, id: String) -> Dictionary` — Título y descripción del aviso de un arco, con la frase del personaje. {titulo, descripcion}.
- `static resumen_ficha(m: MotorTurno, id: String) -> String` — Ficha en una línea: «Lealtad 62 · Ambición 40 · Competencia 71 · Rasgo: técnica · con molestia» (sin género).
- `static de_area(m: MotorTurno, area: String) -> Array` — Lo que agregan los personajes a una charla del Despacho: en Gabinete, hasta dos ministros con algo que decir (su ánimo o un

## `LineasReales` (`sim/lineas_reales.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — La sección leyes.json › lineas_reales ({} si los datos no la traen).
- `static de_carta(m: MotorTurno, carta_id: String) -> Dictionary` — La línea real que mueve esta carta ({} si no es una).
- `static olvidar(e: EstadoSimulacion) -> void` — Suelta las cachés de una partida que se cierra (LiberarMotor) o que se restaura en el mismo estado.
- `static hoy(m: MotorTurno) -> int` — Último día de la semana en curso (la cabecera, Barras.fecha_iso, muestra el primero), en días desde el 1-ene-1970. La semana en que
- `static apertura(m: MotorTurno, l: Dictionary) -> int` — Día efectivo de apertura: el oficial menos el adelanto de la carta, si se jugó.
- `static jugar(m: MotorTurno, carta: Dictionary, efectos_final: Array, region: String) -> bool` — La carta de una línea real: anota el impulso en vez de abrir una obra. false si la carta no es de una línea real.
- `static revisar(m: MotorTurno) -> void` — Al cerrar la semana: inaugura las líneas cuya apertura cae en ella o ya pasó. Cada una, una sola vez.
- `static aperturas(m: MotorTurno) -> Dictionary` — {id: fecha AAAA-MM-DD} con la que el mapa abre cada línea en esta partida: la de su inauguración o la efectiva.
- `static pendientes(m: MotorTurno) -> Array[Dictionary]` — Líneas reales que impulsaste y aún no abren: [{linea, nombre, apertura AAAA-MM-DD}], la más próxima primero (Obras en curso).

## `ListasParlamentarias` (`sim/listas_parlamentarias.gd`)

- `static proyectar(m: MotorTurno) -> Array[Dictionary]` — Estimación por región, ordenada por dónde más rinde trabajar: [{region, escanos, senadores, voto_lista, electos, electos_senado,
- `static aplicar_plan(m: MotorTurno) -> Dictionary` — Plan recomendado (no registra entradas: lo hace quien lo llama): lista completa donde no hay, con los sexos repartidos para dejar la

## `LogrosCarrera` (`sim/logros_carrera.gd`)

- `static catalogo(leyes: Dictionary) -> Array` — Logros de carrera en el orden de leyes.json: [{id, secreto, requisitos}].
- `static cumplidos(r: Dictionary, leyes: Dictionary) -> Array[String]` — Ids de los logros cuyos requisitos cumple el resumen `r` (con las cifras de la colección ya sumadas).
- `static con_coleccion(r: Dictionary, finales_vistos: int, mandatos_total: int, partidas_total: int) -> Dictionary` — Copia del resumen con las cifras de la colección entre partidas (para los logros de varias partidas).
- `static meta(l: Dictionary) -> Dictionary` — Cifra única que el logro pide como mínimo ({campo, valor}) o {} si pide varias cosas o un máximo: solo esos muestran progreso.
- `static texto(l: Dictionary) -> Dictionary` — {nombre, texto} del logro, con las cifras de sus requisitos escritas en el texto.
- `static filas(leyes: Dictionary, logrados: Dictionary, mejores: Dictionary) -> Array[Dictionary]` — Para la galería: [{id, nombre, texto, logrado, secreto, progreso, meta}]: un secreto no logrado va con el texto de «secreto»;
- `static mejores(previos: Dictionary, r: Dictionary, leyes: Dictionary) -> Dictionary` — Mejores marcas para el progreso: por cada campo que algún logro pide como cifra mínima, el mayor valor visto en un fin de periodo.

## `LunaDeMiel` (`sim/luna_de_miel.gd`)

- `static semana(estado: EstadoSimulacion) -> int` — Semana de gobierno (1 = primera); 0 si no se está gobernando.
- `static intensidad(estado: EstadoSimulacion, leyes: Dictionary) -> float` — 1,0 en la primera semana, decae hasta 1/semanas en la última y vale 0 después; escalada por la dificultad.
- `static valor(leyes: Dictionary, intens: float, clave: String) -> float` — Efecto de la clave (bono_ancla, bono_apoyo…) a la intensidad dada.
- `static ajustes(leyes: Dictionary, intens: float) -> Dictionary` — Ajustes del amanecer a esa intensidad: {ancla: puntos a sumar al ancla de aprobación, desgaste: factor del desgaste semanal}.
- `static efecto_aprobacion(leyes: Dictionary, intens: float, actual: float, ancla: float, reversion: float, desgaste: float) -> float` — Cuántos puntos de aprobación nacional suma la luna de miel en este amanecer (aproximación para explicarlo en los motivos de la semana; no se aplica).
- `static vista(estado: EstadoSimulacion, leyes: Dictionary) -> Dictionary` — Solo lectura para la interfaz: {activa, semana, semanas_restantes, intensidad, termina_ahora}. termina_ahora = es la primera semana sin luna de miel («Se acabó la luna de miel»).
- `static amanecer(estado: EstadoSimulacion, leyes: Dictionary) -> void` — Deja constancia en el registro de acciones del inicio y del fin de la luna de miel (solo gobierno).

## `MazoAuxiliar` (`sim/mazo_auxiliar.gd`)

- `por_hecho(mz: MotorMazo, _m: MotorTurno, evt: Dictionary) -> String` — §FB: un hecho del gobierno trae su respuesta: la primera carta disponible del mazo con una categoría ligada al hecho (leyes.json ›
- `reposicion(mz: MotorMazo, _m: MotorTurno) -> Array[String]` — DISENO_V2 §12: si la mano quedó vacía y quedan movimientos, entran más cartas disponibles (incluidas las que

## `MazoCampana` (`sim/mazo_campana.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — El mazo ({} si no está: no hay eventos de mazo).
- `static elegibles(m: MotorTurno) -> Array` — Eventos que pueden salir ahora: de esta vuelta, con el rasgo y la vía de entrada que piden, sin repetir mientras queden otros.
- `static sortear(m: MotorTurno, hechos: Dictionary, desde: int) -> Dictionary` — Pendiente nueva del mazo para esta semana ({} si no toca): una sola tirada por semana (queda marcada en `hechos`).
- `static opciones(m: MotorTurno, p: Dictionary) -> Array` — Opciones del evento pendiente (sin las de un rasgo que no tienes), en el formato que resuelve CampanaDecisiones._resolver:
- `static evento(m: MotorTurno, p: Dictionary, rival: String) -> Dictionary` — Título y descripción del evento pendiente, con la región y el rival puestos. Si es de un rasgo, `insignia` lleva su nombre.
- `static variante(m: MotorTurno, evt: Dictionary) -> Dictionary` — §R15 («Campaña más viva»): un evento fijo de la campaña puede salir como una de sus versiones alternativas
- `static con_variante(m: MotorTurno, evt: Dictionary) -> Dictionary` — El evento con la variante elegida para él (estado.extra.camp_var), o el mismo evento si salió el original.

## `MazoNativo` (`sim/mazo_nativo.gd`)

- `listo(mz: MotorMazo, _m: MotorTurno) -> bool` — ¿Va este motor por la ruta nativa? (con las secciones de leyes de `mz` ya leídas; se reconfigura si cambian leyes o índices).
- `robar(mz: MotorMazo, _m: MotorTurno, n: int) -> void` — = MotorMazo.robar(n) tras _secciones.
- `refiltrar(mz: MotorMazo, _m: MotorTurno) -> void` — = MotorMazo.refiltrar_mano() tras _secciones.
- `circula(cat: String) -> bool` — = MotorGabinete.categoria_circula (DisponibilidadMazo._clase).
- `anio() -> int` — = MotorGabinete.anio_gobierno (DisponibilidadMazo._preparar_disp).
- `disponible(carta: Dictionary) -> bool` — = MotorGabinete.disponible para una carta fuera del índice (DisponibilidadMazo._disp).
- `es_real(carta: Dictionary) -> bool` — = MotorCartas.es_real para una carta fuera del índice.
- `reponer() -> bool` — = MotorMazo._reponer con la disponibilidad de GDScript preparada (baraja con el RNG de la partida). El núcleo repone en C++ y
- `rng() -> RandomNumberGenerator` — El RNG de la partida: el núcleo repone el mazo (= MotorMazo._reponer y MotorCartas.reales_para_mazo) y baraja con él.
- `repetida(id: String) -> bool` — = EmpresasPropiedad.carta_repetida (MotorMazo._robar).
- `gasto(carta: Dictionary) -> bool` — = ¿es gasto? de MotorMazo._omitir_caja.

## `MediosAccion` (`sim/medios_accion.gd`)

- `cfg() -> Dictionary` — leyes.json › medios_accion ({} si no hay sección o está apagada).
- `activo() -> bool` — ¿Se puede actuar con los medios? (sección encendida y prensa en curso: solo en gobierno).
- `historial() -> Array` — Lo último que pasó con los medios, del más antiguo al más reciente: [{s, k, medio, r}] (k: replica, desmentir, explicar, ignorar,
- `periodista(medio: String) -> String` — Id del periodista del medio en el elenco ampliado ("" si no tiene).
- `relacion(medio: String) -> float` — Relación con el medio (0 a 100): la de su periodista.
- `trato(medio: String) -> String` — «aliado», «neutral» u «hostil»: la postura del medio hacia el gobierno (sesgo, afinidad y relación), con los umbrales de los datos.
- `replicas() -> Dictionary` — Réplicas pedidas en la semana en curso: {medio: 1 publicada bien, -1 recortada}.
- `replica_vista(medio: String) -> Dictionary` — ¿Se puede pedir réplica a este medio ahora? {ok, prob, bien, mal, costo} o {ok: false, razon}.
- `replicar(medio: String) -> Dictionary` — Pide derecho a réplica al medio: {ok, exito, delta} o {ok: false, razon} sin cambiar nada. Entrada «ext» (medios/replica).
- `filtracion() -> Dictionary` — Filtración abierta ({} si no hay): {t: tema, medio, s, vence, sol: «alta», «media» o «baja», resta: semanas para responder,
- `filtracion_vista(op: String) -> Dictionary` — ¿Se puede responder así? {ok, costo} o {ok: false, razon}.
- `responder(op: String) -> Dictionary` — Responde la filtración abierta: «desmentir», «explicar» (con datos) o «ignorar». {ok, op, delta[, cierta]} o {ok: false, razon}
- `cuota(medio: String, extra := 0) -> float` — Parte del avisaje de la ventana que va a este medio (contando `extra` avisos más).
- `avisaje_vista(medio: String) -> Dictionary` — ¿Se puede poner avisaje estatal en este medio? {ok, costo, fiscal, relacion, cuota, escrutinio} o {ok: false, razon[, semanas]}.
- `avisar(medio: String) -> Dictionary` — Pone avisaje estatal en el medio: {ok, escrutinio} o {ok: false, razon} sin cambiar nada. Entrada «ext» (medios/avisaje).
- `amanecer() -> void` — Después de la edición de la semana: desmentidos que salen a la luz, filtraciones que vencen y, a veces, una nueva.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «medios».

## `MejorasLinea` (`sim/mejoras_linea.gd`)

- `seguir() -> bool` — Estudia el próximo cambio posible. true mientras queden.
- `mejores() -> Array` — Los cambios que sirven, de mejor a peor y a lo más uno de cada clase: [{clave, por, plan, sube, nota, abre, viajes, costo, …}].

## `MesaGremio` (`sim/mesa_gremio.gd`)

- `static prob_acuerdo(mv: Movilizaciones, act: Dictionary) -> float` — Probabilidad de que la mesa termine en acuerdo: base, más por punto de relación del dirigente sobre lo neutro, menos por fase.
- `static efectos_acuerdo(mv: Movilizaciones, act: Dictionary) -> Array` — Lo que cuesta y deja el acuerdo: sus efectos, la caja de la concesión (por la fuerza del gremio) y, si la ley rige, parte de la reversión.
- `static juntar(efs: Array) -> Array` — Un efecto por indicador (suma los repetidos, en el orden en que aparecen): la carta no muestra «Capital ↓» y «Capital ↑» a la vez.
- `static abrir(mv: Movilizaciones, act: Dictionary, sem: int) -> void` — Se sienta a la mesa: la escalada se congela hasta que la mesa cierre.
- `static semana(mv: Movilizaciones, m: MotorTurno, c: Dictionary, st: Dictionary, sem: int) -> void` — Una semana con la mesa abierta: si aún no cierra, la protesta sigue a medio costo; si cierra, acuerdo o fracaso.

## `ModoHistoria` (`sim/modo_historia.gd`)

- `static escenarios(leyes: Dictionary) -> Array` — Escenarios del modo historia en el orden de los datos ([] si la sección no existe).
- `static escenario(leyes: Dictionary, id: String) -> Dictionary` — Escenario `id` de leyes.json › modo_historia; {} si no existe.
- `static id_de(estado: EstadoSimulacion) -> String` — Escenario de la partida ('' si no es del modo historia): lo lleva escrito el partido inicial.
- `static partido(esc: Dictionary, datos: Dictionary) -> Dictionary` — Partido inicial del escenario: partido propio con su ideología, habilidad y dificultad, partida corta sin etapa previa, los
- `static aplicar_inicio(motor: MotorTurno, partido_ini: Dictionary) -> void` — Punto de partida de un escenario, leído del partido guardado: la partida empieza en la semana 1 de gobierno (sin etapa previa
- `static objetivo(motor: MotorTurno, o: Dictionary, terminado: bool) -> Dictionary` — Estado de un objetivo: {id, tipo, texto, pista, estado (logrado | en_camino | pendiente | fallido), fraccion 0..1, actual, meta,
- `static objetivos(motor: MotorTurno, leyes: Dictionary) -> Array[Dictionary]` — Objetivos del escenario de la partida con su estado ([] si no es del modo historia o el escenario ya no existe).
- `static calificacion(leyes: Dictionary, cumplidos: int, total: int, caido: bool) -> Dictionary` — {estrellas, nombre} según la fracción de objetivos cumplidos (leyes.json › modo_historia › calificaciones); un gobierno caído vale 0.
- `static resultado(motor: MotorTurno, leyes: Dictionary) -> Dictionary` — Resumen del escenario: {id, nombre, cumplidos, en_camino, total, semana, semanas, terminado, estrellas, calificacion}.

## `ModulosExtra` (`sim/modulos_extra.gd`)

- `amanecer_gobierno() -> void` — Final del amanecer: sintonía con partido y sector (P07-07) y logros (P07-02), consultas y gasto permanente en subsidios (V3-11), después del piso y de la luna de miel.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del guardado: la entrega al módulo que la registró.
- `eventos_congreso() -> Array[Dictionary]` — Paso 2 (tienen fecha, no gastan fichas del ritmo): obras prometidas a las bancadas que vencieron y avisos del plebiscito.

## `MotorActores` (`sim/motor_actores.gd`)

- `regla(id: String) -> Dictionary` — Regla de consecuencias de un actor ({} si no tiene): primero el id exacto, luego una clave-prefijo terminada en «_».
- `consecuencias() -> Array[Dictionary]` — [{id, nombre, relacion, estado: aliado|hostil|neutral, ind, delta, texto}] de los actores con regla y relación conocida.
- `estado_de(id: String) -> String` — «aliado», «hostil» o «neutral» (también para un actor sin regla o sin decisiones).
- `amanecer() -> void` — Cada semana de gobierno: aplica la ayuda o el estorbo de cada institución aliada u hostil, con su causa en los motivos.

## `MotorAcuerdos` (`sim/motor_acuerdos.gd`)

- `acuerdo(id: String) -> Dictionary` — Ficha del catálogo ({id, nombre, tipo, socios, vigor, peso, real, vigente, rotulo, fuente}) o {} si no existe.
- `vigente(id: String) -> bool` — ¿Está vigente? Los reales desde el inicio, los demás si se ratificaron en esta partida.
- `capitulos_de(id: String) -> Array` — Capítulos modernizados de un acuerdo en esta partida.
- `negociacion() -> Dictionary` — Negociación en curso ({id, cap, fin, bono}) o {} si no hay.
- `relacion_socios(id: String) -> float` — Relación media de Chile con los socios del acuerdo.
- `prob_exito(id: String, bono: float = 0.0) -> float` — Probabilidad de que la negociación resulte: sube con la relación media de los socios.
- `lista() -> Array[Dictionary]` — Catálogo con su situación: [{…ficha, esta_vigente, capitulos, negociando}].
- `verificar(accion: String, id: String, cap: String = "", sin_costo_pa: bool = false) -> Dictionary` — ¿Se puede negociar (accion «negociar») o modernizar (accion «modernizar», con capítulo) ahora? {ok, costo, costo_capital} o {ok:false, razon}.
- `negociar(id: String) -> Dictionary` — Empieza a negociar un acuerdo nuevo. {ok, fin} o {ok:false, razon} sin cambiar nada.
- `modernizar(id: String, cap: String) -> Dictionary` — Empieza a negociar un capítulo nuevo de un acuerdo vigente. {ok, fin} o {ok:false, razon} sin cambiar nada.
- `propuesta() -> Dictionary` — Propuesta de un país abierta ahora (P07-08): {inicio, id, iso, vence} o {} si no hay.
- `responder(aceptar: bool) -> Dictionary` — Acepta (empieza la negociación sin costo de movimientos y con bono de éxito) o rechaza (baja la relación) la propuesta abierta.
- `efecto_semanal() -> Dictionary` — Empuje semanal a la economía de los acuerdos nuevos y capítulos modernizados, menos los reales suspendidos: {inversion, crecimiento}, con tope.
- `amanecer() -> void` — Cierra la negociación que vence (resultado y ratificación) y aplica el empuje semanal a la economía.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo acuerdos.

## `MotorAdp` (`sim/motor_adp.gd`)

- `activa() -> bool` — true si hay datos de ADP y se está gobernando.
- `servicio(sid: String) -> Dictionary` — Ficha del servicio ({} si no existe).
- `semana_gobierno() -> int` — Semana del período presidencial (1 = primera); 0 fuera del gobierno.
- `en_plazo() -> bool` — ¿Sigue abierta la ventana de nombramiento directo (los tres meses del art. trigésimo sexto bis)?
- `cupos_restantes() -> int` — Nombramientos directos que quedan en este período (0 fuera de plazo).
- `semanas_restantes() -> int` — Semanas que le quedan a la ventana (0 si ya cerró).
- `verificar(accion: String, sid: String, perfil: String) -> Dictionary` — ¿Se puede? accion «directo» (con perfil «tecnico» o «politico»), «mantener» (perfil vacío) o «concurso». {ok, ...} o {ok:false, razon}.
- `nombrar(sid: String, perfil: String) -> Dictionary` — Nombramiento directo (sin concurso) dentro del plazo.
- `mantener(sid: String) -> Dictionary` — Ratifica a la autoridad vigente dentro del plazo: no gasta cupo de nombramiento directo.
- `concursar(sid: String) -> Dictionary` — Llama a concurso de ADP para el cargo: el jefe nuevo (perfil técnico) asume al terminar.
- `amanecer() -> void` — Cada semana de gobierno: terminan los concursos vencidos y los jefes políticos pueden caer en un escándalo (una vez cada uno).
- `panel() -> Dictionary` — Solo lectura para la interfaz: {cupos, semanas, en_plazo, filas: [{id, nombre, sigla, perfil, ratificado, escandalo, concurso_semanas, puede_directo, puede_mantener, puede_concurso}]}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «adp».

## `MotorAgenda` (`sim/motor_agenda.gd`)

- `urgencia(id: String) -> Dictionary` — Definición de una urgencia (simple, suma, inmediata); {} si no existe.
- `estado_agenda() -> Dictionary` — Salida para la UI: {en_tramite, maximo, puede_presentar, razon}.
- `prob_estimada(tipo_id: String, urg: Dictionary, desde: String = "primer_tramite", bono: Dictionary = {}, origen: String = "camara") -> float` — Probabilidad estimada de aprobación (0 a 1) desde una etapa, con el apoyo de hoy y los votos negociados (`bono`; sin usar el azar). Solo lectura.
- `abrir(carta: Dictionary, escala: float, region_id: String, urgencia_id: String, delegada: bool) -> Dictionary` — Ingresa el proyecto a la agenda (lo llama MotorCartas al ejecutar una presentación) y lo deja en su primera etapa.
- `corrector_de(carta: Dictionary, urg_id: String, motivo: String, probs: Dictionary = {}) -> Dictionary` — Nunca un «no» seco: otra urgencia, versión por tramos o esperar a tener más apoyo. `probs`: «ley|urgencia» -> prob ya calculada (agenda_catalogo).
- `agenda_catalogo(categoria: String = "") -> Array[Dictionary]` — Catálogo de proyectos que el gobierno puede presentar ahora (gabinete, ventana, etapa y quórum), aunque no estén en la mano (CatalogoAgenda.armar). Solo lectura.
- `en_tramite() -> Array[Dictionary]` — Proyectos de la agenda en trámite: {carta_id, titulo, categoria, tipo_ley, urgencia, etapa, etapa_nombre, camara, semanas_restantes, prob_aprobacion, delegada}. Solo lectura.
- `prob_hoy(p: Dictionary, agenda: bool) -> float` — Probabilidad de un proyecto en trámite con lo que de verdad pesa al votar: su urgencia, los votos negociados, el informe de la comisión y
- `presentar(carta_id: String, urgencia_id: String = "simple", ministro_id: String = "", delegar: bool = false, region_id: String = "") -> Dictionary` — Mensaje del Ejecutivo: presenta una ley del catálogo (aunque no esté en la mano) con una urgencia. Cuesta los movimientos de la carta
- `poner_en_discusion_inmediata(carta_id: String) -> Dictionary` — Sube un proyecto en trámite a discusión inmediata sin cobrar capital ni movimientos (lo cobra quien lo llama, p. ej. una bala): acorta el plazo de la etapa
- `avanzar() -> Array[Dictionary]` — Cierre de semana: resuelve las etapas cuyo plazo venció (puede ser más de una por semana con urgencia alta) y devuelve los resultados finales.
- `liberar_rechazada(carta_id: String, en_origen: bool = false) -> void` — Una ley que cayó (Congreso, Tribunal Constitucional o un DFL fallido) no queda quemada: deja de contar como ejecutada y puede volver a
- `en_espera(carta_id: String) -> bool` — true si la ley fue rechazada hace poco y todavía no puede volver a presentarse (ni por la agenda ni desde la mano).
- `anular_carta(carta_id: String) -> void` — La ley no llegó a regir: deja de contar como ejecutada y se anula la consecuencia que programó al presentarse (si se presenta de nuevo, la programa otra vez).
- `puede_reingresar(carta_id: String, urgencia_id: String = "simple") -> Dictionary` — D14 b (dueño, 9-dic-2026): tras un rechazo, la ley puede volver de inmediato como «versión reducida» (menos efecto, menos costo,
- `reingresables() -> Array[Dictionary]` — Leyes rechazadas que hoy admiten la versión reducida (urgencia simple): [{carta_id, titulo, costo, prob, escala}]. Solo lectura.
- `reingresar_reducida(carta_id: String, urgencia_id: String = "simple") -> Dictionary` — Presenta de nuevo, sin esperar, una ley recién rechazada en su versión reducida (ver puede_reingresar). Entra a la agenda como un mensaje

## `MotorAjustes` (`sim/motor_ajustes.gd`)

- `cambios_restantes() -> int` — Cambios de carta que quedan esta semana.
- `verificar_cambio(idx: int) -> Dictionary` — ¿Se puede cambiar la carta `idx` de la mano? {ok, costo} o {ok:false, razon}.
- `cambiar_carta(idx: int) -> Dictionary` — Manda la carta `idx` de la mano al descarte y roba otra. {ok, sale, entra} o {ok:false, razon} sin cambiar nada.
- `nivel_impuestos() -> int` — Nivel tributario actual: 0 = el de partida; positivo = impuestos más altos.
- `semanas_para_tributaria() -> int` — Semanas que faltan para poder mover otra vez los impuestos (0 = ya se puede).
- `verificar_impuestos(dir: int) -> Dictionary` — ¿Se pueden subir (dir = 1) o bajar (dir = -1) los impuestos ahora? {ok, costo, efectos} o {ok:false, razon}.
- `mover_impuestos(dir: int) -> Dictionary` — Sube (1) o baja (-1) los impuestos un tramo: gasta movimientos y capital y aplica los efectos del tramo. {ok, nivel, efectos} o {ok:false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo ajustes.

## `MotorBalas` (`sim/motor_balas.gd`)

- `definicion(id: String) -> Dictionary` — Definición de una bala del catálogo; {} si no existe.
- `usos_habilitados() -> int` — Balas que se pueden haber usado hasta ahora: las iniciales, y todo el cupo desde el año `anio_uso_extra`.
- `usos_restantes() -> int` — Balas que aún puedes usar ahora (habilitadas menos usadas).
- `semanas_de_espera() -> int` — Semanas que faltan para poder usar otra bala (0 si no hay enfriamiento).
- `objetivos(def: Dictionary) -> Array[Dictionary]` — Proyectos de ley en trámite sobre los que la bala puede actuar ({idx, carta_id, titulo, tipo_ley, dias, fuente}); vacío si la bala no necesita objetivo.
- `riesgo_estimado(def: Dictionary) -> float` — Probabilidad (0 a 1) de que la bala salga mal ahora: base + peso x (centro - indicador), acotada.
- `baul() -> Dictionary` — Solo lectura para la interfaz: reserva, usos, enfriamiento y, por bala, costo, riesgo, condición cumplida o no y por qué.
- `usar(id: String, objetivo: int = -1, reducida: bool = false) -> Dictionary` — Usa una bala de la reserva. objetivo: índice en estado.proyectos_ley (-1 = el proyecto más lejano de votarse). reducida: acepta la versión con menos

## `MotorCampana` (`sim/motor_campana.gd`)

- `coherencia(apertura: String, mensaje: String, cierre: String) -> float` — Multiplicador del mensaje según cuántas de las tres partes comparten tono (3, 2 o ninguna). 0 si alguna parte no existe.
- `momento() -> Dictionary` — C9: qué rinde más ahora. {situacion: "detras"|"adelante", cohesion_baja: bool, mult: {tono: factor}} desde la última encuesta de
- `factor_momento(mensaje: String) -> float` — Multiplicador del momento para el tono del mensaje (1 si no aplica).
- `fase_semana() -> String` — §R11: «temprano» (primeras semanas), «final» (las últimas antes de la elección) o «medio».
- `factor_publico(apertura: String, mensaje: String, cierre: String, publico: String) -> float` — §R11: cuánto rinde el mensaje con ese público (tono del mensaje, afinidad de las piezas y semana de la campaña). 0 si el público no existe.
- `multiplicador_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> float` — Cuánto rinde el mensaje: coherencia × momento × público y semana (§R11), acotado a spot.mult_max. 0 si una parte no existe.
- `verificar_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> Dictionary` — ¿Se puede grabar este spot ahora? {ok, costo, coherencia} o {ok:false, razon}.
- `verificar_terreno(accion: String, region: String) -> Dictionary` — ¿Se puede hacer este trabajo en terreno ahora? {ok, costo} o {ok:false, razon}.
- `grabar_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> Dictionary` — Graba y emite un spot de la franja: aplica el efecto del mensaje por la coherencia de tono, el momento y (§R11) el público y la
- `estimar_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> Dictionary` — §R13: vista previa del spot antes de grabarlo (solo lectura): {votos (puntos de voto que dejaría hasta la elección si sale bien),
- `terreno(accion: String, region: String) -> Dictionary` — Trabajo en terreno (una vez por semana): gasta presupuesto y sube la aprobación de la región elegida (o la nacional si la acción no es regional).
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «camp» del guardado.
- `vista() -> Dictionary` — Para la interfaz (solo lectura): {fondo, spots_restantes, spot_esta_semana, terreno_esta_semana}.

## `MotorCanjePromesa` (`sim/motor_canje_promesa.gd`)

- `usados() -> int` — Canjes hechos en el mandato actual (el contador se reinicia con cada periodo de la carrera).
- `restantes() -> int` — Canjes que quedan en este mandato.
- `motivo_promesa(carta_id: String) -> String` — "" si la promesa de esa carta se puede empujar con un canje; si no, la razón (texto en game/componentes/razones.gd).
- `promesas() -> Array[Dictionary]` — Salida para la UI: promesas pendientes (sin repetir carta) con {carta_id, titulo, motivo}; motivo "" = se puede canjear.
- `verificar(idx: int, carta_id: String, pago: String) -> Dictionary` — ¿Se puede canjear la carta `idx` de la mano por la de la promesa `carta_id`, pagando con `pago` ("capital" o id de un aliado)?
- `canjear(idx: int, carta_id: String, pago: String) -> Dictionary` — Saca la carta `idx` de la mano (al descarte) y pone en su lugar la carta de la promesa. {ok, sale, entra} o {ok:false, razon} sin cambios.

## `MotorCartas` (`sim/motor_cartas.gd`)

- `costo_carta(carta: Dictionary, ministro_id: String = "") -> int` — Costo en movimientos de una carta, con el descuento del ministro y los bonos del gabinete y los asesores.
- `descartar_mano() -> void` — Cierre de turno: las cartas más antiguas sin jugar van al descarte (MotorMazo.descartar_fin_semana, que las anota para #154).
- `es_real(carta: Dictionary) -> bool` — true si la carta es de un proyecto real (usa el índice; cae a su tipo si no está en el catálogo).
- `no_reales() -> Array[Dictionary]` — Cartas diseñadas (no basadas en un proyecto real), del índice compartido.
- `reales_para_mazo(ya: Variant = null) -> Array[String]` — Una carta por proyecto público real: en cada mazo circula un subconjunto sorteado con la semilla (leyes.json › mano.reales_en_mazo).
- `es_unica(carta: Dictionary) -> bool` — true si la carta solo puede ejecutarse una vez en el gobierno.
- `vista_carta(idx: int, ministro_id: String = "") -> Dictionary` — Datos de una carta de la mano para la interfaz: costo, corrector de realismo y si alcanzan los movimientos.
- `jugar_carta(idx: int, ministro_id: String = "", region_id: String = "", delegada: bool = false) -> Dictionary` — `delegada`: la carta la ejecuta un ministro del gabinete por delegacion.costo_mov movimientos (menos que jugarla), pero puede salir mal (DISENO_V2 §5).
- `static costo_capital(carta: Dictionary) -> float` — Capital político que la carta resta al jugarla (suma de sus efectos inmediatos negativos de capital); 0 si no resta.
- `aprobar_propuesta(prop_id: String, variante_id: String, region_id: String = "", custom: Dictionary = {}, nombres: Dictionary = {}) -> Dictionary` — Aprueba una propuesta del Comité con una variante (A/B/C) o una personalizada y arranca su obra; registra la entrada.
- `static limpiar_nombre(texto: String, maximo: int) -> String` — Nombre elegido por el jugador: sin saltos ni caracteres de control, espacios colapsados y con largo máximo (sim/lineas_jugador.gd).
- `resolver_proyectos() -> Array[Dictionary]` — Vota los proyectos de ley cuyo plazo venció esta semana (Senado, Cámara y Tribunal Constitucional) y aplica sus efectos.

## `MotorCoalicion` (`sim/motor_coalicion.gd`)

- `cargar(lista: Array) -> void` — Carga el catálogo de los partidos de la coalición.
- `afinidad(id: String) -> float` — 1 = misma ideología que el partido del jugador; 0 = distancia >= distancia_max (ejes eco/inst).
- `adoptar_partido_propio(id: String) -> void` — PR-01: quien entra a un partido existente lo lleva como aliado permanente que pide poder (sus ministerios) y castiga si se le ignora.
- `unirse(id: String) -> Dictionary` — Invita a un partido a la coalición del gobierno; devuelve {ok, razon}.
- `salir(id: String, ruptura: bool = false) -> Dictionary` — Saca a un partido de la coalición (con ruptura si se va enojado); devuelve {ok, razon}.
- `asignar_cuota(id: String, tipo: String, valor: String, quitar: bool = false) -> Dictionary` — tipo "ministerio" (id de ministro del gabinete) o "asesor" (id de asesor contratado), entregado al partido aliado.
- `cumplimiento(id: String) -> float` — Fracción 0..1 de la petición del partido (ministerios y asesores asignados que siguen vigentes).
- `objetivo(id: String) -> float` — Satisfacción hacia la que tiende un aliado según se cumplan sus peticiones y su afinidad ideológica.
- `carta_jugada(carta: Dictionary) -> void` — Jugar cartas de las categorías que pide un aliado mejora su satisfacción.
- `mult_carta(carta: Dictionary) -> float` — Multiplicador del efecto de una carta de gobierno: un aliado satisfecho potencia las cartas de las categorías que pide;
- `amanecer() -> void` — Cada turno de gobierno: la satisfacción converge a su objetivo y se aplican cohesión, votos y movimientos internos.
- `dependencia() -> float` — §ED («3 menos dependencia»): multiplicador de lo que te cuestan los aliados enojados (1 = normal; menor si tu afiliación lo fija).
- `exige_cargos(id: String) -> bool` — Partido que pide poder y castiga (§ED, «4 si»): el marcado en data/coalicion.json y tu partido si entraste a uno existente.

## `MotorConsultas` (`sim/motor_consultas.gd`)

- `opcion(id: String) -> Dictionary` — Datos de una opción de respuesta ({} si no existe).
- `ministro_de(inicio: int) -> String` — Id del ministro que consulta en el periodo que empieza en la semana `inicio` ("" sin gabinete).
- `pendiente() -> Dictionary` — Consulta abierta ahora: {inicio, ministro, cartera, vence} o {} si no hay ninguna.
- `lealtad(cartera: String) -> float` — Puntos de lealtad que suman las respuestas a las consultas de esa cartera (acotados a ± lealtad_tope).
- `golpe_delegacion(ministro_id: String) -> void` — §R7: un encargo delegado que fracasa daña la relación con ese ministro: baja la lealtad de su cartera (leyes.json › delegacion ›
- `tope() -> float` — Cuánto puede subir o bajar la lealtad de una cartera (0 si la sección no existe).
- `nuevo_ministro(cartera: String, sale: String, entra: String) -> void` — Cambió quien ocupa esa cartera: empieza sin historia contigo (ni decisiones ni lealtad). La lealtad de quien se fue queda guardada con
- `relevo(antes: Array, ahora: Array) -> void` — Al nombrar otro gabinete: cada cartera que cambió de manos empieza de cero (o como quedó con esa persona, si ya había estado).
- `dolidos() -> int` — Ministros y exministros que terminaron mal contigo (lealtad de dolido_bajo o menos).
- `sumar_lealtad(cartera: String, delta: float) -> void` — Mueve la lealtad de una cartera, dentro de ± lealtad_tope.
- `recargo_delegacion(ministro_id: String) -> float` — §R7: probabilidad de fallo extra al delegar en un ministro resentido (lealtad negativa de su cartera × recargo_por_deslealtad).
- `responder(id: String) -> Dictionary` — Responde la consulta abierta. {ok, cartera, lealtad} o {ok:false, razon} sin cambiar nada.
- `amanecer() -> void` — Si la consulta del periodo venció sin respuesta, cuenta como posponer.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo consultas.

## `MotorDiplomacia` (`sim/motor_diplomacia.gd`)

- `estado_organismo(id: String) -> String` — Situación de Chile en el organismo en esta partida: la real del catálogo, o «miembro» si ya ganó el ingreso. "" si no existe.
- `prob_ingreso(id: String) -> float` — Probabilidad de que la gestión de ingreso resulte: depende de la relación media con los países clave. 0 si no es un candidato.
- `verificar_ingreso(id: String) -> Dictionary` — ¿Se puede abrir una gestión de ingreso a este organismo? {ok, costo_capital, semanas, prob} o {ok:false, razon}.
- `semanas_gestion() -> int` — Semanas que faltan para poder cerrar la gestión abierta (0 = lista para cerrar); -1 si no hay gestión.
- `actuar(accion: String, a: String = "") -> Dictionary` — Acción de diplomacia: «ingreso» (a = organismo), «cerrar_ingreso», «candidatura», «gestion» (a = grupo regional), «votacion» (la elección
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo de diplomacia.
- `fase_consejo() -> String` — "" (sin candidatura), «campana», «asiento» o «espera» (no se puede postular todavía). El asiento y la espera vencen solos por calendario.
- `votos_necesarios() -> int` — Dos tercios de los Estados que votan (regla real; se supone que todos están presentes y votan).
- `votos_estimados() -> int` — Votos que se esperan hoy (valor esperado, sin azar): cada país aporta su probabilidad de votar a favor; incluye el voto de Chile.
- `semanas_para_votacion() -> int` — Semanas de campaña que faltan para la votación en la Asamblea General (0 = ya se puede votar); -1 si no hay candidatura.
- `verificar_candidatura() -> Dictionary` — ¿Se puede lanzar la candidatura al Consejo de Seguridad? {ok, costo_capital} o {ok:false, razon}.
- `verificar_gestion(grupo: String) -> Dictionary` — ¿Se puede hacer una gestión de apoyo con este grupo regional esta semana? {ok, costo_capital} o {ok:false, razon}.
- `resolucion_pendiente() -> Dictionary` — La resolución que el Consejo vota ahora, si Chile tiene asiento y ya pasó el plazo desde la anterior; si no, {}.
- `vista() -> Dictionary` — Para la interfaz (solo lectura): {gestion: {id, semanas} o {}, fase, semanas_votacion, estimado, necesarios, apoyo, semanas_asiento}.

## `MotorEconomia` (`sim/motor_economia.gd`)

- `tiene(id: String) -> bool` — ¿Existe el indicador `id` en los datos? (§FB: los indicadores nuevos pueden faltar en datos viejos).
- `valor(id: String) -> float` — Valor actual de un indicador económico (ids en leyes.json › economia › indicadores).
- `valores() -> Dictionary` — Todos los valores actuales {id: x} (compartido: no modificar; para leer varios indicadores en un mismo paso).
- `media(id: String) -> float` — Media de largo plazo de un indicador económico (0 si no existe).
- `ajustar(deltas: Dictionary) -> void` — Empuje directo de una decisión de gobierno (p. ej. la Ley de Presupuestos): {id: delta}, dentro de los límites de cada indicador.
- `choque_evento(evento_id: String) -> void` — Un evento con efecto económico (leyes.json › economia › eventos) mueve los indicadores una vez, al ocurrir.
- `carta_jugada(categoria: String, escala: float = 1.0, carta: Dictionary = {}) -> void` — Una carta ejecutada empuja la economía según su categoría (leyes.json › economia › cartas), en proporción a lo que se ejecutó.
- `amanecer() -> void` — Paso semanal: vuelta a la media, ruido de la semana y enlaces entre indicadores (todo calculado sobre los valores de la semana anterior);
- `recaudacion_semanal() -> float` — §DT-5 (8-dic-2026): recaudación permanente de las leyes que subieron la caja, menor que su impulso inicial («boom») y movida
- `informe_visible() -> bool` — ¿Se publica el informe trimestral? Un escenario de época anterior a 1960 lo oculta (EscenarioEconomia: cita instituciones y series de hoy).
- `contexto() -> String` — Texto de la economía de la época que trae el escenario, con su fuente ("" sin escenario): solo presentación (Hacienda).
- `toca_informe() -> bool` — ¿Esta semana se publicó un punto nuevo de la serie (informe trimestral)?
- `proyeccion(id: String, semanas: int = 0) -> Dictionary` — Rango proyectado para un indicador a `semanas` (por defecto, un año): el valor esperado por la vuelta a la media, más y menos su banda,
- `informe(diferir: bool = false) -> Dictionary` — Informe al estilo de un banco central (solo lectura): {semana, filas: [{id, nombre, unidad, decimales, valor, anterior, cambio, meta, proy_min,
- `completar_informe(inf: Dictionary) -> void` — Arma la parte larga de un informe diferido con los valores guardados al publicarlo: queda igual que si se hubiera armado entonces.
- `descripcion_informe(inf: Dictionary) -> String` — Texto del aviso del informe (el comunicado y la advertencia de que es ilustrativo); "" si el informe está diferido.
- `evento_informe() -> Dictionary` — Si esta semana toca informe, el aviso que acompaña a los eventos de la semana (no entra al catálogo ni al reloj del director); si no, {}.
- `informe_completo() -> bool` — El informe de este trimestre abre su hoja; los otros llegan como aviso breve y se leen en Gestión (§C5: el espacio es para decidir).

## `MotorEfectos` (`sim/motor_efectos.gd`)

- `configurar(p_estado: EstadoSimulacion, p_leyes: Dictionary, p_regiones: Regiones) -> void` — Enlaza el estado, las leyes y las regiones y fija los límites y parámetros de los efectos.
- `aplicar_efecto(ef: Dictionary, escala: float, region: String) -> void` — Aplica un efecto de carta o evento ({ind, delta[, alcance]}) escalado a un indicador o a la aprobación. `alcance` (solo en aprobación): «nacional» ignora la región elegida; «regional» va a la elegida (o a la de mayor potencial); sin alcance decide la región elegida.
- `rendimiento() -> float` — Parte de una subida de aprobación que de verdad se suma hoy: mientras más alta la aprobación, menos (las bajas van enteras).
- `delta_aprobacion(delta: float, region: String, decreciente: bool = false) -> void` — Cambia la aprobación (nacional o de una región) con rendimientos decrecientes al subir cuando es alta.
- `sumar_ind(nombre: String, delta: float, causa: String = "") -> void` — Suma al indicador respetando sus mínimos y máximos; con `causa` (frase corta para el jugador) anota el cambio real en los motivos de la semana.
- `reiniciar_motivos() -> void` — Vacía los motivos de la semana (se llama al cerrar el turno; el amanecer siguiente sigue sumando).
- `anotar(nombre: String, causa: String, delta: float) -> void` — Anota en los motivos de la semana un cambio ya explicado (solo salida para la UI; no toca indicadores).
- `motivos_semana() -> Array[Dictionary]` — Hasta 3 cambios de la semana con causa conocida, de mayor a menor |delta|: {ind, delta, causa}. Solo salida: no entra al guardado ni a la huella.
- `marcar_cumplida(carta_id: String) -> void` — Marca como cumplida la primera promesa de campaña pendiente de esa carta.
- `motivos_de(nombre: String) -> Dictionary` — Panel «¿Por qué pasó esto?»: todas las causas anotadas esta semana para un indicador, de mayor a menor |delta|.

## `MotorEmpresas` (`sim/motor_empresas.gd`)

- `empresas() -> Array` — Empresas vigentes: las reales (sin las cerradas o vendidas; las vendidas en parte, con su parte) más las creadas en la partida.
- `factor(e: Dictionary) -> float` — Multiplicador del resultado por el precio ligado: 1 + elasticidad × (precio / media − 1); 1 si no está ligada a un precio del juego.
- `resultado_anual(e: Dictionary) -> float` — Resultado anual de la empresa hoy, en puntos fiscales: base × factor del precio + |base| × (multiplicador de gestión − 1 + modelo).
- `desvio_semanal() -> float` — Suma de (resultado de hoy − base) / semanas del año de las reales, más el resultado completo de las creadas, menos el flujo
- `rendimiento() -> float` — Bono sobre la parte positiva del aporte de gestión: tecnologías (bono.recurrente.rendimiento_empresas) más habilidades, con tope_rendimiento.
- `curva(x: float) -> float` — Rendimientos decrecientes sin techo (§DU), al año: lineal hasta `lineal_hasta` y luego lineal_hasta + escala × ln(1 + exceso / escala);
- `aporte_anual() -> Dictionary` — Lo que las empresas agregan a la caja al año a este ritmo: {precio (acotado), gestion_bruta, gestion (con rendimiento y curva), total}.
- `resumen() -> Dictionary` — Solo salida: {total_base, total_hoy, utilidad, deficit, n} del conjunto, en puntos fiscales al año.
- `amanecer() -> void` — En gobierno, cada `cada_semanas` semanas suma a la caja el aporte de esas semanas (precio acotado, gestión con la curva).
- `estado_de(id: String) -> Dictionary` — Estado de gestión de una empresa (copia con valores por defecto si aún no hay acciones; no crea la clave).
- `multiplicador(id: String) -> float` — 1 + capacidad ganada + efecto de la tarifa + efecto de la dotación + eficiencia del gerente (1 si no hubo acciones).
- `buscar(id: String) -> Dictionary` — Registro del catálogo con ese id ({} si no existe).
- `verificar(accion: String, id: String, b: String) -> Dictionary` — ¿Se puede hacer `accion` sobre la empresa `id` con parámetro `b`? {ok} o {ok:false, razon} (texto en razones.gd).
- `actuar(accion: String, id: String, b: String = "") -> Dictionary` — Ejecuta una acción sobre una empresa y la registra en el guardado. {ok, texto} o {ok:false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo empresas (la cola de decisiones, §FB, tiene sus propias entradas).
- `ejecutar_desde_cola(accion: String, id: String, b: String) -> String` — Ejecuta una decisión ya verificada que estaba en la cola (§FB): no es una entrada del guardado, la reproduce el amanecer.
- `capitalizar(id: String) -> void` — Una ley que crearía una empresa que ya existe la capitaliza (§FB): suma la capacidad de un aporte de capital, sin cobrar caja.
- `fijar_retiro(id: String, frac: float) -> void` — Fija el retiro de utilidades (0–1) de una empresa sin pasar por la decisión semanal (Ley de Presupuestos, directorio, creación).
- `marcar_semana(id: String) -> void` — Anota que la empresa ya tuvo su decisión de esta semana.
- `fijar_retiros_ley(anio: int, retiros: Variant) -> Dictionary` — Gancho de V3-10 para la Ley de Presupuestos: retiros {id: porcentaje} del año `anio` (ver EmpresasPropiedad.fijar_retiros_ley).
- `costo(accion: String, id: String) -> float` — Caja que cuesta la acción hoy (la expansión sube con cada expansión hecha).
- `rinde(accion: String, id: String) -> Dictionary` — Lo que esa inversión le suma a la caja al año, hoy, y en cuántos años se paga: {anual, anios} (anios INF si no suma nada). Una empresa

## `MotorEquipo` (`sim/motor_equipo.gd`)

- `cargar(lista: Array) -> void` — Carga el catálogo de asesores.
- `contratar(id: String) -> Dictionary` — Contrata un asesor (hay un máximo de asesores); devuelve {ok, razon}.
- `despedir(id: String) -> Dictionary` — Despide a un asesor; devuelve {ok, razon}.
- `afinidad(id: String) -> float` — 1 = misma ideología que el partido; 0 = distancia mayor o igual a `distancia_max` (ejes eco/inst de data/ideologia.json).
- `movimientos_extra() -> int` — Movimientos adicionales por turno que dan los asesores contratados.
- `mult_categoria(categoria: String) -> float` — Multiplicador de efecto para una categoría de cartas según los asesores (bueno o malo).
- `efectos_amanecer() -> void` — Efectos de indicador de los asesores, una vez por turno de gobierno.

## `MotorEventos` (`sim/motor_eventos.gd`)

- `invalidar_indice() -> void` — El catálogo cambió (lo cargó MotorTurno.inicializar o le sumó eventos AgendasElenco.cargar): la próxima consulta rearma el índice.
- `cargar_catalogo(eventos: Array) -> void` — Catálogo de eventos del motor (MotorTurno.inicializar): lo asigna e invalida el índice.
- `semana_abs() -> int` — Semana absoluta de la carrera (los periodos reinician el turno, no esta cuenta).
- `procesar_semana() -> Array[Dictionary]` — Paso 2 del turno: cumple lo pendiente, aplica los eventos programados de la semana y, en gobierno, reparte el ritmo de las fuentes
- `nativo() -> Object` — NucleoEventos (ruta nativa del paso de eventos, docs/NATIVO.md) o null; se decide una vez por motor.
- `relacion_actor(id: String) -> float` — Relación (0-100) con un actor político según tus decisiones anteriores (memoizada).
- `relaciones_memo() -> Array[Dictionary]` — Como relaciones_actores, memoizada y compartida (no se debe modificar).
- `reconstruir() -> void` — Reconstruye la memoria del director de eventos a partir de lo ocurrido (tras restaurar un estado).
- `aplicar_evento(evt: Dictionary) -> Dictionary` — Aplica un evento (efectos, votación y TC si los tiene), lo registra y desbloquea cartas ligadas; devuelve lo que muestra la interfaz.
- `relacion_exterior(iso: String, base: float) -> float` — Relación con un país vecino: valor base (data/vecinos.json) + efecto de los eventos «vecino» ya ocurridos en la partida (sin estado nuevo).
- `gestiones_exteriores() -> Dictionary` — PR-06: cartas de política exterior jugadas en la partida, por país: {iso: [{carta, titulo, relacion, turno}]}. Sirve para
- `decidir(evento_id: String, idx: int) -> Dictionary` — Responde a un evento con opciones (no gasta movimientos): aplica los efectos de la opción y queda registrado para el replay.
- `prob_bloqueo() -> float` — Probabilidad de que tu postura prospere en el Congreso (oposición): bancada propia y aliados del Senado más la cohesión del partido.
- `relaciones_actores() -> Array[Dictionary]` — Marco de actores (PR-24): [{id, nombre, relacion}] solo de los actores con quienes ya decidiste algo; derivado de estado.decisiones.
- `cuentas_regresivas() -> Array[Dictionary]` — Crisis con cuenta regresiva aún abiertas (PR-07): [{id, titulo, semanas}] con las semanas que faltan para que escalen.
- `mult_ventana(categoria: String) -> float` — Multiplicador de las cartas de una categoría por las ventanas de oportunidad abiertas (PR-07). Se deriva de lo ocurrido y
- `ventanas_abiertas() -> Array[Dictionary]` — Ventanas de oportunidad abiertas (PR-07): [{id, titulo, categoria, factor, semanas}] con las semanas que les quedan.

## `MotorExterior` (`sim/motor_exterior.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › exterior ({} si no existe: todo apagado).
- `activo() -> bool` — ¿Hay política exterior con los vecinos? (datos encendidos y etapa de gobierno).
- `vecinos() -> Array` — Isos de los vecinos con tensión, en el orden de los datos.
- `st() -> Dictionary` — Estado (se crea con las tensiones en su base la primera vez).
- `lider_clave(iso: String) -> String` — «actual», o «afin»/«distante» si ya votó la elección que cambia al líder (resultado ficticio de EleccionesVecinas).
- `lider(iso: String) -> Dictionary` — Líder ficticio vigente del vecino: {nombre, cargo, retrato, clave}.
- `base(iso: String) -> float` — Tensión de equilibrio con el vecino: la de los datos, corrida por el gobierno que eligió (afín baja, distante sube).
- `tension(iso: String) -> float` — Tensión actual con el vecino (0 a 100); la base si aún no hay estado.
- `nivel(iso: String) -> String` — «calma», «roce», «tension» o «crisis».
- `sumar_tension(iso: String, delta: float) -> void` — Sube o baja la tensión con un vecino (0 a 100). Ignora países sin tensión.
- `sumar_relacion(iso: String, delta: float) -> void` — Relación ganada o perdida por tratados y cumbres (se suma en MotorEventos.relacion_exterior).
- `delta_relacion(iso: String) -> float` — Lo que la política exterior suma a la relación: lo ganado en tratados y cumbres menos la tensión sobre la base. O(1).
- `amanecer() -> void` — Cada semana de gobierno: la tensión deriva hacia su base, cobra lo que cuesta una tensión alta, vencen las decisiones sin respuesta
- `semanas_para_gesto(iso: String) -> int` — Semanas que faltan para el próximo gesto con ese vecino (0 = ya).
- `verificar_gesto(iso: String, gesto: String) -> Dictionary` — ¿Se puede hacer el gesto (llamar o endurecer) con el vecino ahora? {ok} o {ok:false, razon}.
- `gesto(iso: String, id: String) -> Dictionary` — Llama al líder vecino (baja la tensión) o endurece el tono (la sube y gusta a los tuyos). {ok, tension} o {ok:false, razon}.
- `incidente(_ocurridos: Array) -> Array[Dictionary]` — Fuente «exterior» del cupo compartido (RitmoEventos): a lo más un incidente con el vecino más tenso, si toca.
- `cumbres_semana() -> Array[Dictionary]` — Cumbres que caen en la semana (eventos con fecha: no gastan fichas del cupo). Una por cumbre y año.
- `pendiente(evid: String) -> Dictionary` — Decisión pendiente de un incidente o una cumbre ({} si no).
- `decidir(evid: String, idx: int) -> Dictionary` — Tu respuesta a un incidente o una cumbre (ids «exg_», desde MotorEventos.decidir). Mismo formato que MotorEventos.decidir.
- `reaccion(evid: String, idx: int) -> Dictionary` — Lo que dice el líder vecino tras tu respuesta (formato de AgendasElenco.reaccion); {} si no es un evento suyo.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «exterior».

## `MotorGabinete` (`sim/motor_gabinete.gd`)

- `por_defecto() -> Array[String]` — Gabinete inicial determinista: el relleno automático equilibrado sobre un gabinete vacío (con tamaño 25, todos los ministerios).
- `slot_de(id: String) -> String` — Ministerio (cargo) que ocupa un candidato: cada ministerio tiene 3 candidatos con perfil propio (Fase C).
- `tiene_ministerio(slot: String) -> bool` — true si el gabinete tiene un ministro en ese cargo (ministerio).
- `de_ministerio(slot: String) -> String` — Id del ministro que ocupa un cargo ('' si está vacío): el primero del gabinete con ese cargo (mapa armado una vez por gabinete).
- `afinidad(id: String) -> float` — 1 = el ministro piensa como tu partido; 0 = distancia ideológica máxima (ejes eco/inst).
- `titular(categoria: String) -> String` — Ministro del gabinete que lleva las cartas de una categoría: el de mejor rendimiento (ahorro de costo y bono de ejecución) entre los de esa área.
- `rellenar(elegidos: Array, modo: String = "") -> Array[Dictionary]` — PR-05: completa el gabinete sin tocar lo ya escogido, un candidato por ministerio. Determinista (puntaje, desempate por id).
- `elegir(ids: Array) -> Dictionary` — Nombra el gabinete. Se puede cambiar en campaña o en la primera semana de gobierno (antes de gobernar).
- `categorias_activas() -> Dictionary` — Categorías de cartas habilitadas por el gabinete actual (con caché por firma del gabinete).
- `categoria_activa(cat: String) -> bool` — true si la categoría de cartas está habilitada por el gabinete.
- `anio_gobierno() -> int` — Año de mandato 1..N (en campaña cuenta como año 1).
- `bloqueo(carta: Dictionary) -> Dictionary` — Única regla de disponibilidad explicada: {} si la carta circula; si no, {codigo, valor} (sim/gabinete_vistas.gd).
- `abrir_contexto() -> void` — Los recorridos de ~2.000 cartas (rearmar el mazo) consultan lo mismo una y otra vez: categorías activas, año y fiscal se calculan una vez.
- `abrir_contexto_m(_m: MotorTurno) -> void` — abrir_contexto con el motor ya resuelto (lo llaman el robo y el mazo en cada carta jugada).
- `cerrar_contexto() -> void` — Libera el contexto de consulta abierto con abrir_contexto().
- `categoria_circula(cat: String) -> bool` — ¿Circulan las cartas de esta categoría (sin condiciones propias)? Igual que las primeras reglas de `bloqueo`.
- `disponible(carta: Dictionary) -> bool` — Misma regla que `bloqueo` (que además explica el motivo), sin crear diccionarios. Dentro de abrir/cerrar_contexto usa valores ya calculados.
- `amanecer() -> void` — Efectos semanales del gabinete: el estilo de cada ministro y la afinidad ideológica media con tu partido (leyes.json › gabinete.identidad).
- `pendiente_confirmar() -> bool` — Solo salida: gabinete por confirmar tras ganar la elección (sim/gabinete_vistas.gd).
- `efecto_semanal_de(ids: Array) -> Dictionary` — Solo salida: efecto semanal de ese gabinete.
- `ficha_candidato(id: String) -> Dictionary` — Solo salida: ficha de un candidato.
- `efecto_de_nombrar(id: String) -> Dictionary` — Solo salida: cambio del efecto semanal al nombrar a `id`.
- `revisar_renuncia(actor_id: String, forzar: bool = false) -> Dictionary` — Si tu relación con el ministro de ese ministerio cae bajo el umbral (o `forzar`, p. ej. un incidente de presupuesto), renuncia y asume el mejor candidato restante (la relación parte de cero).
- `validar_delegacion(ministro_id: String) -> Dictionary` — Comprueba que se puede delegar en ese ministro (en gobierno, en el gabinete y bajo el tope por turno); devuelve {ok, razon}.
- `prob_fallo(carta: Dictionary, ministro_id: String) -> float` — Probabilidad de que el ministro falle al ejecutar la carta delegada.
- `resolver_delegacion(carta: Dictionary, ministro_id: String) -> Dictionary` — Sortea con la semilla si el ministro lo hace bien. Si falla: efecto reducido y posible escándalo.

## `MotorHabilidades` (`sim/motor_habilidades.gd`)

- `comprados() -> Array` — Ids de los nodos comprados, en el orden en que se compraron.
- `puntos_legado() -> int` — Puntos que dejan los gobiernos cerrados de la carrera (tramo de legado × mult_puntos de la dificultad, hacia abajo).
- `hitos_actuales() -> int` — Hitos del gobierno en curso: umbrales de promesas de campaña cumplidas ya alcanzados (con tope por mandato).
- `puntos_semestres() -> int` — §R8: puntos por semestre de gobierno cumplido (por_semestre cada semanas_semestre semanas, con tope por mandato).
- `puntos_hitos() -> int` — Puntos por hitos de todos los gobiernos (los cerrados quedan anotados en estado.extra).
- `puntos_ganados() -> int` — Total de puntos ganados en la carrera (legado + hitos + puntos de otras fuentes, §R14).
- `puntos_externos(fuente: String = "") -> int` — §R14, gancho para el modo carrera (PR #264): puntos que otra parte del juego fijó con fijar_externos (con `fuente`, solo los suyos).
- `fijar_externos(fuente: String, n: int) -> void` — §R14: fija (no suma) los puntos que da una fuente externa al árbol, p. ej. fijar_externos("carrera", 3). Idempotente: el replay puede
- `brillo_actual() -> int` — §R14: semestres de este gobierno que cerraron con la aprobación sobre semestre_brillante.umbral_aprobacion.
- `puntos_brillo() -> int` — §R14: puntos por semestres brillantes del gobierno en curso (por_semestre cada uno, hasta tope_mandato).
- `puntos_gastados() -> int` — Suma del costo de los nodos comprados.
- `disponibles() -> int` — Puntos que puedes gastar ahora.
- `mod(clave: String) -> float` — Modificador total de una clave (p. ej. "cohesion_desgaste", "cupos_tecnologia") sumando los nodos comprados. Las claves
- `suma_mod(clave: String) -> float` — Suma sin tope de una clave de mods de los nodos comprados (§R14: tope_extra, sin_exclusion, logros_sin_tope).
- `verificar(id: String) -> Dictionary` — ¿Se puede comprar el nodo `id`? {ok} o {ok:false, razon}.
- `comprar(id: String) -> Dictionary` — Compra el nodo `id`. {ok} o {ok:false, razon} sin cambiar nada.
- `verificar_olvidar() -> Dictionary` — ¿Se puede «olvidar» (devolver todos los puntos)? Solo entre gobiernos.
- `olvidar() -> Dictionary` — Devuelve todos los puntos gastados. {ok} o {ok:false, razon}.
- `arbol() -> Array[Dictionary]` — Salida para la UI: nodos con {id, rama, nivel, nombre, texto, costo, exp_min, comprado, motivo (""= se puede comprar), oculto (sin revelar:
- `maximo() -> Dictionary` — §R14: cuánto falta para el personaje maximizado: {nodos, total, puntos_faltan} (puntos que cuestan los nodos sin comprar).
- `amanecer() -> void` — Cada semana de gobierno: anota los hitos nuevos del mandato y aplica los modificadores de los nodos sobre la dinámica semanal.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo habilidad.

## `MotorIndices` (`sim/motor_indices.gd`)

- `hay() -> bool` — ¿Trae la partida la sección de índices? (datos viejos o recortados no la tienen).
- `static anio_inicio(m: MotorTurno) -> int` — Año en que empieza el mandato con el calendario de la partida (corrido por un escenario de época).
- `epoca() -> bool` — ¿Es un gobierno de época (empieza antes de anio_base)? Entonces no hay cifras de hoy que valgan.
- `activo() -> bool` — Los índices nuevos existen en esta partida: hay datos y el gobierno no es de época.
- `valor(id: String) -> float` — Valor actual de un índice social (su inicial si la partida no los calcula).
- `ids() -> Array[String]` — Ids de los índices sociales, en el orden de los datos.
- `amanecer() -> void` — Paso semanal de gobierno: llega el impulso que vence esta semana, el impulso se desgasta y cada índice avanza hacia su meta.
- `carta_jugada(categoria: String, escala: float, es_ley: bool, area: String = "", area_peso: float = 1.0) -> void` — Una carta ejecutada en el gobierno deja su impulso por categoría (las leyes pesan factor_ley), que llega con el rezago de cada índice.
- `efectos_carta(categoria: String, es_ley: bool = false, area: String = "", area_peso: float = 1.0) -> Array` — Lo que una carta de esa categoría (y de esa área por su area_peso, si es de deporte, ciencia o cultura) deja en los índices, como efectos
- `en_camino(id: String) -> float` — Impulso que ya dejaron las cartas y los eventos y todavía no llega a ese índice (por el rezago). Solo lectura.
- `choque_evento(evt: Dictionary) -> void` — Un evento del gobierno empuja los índices por su familia (desastres naturales) o por su id (choques del empleo y la inversión).
- `foto() -> Dictionary` — Todos los indicadores del apartado ahora: {sem, sem_eco, turno, ciclo, v: {id: x}} (los cuatro de arriba, la economía y los índices).
- `al_asumir() -> void` — Empieza un gobierno: guarda la foto de partida (y cierra la del gobierno anterior) y reinicia la serie del mandato.
- `resumen_mandato(n: int = -1) -> Dictionary` — Resumen para el apartado «Indicadores» y el informe del legado (docs/INDICES_SOCIALES.md): con n = -1, el gobierno en curso (fin = hoy);

## `MotorInstituciones` (`sim/motor_instituciones.gd`)

- `institucion(id: String) -> Dictionary` — Ficha del catálogo o {} si no existe.
- `reforma(id: String) -> Dictionary` — Definición de una reforma ({id, institucion, nombre, descripcion, tipo_ley, efectos}) o {} si no existe.
- `reformas_de(institucion_id: String) -> Array[Dictionary]` — Reformas posibles de una institución, con su situación: [{…definición, vigente, prob_senado, prob_camara}].
- `vigentes() -> Array[String]` — Ids de las reformas aprobadas en esta partida, en orden alfabético.
- `modernizacion() -> Dictionary` — Avance de la modernización del Estado (P07-10): {hechas, total, siguiente} con la siguiente etapa por aprobar ("" si terminó).
- `semanas_para_reforma() -> int` — Semanas que faltan para poder proponer otra reforma institucional (0 = ya se puede).
- `verificar(id: String) -> Dictionary` — ¿Se puede proponer esta reforma ahora? {ok, costo, costo_capital, tipo_ley} o {ok:false, razon}.
- `proponer(id: String) -> Dictionary` — Propone la reforma: gasta movimientos y capital y se vota en el Senado y la Cámara con el quórum de su tipo de norma. Si se aprueba queda
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo de instituciones.

## `MotorIntermedias` (`sim/motor_intermedias.gd`)

- `turno_de(iso: String) -> int` — Semana de gobierno (1 = primera) que contiene esa fecha ISO.
- `proxima() -> Dictionary` — Para la UI (solo lectura): {fecha_iso, turno, semanas_restantes, segunda_iso, turno_segunda}; {} si ya no queda ninguna votación en este mandato.
- `resultado() -> Dictionary` — Para la UI (solo lectura): {} hasta la semana de la elección; después el resultado completo (ver docs/ELECCIONES_INTERMEDIAS.md §3).
- `avanzar() -> void` — Se llama al cerrar cada semana de gobierno: resuelve la primera vuelta o la segunda votación cuando cae en la semana que se cierra.

## `MotorLegal` (`sim/motor_legal.gd`)

- `configurar(p_leyes: Dictionary, p_rng: RandomNumberGenerator) -> void` — Enlaza las leyes y el generador de azar de la partida.
- `umbral(t: Dictionary, total: int) -> int` — Votos mínimos en una cámara de `total` miembros: base "en_ejercicio" (todos) o "presentes" (asistencia supuesta);
- `tipo(id: String) -> Dictionary` — Definición de un tipo de ley (quórum, trámite, TC); {} si no existe.
- `apoyo_base(estado: EstadoSimulacion) -> float` — Apoyo 0..1 de los parlamentarios que no son de tu bancada: base + capital + cohesión + el impulso de la luna de miel (D-BW, solo en las primeras semanas de gobierno).
- `prob_aprobacion(estado: EstadoSimulacion, tipo_id: String, recargo: float = 0.0, bono: Dictionary = _VACIO) -> Dictionary` — Probabilidad (0 a 1) de que cada cámara alcance el quórum del tipo de ley con el apoyo de hoy, sin usar el azar: {senado, camara}. Solo lectura.
- `sin_congreso() -> bool` — true en un escenario sin Congreso (EscenarioCamaras): se gobierna por decreto, sin acuerdos del Senado ni acusaciones.
- `senado_hoy(estado: EstadoSimulacion, quorum: Dictionary) -> Dictionary` — Votos que el Senado daría hoy a un nombramiento sin bono, sin azar: {votos, minimo, total, ruido} (la quina de Nombramientos).
- `prob_acuerdo_senado(estado: EstadoSimulacion, quorum: Dictionary, bono: int = 0) -> float` — Probabilidad (0 a 1) de que el Senado dé su acuerdo a un nombramiento con el quórum `quorum` ({regla, fraccion?, base_quorum}) y `bono` votos más; sin azar.
- `acuerdo_senado(estado: EstadoSimulacion, quorum: Dictionary, bono: int = 0) -> Dictionary` — Vota en el Senado el acuerdo para un nombramiento (§EF punto 4; usa el azar): {aprobada, senado, min_senado, total_senado}.
- `votar(estado: EstadoSimulacion, tipo_id: String, votos_firmes_senado: int = -1, recargo: float = 0.0, bono: Dictionary = _VACIO) -> Dictionary` — Simula la votación de un tipo de ley en el Senado y la Cámara; devuelve votos, quórums y si fue aprobada (usa el azar).
- `acusacion(estado: EstadoSimulacion, quorum_camara: Dictionary, quorum_senado: Dictionary, recargo: float = 0.0) -> Dictionary` — §FB #110: acusación constitucional contra un ministro (Art. 52 n.º 2 letra b y Art. 53 n.º 1 CPR; usa el azar como votar()). Acusan
- `composicion(estado: EstadoSimulacion, camara: bool) -> Dictionary` — Bloques esperados de una cámara: bancada propia, aliados que suelen apoyar y oposición.
- `oficialismo(estado: EstadoSimulacion) -> Dictionary` — §FB #65: asientos que se cuentan con el gobierno en cada cámara (bancada propia + aliados que suelen apoyar): {camara, senado}. Solo lectura.
- `resolver_tc(tipo_id: String, prob_exito_override: float = -1.0) -> Dictionary` — recurso: la oposición acude al TC. cae: el TC declara inconstitucional (el gobierno pierde).
- `static fmt_cifra(n: float, unidad: String) -> String` — Formatea una cifra para los mensajes del corrector («12 mil km»).
- `corregir(carta: Dictionary, estado: EstadoSimulacion) -> Dictionary` — Nunca responde con un "no" seco: ofrece una versión viable o por tramos.
- `mayoria(estado: EstadoSimulacion) -> bool` — §FB: ¿la bancada propia más los aliados que suelen apoyar superan la mitad en ambas cámaras?
- `static costo_fiscal(efectos: Array) -> float` — Puntos de fiscal que consume un conjunto de efectos (la suma de sus deltas negativos de `fiscal`, sin escalar).
- `costo_fiscal_carta(carta: Dictionary) -> float` — costo_fiscal(carta["efectos"]) con caché por carta (se consulta al robar y al jugar cada carta; los efectos del catálogo no cambian).
- `presupuesto(efectos: Array, estado: EstadoSimulacion) -> Dictionary` — Paso Presupuesto (tras Legal): si la caja fiscal no cubre lo que pide la acción, se rechaza con el Corrector
- `presupuesto_carta(carta: Dictionary, estado: EstadoSimulacion) -> Dictionary` — presupuesto(carta["efectos"], estado) con el costo fiscal de la carta en caché.
- `sin_version(r: Dictionary) -> Dictionary` — El rechazo de presupuesto sin la propuesta de versión viable, para leyes, obras y propuestas, que no se juegan a escala (revisión 22-dic, F8).

## `MotorLeyPresupuestos` (`sim/motor_ley_presupuestos.gd`)

- `ventana() -> Dictionary` — Plazo de la ley en la semana actual (solo lectura): {abierta, anio, primera_semana, semanas_restantes, presentada}. `anio` es el año de
- `dia_semana() -> int` — Primer día de la semana de gobierno en curso, en segundos Unix (el reloj de la cabecera).
- `semanas_hasta_vigencia(anio: int) -> int` — Semanas desde la semana en curso hasta el 1 de enero en que empieza a regir la ley ingresada en `anio` (0 si ya rige).
- `pendiente() -> bool` — true si el plazo está abierto y la ley de este año aún no se presenta.
- `registro(anio: int) -> Dictionary` — Ley presentada ese año ({orientacion, aprobada, semana, meta, evaluada}) o {} si no hubo.
- `opciones() -> Array[Dictionary]` — Las orientaciones en su orden, con sus efectos y la probabilidad de aprobación en cada cámara (para la interfaz).
- `verificar(orientacion: String, retiros: Variant = {}, ajustes: Variant = {}) -> Dictionary` — ¿Se puede presentar ahora? {ok} o {ok:false, razon}. Retiros {id: porcentaje} de empresas (V3-10) se validan con EmpresasPropiedad; ajustes (subsidios) aún deben ir vacíos.
- `presentar(orientacion: String, retiros: Variant = {}, ajustes: Variant = {}) -> Dictionary` — Presenta la ley con esa orientación: aplica sus efectos, la vota el Congreso y, si la rechaza, rige igual con costo de capital. Se registra
- `aplicar(anio: int, orientacion: String, apoyo: float = 0.0, retiros: Dictionary = {}) -> Dictionary` — Aplica la ley de ese año sin registrar entrada ni verificar el plazo (lo usan presentar() y el cierre del debate, sim/debate_presupuestos.gd):
- `amanecer() -> void` — Paso semanal (gobierno): al abrirse el plazo del año siguiente se revisa la meta de balance de cada ley aún no evaluada.
- `evento() -> Dictionary` — Aviso de la semana de ingreso (una vez por año, si aún no se presenta), con el formato de los avisos sin decisión; si no toca, {}.

## `MotorLogros` (`sim/motor_logros.gd`)

- `desbloqueados() -> Dictionary` — {id: semana absoluta en que se desbloqueó}.
- `catalogo() -> Array` — Lista de logros con su estado: [{id, nombre, texto, logrado, semana}].
- `unico() -> bool` — R1-equilibrio (22-dic-2026): con modo «unico» cada logro suma su bono una sola vez, al desbloquearse, en vez de cada semana.
- `bono_de(id: String) -> float` — Bono de aprobación de un logro: el de las promesas o el común.
- `bono_semanal() -> float` — Aprobación que suman los logros cada semana (0 en una partida con trucos y en modo «unico», donde suman una sola vez).
- `sin_tope() -> bool` — §R14: la habilidad oculta «Leyenda viva» (mods.logros_sin_tope) quita el tope de los logros: cada uno vuelve a rendir completo.
- `revisar() -> Array[String]` — Desbloquea los logros cuyas condiciones se cumplen ahora. Devuelve los ids nuevos.
- `amanecer() -> void` — Paso 1 (gobierno): revisa logros y aplica el bono semanal, después del piso y de la luna de miel.

## `MotorMandato` (`sim/motor_mandato.gd`)

- `evaluar_legado() -> void` — En los turnos de evaluación del legado, cobra capital y aprobación por cada promesa pendiente. §R7: con legado › gradual, el cobro
- `turnos_legado() -> Array` — Turnos de evaluación del legado de este mandato (la partida corta lo mide en su última semana).
- `es_corta() -> bool` — true si la partida es corta (partido.duracion = «corta»; data/leyes.json › partida_corta).
- `turnos_mandato() -> int` — Semanas de gobierno del mandato: las de la partida corta o duracion_mandato_dias / dias_por_turno.
- `evaluar_crisis() -> void` — Cuenta las semanas con aprobación bajo el umbral y termina el gobierno por crisis al completar la racha.
- `calcular_puntaje() -> int` — Puntaje del mandato: aprobación, legado, obras, fiscal y capital con los pesos de leyes.json.
- `obras_periodo() -> int` — Obras terminadas en el periodo actual (sin las de gobiernos anteriores de la carrera).
- `fraccion_legado() -> float` — Proporción de promesas cumplidas (0 a 1). Sin promesas, legado reducido: legado.fraccion_sin_promesas (§ED, «1 reducido»).
- `finalizar(motivo: String) -> void` — Cierra el periodo con un motivo (fin de mandato o crisis), fija el resultado y el puntaje.
- `hitos(maximo: int = 8) -> Array[Dictionary]` — Resumen de sesión: hitos del registro de acciones (solo lectura): [{turno, texto, nota}] en orden cronológico, los más recientes si hay muchos.
- `sucesion() -> String` — Texto de la sucesión presidencial (solo mandato completo): depende de la aprobación final; umbrales en data/leyes.json «sucesion».
- `epilogo() -> Dictionary` — Final variado (solo texto, no toca el estado): con leyes.json › desenlaces, el de Desenlaces (varios ejes del periodo, relato y destinos,
- `continuar_carrera(con_fecha: bool = true, con_previa: bool = true) -> Dictionary` — Tras un fin de periodo (mandato completo, caída del gobierno o derrota electoral) la carrera sigue: oposición, o campaña de reelección
- `puede_segundo_mandato() -> bool` — §EF punto 1: ¿se ofrece seguir gobernando? Mandato completo, reforma de reelección aprobada, aprobación final alta y sin pasar el tope de mandatos seguidos.
- `continuar_segundo_mandato() -> Dictionary` — Segundo mandato en la misma partida (§EF punto 1): 208 semanas más de gobierno, sin campaña, con el mismo gabinete, partido e
- `amanecer_oposicion() -> void` — Cada semana de oposición: el gobierno rival se mueve (camino aleatorio hacia su media) y tu aprobación converge a un ancla que sube si el rival lo hace mal.
- `cerrar_oposicion() -> void` — Terminadas las semanas de oposición empieza la campaña siguiente (cierre automático dentro de cerrar_turno). §R13: antes, tu partido
- `e_dias_oposicion() -> int` — Días jugados en el periodo actual (turnos jugados por días por turno).
- `caducar_tramites() -> void` — El trámite legislativo muere con el periodo: los proyectos sin votar dejan de contar como ejecutados (una reforma en trámite no es una
- `nivel() -> Dictionary` — Preset de dificultad de la partida (PR-01): fácil, normal o difícil, según estado.partido["dificultad"]; sin dato usa el defecto.
- `mult_gobierno(clave: String) -> float` — §DT-4: multiplicador de la dificultad en la etapa de gobierno (regen_capital, regen_fiscal, desgaste_cohesion); 1 si el preset no lo trae.
- `resolver_eleccion(fijar: String = "") -> Dictionary` — Vota (1ª vuelta: gana quien supera el umbral; si no, 2ª vuelta tras semanas_balotaje); `fijar` (§R9b, ver EleccionFijada) conserva el de un guardado migrado.
- `efecto_rival_voto() -> float` — Votos que te da (o quita) el gobierno rival en las campañas posteriores a la primera: peso_rival_voto · (rival_neutro − su aprobación),
- `elegir_congreso(filas: Array) -> Dictionary` — Elección parlamentaria conjunta de la 1ª vuelta (#190; etapa 6, por distrito): con leyes.json › congreso_electo activo, el Congreso sale del
- `asumir_gobierno() -> void` — Transición al gobierno tras ganar la elección: etapa «gobierno», semana 1 y día 1 (después del primer ciclo, las semanas de campaña ya

## `MotorMazo` (`sim/motor_mazo.gd`)

- `robar(n: int) -> void` — Roba cartas disponibles hasta completar la mano, rearmando el mazo desde el descarte si hace falta.
- `descartar_fin_semana() -> void` — Cierre de turno: las cartas más antiguas sin jugar van al descarte (leyes.json › mano.descartes_por_turno) para que la mano no se atasque;
- `reponer() -> bool` — Devuelve al mazo las cartas del descarte que vuelven a estar disponibles; true si pudo reponer.
- `refiltrar_mano() -> void` — Tras cambiar el gabinete, el año, un evento o el fiscal: las cartas que dejaron de estar disponibles vuelven al descarte y entran otras.
- `incorporar(ids: Array) -> Array[String]` — Desbloqueo (meta, evento o ventana): las cartas disponibles pasan al tope del mazo para robarse pronto.
- `nativo_listo(_m: MotorTurno) -> bool` — ¿Va el mazo de este motor por la ruta nativa? (con las secciones de leyes al día)
- `por_hecho(evt: Dictionary) -> String` — §FB: un hecho del gobierno trae su respuesta: la primera carta disponible del mazo con una categoría ligada al hecho sube al tope
- `ids_con_disponibilidad(clave: String, valor: Variant, solo_no_reales: bool = false) -> Array[String]` — Cartas ligadas a una condición (evento, año...): índice precalculado con los datos (antes recorría las ~2.000 cartas por cada evento).
- `reposicion() -> Array[String]` — DISENO_V2 §12: si la mano quedó vacía y quedan movimientos, entran más cartas disponibles (MazoAuxiliar.reposicion).

## `MotorMovimientos` (`sim/motor_movimientos.gd`)

- `cargar(lista: Array) -> void` — Carga el catálogo de metas y movimientos internos.
- `amanecer() -> void` — Paso 1 del turno: renueva delegaciones y movimientos internos, y abre las cartas cuya ventana de año comienza.
- `bono_aprobacion() -> int` — DISENO_V2 §11: movimientos extra por cada umbral de aprobación superado (tramos en leyes.json › bono_movimientos).
- `fijar_movimientos() -> void` — Fin del amanecer: movimientos del turno = ahorro anterior + (base + bono por aprobación (solo gobierno) + asesores), con tope mano.tope_ahorro; y efectos de asesores.
- `ahorro_movimientos() -> Dictionary` — Salida para la UI (solo lectura): {disponibles, ingreso, tope, tope_efectivo, se_guardan, se_pierden}. `ingreso` = base + bono + asesores de esta semana;
- `costo_capital_meta() -> float` — §R12: capital político que cuesta cumplir una meta interna (sistemas_r8 › metas › costo_capital; 0 si no está).
- `costo_capital() -> float` — Capital político que cuesta cada movimiento interno (leyes.json › movimientos_internos.costo_capital; R1-equilibrio, 22-dic-2026).
- `metas_disponibles() -> Array[Dictionary]` — Metas que el jugador puede intentar ahora (sector con ministro, requisito previo cumplido, sin cumplir).
- `tope_anual() -> int` — §R8: metas internas que se pueden cumplir en un año de gobierno.
- `metas_este_anio() -> int` — §R8: metas cumplidas en el año de gobierno en curso (las cumplidas guardan la semana de gobierno).
- `rival_de(meta_id: String) -> Dictionary` — §R8: {meta: id de la rival, texto} si la meta compite con otra, o {}.
- `excluida_por(meta_id: String) -> String` — §R8: id de la meta rival ya cumplida que cierra esta ("" si ninguna).
- `buscar_meta(meta_id: String) -> Dictionary` — Movimiento interno: cumple una meta (aplica sus efectos y desbloquea cartas); devuelve {ok, razon}.
- `cartas_de_meta(meta_id: String) -> Array[String]` — Read-only: the cards that fulfilling this goal really opens, taken from the same two sources `buscar_meta` grants from (the
- `cartas_de_meta_ya(meta_id: String) -> Array[String]` — Read-only: of `cartas_de_meta`, the ones that would enter the deck right now if the goal were fulfilled today (the same
- `ajustar_sector(sector: String, direccion: int) -> Dictionary` — Movimiento interno: sube o baja el énfasis de un sector (dirección ±1); devuelve {ok, razon}.
- `reducir_errores() -> Dictionary` — Movimiento interno: baja el riesgo de ejecución; devuelve {ok, razon}.
- `acelerar_proyecto(idx: int) -> Dictionary` — Movimiento interno: adelanta la obra en curso indicada; devuelve {ok, razon}.

## `MotorMundo` (`sim/motor_mundo.gd`)

- `pais(iso: String) -> Dictionary` — Ficha del catálogo ({iso, nombre, nombre_oficial, continente, subregion, grupo_onu}) o {} si no existe.
- `relacion(iso: String, extra: float = 0.0) -> float` — Relación de Chile con el país (0 a 100, ilustrativa): la inicial, más los eventos con vecinos ya ocurridos, más lo ganado o perdido en visitas. `extra`: cuánto quedaría si se moviera esos puntos.
- `relacion_base(iso: String) -> float` — La relación de siempre con el país, sin lo que pasó en la partida (0 si el país no está, como relacion).
- `tramo(valor: float) -> String` — Texto del tramo de relación («Aliado cercano», «Relación fría»…).
- `paises(continente: String = "") -> Array[Dictionary]` — Todos los países menos Chile (o los de un continente), con su relación: [{iso, nombre, continente, subregion, grupo_onu, relacion}].
- `prob_exito(iso: String, objetivo: String) -> float` — Probabilidad de que la visita cumpla su objetivo: sube con la relación. 0 si el país o el objetivo no existen.
- `semanas_para_visita() -> int` — Semanas que faltan para poder hacer otra visita de Estado (0 = ya se puede).
- `verificar_visita(iso: String, objetivo: String) -> Dictionary` — ¿Se puede hacer esta visita ahora? {ok, costo, costo_capital, prob} o {ok:false, razon}.
- `visitar(iso: String, objetivo: String) -> Dictionary` — Visita de Estado: gasta movimientos y capital; según la relación cumple o no su objetivo, aplica sus efectos y mueve la relación.
- `sumar_relacion(iso: String, delta: float) -> void` — Mueve la relación con un país (lo usan las gestiones de diplomacia); ignora países que no existen.
- `jugar_exterior(idx: int, iso: String) -> Dictionary` — §EE (dueño, 8-dic-2026: «3 a»): carta de relaciones exteriores arrastrada sobre un país del mapa: se juega como siempre y su
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo mundo.

## `MotorObras` (`sim/motor_obras.gd`)

- `configurar(p_leyes: Dictionary, p_rng: RandomNumberGenerator, p_regiones: Regiones) -> void` — Enlaza leyes, azar y regiones para las obras.
- `static fase_de(obra: Dictionary) -> int` — Fase de la obra (1 a 5) según sus días avanzados sobre los totales.
- `iniciar(estado: EstadoSimulacion, nombre: String, dias_totales: int, region: String, carta_id: String, efectos_final: Array, extra: Dictionary = {}) -> Dictionary` — Abre una obra en curso con sus días y efectos finales; devuelve la obra creada.
- `por_tramos(estado: EstadoSimulacion) -> Array` — Las propuestas que abren un primer tramo. Las de `desde_version` no, en una partida empezada antes de esa versión (ReglasGuardado).
- `ajuste_gobernador(estado: EstadoSimulacion, region: String) -> float` — Puntos de riesgo de ejecución que el gobernador de la región suma o resta a las obras de esa región tras las elecciones de mitad de mandato del periodo en curso (V3).
- `prob_retraso(estado: EstadoSimulacion, region: String) -> float` — Probabilidad de que una obra de esa región se retrase esta semana: riesgo nacional más el ajuste de su gobernador.
- `avanzar(estado: EstadoSimulacion, dias: int, aplicar_efecto: Callable, marcar_cumplida: Callable) -> Array[Dictionary]` — Avanza todas las obras los días dados; devuelve las terminadas y aplica sus efectos.

## `MotorOposicion` (`sim/motor_oposicion.gd`)

- `estado_periodo() -> Dictionary` — Estado del periodo de oposición en curso, solo para leer (el de otro periodo vuelve vacío). Lo usa la interfaz (§R11).
- `semanas() -> int` — Cuántas semanas dura este periodo de oposición (la duración elegida, o la corta por defecto).
- `multiplicador(carta: Dictionary, ef: Dictionary) -> float` — Cuánto rinde un efecto de una carta de oposición según tu postura (1 si no elegiste, no es carta de oposición o no estás en oposición).
- `prob_negociar() -> float` — Probabilidad de éxito al negociar una comisión o una mesa con el gobierno: sale de tu peso en el Congreso (bancada, aliados y cohesión).
- `bono_bloqueo() -> float` — Lo que suman tus comisiones a la probabilidad de que tu postura prospere en las votaciones del gobierno.
- `verificar(accion: String, id: String) -> Dictionary` — ¿Se puede hacer ahora? {ok[, costo]} o {ok:false, razon}. Acciones: postura, duracion, comision, mesa, criticar, bancada y, desde
- `actuar(accion: String, id: String) -> Dictionary` — Ejecuta una acción de oposición y la registra en el guardado. {ok, exito, efectos, texto} o {ok:false, razon} sin cambiar nada.
- `amanecer() -> void` — Cada semana de oposición: el beneficio de las comisiones que presides.
- `vista() -> Dictionary` — Para la interfaz (solo lectura): {postura, semanas, semanas_restantes, comisiones, mesas_restantes, prob_negociar, usada: {negociar, criticar, bancada}}.

## `MotorPersonaje` (`sim/motor_personaje.gd`)

- `static habilidad_propuesta(etapas: Dictionary, cfg: Dictionary, cfg_hab: Dictionary) -> String` — Habilidad que propone la trayectoria: la que más puntos suman las 3 etapas (empate: el orden de leyes.json › habilidades).
- `static trayectoria_de(habilidad: String, cfg: Dictionary) -> Dictionary` — Etapas por defecto de una habilidad (migración de guardados viejos y «personaje rápido»).
- `static validar(pj: Dictionary, cfg: Dictionary) -> Dictionary` — ¿Es válido el personaje? {ok} o {ok:false, razon}: etapas conocidas, 2 a 3 rasgos distintos y conocidos, estilo conocido.
- `static crear(partido: Dictionary, pj: Dictionary, leyes: Dictionary) -> Dictionary` — Fija partido.personaje (nombre acortado, etapas, rasgos, estilo) si es válido; la habilidad queda la del partido. {ok} o {ok:false, razon}.
- `static cambiar_habilidad(partido: Dictionary, nueva: String, cfg_hab: Dictionary) -> void` — Cambia la habilidad del partido quitando el bono de la anterior antes de sumar el de la nueva (nunca se apilan).
- `static mods(pj: Dictionary, cfg: Dictionary, factor_contra: float = 1.0) -> Dictionary` — Suma de mods de etapas y rasgos (pro y contra × factor_contra: rasgos maduros, V3-23) por indicador, acotada a ±tope_mod_indicador.
- `personaje() -> Dictionary` — Personaje de la partida; sin uno guardado, el derivado de la habilidad (solo lectura, sin efectos).
- `activo() -> bool` — ¿La partida tiene personaje propio (con efectos)?
- `fijar_estilo(nuevo: String) -> void` — Fija el estilo vigente sin costo (lo usa EvolucionPersonaje entre gobiernos, que cobra experiencia).
- `estilo() -> String` — Estilo de liderazgo vigente (el elegido o el último cambio).
- `amanecer() -> void` — Gobierno: al empezar cada gobierno aplica los mods de biografía y rasgos; cada semana, los del estilo.
- `verificar_cambio(nuevo: String) -> Dictionary` — ¿Se puede cambiar al estilo `nuevo`? Una vez por gobierno, con capital suficiente.
- `cambiar_estilo(nuevo: String) -> Dictionary` — Cambia el estilo de liderazgo pagando capital; se registra como entrada «ext». {ok} o {ok:false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de un cambio de estilo o de un gesto con una figura.
- `reaccion(clave: String) -> float` — Reacción de los actores a tu estilo (ministros_lealtad, congreso, oposicion_mesa); 0 sin personaje propio. No crea estado.
- `static apoyo_congreso(estado: EstadoSimulacion, leyes: Dictionary) -> float` — Apoyo extra (o menos) del Congreso por tu estilo de liderazgo, gobernando con personaje propio; 0 en otro caso.
- `eventos_semana() -> Array[Dictionary]` — Eventos de la semana del personaje (esqueletos, relaciones, prensa) para la lista de MotorEventos; los entrega una vez.
- `pasado() -> Array` — Esqueletos en el clóset: los de partido.personaje.pasado o, si no se eligieron, los sorteados con la semilla (0 a max_esqueletos).
- `revelados() -> Array` — Esqueletos que ya salieron a la luz.
- `reputacion() -> float` — Reputación 0 (quemado) a 100 (limpio): parte de reputacion_ini, baja por cada esqueleto y más por cada uno revelado.
- `esqueleto(id: String) -> Dictionary` — Ficha de un esqueleto: la de leyes.json o, si llegó desde el modo carrera (§R15c), la escrita en partido.personaje.pasado_def.
- `figura(id: String) -> Dictionary` — Ficha de una figura del entorno; si llegó desde el modo carrera (§R15c) lleva el nombre y el papel de tu contacto o tu rival.
- `figuras() -> Array` — Las figuras ficticias de tu personaje (ids): las de partido.personaje.relaciones o las sorteadas con la semilla.
- `relacion(id: String) -> float` — Vínculo con una figura (−100..100): valor inicial más lo que movieron el estilo, los gestos y el pasado.
- `verificar_gesto(id: String, tipo: String) -> Dictionary` — ¿Se puede hacer un gesto («acercar» cuesta capital, «enfrentar» da cohesión) con esa figura? Uno por semana, gobernando.
- `gesto(id: String, tipo: String) -> Dictionary` — Gesto con una figura (entrada «ext», accion «relacion»): mueve el vínculo y puede gatillar su evento. {ok} o {ok:false, razon}.

## `MotorPrensa` (`sim/motor_prensa.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › prensa ({} si no existe: la prensa queda apagada).
- `activa() -> bool` — ¿Hay prensa? (sección encendida en leyes.json y etapa de gobierno).
- `ediciones() -> Array` — Ediciones publicadas, de la más antigua a la más reciente (solo lectura): [{semana, turno, ciclo, hechos, posturas, columna, efecto}].
- `ultima() -> Dictionary` — Edición más reciente ({} si aún no hay).
- `medio(id: String) -> Dictionary` — Ficha numérica de un medio (leyes.json › prensa › medios); {} si no existe.
- `relacion(personaje: String) -> float` — Relación del periodista con el jugador (0 a 100); la neutra si no hay profundidad de personajes o el medio no tiene periodista.
- `postura(md: Dictionary) -> float` — Postura del medio hacia el gobierno (negativa = hostil): sesgo + afinidad ideológica con tu partido + relación con su periodista.
- `tono(md: Dictionary, h: Dictionary, p: float) -> String` — Encuadre de un hecho en un medio: «favorable», «neutral» u «hostil» (valencia del hecho + postura + simpatía por su categoría).
- `amanecer() -> void` — Edición de la semana, influencia de la prensa hostil y encuestas. Una sola vez por semana de gobierno.
- `eleccion(md: Dictionary, hechos: Array) -> int` — Índice del hecho que el medio pone en su titular: el de más peso × interés del medio por el tipo y por la categoría.
- `titulares(ed: Dictionary) -> Array` — Titulares de una edición, uno por medio en el orden de leyes.json: [{medio, hecho, tipo, ref, cat, cifra, tono, postura, h}].

## `MotorPresupuesto` (`sim/motor_presupuesto.gd`)

- `gastado_anio() -> float` — Fiscal ya comprometido en extras este año de gobierno (se compara con el tope anual de la regla fiscal).
- `semanas_libre(slot: String) -> int` — Semanas que faltan para poder volver a asignar extra a ese ministerio (0 si puede).
- `fraccion_alineada(slot: String) -> float` — Fracción esperada del extra que el ministro dedica a TUS prioridades: lealtad, afinidad ideológica y competencia, acotada.
- `niveles_posibles(slot: String) -> Array[String]` — Niveles de extra que se podrían asignar hoy a ese ministerio (de menor a mayor costo en fiscal); vacío si ninguno.
- `panel() -> Dictionary` — Solo lectura para la pestaña Gabinete: topes globales y, por ministerio con ministro, extra asignado, fracción alineada esperada, riesgo y efecto semanal.
- `asignar(slot: String, nivel: String, prioridades: Array = []) -> Dictionary` — Asigna presupuesto extra a un ministerio por una temporada. prioridades: ids de cartas (obras, leyes o promesas de su sector; vacío = automático).
- `fijar_prioridades(slot: String, prioridades: Array) -> Dictionary` — Cambia las prioridades de un ministerio con extra en curso (mismo máximo).
- `amanecer() -> void` — Cada semana de gobierno: cada ministerio con extra acelera obras y leyes de su sector (más las prioritarias, menos su agenda propia) y baja el riesgo de ejecución;
- `dias_investigacion(tec: String) -> float` — Días por semana que hoy le suma el presupuesto extra a una investigación en curso, antes del tope (0 si Ciencia no tiene extra).
- `dias_investigacion_nivel(slot: String, nivel: String) -> float` — Días por semana que un refuerzo de ese nivel le sumaría hoy a una investigación priorizada, ya con su tope (para elegir antes de pagar).

## `MotorRecompensa` (`sim/motor_recompensa.gd`)

- `activa() -> bool` — ¿Está encendida la recompensa en los datos? Con `activo` en false la interfaz no la ofrece y `cobrar` la rechaza.
- `activa_en(plataforma: String) -> bool` — ¿Se ofrece en esta plataforma? Encendida en los datos y la plataforma no está en `sin_plataformas` (Windows no tiene anuncios).
- `historico() -> int` — Videos vistos en toda la carrera (no se reinicia por periodo).
- `cosmeticos() -> Array[Dictionary]` — Cosméticos de la recompensa con su estado: [{id, nombre, videos, desbloqueado}]. Solo apariencia: la simulación no los lee.
- `usadas_periodo() -> int` — Recompensas cobradas en el periodo actual (campaña o gobierno de este ciclo).
- `usadas_semana() -> int` — Recompensas cobradas en la semana en curso.
- `tope_periodo() -> int` — Tope de recompensas del periodo actual (0 si la etapa no las admite).
- `estado() -> Dictionary` — Para la interfaz (solo lectura): {activa, delta, restantes_semana, restantes_periodo, ok, razon}; `ok` dice si hoy se puede cobrar una.
- `verificar() -> Dictionary` — Comprueba sin cambiar nada si se puede cobrar una recompensa ahora; {ok} o {ok:false, razon}.
- `cobrar() -> Dictionary` — Aplica la recompensa (aprobación nacional) y la registra en el guardado; {ok, delta} o {ok:false, razon} sin cambiar nada.

## `MotorRedes` (`sim/motor_redes.gd`)

- `activa() -> bool` — ¿Hay redes en esta etapa? (campaña, gobierno y oposición, si los datos las tienen encendidas).
- `foto(eventos: Array) -> void` — Al empezar la semana (ya con sus eventos): guarda la situación que verán las publicaciones y reinicia las interacciones de la semana.
- `muro() -> Array[Dictionary]` — Publicaciones de la semana (solo lectura): [{idx, autor, usuario, tipo, tono, texto, respondida, pid}]. Las mismas para la misma semilla,
- `usadas_semana() -> int` — Interacciones hechas en la semana en curso.
- `restantes() -> int` — Interacciones que quedan esta semana.
- `costo_mov() -> int` — Movimientos que cuesta cada interacción (leyes.json › redes.costo_mov; R1-equilibrio, 22-dic-2026: antes era gratis y siempre convenía).
- `verificar(idx: int, accion_id: String) -> Dictionary` — ¿Se puede hacer esta interacción ahora? `idx` = publicación del muro a la que respondes, o −1 para publicar algo tuyo. {ok} o {ok:false, razon}.
- `interactuar(idx: int, accion_id: String) -> Dictionary` — Responde a una publicación (idx ≥ 0) o publica algo tuyo (idx = −1). Aplica el efecto de los datos; con la probabilidad de `riesgo` sale

## `MotorRemocion` (`sim/motor_remocion.gd`)

- `cargo(cid: String) -> Dictionary` — Ficha de una autoridad autónoma ({} si no existe).
- `verificar(accion: String, a: String, b: String) -> Dictionary` — accion «ministro» (a = saliente, b = entrante), «adp» (a = servicio) o «legal» (a = cargo autónomo). {ok} o {ok:false, razon}.
- `cambiar_ministro(saliente: String, entrante: String) -> Dictionary` — Reemplaza a un ministro por otro candidato del mismo ministerio (exclusiva confianza).
- `remover_jefe(sid: String) -> Dictionary` — Pide la renuncia a un jefe de servicio ADP: cuesta capital e indemnización; el cargo va a concurso.
- `iniciar_legal(cid: String) -> Dictionary` — Inicia la vía legal contra una autoridad autónoma: se resuelve en N semanas, con resultado incierto.
- `amanecer() -> void` — Cierra los procesos legales vencidos: prosperan (vacante y gancho) o fracasan (costo extra). Azar propio sembrado.
- `panel() -> Dictionary` — Solo lectura para la interfaz: {autonomos: [{id, nombre, via, semanas_restantes, vacante, puede}], adp_jefes: [sid]}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo remocion.

## `MotorSectra` (`sim/motor_sectra.gd`)

- `static etapa_de(estado_txt: String) -> int` — Etapa del plan según el estado publicado por SECTRA. -1 = ya ejecutado o en ejecución (no se gestiona).
- `cargar(datos: Dictionary) -> void` — Carga los planes de SECTRA (proyectos de transporte) de data/.
- `existe(pid: String) -> bool` — true si el proyecto SECTRA existe.
- `proyecto(pid: String) -> Dictionary` — Datos de un proyecto SECTRA ({} si no existe).
- `estado_de(pid: String) -> Dictionary` — Lectura sin efectos: un proyecto sin trámite devuelve su etapa inicial sin tocar el estado de la partida.
- `musd(p: Dictionary) -> float` — Inversión del proyecto en millones de dólares (ilustrativo).
- `en_curso() -> int` — Cantidad de proyectos SECTRA en trámite.
- `disponible() -> bool` — ¿Ofrece el Comité la cartera de SECTRA? Es la cartera publicada en 2026 (data/sectra_planes.json): en un gobierno de época (que empieza
- `impulsar(pid: String) -> Dictionary` — Gasta movimientos para impulsar un proyecto SECTRA; devuelve {ok, razon}.
- `avanzar() -> void` — Cierre de turno: los proyectos cuyo trámite vence esta semana pasan a la etapa siguiente.

## `MotorSubsidios` (`sim/motor_subsidios.gd`)

- `subsidio(id: String) -> Dictionary` — Datos de un subsidio del catálogo ({} si no existe).
- `factor(id: String) -> float` — Multiplicador vigente del monto (1 al empezar, 0 si se derogó).
- `costo_total() -> float` — Costo semanal vigente de todo el gasto permanente, en puntos de fiscal.
- `costo_base() -> float` — Costo semanal de partida (ya incluido en el fiscal inicial), en puntos de fiscal.
- `verificar(accion: String, id: String, dir: int) -> Dictionary` — ¿Se puede ajustar (dir ±1) o derogar ese subsidio ahora? {ok} o {ok:false, razon}.
- `ajustar(id: String, dir: int) -> Dictionary` — Sube (dir 1) o baja (dir −1) el monto de un subsidio flexible. {ok, factor} o {ok:false, razon} sin cambiar nada.
- `derogar(id: String) -> Dictionary` — Deroga un subsidio flexible: deja de costar y resta su costo de retiro en aprobación. {ok} o {ok:false, razon}.
- `amanecer() -> void` — Cobra cada semana de gobierno la diferencia de gasto permanente respecto de la partida (ahorro si se recortó).
- `panel() -> Dictionary` — Lista para la interfaz: {costo_total, costo_base, filas: [{id, nombre, base_legal, flexible, factor, costo, derogado, puede_subir, puede_bajar, puede_derogar}]}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo subsidios.

## `MotorTecnologias` (`sim/motor_tecnologias.gd`)

- `definicion(id: String) -> Dictionary` — Tecnología del catálogo por id, o {} si no existe.
- `cupos() -> int` — Programas que pueden investigarse a la vez: cupos_base más los del nodo «Ciencia» del árbol de habilidades (V3-25), con tope cupos_max.
- `activos() -> Dictionary` — {id: semanas avanzadas} de los programas en curso.
- `completas() -> Array` — Ids de las tecnologías ya completadas.
- `estado_de(id: String) -> String` — «completa», «activa», «disponible» o «bloqueada» (le falta un requisito).
- `faltan(id: String) -> Array[String]` — §R14, para la interfaz: nombres de lo que falta para investigar `id` (tecnologías y nodos de habilidad).
- `abre(id: String) -> Array[String]` — §R14, para la interfaz: nombres de las tecnologías que piden `id`.
- `semanas_restantes(id: String) -> int` — Semanas que le faltan a un programa activo (o su duración total si no ha empezado).
- `verificar_inicio(id: String) -> Dictionary` — ¿Se puede iniciar este programa ahora? {ok} o {ok:false, razon}.
- `iniciar(id: String) -> Dictionary` — Inicia un programa de investigación. {ok} o {ok:false, razon} sin cambiar nada.
- `cancelar(id: String) -> Dictionary` — Cancela un programa en curso: lo gastado no se devuelve. {ok} o {ok:false, razon}.
- `recurrente(clave: String) -> float` — Suma de bono.recurrente[clave] de las tecnologías completadas (§DU: fiscal_semanal, rendimiento_empresas). Siguen en otros gobiernos.
- `amanecer() -> void` — Paso semanal en gobierno: suma el aporte recurrente a la caja, cobra el costo de cada programa, avanza (salvo retraso) y completa los que llegan a su plazo.
- `para_presupuesto() -> Dictionary` — {ministerio: [{carta_id, titulo, tipo, tec}]}: las investigaciones en curso como proyectos que el presupuesto extra puede acelerar
- `dias_impulso(id: String) -> float` — Días por semana que hoy adelanta el presupuesto extra, ya con el tope (para la interfaz).
- `tope_impulso() -> float` — Lo más que el presupuesto extra adelanta una investigación en una semana, en días.
- `dias_posibles() -> float` — Lo más que hoy podría adelantar una investigación por semana el mejor refuerzo que se le puede dar a su ministerio.
- `con_caja(id: String) -> bool` — La caja de hoy alcanza para el costo semanal del programa; si al empezar la semana no alcanza, queda en pausa (como en amanecer).
- `aviso_impulso(id: String) -> String` — Qué decir hoy de su avance con presupuesto extra: «gana» (días por semana), «sin_caja» (puede quedar en pausa), «puede» (se le puede dar extra a
- `anotar_extra(id: String, dias: float) -> void` — Anota los días que el presupuesto extra le da esta semana a un programa; se suman en amanecer, si la semana se paga.
- `impulsar(id: String, dias: float) -> void` — Suma días de avance a un programa en curso (con tope semanal); los que completan una semana la suman, y puede terminarlo.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo tec.
- `cartas_permanentes() -> Array` — Ids de las cartas permanentes (una por tecnología completada, en orden de completado).
- `recarga_restante(id: String) -> int` — Semanas que faltan para volver a jugar la carta permanente `id` (0 si está lista).
- `efectos_carta(id: String) -> Array` — Efectos de la carta permanente según la rama de la tecnología.
- `costo_carta() -> int` — Movimientos que cuesta jugar una carta permanente.
- `verificar_carta(id: String) -> Dictionary` — ¿Se puede jugar la carta permanente `id`? {ok, costo} o {ok:false, razon}.
- `jugar_carta(id: String) -> Dictionary` — Juega la carta permanente de una tecnología: cobra movimientos, aplica sus efectos y la deja en recarga.
- `titular_nueva(id: String) -> String` — Titular breve al completar una tecnología: «Nueva tecnología: …».

## `MotorTrucos` (`sim/motor_trucos.gd`)

- `con_trucos() -> bool` — ¿Se usó algún truco en esta partida? (No se puede quitar.)
- `usos() -> int` — Cuántos trucos se han aplicado en la partida.
- `paso(clave: String) -> float` — Tamaño de un toque de «+»/«−» para la estadística `clave`.
- `estadisticas() -> Array[Dictionary]` — Lista de lo que se puede tocar ahora: [{clave, nombre, valor}].
- `valido(clave: String) -> bool` — ¿Existe la estadística `clave` en esta etapa de la partida?
- `aplicar(clave: String, delta: float) -> Dictionary` — Suma `delta` a la estadística `clave`. {ok, valor} o {ok:false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo trucos.

## `MotorTurno` (`sim/motor_turno.gd`)

- `inicializar(p_estado: EstadoSimulacion, p_cartas: Array, p_eventos: Array, p_leyes: Dictionary, p_ministros: Array, p_extra: Dictionary = {}) -> void` — Conecta estado y catálogos y crea los módulos del motor.
- `turnos_mandato() -> int` — Turnos del mandato: completo (duración en días entre días por turno) o partida corta (MotorMandato.turnos_mandato).
- `aplicar_partido_inicial(datos_partido: Dictionary) -> void` — Aplica el partido elegido: indicadores, regiones y coalición propia; deja la partida en campaña.
- `iniciar_turno() -> Array[Dictionary]` — Pasos 1 y 2 del turno: amanecer y eventos; devuelve los eventos de la semana.
- `terminar_turno() -> Array[Dictionary]` — Cierra el turno y, si la partida sigue y no toca elección, inicia el siguiente.
- `ejecutar_amanecer() -> void` — Paso 1: regenera movimientos y aplica la dinámica semanal de los indicadores (ancla de aprobación, desgaste, regeneraciones).
- `cerrar_turno() -> void` — Pasos 7 y 8: votaciones, obras, crisis y avance del calendario; registra la entrada «cerrar».
- `cerrar() -> void: LiberarMotor.liberar(self)` — Libera los ciclos de referencias al terminar con la partida (después el motor ya no se usa; no cambia el estado ni el guardado).
- `motivos_semana() -> Array[Dictionary]` — Cambios de la semana con su causa (solo salida para la UI).
- `resolver_eleccion_presidencial(fijar: String = "") -> Dictionary` — Vota la elección presidencial (puede dar segunda vuelta); `fijar`, solo al migrar un guardado (§R9b).
- `continuar_carrera(con_fecha: bool = true, con_previa: bool = true) -> Dictionary` — Tras un fin de periodo abre la oposición o la campaña de reelección.
- `procesar_eventos_semana() -> Array[Dictionary]` — Atajo de MotorEventos.procesar_semana.
- `costo_carta(carta: Dictionary, ministro_id: String = "") -> int` — Atajo de MotorCartas.costo_carta.
- `es_unica(carta: Dictionary) -> bool` — Atajo de MotorCartas.es_unica.
- `vista_carta(idx: int, ministro_id: String = "") -> Dictionary` — Atajo de MotorCartas.vista_carta.
- `jugar_carta(idx: int, ministro_id: String = "", region_id: String = "") -> Dictionary` — Juega una carta de la mano (con movimientos).
- `aprobar_propuesta(prop_id: String, variante_id: String, region_id: String = "", custom: Dictionary = {}, nombres: Dictionary = {}) -> Dictionary` — Atajo de MotorCartas.aprobar_propuesta.
- `impulsar_proyecto(pid: String) -> Dictionary` — Atajo de MotorSectra.impulsar.
- `calcular_puntaje() -> int` — Atajo de MotorMandato.calcular_puntaje.
- `robar_mano(n: int = 5) -> void: mazo.robar(n)` — Atajo de MotorMazo.robar.
- `carta_disponible(carta: Dictionary) -> bool` — true si el gabinete y las condiciones permiten que la carta circule.
- `elegir_gabinete(ids: Array) -> Dictionary` — Nombra el gabinete (solo en campaña o en la primera semana de gobierno).
- `delegar_carta(idx: int, ministro_id: String, region_id: String = "") -> Dictionary` — Juega una carta delegándola en un ministro (por delegacion.costo_mov movimientos, con riesgo de fallo).
- `prob_fallo_delegacion(idx: int, ministro_id: String) -> float` — Probabilidad de fallo de delegar la carta de la mano en ese ministro.
- `buscar_meta(meta_id: String) -> Dictionary` — Atajo de MotorMovimientos.buscar_meta.
- `ajustar_sector(sector: String, direccion: int) -> Dictionary` — Atajo de MotorMovimientos.ajustar_sector.
- `reducir_errores() -> Dictionary` — Atajo de MotorMovimientos.reducir_errores.
- `acelerar_proyecto(idx: int) -> Dictionary` — Atajo de MotorMovimientos.acelerar_proyecto.
- `contratar_asesor(id: String) -> Dictionary` — Atajo de MotorEquipo.contratar.
- `despedir_asesor(id: String) -> Dictionary` — Atajo de MotorEquipo.despedir.
- `unirse_coalicion(id: String) -> Dictionary` — Atajo de MotorCoalicion.unirse.
- `salir_coalicion(id: String) -> Dictionary` — Atajo de MotorCoalicion.salir.
- `asignar_cuota(id: String, tipo: String, valor: String) -> Dictionary` — Entrega a un aliado un ministerio o asesor que pide.
- `quitar_cuota(id: String, tipo: String, valor: String) -> Dictionary` — Retira esa cuota a un aliado.

## `MotorVeto` (`sim/motor_veto.gd`)

- `mocion_de(inicio: int) -> Dictionary` — Moción que despacha el Congreso en el periodo que empieza en la semana de gobierno `inicio` (sorteo ponderado con un hash fijo).
- `pendiente() -> Dictionary` — Moción en tu escritorio: {inicio, mocion, vence, prob_insistencia} o {} si no hay.
- `prob_insistencia() -> float` — Probabilidad de que las Cámaras insistan con dos tercios: más alta cuanto más baja tu aprobación (menos con el nodo «Operador político»).
- `prob_aditivo() -> float` — Probabilidad de que las Cámaras aprueben tu observación aditiva (las dos con el quórum de una ley simple, sin azar).
- `tercio_oficialista() -> bool` — B5: ¿tu bancada más la coalición tienen al menos un tercio en las dos Cámaras? (data › veto.tercio_bloqueo.fraccion)
- `costo(accion: String, mo: Dictionary = {}) -> Dictionary` — Lo que cuesta una decisión: {capital, movimientos}. Vetar una moción de gasto no cuesta capital con el nodo «Disciplina fiscal».
- `verificar(accion: String) -> Dictionary` — ¿Se puede tomar esta decisión ahora? {ok, costo} o {ok:false, razon}.
- `verificar_veto() -> Dictionary` — ¿Se puede vetar del todo ahora? {ok} o {ok:false, razon}.
- `decidir(accion: String) -> Dictionary` — «promulgar», «vetar», «parcial» o «aditivo» la moción pendiente. {ok, resultado} o {ok:false, razon} sin cambiar nada.
- `vetar_blindado() -> String` — Bala «veto»: la moción pendiente cae sin insistencia posible y sin costo de capital (la bala ya lo cobró).
- `amanecer() -> void` — Si la moción venció sin decisión, se promulga sola (art. 75 CPR).
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo veto.
- `decidir_sin_registro(accion: String) -> void` — Aplica la decisión sin registrar la entrada (solo para el replay).

## `MotorVitrina` (`sim/motor_vitrina.gd`)

- `hay() -> bool` — ¿Trae la partida la sección? (datos viejos o recortados no la tienen).
- `cartas_cuentan() -> bool` — ¿Suben su área las cartas que no son ley? (vitrina › cartas_cuentan, entrada 4). Una partida de la versión 23 no lo trae (DatosAntes):
- `areas() -> Array[String]` — Ids de las áreas, en el orden de los datos.
- `area_def(id: String) -> Dictionary` — Datos del área ({id, nombre, ministerio, indice, logros, desfase}) o {} si no existe.
- `nivel(area: String) -> float` — Nivel del área (su inicial si la partida aún no lo mueve).
- `tramo(x: float) -> Dictionary` — Tramo del nivel ({desde, id, nombre}): el último cuyo «desde» no supera x.
- `carta_jugada(carta: Dictionary, escala: float) -> void` — Una carta del área ejecutada en el gobierno sube su nivel (por_carta × area_peso) y suma lo que costó a la caja.
- `decision(evt: Dictionary, op: Dictionary) -> void` — Respondiste un evento del área con una opción que pone plata: sube el nivel y cuenta como inversión.
- `encargo(ministerio: String, escala: float) -> void` — El ministro del área hizo su encargo propio (EncargosMinistros): sube como otras_vias › encargo cartas, por la escala con que rindió.
- `presupuesto(partidas: Dictionary, deltas: Dictionary) -> void` — Se votó la Ley de Presupuestos (EjecucionPresupuesto.aplicar_ley): cada punto sobre o bajo la base de la partida que financia al
- `paso_ruta(paso: Dictionary) -> void` — Terminó un paso de la Hoja de ruta con campo «vitrina» ({área: cartas}): cada área sube como esas cartas.
- `semana(ocurridos: Array = []) -> Array[Dictionary]` — Paso semanal de gobierno: olvido, presupuesto extra del ministerio, obras del área inauguradas y, cuando toca, la temporada de cada
- `se_nota(area: String) -> bool` — ¿El área está en el tramo «Se nota» o más? Los hechos con fecha real de la vitrina salen como pantalla con decisión solo así.
- `sin_inversion(evt: Dictionary, ocurridos: Array[Dictionary]) -> bool` — Hecho con fecha real de un área que no se nota (vitrina › sin_inversion): ocurre igual, pero llega como aviso breve sin efecto, que se
- `anotar_hito(h: Dictionary) -> void` — Agrega un hito del mandato (lo usa la sede de juegos) respetando el máximo guardado.
- `es_sede() -> bool` — ¿Está el país organizando unos juegos? (ganó la sede hace menos de localia_semanas, en este gobierno; por la cadena del ministro o
- `texto_hito(h: Dictionary) -> Dictionary` — Título y texto de un hito guardado (para la interfaz).
- `vista() -> Dictionary` — Lo invertido y lo que dejó, por área, para Gestión › «Vitrina» (no escribe en la partida). {epoca, gobierno, areas: [...]}
- `static marcar_datos(d: Dictionary, base: String) -> void` — Entrada 4: pone «area» (y en las cartas «area_peso») a las cartas y eventos de data/vitrina_areas.json que no lo traen; los eventos

## `MotorVoceria` (`sim/motor_voceria.gd`)

- `tipo(id: String) -> Dictionary` — Datos de un tipo de vocería ({} si no existe).
- `usada_esta_semana() -> bool` — Verdadero si ya se usó la vocería en la semana actual (una por semana).
- `hay_logro() -> bool` — ¿Hay algo que defender? Una promesa cumplida o una obra terminada.
- `rendimiento(id: String) -> float` — Multiplicador por repetir: 1 la primera vez, decaimiento^n si se repite n semanas seguidas.
- `riesgo(id: String) -> float` — Probabilidad de que salga mal ahora.
- `verificar(id: String) -> Dictionary` — ¿Se puede usar la vocería de tipo `id` ahora? {ok, costo, efecto, riesgo} o {ok:false, razon}.
- `usar(id: String) -> Dictionary` — Usa la vocería. {ok, salio_mal, delta} o {ok:false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo vocería.

## `Movilizaciones` (`sim/movilizaciones.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › movilizaciones ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
- `activa() -> Dictionary` — Movilización en curso: {id, g, carta, ley, fase, desde, sem_fase, pend, vence, postura, resistidas} o {}.
- `gremio(g: String) -> Dictionary` — Datos de un gremio (leyes.json › movilizaciones › gremios).
- `gremio_de(carta: String) -> String` — Gremio al que golpea una ley ("" si ninguno): el primero de la sección que la tiene en su lista.
- `relacion_lider(g: String) -> float` — Relación del dirigente del gremio contigo (relacion_neutra si el gremio no tiene dirigente en el elenco).
- `probabilidad(g: String, aprobada: bool) -> float` — Probabilidad de que el gremio se movilice por una ley (aprobada o en trámite).
- `bonos() -> int` — Bonos pagados a gremios en este gobierno (con tope): cada uno encarece el siguiente y hace más probable movilizarse.
- `azar(sem: int, sal: int) -> float` — Sorteo determinista 0..1 de la semilla, la semana y `sal` (Huella.mezcla32; sin tocar el RNG del motor).
- `amanecer() -> void` — Cada semana de gobierno: avanza la movilización en curso (ley, plazo, desgaste, escalada y costo) o, si no hay, mira las leyes de la
- `leyes_semana_pasada(_m: MotorTurno) -> Array` — [[carta, aprobada], …] de las leyes aprobadas (votación) o presentadas al Congreso (agenda) en el turno anterior de gobierno.
- `prob_desgaste(semanas_resistidas: int) -> float` — Probabilidad de que el gremio se desgaste y levante la movilización tras `semanas_resistidas` semanas en que resististe.
- `costo_semana(act: Dictionary) -> Array` — Efectos de una semana en la fase actual (por la fuerza del gremio), sin el componente regional.
- `costo_regional(act: Dictionary) -> float` — Aprobación que pierde cada región del gremio por semana en la fase actual.
- `efectos_opcion(opcion: String, act: Dictionary) -> Array` — Efectos inmediatos de una opción en la fase actual (lo que muestra la carta; el cambio de ley y la represión fallida van aparte).
- `reversion(carta: String) -> Array` — Lo que se devuelve al suavizar una ley vigente: una fracción de sus efectos con el signo contrario (sin la aprobación).
- `riesgo_opcion(opcion: String, act: Dictionary) -> Dictionary` — Lo que puede salir mal (para la carta y los bots): si resistes o reprimes y el gremio sigue, dos semanas de la fase siguiente.
- `eventos_semana() -> Array[Dictionary]` — Avisos de la semana (movilización que empieza o escala, y cómo terminó); se entregan una vez.
- `decidir(evento_id: String, idx: int) -> Dictionary` — Tu respuesta a la fase abierta (índice en OPCIONES): la aplica y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta a una movilización.
- `avisar(ev: Dictionary) -> void` — Suma un aviso a los de la semana (lo usa la mesa de negociación).

## `MovilizacionesTextos` (`sim/movilizaciones_textos.gd`)

- `static datos_gremio(g: String, es: bool = false) -> Dictionary` — Textos del gremio: {nombre, corto, fases: [3]}.
- `static nombre_gremio(g: String, es: bool = false) -> String` — Nombre del gremio para los textos («los camioneros»).
- `static fases(g: String, es: bool = false) -> Array` — Nombres de las tres fases del gremio (marcha, paro y paro nacional, o los suyos).
- `static ref_prensa(g: String, fase: int) -> String` — Titular corto para la prensa: el de la fase (0 a 2) o, con fase -1, el del acuerdo («Paro en los puertos», «Acuerdo con los portuarios»).
- `static lider(m: MotorTurno, mv: Movilizaciones, g: String, linea: String) -> Dictionary` — Quien habla por el gremio: su dirigente del elenco ampliado o, si no tiene, su vocero de data/figuras_entorno.json («gremio:<id>»).
- `static evento(m: MotorTurno, mv: Movilizaciones, act: Dictionary) -> Dictionary` — Aviso con decisión de la fase abierta de la movilización `act` (Movilizaciones.activa()).
- `static fin(m: MotorTurno, act: Dictionary, como: String) -> Dictionary` — Aviso breve sin decisión: el gremio se desgastó, el paro nacional se agotó, la ley cayó en el Congreso o la mesa terminó.

## `Nativo` (`sim/nativo.gd`)

- `static disponible(clase: String) -> bool` — ¿Hay ruta nativa para `clase` en esta plataforma y con la versión esperada? (falso con forzar_gdscript o SIM_SIN_NATIVO=1).
- `static crear(clase: String) -> Object` — Instancia de la clase nativa, o null si no hay ruta nativa (ver disponible()).

## `NocheEscenas` (`sim/noche_escenas.gd`)

- `static elegir(m: MotorTurno, n: NocheMoneda, st: Dictionary, sem: int) -> Dictionary` — La oferta de esta noche: {sem, esc, pj} o {} si ninguna escena calza.
- `static todas(c: Dictionary) -> Array` — Las escenas de leyes.json: las de toda partida y, después, las que solo piden una familia que llegó de la Carrera (NocheFamilia).
- `static compilar(c: Dictionary) -> Dictionary` — Las escenas listas para elegir: {urgentes: [...] de mayor a menor prioridad, grupos: {grupo: [...]}} (sin las que solo llegan
- `static grupo(q: String) -> String` — «familia», «asesor» o «ministro» según el protagonista de la escena.
- `static quien(m: MotorTurno, n: NocheMoneda, st: Dictionary, q: String, sem: int, ctx: Dictionary) -> String` — Protagonista de una escena: un rol de la familia, «asesor» o el id del ministro que calza con `q` ("" si nadie). Los ministros con

## `NocheFamilia` (`sim/noche_familia.gd`)

- `static de(m: MotorTurno) -> Dictionary` — La familia que llegó de la Carrera ({} si la partida no viene de una, o viene de un guardado de antes).
- `static roles(m: MotorTurno) -> Array[String]` — Los roles que existen en esta partida, en orden fijo.
- `static persona(m: MotorTurno, rol: String) -> Dictionary` — {nombre, fem[, edad]} de un rol que llegó de la Carrera ({} si no).
- `static inicial(m: MotorTurno, c: Dictionary) -> Dictionary` — Cercanía con que empieza cada rol: la de siempre, o la de la Carrera según cómo quedó tu casa y si tus padres viven contigo.
- `static edad_hijo(m: MotorTurno, sem: int, c: Dictionary) -> int` — Años de tu hija o hijo en la semana `sem` de la carrera presidencial (-1 si no hay o no se sabe).
- `static cumple(m: MotorTurno, cond: String, sem: int, c: Dictionary) -> bool` — Condiciones de familia de una escena. Sin Carrera, las que solo descartan casos de la Carrera («hijo_edad», «madre_aparte»,
- `static en_publico(m: MotorTurno, rol: String, sem: int, c: Dictionary) -> bool` — ¿Ese rol puede salir en las escenas que valen para cualquiera de la familia (la revista, la once)? Una hija o un hijo chico, no.

## `NocheMoneda` (`sim/noche_moneda.gd`)

- `cfg() -> Dictionary` — leyes.json › noche_moneda ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Hay noches en esta partida? En gobierno, con la sección encendida y fuera de las épocas históricas (sus textos son de hoy:
- `escena(id: String) -> Dictionary` — La escena `id` de leyes.json › noche_moneda › escenas o escenas_carrera ({} si no existe).
- `compiladas() -> Dictionary` — Las escenas listas para elegir (NocheEscenas.compilar), armadas una vez por motor.
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} antes de la primera noche).
- `oferta() -> Dictionary` — La escena que te espera esta noche: {sem, esc, pj} o {} si no es semana de noche, ninguna escena calza o ya respondiste. Se elige
- `respondida() -> bool` — ¿Ya respondiste la escena de esta semana?
- `cercania(rol: String) -> float` — Cercanía de un miembro de tu familia (0 a 100).
- `confianza() -> float` — Confianza de tu jefe de gabinete (0 a 100).
- `asesor_fuera() -> int` — Semanas que faltan para que vuelva tu jefe de gabinete (0 si está).
- `desvelo() -> float` — Tu desvelo hoy (0 a 100), con lo que bajó solo desde la última vez que se anotó.
- `desvelo_en(st: Dictionary, sem: int) -> float` — Desvelo de `st` en la semana `sem`: lo anotado menos lo que baja solo cada semana (sin cambiar el estado).
- `diario() -> Array` — Lo que dejaron las últimas noches, de la más antigua a la más reciente: [{s, esc, o, pj, info}].
- `secuelas_semana() -> Array` — Secuelas que se resolvieron este amanecer: [{s, t, pj, k}] (k: clave del texto en lineas_personajes › noche › secuelas).
- `verificar(esc: String, idx: int, estricto: bool = true) -> Dictionary` — ¿Se puede responder `idx` en la escena `esc`? {ok} o {ok: false, razon}. Sin `estricto` (al reproducir) no vuelve a elegir la
- `elegir(idx: int) -> Dictionary` — Responde la escena de esta noche con la opción `idx` y lo registra («ext», módulo «noche»). {ok, esc, pj, op, info, secuela, sale}
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «noche» (b = «respuesta:protagonista»).
- `amanecer() -> void` — Cada semana de gobierno: vuelve el jefe de gabinete si cumplió su tiempo fuera, se resuelven las secuelas que vencen, se pierden

## `NocheSecuelas` (`sim/noche_secuelas.gd`)

- `static agendar(st: Dictionary, x: Dictionary) -> void` — Agrega una secuela pendiente manteniendo la lista ordenada por semana de vencimiento.
- `static anotar_diario(st: Dictionary, x: Dictionary, maximo: int) -> void` — Anota en el diario de las noches (lo último al final), con tope.
- `static efecto(m: MotorTurno, ind: String, delta: float) -> void` — Aplica un cambio de aprobación (nacional) o de otro indicador, con su motivo («una noche en La Moneda», en español: no cambia con el idioma).
- `static resolver(m: MotorTurno, n: NocheMoneda, st: Dictionary, sem: int) -> void` — Resuelve las secuelas que vencen esta semana (o antes) y anota cada resultado en st["sec"] y en el diario.
- `static info(m: MotorTurno, tipo: String) -> Dictionary` — Lo que te cuenta el jefe de gabinete o un ministro: {k, id?, v?, i?, nivel?, tema?} (k: clave del texto; «*_nadie» si no hay qué contar).

## `Nombramientos` (`sim/nombramientos.gd`)

- `cfg() -> Dictionary` — leyes.json › instituciones › quina ({} si no existe).
- `activo() -> bool` — ¿La quina corre en esta partida? (sección activa, con Congreso y desde anio_minimo)
- `es_quina(cid: String) -> bool` — ¿Este cargo se nombra por quina en esta partida?
- `leer() -> Dictionary` — Estado sin crearlo (solo lectura).
- `ciclo() -> int` — El periodo en curso de la partida (cambia al empezar otro gobierno, la oposición o una campaña).
- `st() -> Dictionary` — Estado, creado al primer uso.
- `azar(clave: String) -> float` — Sorteo determinista 0..1 de la semilla y una clave (no toca el azar de la partida).
- `rng(clave: String) -> RandomNumberGenerator` — Generador propio sembrado con una clave (la votación del Senado).
- `vacante(cid: String) -> Dictionary` — Vacante abierta hoy: {cargo, ini, clave, cupo, motivo, quedan, atraso, plazo} o {} (atraso: semanas después del plazo, desde 1).
- `datos_vac(v: Dictionary, crear: bool = false) -> Dictionary` — Lo que hiciste en esta vacante ({} si nada): {ini, prop, fuera, ges, votos, visto, espera, ultimo, bono}.
- `al_remover(cid: String) -> void` — Gancho de MotorRemocion: la remoción del Fiscal Nacional abre su quina en el acto; la del Contralor abre su vacante en Jefaturas.
- `candidato(id: String) -> Dictionary` — Ficha de un candidato ficticio ({} si no existe).
- `quina(v: Dictionary) -> Array[Dictionary]` — Las cinco personas de la quina de una vacante (NombramientosQuina.de).
- `perfil_de(x: Dictionary) -> String` — «independiente», «cercano» o «neutro» según la independencia y la cercanía (quina › perfiles).
- `reforma() -> bool` — ¿Está vigente la reforma de nombramientos judiciales?
- `vacantes() -> Array[Dictionary]` — Vacantes de quina abiertas hoy (para la interfaz y los bots).
- `amanecer() -> void` — Cada semana de gobierno: aviso de la vacante que se abre, reclamo de la Corte por el plazo vencido (con tope), la reforma que nombra
- `efectos(lista: Array, escala: float = 1.0) -> Array` — Aplica una lista de efectos (aprobación nacional) y la devuelve como hechos [{ind, delta}].
- `texto(clave: String, vals: Dictionary) -> String` — Texto de quina › textos con sus marcas llenas ({cargo}, {candidato}…).
- `static texto_de(t: String, vals: Dictionary) -> String` — Llena las marcas {clave} de un texto de los datos.
- `aviso(id: String, clave: String, vals: Dictionary) -> void` — Lo mismo, para NombramientosSenado.
- `aviso_texto(id: String, titulo: String, descripcion: String) -> void` — Aviso menor con el título y el texto ya armados (SillasTC, TomaRazon).
- `al_dictar(carta: Dictionary, escala: float, region: String, obra: bool, riesgo: bool) -> bool` — MotorCartas, antes de dictar una carta sin ley ni propuesta: una obra puede ir al Tribunal Ambiental (rige igual) y un decreto con
- `encolar(ev: Dictionary) -> void` — Un evento con decisión de un nombrado (NombramientosSenado).
- `cola() -> Array[Dictionary]` — Copia de los avisos y eventos que esperan entregarse esta semana (para la instantánea).
- `recuperar_cola(ev: Array) -> void` — La cola de la instantánea, al restaurar (Instantanea.restaurar).
- `eventos_semana() -> Array[Dictionary]` — Avisos y eventos de la semana; se entregan una vez.
- `jefe(cid: String) -> Dictionary` — Quien nombraste en un cargo de quina ({} si nadie): {id, nombre, cargo, sem, perfil, indep, cerc, merito, c, rem}.
- `huella_fiscal() -> Dictionary` — Cómo cambia el Fiscal Nacional que nombraste los casos de corrupción: {acierto, semanas, escala} (ceros sin nombrado o neutro).
- `ajuste_remocion(cid: String) -> float` — La Corte Suprema que nombraste pesa en la remoción del Fiscal Nacional (art. 89): suma a su probabilidad de éxito.
- `cara(institucion: String) -> Dictionary` — Quién encabeza la institución por tu nombramiento, para la ficha: {nombre, id, cargo, perfil} o {} (sigue el elenco fijo).
- `proponer(cid: String, cand: String) -> Dictionary` — Propones a una persona de la quina al Senado (cuesta quina › costo_proponer movimientos). {ok} o {ok:false, razon}.
- `gestion(cid: String, cand: String, gid: String, bid: String = "", oferta: String = "") -> Dictionary` — Una gestión antes de votar (audiencia_previa, defender_en_comision, negociar_bancada con bancada y oferta, reunion_privada).
- `votar(cid: String) -> Dictionary` — El Senado vota a quien propusiste. {ok, aprobada, voto, efectos, falto_uno}.
- `retirar(cid: String) -> Dictionary` — Retiras el nombre antes de votar (cuesta capital; la Corte pone a otra persona).
- `reaccionar(cid: String, idx: int) -> Dictionary` — Tu reacción a un rechazo por un voto (quina › reaccion_un_voto).
- `pendientes() -> Array[Dictionary]` — Eventos de las instituciones que esperan tu respuesta en la pestaña de instituciones (reparo de la Contraloría, terna, informe...).
- `decidir(evento_id: String, idx: int) -> Dictionary` — Respuesta a un evento de un nombrado (prefijo «inst_»). Mismo formato que MotorEventos.decidir.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «inst» con acción quina_*.

## `NombramientosQuina` (`sim/nombramientos_quina.gd`)

- `static de(_m: MotorTurno, nom: Nombramientos, v: Dictionary) -> Array[Dictionary]` — Las cinco personas de la quina de una vacante, en orden: copias de la ficha con «antiguedad_sello», «visto» (su sombra se conoce),

## `NombramientosSenado` (`sim/nombramientos_senado.gd`)

- `static gestion_def(m: MotorTurno, gid: String) -> Dictionary` — Definición de una gestión antes de votar ({} si no existe).
- `static oferta_def(m: MotorTurno, oid: String) -> Dictionary` — Definición de una oferta a una bancada ({} si no existe).
- `static inclinacion(m: MotorTurno, bid: String, cand: Dictionary) -> float` — Cuánto se inclina una bancada por esta persona: su afinidad con el gobierno (Bancadas) más lo que piden o rechazan de lo que a la
- `static aporte(m: MotorTurno, cand: Dictionary) -> int` — Votos que la persona suma o resta por sí misma (quina › votos).
- `static votos(m: MotorTurno, nom: Nombramientos, v: Dictionary, cand: Dictionary) -> Dictionary` — Votos esperados hoy para esta persona, sin azar: {base, aporte, gestiones, reglas, total, minimo, n, prob}.
- `static ganancia_bancada(m: MotorTurno, cand: Dictionary, bid: String, oid: String) -> int` — Votos que una bancada te da por esta persona con esa oferta (0: no te escucha).
- `static bancadas(m: MotorTurno, cand: Dictionary) -> Array[Dictionary]` — Las bancadas que más se inclinan por esta persona (quina › gestiones › negociar_bancada › bancadas_max): [{id, sigla, nombre, votos}].
- `static verificar(m: MotorTurno, nom: Nombramientos, accion: String, a: String, cand: String, b: String) -> Dictionary` — ¿Se puede hacer ahora? {ok, ...} o {ok:false, razon}. `a` es el cargo (o el id del evento en quina_decidir).
- `static actuar(m: MotorTurno, nom: Nombramientos, accion: String, a: String, cand: String, b: String) -> Dictionary` — Verifica, registra la entrada «ext» (módulo «inst») y aplica.
- `static reproducir(m: MotorTurno, nom: Nombramientos, ent: Dictionary) -> void` — Replay de una entrada quina_*.
- `static nombrar(m: MotorTurno, nom: Nombramientos, v: Dictionary, x: Dictionary, voto: Dictionary) -> Array` — Deja nombrada a la persona: ficha en el cargo, vacante cerrada, efectos de su perfil, promesa a la bancada, sombra y eventos futuros.
- `static semana(m: MotorTurno, nom: Nombramientos, s: Dictionary, sem: int) -> void` — Lo que trae la semana a quien nombraste: sombras que vuelven, eventos programados y el evento que venció sin respuesta.

## `NombreCompuesto` (`sim/nombre_compuesto.gd`)

- `static traducir(nombre: String) -> String` — El nombre en el idioma de la interfaz: entero si tiene traducción; si no, parte por parte (la que no tiene, tal cual).
- `static de_obra(obra: Dictionary, lineas: Array) -> String` — El nombre de una obra para mostrar. Si es la obra de una línea del jugador con nombre propio («Esperanza · <variante>»),

## `NombresPartido` (`sim/nombres_partido.gd`)

- `static original() -> Dictionary` — Partidos de data/coalicion.json por id, tal como están en el disco ({} si falta el archivo). Respaldo de resolver().
- `static tiene_marcas(texto: String) -> bool` — ¿El texto trae {sigla} o {partido}?
- `static resolver(texto: String, partido_id: String, catalogo: Dictionary) -> String` — Llena {sigla} y {partido} con la sigla y el nombre de `partido_id` en `catalogo` (id -> partido, p. ej. motor.coalicion.partidos).
- `static resolver_todo(valor: Variant, partido_id: String, catalogo: Dictionary) -> Variant` — resolver() aplicado a cada texto de un valor (textos, listas y diccionarios anidados); devuelve una copia y no toca el original.
- `static figura(f: Dictionary, catalogo: Dictionary) -> Dictionary` — Copia de una figura (o de su ficha) con sus textos llenados según su campo «partido»; la misma figura si no tiene partido.

## `OposicionBlanco` (`sim/oposicion_blanco.gd`)

- `static elegir(og: OposicionGobierno, _m: MotorTurno, s: Dictionary, sem: int) -> Dictionary` — {a: acción, slot, motivo, area, carta, n} con peso × novedad, o {} si nada se puede.
- `static categorias(_m: MotorTurno, desde := 0) -> Dictionary` — Categorías de las cartas jugadas en este gobierno (desde la posición `desde` del registro): {categoria: true}.

## `OposicionGobierno` (`sim/oposicion_gobierno.gd`)

- `cfg() -> Dictionary` — data/oposicion_gobierno.json, dentro de leyes.
- `activo() -> bool` — ¿Hay oposición que actúe? (en gobierno, con Congreso y con sus personajes en el elenco)
- `estado() -> Dictionary` — Estado del gobierno en curso, o {} si todavía no hay (solo lectura).
- `azar(sal: String) -> float` — Azar propio de 0 a 1 con la semilla y `sal`: no gasta el de la partida.
- `fuerza() -> float` — Fuerza de la oposición hoy (0 a 100): escaños de la Cámara que no son tuyos, tu aprobación, tu relación con ella y su racha. Solo lectura.
- `nivel(x: float) -> String` — Nombre del nivel de esa fuerza («Dividida», «Atenta», «Fuerte», «A la ofensiva»).
- `eventos_semana(ocurridos: Array) -> Array[Dictionary]` — Paso 2 del turno de gobierno: resultados que vencen y, si toca y la semana está libre, la jugada nueva (gasta ficha del ritmo).
- `proyectos() -> Array[Dictionary]` — Tus proyectos que todavía se votan (agenda y cartas), del más cercano al más nuevo.
- `cartera(slot: String) -> String` — «Salud», «Obras Públicas»… del ministerio (los nombres cortos de los datos; en una época con otros ministerios, el de su cartera).
- `llenar(t: String, x: Dictionary) -> String` — Reemplaza las marcas de un texto con los datos de la jugada.
- `persona(id: String) -> Dictionary` — Quien encabeza la jugada: {id, nombre, rol, grupo, retrato} ({} si no está en el elenco de este escenario).
- `evento(x: Dictionary) -> Dictionary` — Hoja de la jugada abierta, con sus opciones (los efectos y el riesgo que muestra la carta son los que aplica _resolver).
- `prob(r: Dictionary, f: float) -> float` — Probabilidad de que salga mal: crece con la fuerza de la oposición sobre 50.
- `decidir(evento_id: String, idx: int) -> Dictionary` — Tu respuesta a la jugada abierta (ids «opg_», desde MotorEventos.decidir). Mismo formato que MotorEventos.decidir.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta.
- `reaccion(evento_id: String, idx: int) -> Dictionary` — Lo que dice quien encabezó la jugada tras tu respuesta: {quien, cargo, grupo, retrato, personaje, texto, emocion, gesto}; {} si no.
- `sin_responder() -> Array[Dictionary]` — La hoja de la jugada que sigue abierta, para volver a mostrarla al continuar la partida.
- `vista() -> Dictionary` — Resumen para la pestaña Congreso: {fuerza, nivel, relacion, pendientes: [{tipo, slot, area, semanas}], cerca, historial}; {} si no aplica.

## `OposicionOfensiva` (`sim/oposicion_ofensiva.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — Sección oposicion_ofensiva de leyes.json ({} si no está: las acciones no se ofrecen).
- `static disposicion(m: MotorTurno, st: Dictionary) -> float` — Cuánto acompañan los otros partidos de oposición tus firmas y votos (0..1): cohesión de tu partido, desgaste del gobierno y alianza.
- `static votos(m: MotorTurno, st: Dictionary) -> Dictionary` — Firmas y votos con que cuentas en cada cámara: {dip, sen, n_dip, n_sen}. Tu bancada + la parte dispuesta del bloque opositor.
- `static evidencia(st: Dictionary) -> int` — Antecedentes reunidos en este periodo de oposición.
- `static prob(m: MotorTurno, st: Dictionary, accion: String, id: String) -> float` — Probabilidad de que la acción prospere (la que muestra la interfaz y la que se sortea). Acusación: Cámara × Senado.
- `static prob_camaras(m: MotorTurno, st: Dictionary) -> Dictionary` — Acusación: probabilidad de que la Cámara declare que ha lugar y de que el Senado condene. {camara, senado}.
- `static verificar(m: MotorTurno, st: Dictionary, accion: String, id: String) -> Dictionary` — ¿Se puede ahora? {ok, costo} o {ok:false, razon}. MotorOposicion ya comprobó que estás en la oposición.
- `static actuar(m: MotorTurno, st: Dictionary, accion: String, id: String, suerte: Callable) -> Dictionary` — Resuelve la acción (ya verificada y cobrada): {exito, efectos, detalle}. Escribe en st; los efectos los aplica MotorOposicion.
- `static legado(m: MotorTurno, ciclo: int) -> float` — Puntos de voto que la oposición dejó para la campaña del ciclo dado (con tope); 0 si no dejó nada.
- `static vista(m: MotorTurno, st: Dictionary) -> Dictionary` — Para la interfaz: {evidencia, votos, disposicion, legado, prob_camaras, alianza, leyes}.

## `Partida` (`sim/partida.gd`)

- `static armar(datos_juego: Dictionary, semilla: int, compartir_leyes := false, escenario: Variant = null) -> MotorTurno` — Motor con los catálogos cargados y el estado vacío (sin partido ni primer turno). Con `compartir_leyes` el motor usa data/leyes.json
- `static leyes_motor(leyes: Dictionary, compartir: bool) -> Dictionary` — Leyes de un motor nuevo: copia completa (las pruebas ajustan las de su motor) o, con `compartir` (reproducir un guardado), copia de
- `static partido_nuevo(partido: Dictionary, leyes: Dictionary) -> Dictionary` — Copia del partido de una partida nueva como la empieza la interfaz (Main._iniciar_campana): con la etapa previa (§DZ) y la semana del
- `static crear(datos: Dictionary, semilla: int, partido: Dictionary, compartir_leyes := false) -> MotorTurno` — Crea una partida lista para jugar: motor armado, partido aplicado y primer turno iniciado (`compartir_leyes`: ver armar).
- `static cargar(datos: Dictionary, guardado: Dictionary, instantanea: Dictionary = {}, huella_datos: String = "", sha_guardado: String = "") -> MotorTurno` — Continúa un guardado: con una instantánea válida (ver Instantanea) restaura el estado directamente; si no, reproduce el historial.
- `static migrar(datos: Dictionary, guardado: Dictionary) -> Dictionary` — §R9 (revisión del 22-dic-2026): continúa un guardado de OTRA versión de los datos (otra huella) en vez de descartarlo. Reproduce el
- `static reproducir(datos: Dictionary, guardado: Dictionary) -> MotorTurno` — Reconstruye la partida exacta desde semilla + partido + entradas del jugador.

## `PartidoEstructura` (`sim/partido_estructura.gd`)

- `cfg() -> Dictionary` — Fila data/leyes.json › partido_estructura ({} si no existe).
- `iniciar() -> void` — Al empezar la etapa previa: crea la estructura del partido con la militancia inicial.
- `activa() -> bool` — true si este periodo tiene partido estructurado (partida nueva con etapa previa).
- `directiva() -> String` — Estilo de directiva elegido («tecnica», «territorial», «mediatica») o vacío.
- `figura(region: String) -> String` — Tipo de cabeza de lista de la región o vacío.
- `militantes() -> int` — Afiliados al partido (ilustrativo).
- `verificar(accion: String, region: String, valor: String) -> Dictionary` — {ok} o {ok: false, razon}: directiva una vez; figura solo en regiones con lista inscrita y con tope de rostros nacionales.
- `actuar(accion: String, region: String, valor: String) -> Dictionary` — Elige la directiva o un cabeza de lista. Sin costo en movimientos; se registra la entrada «partido_org».
- `calidad_extra() -> float` — Preparación extra por carta jugada en la etapa previa (directiva técnica y secretaría general, §ER).
- `figuras_partido() -> Dictionary` — Figuras ficticias del partido que pueden ocupar cargos: {id: {nombre, papel, oficio}}.
- `cargo(puesto: String) -> Array` — Ids de las figuras que ocupan el puesto (vacío si nadie).
- `cargo_de(figura_id: String) -> String` — Puesto que ocupa la figura o vacío.
- `verificar_cargo(puesto: String, figura_id: String) -> Dictionary` — {ok} o {ok: false, razon}: solo en la semana del partido, puesto con cupo libre y figura sin otro cargo.
- `bono(region: String) -> float` — Puntos de voto que la estructura suma a la lista de la región: directiva, cabeza de lista y militancia (con tope).
- `semana() -> void` — Cierre de semana de la etapa previa o de la campaña: la militancia crece con la aprobación (y la directiva mediática).
- `cobrar_fondos(resultado: Dictionary) -> float` — Tras la elección parlamentaria: aporte estatal por voto de tus listas (votos ilustrativos por región), en capital y con tope.
- `vista() -> Dictionary` — Resumen para la interfaz.
- `peso_secretaria() -> float` — Peso de la secretaría general para las listas delegadas (R12): 0 sin titular, 1 por titular y el multiplicador si tiene el oficio.
- `sumar_militantes(n: float) -> void` — Suma afiliados (coordinación territorial del organigrama, §R12-estructura).

## `PartidoPersonal` (`sim/partido_personal.gd`)

- `activo() -> bool` — ¿Hay organigrama en los datos y partido estructurado en este periodo?
- `existe(puesto: String) -> bool` — ¿El cargo existe en el organigrama? Los no opcionales siempre; los opcionales si el jugador los creó.
- `puestos() -> Array[String]` — Cargos que existen hoy, en el orden de los datos.
- `opcionales() -> Array[String]` — Cargos opcionales que aún no existen (se pueden crear en la semana del partido).
- `jefe(puesto: String) -> String` — Jefatura de la que depende el cargo («» para la raíz).
- `directos(jefatura: String) -> Array[String]` — Cargos existentes que dependen directamente de `jefatura`.
- `opciones_jefe(puesto: String) -> Array[String]` — Jefaturas existentes de las que `puesto` puede depender sin formar un ciclo (vacío para la raíz).
- `rinde(puesto: String, figura_id: String) -> float` — Multiplicador del efecto de la figura en el cargo: oficio > fortaleza > 1.
- `pretension(figura_id: String) -> float` — Capital que cuesta contratar a la figura.
- `nivel_riesgo(figura_id: String) -> String` — «bajo», «medio» o «alto» según su probabilidad semanal de escándalo.
- `escandalo(figura_id: String) -> int` — Semana absoluta del escándalo de la figura (−1 si no hubo).
- `sin_jefatura(puesto: String) -> bool` — ¿El cargo depende de una jefatura vacante?
- `sobre_tramo(jefatura: String) -> bool` — ¿La jefatura tiene más cargos directos de los que conviene?
- `verificar(accion: String, puesto: String, jefatura: String = "") -> Dictionary` — {ok} o {ok: false, razon}: solo en la semana del partido; crear un opcional, suprimir uno vacío sin dependientes o cambiar su jefatura.
- `actuar(accion: String, puesto: String, jefatura: String = "") -> Dictionary` — Crea, suprime o cambia la jefatura de un cargo. Sin costo; se registra la entrada «ext» del módulo «personal».
- `reproducir(ent: Dictionary) -> void` — Replay de una decisión del organigrama.
- `al_contratar(figura_id: String) -> void` — Lo llama PartidoEstructura al asignar un cargo: cobra la pretensión en capital.
- `efecto_semanal() -> Dictionary` — Lo que el organigrama hará al cerrar la semana, sin aplicarlo: {aprobacion, militantes, cohesion}.
- `semana() -> void` — Cierre de semana de la etapa previa o de la campaña (hasta la elección parlamentaria): efectos semanales de los cargos según el
- `vista() -> Array[Dictionary]` — Organigrama para la interfaz en orden de árbol (raíz primero): [{puesto, nivel, jefe, ocupan, sin_jefatura, sobre_tramo, directos}].
- `candidatos(puesto: String) -> Array[String]` — Figuras sin cargo, ordenadas para comparar en ese cargo: mejor rendimiento primero y, a igualdad, menor pretensión.

## `PersonajesNativo` (`sim/personajes_nativo.gd`)

- `amanecer(p: ProfundidadPersonajes, _m: MotorTurno) -> bool` — Lo que sigue de ProfundidadPersonajes.amanecer después de fijar las señales, por la ruta nativa; false si no hay ruta nativa
- `buscar(a: ArcosPersonajes, _m: MotorTurno, sem: int, mt: Dictionary) -> bool` — = ArcosPersonajes._buscar por la ruta nativa (elige el arco en C++ y lo abre ArcosPersonajes._abrir); false si no hay ruta nativa.

## `PisoIdeologico` (`sim/piso_ideologico.gd`)

- `inclinacion(id: String) -> float` — Inclinación ilustrativa de la región en el eje económico (-1 izquierda … 1 derecha), determinista por semilla. No representa datos reales.
- `afinidad(id: String) -> float` — 0..1: qué tan cerca está la inclinación de la región del eje económico del partido (1 = misma posición).
- `pisos() -> Dictionary` — Piso de aprobación y de voto por región (id -> puntos 0..100); sin partido o sin regiones, todos 0. El diccionario es de solo lectura (se reutiliza mientras no cambien sus entradas).
- `cota_pisos() -> float` — Cifra que ningún piso regional supera (leyes.json › piso_ideologico.tope_region): Regiones no consulta los pisos mientras todas las regiones estén sobre ella.
- `nacional() -> float` — Piso nacional: promedio de los pisos regionales ponderado por población.
- `umbral_crisis(base: float) -> float` — Umbral de aprobación bajo el cual cuenta una semana de crisis: el de siempre, o `crisis_margen_sobre_piso` puntos sobre el piso nacional si eso es más (con un piso alto la aprobación no baja del piso, así que la crisis se mide sobre lo que hay encima).
- `resumen() -> Dictionary` — Solo lectura para la interfaz: {nacional, voto_duro (= nacional), por_region: [{id, piso, afinidad}], frenado} (frenado = puntos de aprobación nacional que el piso evitó perder esta semana).

## `MotorPlebiscito` (`sim/plebiscito.gd`)

- `cfg() -> Dictionary` — leyes.json › plebiscito ({} si no hay o está apagado).
- `actual() -> Dictionary` — Plebiscito en curso (campaña o resultado de esta semana) o {}. Solo lectura.
- `en_campana() -> bool` — ¿Hay una campaña plebiscitaria abierta?
- `historial() -> Array` — Plebiscitos ya votados en la carrera: [{carta, tipo, si, gana, sem}].
- `candidatos() -> Array[Dictionary]` — Medidas que hoy se pueden llevar a votación popular: [{carta_id, titulo, tipo, origen ("tramite" o "rechazada"), ok, razon, costo}].
- `dias_hasta_voto(tipo: String) -> int` — Días desde hoy hasta la votación: 120 días tras el decreto y el domingo siguiente si no cae en domingo (Art. 129 CPR); semanas fijas en la consulta.
- `verificar(tipo: String, carta_id: String) -> Dictionary` — ¿Se puede convocar ahora? {ok, semanas, fecha} o {ok: false, razon[, costo]}.
- `convocar(tipo: String, carta_id: String) -> Dictionary` — Decreto de convocatoria: paga el capital, saca la medida del Congreso y abre la campaña. {ok, semanas, fecha} o {ok: false, razon}.
- `ancla(p: Dictionary) -> float` — Hacia dónde va el «Sí» verdadero esta semana (0 a 100).
- `accion(id: String) -> Dictionary` — Definición de una acción de campaña ({} si no existe).
- `verificar_accion(id: String) -> Dictionary` — ¿Se puede hacer esta acción de campaña ahora? (una por semana). {ok} o {ok: false, razon}.
- `campana(id: String) -> Dictionary` — Acción de campaña de la semana: {ok, delta, mal} o {ok: false, razon}.
- `encuestas() -> Array` — Encuestas publicadas en esta campaña: [{enc, sem, si}] (lo más reciente al final).
- `promedio() -> float` — Promedio del «Sí» en la última encuesta de cada encuestadora (-1 si aún no hay).
- `amanecer() -> void` — Cada semana de gobierno con campaña abierta: el «Sí» se mueve, publican las encuestadoras y, en la semana de la votación, se vota.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «pleb».
- `eventos_semana() -> Array[Dictionary]` — Paso 2 (tienen fecha): aviso breve de las encuestas cada aviso_cada semanas y el resultado la semana de la votación.

## `PreviaCiclos` (`sim/previa_ciclos.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — Sección leyes.json › etapa_previa › ciclos ({} si no existe).
- `static al_continuar(m: MotorTurno, con_fecha: bool, con_previa: bool) -> void` — Lo llama MotorMandato.continuar_carrera: registra la entrada «continuar» (con «fecha» y, con la regla nueva, «previa») y, con la regla
- `static activa(m: MotorTurno) -> bool` — ¿Esta carrera abre etapa previa antes de cada campaña? (la entrada «continuar» llevó «previa» y los datos la tienen activa).
- `static anio_ciclo(m: MotorTurno) -> int` — Año en que empezó el periodo en curso (la oposición): el inicio del calendario más los días de los periodos ya cerrados. La etapa
- `static anio_eleccion(m: MotorTurno) -> int` — En la etapa previa (la primera o una corta): año de la elección que prepara, al terminar sus semanas y las de la campaña. No cambia
- `static rige_cuota(m: MotorTurno) -> bool` — ¿Rige la cuota de género en la elección que prepara la etapa previa? Ley 20.840 (2015; su art. 2 transitorio la aplica desde la elección de 2017): en una
- `static semanas_antes(m: MotorTurno, dias_libres: int) -> int` — Semanas de etapa previa que caben en los días que faltan para la campaña (0 = sin etapa previa).
- `static semanas_de_la_oposicion(m: MotorTurno, elegidas: int = -1) -> int` — Semanas que la etapa previa corta toma del final de la oposición porque el salto de calendario no las cubre (0 sin la regla nueva).
- `static semanas_oposicion(m: MotorTurno, elegidas: int = -1) -> int` — Semanas que se juegan de oposición: las elegidas (o `elegidas`, para mostrar una opción), menos las que pasan a la etapa previa corta.
- `static abrir_campana(m: MotorTurno, dias_oposicion: int, salto: int) -> void` — Lo llama MotorMandato.cerrar_oposicion: abre el periodo de la campaña siguiente y, si caben semanas antes de su fecha, lo deja en una
- `static abrir(m: MotorTurno, semanas: int) -> void` — Pasa el periodo recién abierto a etapa «previa» y arma su estado con listas completas inscritas en cada región (sin entradas: se
- `static al_terminar(m: MotorTurno) -> void` — Lo llama EtapaPrevia.tras_cerrar al pasar a la campaña: las semanas de la etapa corta se suman al reloj de la carrera, así la campaña
- `static semana_cierre(m: MotorTurno, semanas: int) -> int` — Última semana con la inscripción abierta en la etapa corta.

## `PrimariasPartido` (`sim/primarias_partido.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — Sección primarias_partido de leyes.json ({} si no está: no hay primarias).
- `static aplica(m: MotorTurno) -> bool` — ¿Hay primarias al terminar esta oposición? Con datos, en la oposición y con partido (la vía independiente no tiene).
- `static registrar_accion(m: MotorTurno, st: Dictionary, accion: String, exito: bool, neutra: bool = false) -> void` — Lo que una acción ofensiva deja en tu apoyo interno (la llama OposicionOfensiva.actuar). neutra: ni suma ni resta.
- `static retador(m: MotorTurno) -> Dictionary` — Quién te disputa la candidatura: {nombre, perfil, fuerza} (fuerza en puntos: positiva te ayuda).
- `static apoyo(m: MotorTurno) -> Dictionary` — Tu apoyo interno estimado (sin el azar de la votación): {total, nivel (comodo|peleado|riesgo), partes: [{clave, puntos}], retador}.
- `static resolver(m: MotorTurno) -> Dictionary` — Vota las primarias: {gana, voto, umbral, retador}. Lo guarda en estado.extra["primarias"] para la interfaz y lo registra.

## `ProfundidadPersonajes` (`sim/profundidad_personajes.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › personajes_profundidad ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Está encendida la profundidad de personajes (hay sección en leyes.json)?
- `meta() -> Dictionary` — Estado común (cursor del registro, arco pendiente, arcos vividos); lo crea si falta.
- `elenco() -> Array[String]` — Personajes en juego ahora: ministros del gabinete, asesores contratados y elenco ampliado (en ese orden, sin repetir). Se rearma
- `estado_de(id: String, crear := false) -> Dictionary` — Estado vivo de un personaje. Sin `crear` no cambia nada: si aún no existe, devuelve el inicial sin guardarlo ({} si no existe el personaje).
- `ficha(id: String) -> Dictionary` — Ficha completa para la interfaz: base (nombre, cargo, grupo, tipo) más los valores vivos (lealtad, ánimo, relación, memoria, arco).
- `animo(id: String) -> String` — Ánimo del personaje: «neutral», «contento», «molesto» o «preocupado».
- `relacion(id: String) -> float` — Relación con el jugador (0 a 100).
- `memoria(id: String) -> Array` — Decisiones tuyas que el personaje recuerda, de la más antigua a la más reciente: [{semana, tipo, ref}].
- `hecho(id: String, tipo: String, ref: String = "", recordar := true, veces: float = 1.0) -> void` — Aplica un hecho de leyes.json › personajes_profundidad › hechos al personaje (con los multiplicadores de su rasgo; `veces` lo
- `hechos(id: String, lista: Array, recordar := true) -> void` — Varios hechos del mismo personaje de una vez ([[tipo, veces, referencia], …]): suma sus efectos (con su rasgo), anota cada uno en su
- `aplicar(st: Dictionary, lista: Array, recordar: bool) -> bool` — Suma a un estado los hechos de la lista y los anota en su memoria (sin recalcular el ánimo); false si ninguno tenía efecto.
- `acumulados() -> Dictionary` — leyes.json › personajes_profundidad › acumulados como conjunto: hechos cotidianos que la lectura guarda en meta › acum y DerivaPersonajes.pase aplica.
- `recordar_en(st: Dictionary, tipo: String, ref: String, sem: int = -1) -> void` — Anota en la memoria (hasta memoria › max entradas; olvida lo más viejo y lo de hace más de olvido_semanas). `sem`: semana absoluta
- `animo_de(st: Dictionary, id: String) -> String` — Ánimo con las señales de la semana ya fijadas (_senales): molesto, preocupado, contento o neutral, en ese orden.
- `es_hacienda(id: String) -> bool` — ¿La ficha base del personaje es del área de hacienda? (memoria por id: la ficha base no cambia en la partida).
- `amanecer() -> void` — Por costo (cada operación cuenta en el turno): cada `pase_semanas` semanas primero deriva lealtad, relación, ambición, competencia y
- `fijar_senales() -> Array` — Guarda en el estado las señales de la semana (crisis, sin caja) con que se calcula el ánimo y las devuelve.
- `tocar(id: String) -> void` — Marca a un personaje para recalcular su ánimo al cerrar la lectura en curso (o ya, fuera de ella).
- `salida(id: String, despedido: bool) -> void` — Un personaje deja su cargo. Si lo despediste tú, sus aliados en el gabinete lo recuerdan.
- `eventos_semana() -> Array[Dictionary]` — Avisos con decisión de los arcos abiertos esta semana (los entrega una vez, para la lista de MotorEventos).
- `decidir(evento_id: String, idx: int) -> Dictionary` — Respuesta del jugador a un arco (la llama MotorEventos.decidir con los ids «pjp_»). Mismo formato de resultado.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «personajes» (respuesta a un arco o charla con respuesta, CharlaPersonajes).
- `destacados(n: int) -> Array[String]` — Hasta `n` ministros del gabinete con algo que decir (ánimo no neutral o un recuerdo reciente), los más recientes primero.

## `PuntoPrensa` (`sim/punto_prensa.gd`)

- `cfg() -> Dictionary` — leyes.json › discursos › punto_prensa ({} si no hay sección o está apagada).
- `activo() -> bool` — ¿Hay punto de prensa en esta partida? (necesita la prensa con sus medios).
- `actual() -> Dictionary` — Punto de prensa abierto esta semana: {s, p, r, v, d} ({} si no hay).
- `pendiente() -> int` — Índice de la próxima pregunta sin responder del punto abierto (-1 si no hay punto o ya se respondió todo).
- `espera() -> int` — Semanas que faltan para poder citar otro punto de prensa (0 = ya se puede).
- `verificar() -> Dictionary` — ¿Se puede citar un punto de prensa ahora? {ok, costo} o {ok: false, razon[, semanas]}.
- `temas_semana() -> Array[Dictionary]` — Temas posibles de las preguntas, de más a menos peso: [{t, r, c}] con los hechos de esta semana y la anterior (HechosPrensa) y los
- `preguntas() -> Array[Dictionary]` — Las preguntas que traería un punto de prensa ahora: [{t, r, c, m (medio), per (periodista)}] (entre preguntas_min y preguntas_max:
- `abrir() -> Dictionary` — Cita el punto de prensa: cobra el movimiento y fija las preguntas. {ok, preguntas} o {ok: false, razon}.
- `respuesta(id: String) -> Dictionary` — Datos de una forma de responder ({} si no existe).
- `vista(i: int, resp: String) -> Dictionary` — Lo que se espera de responder la pregunta `i` con `resp`: {ok, aprob, riesgo, mal, relacion, postura} o {ok: false, razon}.
- `responder(i: int, resp: String) -> Dictionary` — Responde la pregunta `i` (la próxima sin responder). {ok, viral, delta, relacion, fin} o {ok: false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «punto».

## `RebajaEmpresas` (`sim/rebaja_empresas.gd`)

- `cfg() -> Dictionary` — Reglas de las rebajas (data/leyes.json › empresas_estado › rebaja).
- `activas() -> Dictionary` — Rebajas vigentes en este gobierno: {id: semana en que partió}.
- `costo_anual() -> float` — Lo que cuestan al año, en puntos de caja, las rebajas que rigen.
- `pagan() -> float` — Parte del gasto público del año que cubre hoy el resultado de las empresas (0 a 1; cifra ilustrativa).
- `falta(id: String) -> float` — Aporte de gestión que falta para poder aprobar esa rebaja (0 si alcanza).
- `descubierto() -> float` — Puntos de caja al año que las rebajas cuestan por sobre lo que aporta hoy tu gestión.
- `disponibles() -> Array` — Rebajas que existen en el año en que empezó este gobierno (en una época anterior al impuesto, no; una carrera larga llega a verlas).
- `espera() -> int` — Semanas que faltan para poder pedir otro cambio de impuestos (0 si ya se puede).
- `verificar(accion: String, id: String) -> Dictionary` — ¿Se puede dar o quitar esta rebaja hoy? {ok, razon}.
- `aplicar(accion: String, id: String) -> String` — Ya verificada (MotorEmpresas.actuar o el replay).
- `periodo(semanas: float) -> void` — Cada periodo de las empresas: la rebaja cuesta caja y la gente la nota.

## `RecuerdoLegado` (`sim/recuerdo_legado.gd`)

- `static permitido(partido: Dictionary) -> bool` — ¿Es una partida normal, donde el recuerdo vale? (Una clave vacía o nula no cuenta.)
- `static forma_valida(r: Variant) -> bool` — ¿{nombre, tramo} con textos cortos y nada más? (ValidarGuardado: otra forma descarta el archivo antes de tocar el motor.)
- `static bono_tramo(tramo: String, leyes: Dictionary) -> float` — Puntos de aprobación que da el recuerdo de un gobierno de ese tramo (0 si el tramo no se ofrece: «caido» o desconocido).
- `static bono(partido: Dictionary, leyes: Dictionary) -> float` — Puntos que suma el partido al empezar la partida: 0 sin recuerdo, con uno de otra forma o donde no vale.
- `static sin(partido: Dictionary) -> Dictionary` — El partido sin el recuerdo (el mismo si no trae): «Partida rápida (como la última)» no lo repite, porque se elige cada vez.
- `static ficha(m: MotorTurno) -> Dictionary` — Lo que se anota en el aparato al terminar un gobierno: {nombre, tramo, puntaje, clave}. {} si no fue un gobierno completo de una partida
- `static ofrecidos(gobiernos: Variant, leyes: Dictionary) -> Array[Dictionary]` — De lo anotado en el aparato (un archivo que se puede dañar), los de mejor puntaje hasta max_opciones; a igual puntaje, el más reciente.

## `RedCalles` (`sim/red_calles.gd`)

- `altura(q: Vector2) -> float` — Metros sobre el mar en un punto del plano, entre los cuatro valores de la malla que lo rodean.
- `metros_en_cuesta(muestras: PackedVector2Array, paso_m: float, trecho: int, tope: float) -> float` — Metros de un recorrido, visto en puntos cada `paso_m`, donde un trecho de `trecho` pasos sube o baja más que `tope` (0,03 = 3 %).
- `en_cerro(q: Vector2) -> bool` — ¿Es ladera de un cerro (San Cristóbal, Renca, la precordillera) sin una calle cerca, ni siquiera chica?
- `metros_en_cerro(muestras: PackedVector2Array, paso_m: float) -> float` — Metros de un recorrido, visto en puntos cada `paso_m`, que van por ahí.
- `km(a: Vector2, b: Vector2) -> float` — Distancia en km entre dos puntos del plano.
- `cercanos(p: Vector2, radio_km: float, cuantos: int) -> Array` — Los cruces más cercanos al punto, hasta ese radio: [[km, cruce], …].
- `ruta(a: Vector2, b: Vector2, ac: Dictionary, por_clase: Array, tope: float) -> Dictionary` — Camino por las calles entre dos puntos: {pts: puntos intermedios, km: [km por clase de calle; el último, por manzanas]}; {} si su peso

## `RedMetro` (`sim/red_metro.gd`)

- `cfg() -> Dictionary` — data/red_metro.json, dentro de leyes ({} si no existe: el módulo queda apagado).
- `modo(prop: String) -> Dictionary` — Cómo funciona esa propuesta (capacidad, velocidad, frecuencias); {} si no lleva pasajeros en el juego.
- `de_linea(id: String) -> Dictionary` — Lo mismo para una línea tuya: con lo que cambia la variante elegida (el «Bus rápido» del tren a Valparaíso lleva buses, no trenes) y, en
- `estado(id: String) -> Dictionary` — Estado de la línea (solo lectura); {} si no tiene.
- `funciona(id: String) -> bool` — ¿Ya lleva pasajeros?
- `al_aprobar(ln: Dictionary, variante: Dictionary) -> void` — La línea recién aprobada: guarda la población que atenderá y su largo.
- `trenes_para(id: String, idx: int, parte: float = -1.0) -> int` — Vehículos que hacen falta para pasar cada `minutos[idx]`: los que caben en una vuelta completa, más la reserva.
- `reserva(id: String, idx: int = -1) -> int` — Vehículos libres hoy: los que tienes menos los que están corriendo (o los que correrían con la frecuencia `idx`).
- `en_taller(id: String) -> int` — Vehículos de reserva en revisión después de usarlos en un día difícil: la línea sigue igual, pero no se puede contar con ellos.
- `usar_reserva(id: String, n: int, semanas: int) -> void` — Se usaron `n` vehículos de reserva: pasan a revisión esas semanas (se suman a los que ya estaban).
- `corriendo(id: String, idx: int, parte: float) -> int` — Vehículos en la calle para pasar cada `minutos[idx]`, sin la reserva.
- `tamano(id: String) -> float` — Tamaño (0 a 1) que tendrá la línea completa y madura, con su frecuencia de hoy: con eso se multiplican la caja y la aprobación de sus estaciones.
- `apertura(id: String) -> int` — Índice de la frecuencia con que la obra deja andando la línea: la de referencia (o `abre_desde`, si su tipo la trae) o la primera más
- `calcular(id: String, idx: int, noche: bool, semanas: int) -> Dictionary` — La línea con esa frecuencia y horario, `semanas` después de abrir: {viajes, ocupacion, capacidad_hora, trenes, caja, aprobacion, clave}.
- `nivel(oc: float) -> String` — Clave de cómo va la línea con esa ocupación: vacia, comoda, llena, apretada o saturada.
- `ahora(id: String) -> Dictionary` — calcular() con lo que la línea tiene hoy; {} si todavía no funciona.
- `estaciones_abiertas(id: String) -> int` — Cuántas estaciones funcionan, contadas desde el primer terminal: todas, o las del primer tramo.
- `por_estacion(id: String, viajes: int) -> Array[int]` — Reparto de los viajes del día entre las estaciones abiertas (subidas), una cifra fija por estación: pesan más las del centro. En un tren
- `fuera_de_santiago(id: String, viajes: int) -> int` — De los viajes del día, los que suben fuera del plano de Gran Santiago (0 en las líneas urbanas).
- `amanecer() -> void` — Cada semana de gobierno: abre lo que se inauguró, llegan los trenes pedidos y la línea mueve la aprobación de su región y la caja.
- `gente_para(prop: String, viajes: float) -> float` — Miles de habitantes con que esa línea, ya madura, lleva esos viajes al día: así una trazada a mano mueve lo que prometió su análisis.
- `static crecer(e: EstadoSimulacion, id: String, pob: float, km: float) -> void` — Se terminó una ampliación: la línea atiende a más gente y es más larga. La obra trae los vehículos que eso pide (amanecer).
- `static region(_m: MotorTurno, prop: String) -> String` — La región donde está esa propuesta del Comité, o la de las líneas trazadas a mano.
- `espera(id: String) -> int` — Semanas que faltan para volver a cambiar la frecuencia o el horario de esa línea.
- `decidir(accion: String, id: String, valor: String) -> Dictionary` — Tu decisión sobre una línea que ya funciona: «servicio» (índice de minutos × 2, más 1 si abre de noche) o «trenes» (pide un lote). {ok} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una decisión.
- `lote(id: String) -> Dictionary` — El pedido de trenes que se puede hacer: {n, fiscal, semanas}. n es 0 si ya tiene los que sirven para la frecuencia más seguida.

## `ReformaReeleccion` (`sim/reforma_reeleccion.gd`)

- `cfg() -> Dictionary` — Bloque leyes.json › reforma_reeleccion ({} si los datos no lo traen: entonces todo funciona como antes, con la versión «una»).
- `version() -> String` — Versión elegida para la reforma («una» si nunca se eligió).
- `ficha(v: String = "") -> Dictionary` — Datos de una versión (la elegida si v es ""): nombre, texto, mandatos_max, costo y castigos.
- `versiones() -> Array` — Las versiones que se pueden elegir, en orden, con su id, para la hoja que se abre al presentar la carta.
- `pide_eleccion(carta_id: String) -> bool` — ¿Hay que elegir la versión antes de presentar esta carta? Solo la reforma, con versiones en los datos y sin haberla elegido ya.
- `elegir(v: String) -> Dictionary` — Fija la versión que va al Congreso y cobra su costo extra (aprobación, cohesión y capital: leyes.json › …versiones › costo). Se
- `reproducir(ent: Dictionary) -> void` — Replay de la elección de versión.
- `vigente() -> bool` — ¿Rige la reelección? La carta aprobada (queda para los gobiernos siguientes) y no derogada por la oposición.
- `mandatos_max() -> int` — Mandatos seguidos como máximo con la versión vigente (la «una» usa segundo_mandato › mandatos_max, como antes).
- `mandatos_seguidos() -> int` — Mandatos seguidos de la racha actual (el que termina incluido).
- `permite_postular() -> bool` — ¿Puedes ir a la reelección al terminar este mandato? Reforma vigente y sin llegar al tope de mandatos seguidos.
- `se_deroga() -> bool` — ¿El Congreso derogaría ahora la reelección sin límite? Desde derogacion › desde_mandato, si la aprobación queda bajo aprobacion_max.
- `podra_postular() -> bool` — Lo que verá la pantalla de fin: ¿al cerrar este mandato vas a tu reelección? (permite_postular y sin derogación).
- `al_continuar(previa: String) -> void` — Lo llama MotorMandato.continuar_carrera antes de abrir el periodo siguiente. Al final de un mandato con la versión «indefinida», si
- `al_asumir() -> void` — Lo llama MotorMandato.asumir_gobierno: si ganaste tu propia reelección, la racha suma un mandato; si llegaste desde la oposición, empieza de nuevo.
- `resumen() -> Dictionary` — Para la pantalla de fin y la ficha de la carta: versión, si rige, la racha y el tope.

## `Regiones` (`sim/regiones.gd`)

- `cargar(p_regiones: Array) -> void` — Carga las regiones y calcula los pesos por población.
- `static sinc(e: Object) -> void` — Pone al día el diccionario de aprobación regional del estado `e` (lo llama su getter): vuelca lo que la Regiones enlazada tenga pendiente.
- `existe(id: String) -> bool` — true si el id corresponde a una región.
- `aprobacion_de(estado: EstadoSimulacion, id: String) -> float` — Aprobación vigente de una región (0 si no existe), leída del arreglo de trabajo: no vuelca ni invalida el diccionario del estado.
- `aprobaciones(estado: EstadoSimulacion) -> PackedFloat64Array` — Copia de la aprobación de todas las regiones, en el orden del catálogo (una lectura para quien recorre las 16).
- `aplicar_por_region(estado: EstadoSimulacion, deltas: PackedFloat64Array) -> void` — Suma a cada región su propio delta (en el orden del catálogo; sin derrame) en una sola pasada, con los pisos como aplicar_delta.
- `refrescar_pisos() -> void` — Recalcula los pisos regionales y el nacional desde el estado actual (se llama antes de cada operación que los usa: así dependen solo del estado).
- `piso_de(id: String) -> float` — Piso vigente de una región (al día con el estado); 0 si no existe.
- `inicializar(estado: EstadoSimulacion, aprobacion: float, bastion: String, bono_bastion: float, variacion: float = 0.0) -> void` — Fija la aprobación regional inicial (bastión y variación determinista por semilla) y recalcula la nacional.
- `promedio(estado: EstadoSimulacion) -> float` — Aprobación nacional: promedio regional ponderado por población.
- `mayor_potencial(estado: EstadoSimulacion, tope: float) -> String` — Región donde más rinde una jugada regional sin región elegida: la de mayor peso por aprobación que falta (población × (tope − aprobación)); desempata el primer id; "" si no hay regiones.
- `recalcular(estado: EstadoSimulacion) -> void` — Pone la aprobación nacional igual al promedio regional.
- `aplicar_delta(estado: EstadoSimulacion, delta: float, region: String, derrame: float) -> void` — Si hay región objetivo, recibe el delta completo y el resto un derrame; si no, todas por igual. Actualiza y promedia en una sola pasada.
- `revertir(estado: EstadoSimulacion, ancla: float, tasa: float, persistencia: float = 0.0) -> void` — Acerca cada región hacia un ancla (conservando su carácter) y recalcula la nacional.
- `revertir_a_base(estado: EstadoSimulacion, tasa: float) -> void` — Acerca cada región a su aprobación base según la tasa dada.

## `RegistroLeyes` (`sim/registro_leyes.gd`)

- `static es_ley(motor: MotorTurno, carta_id: String) -> bool` — true si la carta es un proyecto de ley que se vota en el Congreso (el decreto supremo no es ley: no lleva número).
- `static numero_texto(n: int) -> String` — «21.858»: el número de ley con punto de miles, como en el Diario Oficial.
- `static aprobadas(motor: MotorTurno) -> Array[Dictionary]` — «Mis leyes» (#113): leyes aprobadas en la partida, en orden de aprobación: [{carta_id, titulo, numero, rotulo, turno}]. El número es
- `static caidas(motor: MotorTurno) -> Array[Dictionary]` — Proyectos que cayeron (#96), en orden: [{carta_id, titulo, razon, texto, turno, semanas_espera}]. La razón sale del registro: la etapa
- `static semanas_espera(motor: MotorTurno, carta_id: String) -> int` — Semanas que faltan para poder presentar de nuevo una ley rechazada (0 si ya se puede): Art. 68 (52) o la espera corta.
- `static aviso_espera(motor: MotorTurno, carta_id: String) -> String` — «Puedes volver a presentarla en N semanas» para una ley rechazada que todavía espera; vacío si no espera.
- `static presidentes(motor: MotorTurno) -> Dictionary` — Presidencias ficticias (#100) de la Cámara y del Senado, fijas por partida y gobierno: {camara, senado} ('' si no hay lista).

## `ReglasGuardado` (`sim/reglas_guardado.gd`)

- `static rige(e: EstadoSimulacion, version: int) -> bool` — ¿Vale en esta partida lo que cambió en esa versión?
- `static marcar(partido: Dictionary, version: int) -> Dictionary` — El partido de un guardado, con la marca si viene de antes (una copia; el mismo si no hace falta).
- `static catalogo(m: MotorTurno) -> void` — En una partida de antes, las propuestas del Comité con sus estaciones de entonces (`estaciones_antes`), para el panel y para la obra: el

## `ReglasVigentes` (`sim/reglas_vigentes.gd`)

- `invalidar() -> void` — Los nodos comprados o las tecnologías completas cambiaron en su lugar: la próxima consulta vuelve a comparar las fuentes.
- `suma(clave: String) -> float` — Suma de la regla numérica `clave` en todas las fuentes activas (0 si nadie la toca).
- `factor(clave: String) -> float` — 1 + suma(clave), con piso en reglas_vigentes.factor_min (data/leyes.json): para reglas que escalan una probabilidad o una velocidad.
- `lista(clave: String) -> Array` — Regla de lista (p. ej. balas_vedadas): unión de las fuentes activas.
- `dic(clave: String) -> Dictionary` — Regla de diccionario (p. ej. economia_semanal {indicador: delta}): suma por clave interna.
- `activa(clave: String) -> bool` — ¿Alguna fuente activa toca la regla `clave`?
- `enlazar() -> void` — Envuelve los enlaces de MotorObras (velocidad de las constructoras y cooperación regional) para sumar velocidad_obras y
- `reglas_de_reforma(id: String) -> Dictionary` — Reglas que deja una reforma (para la interfaz): {clave: valor} o {}.
- `amanecer() -> void` — Cada semana de gobierno: aplica las reglas de efecto semanal (gasto permanente, aprobación en regiones, riesgo, economía, desgaste).

## `RelacionesActores` (`sim/relaciones_actores.gd`)

- `relacion(id: String) -> float` — Relación con el actor (la base si aún no hay decisiones con él).
- `mapa() -> Dictionary` — Relación de cada actor con decisiones ({id: relación}; los demás valen base()). Compartido: no modificar; vale hasta la próxima decisión.
- `base() -> float` — Relación de un actor sin decisiones (vale tras memo() o mapa()).
- `memo() -> Array[Dictionary]` — Lista de relaciones memoizada y compartida (no se debe modificar).
- `calcular() -> Array[Dictionary]` — [{id, nombre, relacion}] recién armada (no compartida), de mayor a menor relación.

## `RelatoDesenlace` (`sim/relato_desenlace.gd`)

- `static ingles() -> bool` — Si el juego está en inglés, para las cifras (coma de miles, punto decimal). Lee TranslationServer: la simulación no usa Idioma; en las pruebas sin idioma queda «es».
- `static miles(n: int) -> String` — Entero con punto de miles (formato chileno): 9000 -> «9.000»; en inglés con coma, «9,000», como Tema.miles en la interfaz.
- `static cifra(v: Variant) -> String` — Número para un texto, redondeado a un decimal: entero con miles si el decimal es cero; si no, un decimal con coma.
- `static conteo(clave: String, n: int) -> String` — «una emergencia» o «3 emergencias» (data/desenlaces.json › conteos).
- `static destacadas(m: MotorTurno, r: Dictionary) -> Array` — Títulos de las leyes más recordadas del periodo: primero las que cumplieron una promesa, luego en orden de aprobación.
- `static valores(m: MotorTurno, r: Dictionary) -> Dictionary` — Marcas {campo} de los textos, ya escritas para el jugador.
- `static parrafos(m: MotorTurno, id: String, r: Dictionary) -> Array[String]` — De 3 a 5 párrafos: apertura del final, lo que hiciste, la gente y las regiones, los tropiezos (si los hubo) y el legado; uno más
- `static linea_reeleccion(m: MotorTurno, r: Dictionary) -> String` — Texto de la línea de reelección del epílogo (Desenlaces.secundario), con sus marcas llenas; "" si no hay.
- `static destinos(m: MotorTurno, r: Dictionary) -> Array[Dictionary]` — Qué fue de 3 o 4 personajes después del periodo (en la derrota: partido, asesoría y prensa): [{id, nombre, cargo, texto, clave}],

## `RellenoGabinete` (`sim/relleno_gabinete.gd`)

- `static costo(m: MotorTurno, modo: String) -> float` — Capital político que cuesta rellenar con ese modo (0 si el modo no cobra o no existe).
- `static cobrar(m: MotorTurno, modo: String) -> Dictionary` — Descuenta el costo del modo antes de rellenar. Sin capital suficiente no cobra y devuelve ok = false.
- `static aplicar(m: MotorTurno, modo: String) -> void` — Aplica el cobro sin registrar la entrada (también lo usa el replay).
- `static semanas_reembolso(m: MotorTurno, modo: String) -> int` — Semanas en que se devuelve el costo al deshacer el relleno (dueño, 7-dic-2026: «si se devuelve pero no de gol´pe»).
- `static devolver(m: MotorTurno, modo: String) -> Dictionary` — «Deshacer» un relleno pagado: agenda la devolución del capital en cuotas iguales, una por amanecer. Queda en el guardado.
- `static aplicar_devolucion(m: MotorTurno, modo: String) -> void` — Agenda las cuotas sin registrar la entrada (también lo usa el replay).
- `static reproducir(m: MotorTurno, ent: Dictionary) -> void` — Replay de la entrada «ext» del módulo «relleno»: cobro o devolución agendada.
- `static amanecer(m: MotorTurno) -> void` — Paga una cuota de cada devolución pendiente; las terminadas salen de la lista.
- `static vueltas(m: MotorTurno, claves: Array, base: PackedFloat64Array, cats: PackedStringArray, cargos: PackedStringArray, w_cob: float, actuales: Array[String], slots: Dictionary, cubiertas: Dictionary, tam: int) -> Array[Dictionary]` — Vueltas de MotorGabinete.rellenar: en cada una entra el candidato de mayor puntaje (base + cobertura si su área no tiene ministro) de

## `RelojPeriodos` (`sim/reloj_periodos.gd`)

- `static marcar(e: EstadoSimulacion) -> void` — El periodo que empieza: posición en el registro y días de carrera cerrados.
- `static base(e: EstadoSimulacion, i: int) -> int` — Días de carrera ya cerrados al hacer la entrada `i` del registro.

## `ResumenEstado` (`sim/resumen_estado.gd`)

- `static de(e: EstadoSimulacion) -> Dictionary` — Diccionario resumen de un estado para informes y la interfaz.

## `RetiroLey` (`sim/retiro_ley.gd`)

- `static cfg(t: TablaCongreso) -> Dictionary` — Reglas del retiro (data/leyes.json › tabla_congreso › retiro); {} si no están.
- `static opcion(t: TablaCongreso, id: String) -> Dictionary` — Una de las maneras de retirarlo, por id; {} si no existe.
- `static verificar(t: TablaCongreso, accion: String, id: String) -> Dictionary` — Lo llama TablaCongreso.verificar con el proyecto ya encontrado en trámite. `id` vacío: si se puede retirar de alguna manera.
- `static pagado(m: MotorTurno, cid: String) -> float` — Capital que llevas puesto en urgencias de este proyecto desde que lo presentaste por última vez.
- `static aliados(m: MotorTurno, cid: String) -> Dictionary` — Aliados que piden y que rechazan los proyectos de esa área: {pide: [id], rechaza: [id]}.
- `static semana_libre(m: MotorTurno, cid: String) -> int` — Semana hasta la que ya esperaba esta ley cuando volvió en versión reducida: retirarla no borra el año del Art. 68. 0 si no esperaba.
- `static espera(m: MotorTurno, cid: String, o: Dictionary) -> int` — Semanas para volver a presentarlo: las de la manera elegida, o las que falten de su rechazo si era una versión reducida.
- `static fue_retirada(m: MotorTurno, cid: String) -> bool` — Lo último que le pasó en el Congreso fue que la retiraste, sin que antes la rechazaran (una versión reducida viene de un rechazo).
- `static prob(m: MotorTurno, cid: String) -> float` — Probabilidad de que se apruebe si sigue en trámite (0 a 1); -1 si ya no está.
- `static prever(m: MotorTurno, cid: String, id: String) -> Dictionary` — Qué pasaría (solo lectura): {puede, razon, movimientos, capital, aprobacion, pide, rechaza, aliados, espera}.
- `static aplicar(t: TablaCongreso, cid: String, id: String) -> Dictionary` — Retira el proyecto (ya verificado) y lo anota en el registro. Devuelve lo previsto más {ok, texto}.

## `RetoLinea` (`sim/reto_linea.gd`)

- `static centros(a: AnalisisLinea) -> Array` — Las comunas del plano, por nombre: [{i, n, hab, p: centro de su población en el plano 0..1}…].
- `static de_semana(clave: String, l: LineasLibres) -> Dictionary` — El reto de esa semana: {clave, a, b: comunas, tope: US$ millones, regla: {id, nombre, modos}, meta: viajes al día de la mejor línea simple}.
- `avanzar() -> bool` — Prueba una línea simple más; true si el reto ya está listo. Así la pantalla lo prepara de a poco, sin detenerse.
- `static revisar(l: LineasLibres, r: Dictionary, est: PackedVector2Array, estudio: Dictionary) -> Dictionary` — ¿Cumple el reto? {ok, razon («reto_sale» y «reto_llega», con la comuna que falta; «reto_tipo»; «reto_caro», con cuánto se pasa), …}.
- `static estrellas(l: LineasLibres, r: Dictionary, viajes: float) -> int` — De una a tres: cumplir el reto, igualar a la línea simple y superarla con holgura.

## `RitmoEventos` (`sim/ritmo_eventos.gd`)

- `cfg() -> Dictionary` — Sección director_eventos › cupo_compartido de data/leyes.json.
- `st() -> Dictionary` — Estado del ritmo del gobierno en curso (se reinicia con cada gobierno).
- `static pantallas(evs: Array) -> int` — Eventos de pantalla completa de una lista (los avisos «menores» no cuentan).
- `cupo(ocurridos: Array, urgentes: Array, grupo: Dictionary) -> Array[Dictionary]` — Paso 2 del turno de gobierno, después de lo que tiene fecha y de lo urgente (`urgentes`, ya en `ocurridos`): suma las fichas de la
- `releer_configuracion() -> void` — La ruta nativa compila la configuración del cupo una vez; quien la cambie a mitad de partida (pruebas) llama a esto para releerla.
- `hay_lugar(fuente: String, con_ficha: bool = false) -> bool` — Fuentes que abren solas pero comparten las cuotas del cupo («conflicto»: movilizaciones y casos de corrupción, ronda 14): ¿puede
- `conflicto_abierto() -> bool` — ¿Hay un conflicto en curso? Una movilización, un caso de corrupción, un choque entre ministros esperando respuesta o una crisis de
- `contar(fuente: String, fichas: int = 0) -> void` — Anota en el cupo un evento de una fuente que abrió sola (hay_lugar). Si abrió antes del cupo, sus fichas se cobran con lo urgente de la
- `cerrar_semana(ocurridos: Array) -> void` — Al final del paso 2: si la semana tuvo un evento de pantalla, el silencio vuelve a cero.

## `RivalNemesis` (`sim/rival_nemesis.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › rival_nemesis ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} antes de la primera semana de gobierno).
- `activo() -> bool` — ¿El rival existe en esta partida? (sección activa y ya pasó una semana de gobierno).
- `id() -> String` — Id del personaje del elenco ampliado que hace de rival.
- `ficha() -> Dictionary` — {id, nombre, rol} del rival.
- `fuerza() -> float` — Fuerza del rival (0 a 100).
- `nivel() -> String` — «debil», «en_pie», «fuerte» o «amenaza» según los umbrales de leyes.json › rival_nemesis › niveles.
- `visible() -> bool` — ¿Se muestra? En gobierno, y en la campaña que sigue a tu gobierno (es tu rival en esa elección).
- `rival_eleccion() -> String` — Id del rival si te enfrenta en la elección en curso (la campaña que sigue a tu gobierno); "" si no.
- `efecto_eleccion() -> float` — Puntos de voto que te suma (+) o resta (−) el rival en la elección en curso: su fuerza frente a la neutra, con tope.
- `serie() -> Array` — Fuerza al final de cada una de las últimas semanas (la más reciente al final).
- `causas() -> Array` — Lo último que lo movió: [{sem, clave, delta, ref}], lo más reciente al final.
- `reaccion() -> Dictionary` — Su última reacción: {sem, clave, delta, ref, n} o {}.
- `amanecer() -> void` — Cada semana de gobierno: lee lo nuevo del registro, ajusta la fuerza y deja una reacción si hubo algo pesado.

## `SalaCrisis` (`sim/sala_crisis.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › sala_crisis ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Hay sala de crisis en esta partida (sección presente y activa)?
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} si nunca hubo crisis).
- `tipo(id: String) -> Dictionary` — Datos de un tipo de crisis ({} si no existe).
- `fecha_semana() -> String` — Fecha ISO (AAAA-MM-DD) del primer día de la semana en curso, con el calendario de la partida (el de la época en un escenario histórico).
- `vigente(t: String, fecha: String = "") -> bool` — ¿Cabe el tipo `t` en `fecha` (la de esta semana si va vacía)? Entre su «desde» y su «hasta» (leyes.json › sala_crisis › nota_epoca):
- `static cabe(c: Dictionary, fecha: String) -> bool` — ¿Cabe el tipo de crisis `c` (sus datos) en `fecha` (ISO)? Entre su «desde» y su «hasta», ambos incluidos; {} nunca cabe.
- `static equivalente(cfg_sala: Dictionary, t: String, fecha: String) -> String` — El tipo `t` si cabe en `fecha`; si no, el primero de su «familia» que quepa (un terremoto de 1835 por el de hoy) o, sin ninguno, el
- `persona(id: String, fecha: String = "") -> Dictionary` — Persona de la sala con el cargo que tenía en `fecha` (la semana en curso si va vacía): si trae «antes» (de lo más antiguo a lo más
- `cargo_gob(fecha: String = "") -> String` — Cargo de quien encabeza la región de la crisis en `fecha` (la semana en curso si va vacía), según sala_crisis › gob_antes: antes
- `pendiente() -> Dictionary` — Crisis en curso con decisiones por tomar esta semana: {tipo, sem, etapa, dec, marcas, pts} o {}.
- `ultima() -> Dictionary` — Última crisis cerrada: {tipo, sem, pts, auto, dec} o {}.
- `region_de(t: String) -> String` — Región principal de un tipo de crisis (la del gobernador que habla).
- `opciones_etapa(t: String, etapa: int, marcas: Dictionary) -> Array[Dictionary]` — Opciones de una etapa con su índice en los datos (`idx`) y si están disponibles (las que piden una marca que no tienes no lo están).
- `peso(etapa: int) -> float` — Cuánto pesan los efectos de una decisión en esa etapa (peso_hora: las primeras horas pesan más).
- `verificar(accion: String, a: String, b: String) -> Dictionary` — ¿Se puede? «decidir» (a = etapa en curso, b = índice de la opción) o «forzar» (a = tipo: abre una crisis ya, para pruebas y trucos).
- `decidir(idx: int) -> Dictionary` — Decide la etapa en curso con la opción `idx` (índice en los datos). {ok, etapa, opcion, efectos, reaccion, cerrada} o {ok:false, razon}.
- `forzar(t: String) -> Dictionary` — Abre ya una crisis del tipo `t` (consola de trucos y pruebas); queda en el guardado como entrada «ext».
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo sala.
- `amanecer() -> void` — Paso semanal (gobierno): resuelve sola la crisis de la semana pasada si quedó a medias, aplica los ecos y sortea si estalla una nueva.
- `eventos_semana() -> Array[Dictionary]` — Aviso de la crisis que estalló esta semana (urgente, de pantalla) y, a su tiempo, el aviso breve del balance.

## `SectoresCadena` (`sim/sectores_cadena.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — leyes.json › cadena_debates › sectores ({} si no hay sección).
- `static lista(m: MotorTurno) -> Array` — Ids de los sectores en el orden de los datos.
- `static nombre(m: MotorTurno, sector: String) -> String` — Nombre legible de un sector («Sindicatos», «Tu partido»…).
- `static miembros(sector: String) -> Array[String]` — Ids de los personajes del elenco ampliado de ese grupo, en el orden del archivo.
- `static relacion(m: MotorTurno, sector: String) -> float` — Relación del sector contigo (0 a 100): promedio de la de sus personajes (relacion_neutra si el sector no tiene personajes).
- `static relaciones(m: MotorTurno) -> Dictionary` — {sector: relación} de todos los sectores de la lista.
- `static sumar(acc: Dictionary, sectores: Dictionary, escala: float = 1.0) -> void` — Suma a `acc` los cambios por sector de un tono, un tema o un resultado.
- `static aplicar(m: MotorTurno, acc: Dictionary, ref: String) -> Array[Dictionary]` — Reparte los cambios por sector entre sus personajes (hechos de ProfundidadPersonajes) y devuelve, de mayor a menor cambio,
- `static mover(m: MotorTurno, sectores: Dictionary, ref: String) -> void` — Como `aplicar`, sin calcular la relación de antes y después: para lo que pasa casi todas las semanas (cartas ciudadanas, §VC). Las señales
- `static reacciones(m: MotorTurno, cambios: Array[Dictionary], sal: String) -> Array[Dictionary]` — Hasta reacciones_max personajes que reaccionan en voz alta (el de cada sector que más cambió, alternando a favor y en contra):

## `SedeJuegos` (`sim/sede_juegos.gd`)

- `sede_tipos() -> Array` — Tipos de sede que se pueden pedir, en orden, con su id.
- `sede_opciones(pregunta: String) -> Array` — Opciones de una pregunta de la carpeta (recintos, villa, reparto, quien_paga), en orden, con su id.
- `sede_en_curso() -> Dictionary` — La última postulación de este gobierno cuya historia no terminó (resultado por saber, o sede ganada con su cadena viva), o {}.
- `puede_postular() -> Dictionary` — {ok, razon, semanas}: ¿se puede abrir la carpeta ahora? Solo en el gobierno, fuera de las épocas, una a la vez, con 26 semanas
- `ganada_en_gobierno() -> bool` — ¿Ya ganó una sede este gobierno? (una por gobierno).
- `bloquea_ministro() -> bool` — El ministro de Deporte no pide su propia candidatura (evt_min_deporte) mientras hay una del jugador en curso o ya ganó una.
- `semanas_que_quedan() -> int` — Semanas que le quedan al mandato (0 fuera del gobierno).
- `a_tiempo(tipo: String) -> bool` — ¿Alcanza a conocerse el resultado (y, con la cadena, abrir los juegos) antes de que termine el mandato?
- `sede_previa(tipo: String, carpeta: Dictionary) -> Dictionary` — Lo que costaría y cuánto votos tendría la carpeta, sin el azar (para la hoja): {gasto, gasto_mandato, capital, riesgo, voto, umbral,
- `postular(tipo: String, carpeta: Dictionary) -> Dictionary` — Presenta la candidatura: cobra el capital, decide el voto (con el azar propio de la partida) y deja programado el resultado a las
- `cadena_sede() -> String` — De quién es la cadena de sede que corre (para las ramas de evt_vit_sede_medias): «jugador» si la última sede ganada fue la de su
- `elefante_cadena() -> bool` — ¿Eligió la última sede ganada por el jugador (con cadena) recintos que pueden quedar como elefante blanco? (opción con «elefante»).
- `recintos_cadena() -> String` — Recintos («remodelar», «nuevos», «desmontables») de la última sede ganada por el jugador con cadena, o "" si no ganó ninguna.
- `sedes_de(ciclo: int) -> Array` — Postulaciones de un gobierno (para el legado y el mapa de obras).
- `linea_legado(ciclo: int) -> String` — Una línea para el informe del legado («Ganaste la sede de los Juegos Continentales.», con el nombre y su artículo aparte), con la última postulación ya resuelta del
- `reproducir(ent: Dictionary) -> void` — Replay de una postulación.

## `SillasTC` (`sim/sillas_tc.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — leyes.json › instituciones › tc_sillas ({} si no existe).
- `static activo(m: MotorTurno, nom: Nombramientos) -> bool` — ¿Corren las sillas del Tribunal? (con Congreso y desde el año de la quina)
- `static sillas(m: MotorTurno, nom: Nombramientos) -> Array[Dictionary]` — Las diez sillas: [{i, origen, favorable, renueva (semana del mandato o -1), cambiada}] (solo lectura).
- `static aporte(m: MotorTurno, nom: Nombramientos) -> float` — Lo que las sillas suman a tc_exito (0 mientras ninguna cambió: hay justo `neutro` favorables).
- `static ventanas(m: MotorTurno) -> PackedInt32Array` — [inicio, fin) de las semanas del mandato en que hay una renovación abierta (para el atajo de Nombramientos.amanecer).
- `static pendiente(m: MotorTurno, nom: Nombramientos) -> Dictionary` — La silla del Presidente que puedes designar hoy: {silla, ini, quedan, clave} o {}.
- `static semana(m: MotorTurno, nom: Nombramientos, sg: int) -> void` — Renovaciones de la semana: aviso de la del Presidente; la del Congreso y la de la Suprema se resuelven solas.
- `static designar(m: MotorTurno, nom: Nombramientos, op: String) -> Dictionary` — Designas la silla del Presidente con una de las opciones (afín o independiente). Entrada «ext» del módulo «inst».
- `static verificar(m: MotorTurno, nom: Nombramientos, op: String) -> Dictionary` — ¿Se puede designar ahora con esa opción? {ok} o {ok:false, razon}.
- `static opcion(m: MotorTurno, op: String) -> Dictionary` — Una de las opciones para la silla del Presidente ({} si no existe).
- `static reproducir(m: MotorTurno, nom: Nombramientos, ent: Dictionary) -> void` — Replay de una entrada quina_tc.

## `Sintonia` (`sim/sintonia.gd`)

- `animo_partido() -> float` — -1..1: satisfacción de tu propio partido (o la cohesión si no está en la coalición).
- `animo_sector() -> float` — -1..1: satisfacción media de los aliados, pesada por su afinidad ideológica contigo (0 sin aliados).
- `efecto() -> float` — Puntos de aprobación nacional que suma (o resta) la sintonía esta semana.
- `amanecer() -> void` — Paso 1 (gobierno): aplica la sintonía y la anota en los motivos de la semana.

## `SistemasR8` (`sim/sistemas_r8.gd`)

- `cfg() -> Dictionary` — Sección sistemas_r8 de leyes.json (TC, combinaciones, castigos, vecinos, empresas).
- `regla_legal(clave: String) -> float` — Lo que MotorLegal suma a una regla: reformas, habilidades y tecnologías, más la preparación vigente ante el TC.
- `semanas_tc(accion: String) -> int` — Semanas que le quedan a una preparación vigente (0 si no hay).
- `costo_tc(accion: String) -> Dictionary` — Costo de la preparación hoy: {movimientos, capital, fiscal, cohesion}. Negociar cuesta menos con el nodo «Mesa de coalición».
- `verificar_tc(accion: String) -> Dictionary` — ¿Se puede preparar ahora? {ok, costo} o {ok:false, razon}.
- `preparar_tc(accion: String) -> Dictionary` — Encarga el informe en derecho o negocia con la oposición. {ok, semanas} o {ok:false, razon} sin cambiar nada.
- `cae_tc() -> void` — §R12: el Tribunal Constitucional derribó una ley del gobierno: cuesta capital (tc › capital_perdido_si_cae) y aprobación
- `blindar_tc() -> void` — Bala «nombramiento»: el TC queda más favorable el resto del mandato.
- `frenar_crisis() -> int` — Bala «estado de excepción»: quita los ecos negativos que la sala de crisis cobra cada semana. Devuelve cuántos quitó.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo r8.
- `amanecer() -> void` — Paso semanal: aplica comercio, vecinos y empresas antes del turno.

## `SucesionCarrera` (`sim/sucesion_carrera.gd`)

- `static sector_propio(m: MotorTurno) -> bool` — ¿Gobierna tu sector después de tu mandato completo? Sí sobre el umbral alto, no bajo el reñido; entre ambos decide la semilla, más
- `static rompe(m: MotorTurno) -> bool` — ¿Seguir la carrera ahora es romper con tu sector? (mandato completo sin reelección y tu sector sigue gobernando). En un gobierno de
- `static al_continuar(m: MotorTurno, con_fecha: bool) -> void` — Lo llama MotorMandato.continuar_carrera antes de abrir el periodo: con la regla nueva, deja el reloj listo para saltar al cerrar la
- `static activa(m: MotorTurno) -> bool` — ¿Esta carrera sigue con las reglas de §R22? (la entrada «continuar» llevó «fecha»; un guardado anterior no).
- `static saltar(m: MotorTurno) -> int` — Lo llama MotorMandato.cerrar_oposicion: calcula el salto y, si lo hay, deja el aviso de los años que pasan para la primera semana de
- `static aviso(m: MotorTurno) -> Dictionary` — Aviso de la primera semana de la campaña tras un salto (o de su etapa previa corta, si la hay): {texto, n, anio}, con texto la plantilla de leyes.json › sucesion › textos
- `static salto(m: MotorTurno, dias_oposicion: int = -1) -> int` — Días que salta el reloj al cerrar la oposición, para que la campaña parta 8 semanas antes de la primera vuelta que toca (en múltiplos de
- `static primera_vuelta(anio: int) -> float` — Unix de la primera vuelta presidencial de ese año: el tercer domingo de noviembre (Constitución, art. 26; 16-nov-2025, 20-nov-2033).

## `SuspensionAcuerdos` (`sim/suspension_acuerdos.gd`)

- `static cfg(ac: MotorAcuerdos) -> Dictionary` — Las cifras, en leyes.json › acuerdos › suspension; vacías (nada se suspende) en una partida empezada antes de esta regla.
- `static activa(ac: MotorAcuerdos) -> bool` — ¿Hoy los acuerdos se pueden suspender? No en otra época ni en una partida de antes de la regla.
- `static situacion(ac: MotorAcuerdos, id: String) -> Dictionary` — {} si está normal; si no {f, t, propia, resp}.
- `static suspendido(ac: MotorAcuerdos, id: String) -> bool` — ¿Hoy no rige, porque lo suspendieron o porque lo dejaste?
- `static caida(ac: MotorAcuerdos, id: String, extra: float = 0.0, con: Array = []) -> float` — Cuántos puntos bajó la relación media con sus socios desde la de siempre (negativo si mejoró). `extra`: si además se moviera eso (con
- `static regiones_de(ac: MotorAcuerdos, id: String) -> Dictionary` — {gana: regiones que venden a esos países, cede: regiones cuyos productores compiten con ellos}, según su perfil productivo.
- `static golpe(ac: MotorAcuerdos, id: String) -> float` — Puntos de aprobación que pierde cada región que vende a esos países si el acuerdo se cae.
- `static al_firmar(ac: MotorAcuerdos, id: String) -> void` — Un acuerdo nuevo entra en vigor: lo celebran las regiones que le venden y lo resienten las que compiten.
- `static peso_suspendido(ac: MotorAcuerdos) -> float` — Peso de los acuerdos reales suspendidos: lo que la economía de partida ya traía y hoy falta.
- `static semana(ac: MotorAcuerdos) -> void` — Cada `cada_semanas` de gobierno: avisos nuevos, suspensiones que vencen y acuerdos que vuelven. Solo mira los países cuya relación se movió.
- `static opciones(ac: MotorAcuerdos, id: String) -> Array` — Las respuestas que hoy tienen sentido: «no ceder» solo mientras es un aviso.
- `static verificar(ac: MotorAcuerdos, accion: String, id: String, op: String = "") -> Dictionary` — ¿Se puede responder a la tensión («responder», con opción) o dejar el acuerdo («dejar»)? {ok} o {ok: false, razon}.
- `static prever(ac: MotorAcuerdos, id: String, op: String) -> Dictionary` — Qué pasaría al responder (solo lectura): lo que de verdad se movería hoy, con topes y rendimientos ya contados.
- `static prever_dejar(ac: MotorAcuerdos, id: String) -> Dictionary` — Lo mismo para retirarse por decisión propia.
- `static hacer(ac: MotorAcuerdos, accion: String, id: String, op: String = "") -> Dictionary` — Responde a una tensión o deja un acuerdo, y lo guarda para el replay. {ok, …} o {ok: false, razon} sin cambiar nada.
- `static aplicar(ac: MotorAcuerdos, accion: String, id: String, op: String) -> Dictionary` — Aplica una respuesta ya verificada (lo usan el botón y la repetición de partidas).

## `TablaCongreso` (`sim/tabla_congreso.gd`)

- `cfg() -> Dictionary` — leyes.json › tabla_congreso ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Hay tabla y comisiones? Solo en gobierno con la sección encendida.
- `estado() -> Dictionary` — Estado del módulo (solo lectura; {} si aún no empieza).
- `comision_de(categoria: String) -> Dictionary` — Comisión que estudia los proyectos de esa categoría (la de `comision_defecto` si ninguna la nombra).
- `presidencias() -> Array[Dictionary]` — Para la interfaz: [{id, nombre, bancada, sigla, gob}] en el orden de los datos (TablaVista).
- `hostilidad(bid: String, categoria: String) -> float` — 0 a 1: cuánto se opone la bancada que preside a un proyecto de esa categoría (0 si lo apoya o es del oficialismo).
- `recargo_de(cid: String, agenda: bool, ab: float = -1.0) -> float` — Recargo (fracción de cada cámara) que la tabla le pone hoy a un proyecto: informe, urgencia puesta desde la tabla y abuso de urgencias
- `abuso(sem: int = -1) -> float` — Recargo por abuso de urgencias: las usadas en las últimas `ventana` semanas por sobre las `libres`, con tope (`sem`: la semana, si ya se leyó).
- `urgencias_recientes(sem: int = -1) -> int` — Urgencias (suma o discusión inmediata) que pusiste en las últimas `abuso.ventana` semanas (`sem`: la semana, si ya se leyó).
- `amanecer() -> void` — Cada semana de gobierno: presidencias del año, proyectos que llegan a comisión, congelados que se liberan o se archivan y recargos.
- `sala() -> Array[Dictionary]` — Tabla de la semana (solo lectura; TablaVista): [{carta_id, titulo, urgencia, congelado, entra}].
- `cerrar_semana() -> Array[Dictionary]` — Cierre de la semana (lo llama MotorTurno): arma la tabla (congelados y los que no caben esperan una semana) y vota.
- `en_comision() -> Array[Dictionary]` — Proyectos en trámite con su comisión, informe y decisiones posibles (solo lectura; TablaVista).
- `recorte(cid: String) -> float` — Cuánto rinde menos el proyecto si aceptas las indicaciones de la bancada que preside su comisión.
- `verificar(accion: String, cid: String, b: String) -> Dictionary` — ¿Se puede hacer ahora? {ok} o {ok: false, razon}. «indicaciones» (cid) o «urgencia» (cid, b = suma | inmediata).
- `decidir(accion: String, cid: String, b: String = "") -> Dictionary` — Hace la acción y la registra («ext», módulo «tabla»). {ok, ...} o {ok: false, razon} sin cambiar nada.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «tabla».

## `TablaDecisiones` (`sim/tabla_decisiones.gd`)

- `static aplicar(t: TablaCongreso, accion: String, cid: String, b: String) -> Dictionary` — Aplica una decisión ya verificada («indicaciones» o «urgencia») y la anota en el registro; devuelve {ok, ...}.

## `TablaVista` (`sim/tabla_vista.gd`)

- `static presidencias(tb: TablaCongreso) -> Array[Dictionary]` — Para la interfaz: [{id, nombre, bancada, sigla, gob}] en el orden de los datos (vacío si aún no hay reparto).
- `static sala(tb: TablaCongreso) -> Array[Dictionary]` — Tabla de la semana (solo lectura): [{carta_id, titulo, urgencia, congelado, entra}] en el orden en que compiten por el cupo.
- `static en_comision(tb: TablaCongreso) -> Array[Dictionary]` — Para la interfaz y los bots: proyectos en trámite con su comisión: [{carta_id, titulo, comision, nombre_comision, bancada, sigla, gob,

## `TendenciaRedes` (`sim/tendencia_redes.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › redes › tendencia ({} si no existe: sin tendencia).
- `activa() -> bool` — ¿Hay tendencia? (datos encendidos, redes activas y etapa de gobierno).
- `st() -> Dictionary` — Estado de la tendencia (solo lectura; {} antes de la primera).
- `actual() -> Dictionary` — Tendencia de esta semana: {tipo, ref, cat, iso, reg, h, a} o {} si no hay.
- `respuesta() -> String` — Respuesta dada esta semana («» si aún no respondes).
- `anterior() -> Dictionary` — Cómo terminó la tendencia de la semana pasada: {tipo, ref, h, viral, resp, efectos} o {}.
- `tipo_cfg(tipo: String) -> Dictionary` — Ficha numérica de un tipo de tendencia ({} si no existe).
- `clase() -> String` — Clase de la tendencia actual: error, crisis, bulo, positivo o neutro («» sin tendencia).
- `prob_viral(resp: String = "-") -> float` — Probabilidad de volverse viral de la tendencia actual con la respuesta `resp` («-» = la que ya diste o ninguna).
- `efectos_viral(resp: String = "-") -> Array` — Efectos si se vuelve viral con la respuesta `resp`, ya con su tope: [{ind, delta[, alcance]}] (vista y resolución usan lo mismo).
- `verificar(resp: String) -> Dictionary` — ¿Se puede responder ahora? {ok} o {ok:false, razon}.
- `responder(resp: String) -> Dictionary` — Responde a la tendencia: aplica el costo inmediato de la respuesta y cambia su riesgo. {ok, prob, efectos} o {ok:false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «tendencia».
- `amanecer() -> void` — Al amanecer de gobierno: resuelve la tendencia de la semana anterior (¿se volvió viral?) y aplica sus efectos.
- `semana(_eventos: Array) -> void` — Arma la tendencia de la semana (llamada desde MotorRedes.foto, ya con los eventos de la semana en el registro).
- `sentimiento() -> int` — Ánimo de la conversación de −100 (furia) a 100 (celebración): el del tipo, corrido por la aprobación y por tu respuesta.
- `volumen() -> int` — Publicaciones de la tendencia en miles (ilustrativo; varía con la semana).
- `reacciones(n: int = 3) -> Array` — Cómo reaccionan los medios con periodista a la tendencia y a tu respuesta: [{medio, personaje, tono}] (el más crítico, el más afín y

## `TextoEs` (`sim/texto_es.gd`)

- `static contraer(t: String) -> String` — Contracciones del español en un texto ya armado. Idempotente.
- `static contraer_evento(e: Dictionary) -> void` — Aplica `contraer` al título y a la descripción de un evento de la semana (solo si cambian).
- `static recortar(t: String, n: int) -> String` — `t` en a lo más `n` letras: corta en el último espacio (nunca a mitad de palabra), sin dejar al final una preposición, un artículo

## `TextosPrensa` (`sim/textos_prensa.gd`)

- `static datos() -> Dictionary` — Contenido de data/prensa.json ({} si falta).
- `static datos_es() -> Dictionary` — data/prensa.json en español, sin la copia traducida: para textos que entran al estado de la partida (no cambian con el idioma).
- `static medio(id: String) -> Dictionary` — {nombre, linea, tipo, descripcion} del medio.
- `static nombre_medio(id: String) -> String` — Nombre del medio («El Vocero Nacional»).
- `static tono(t: String) -> String` — «A favor», «Neutral» o «En contra».
- `static ref(r: String) -> String` — Texto de una referencia: tal cual, el de data/prensa.json › refs si es una clave «@…», o una lista «A|B|C» unida como «A, B y C»
- `static lista(partes: Array) -> String` — «A», «A y B», «A, B y C» («and» en inglés): el último nombre va con la conjunción, los demás con coma.
- `static cifra(x: float, r: String = "") -> String` — Número con coma decimal (punto en inglés; un decimal si no es entero) y la unidad del indicador si la tiene.
- `static titular(t: Dictionary, estilo: String) -> String` — Titular de un medio: plantilla de su estilo (o la base) para el hecho y el tono, con la referencia y la cifra puestas.
- `static columna(c: Dictionary) -> Dictionary` — {titulo, cuerpo, tema} de una columna de opinión (vacío si no hay).
- `static encuestadora(id: String) -> Dictionary` — {nombre, metodo} de la encuestadora.
- `static tema(id: String) -> String` — Nombre del tema de las encuestas («Seguridad»).
- `static cadencia(n: int) -> String` — «semanal», «quincenal» o «mensual».
- `static tema_original(id: String) -> String` — Nombre del tema en el español de data/prensa.json, aunque el juego esté en otro idioma (lo que se guarda en el estado no cambia con el idioma).

## `TomaRazon` (`sim/toma_razon.gd`)

- `static cfg(m: MotorTurno) -> Dictionary` — leyes.json › instituciones › toma_razon ({} si no existe).
- `static perfil_contralor(m: MotorTurno) -> String` — «independiente», «cercano» o "" según el perfil del Contralor que nombraste (Jefaturas); "" si sigue el de siempre.
- `static factor_casos(m: MotorTurno) -> float` — Un Contralor cercano deja pasar más: los casos de corrupción por sorteo salen más seguido (1 si no).
- `static interceptar(m: MotorTurno, nom: Nombramientos, carta: Dictionary, escala: float, region: String) -> bool` — Lo llama MotorCartas antes de dictar una carta sin ley, propuesta ni obra: true si la Contraloría la representó (no rige aún).
- `static semana(m: MotorTurno, nom: Nombramientos, s: Dictionary, sem: int) -> void` — El reparo llega como evento la semana siguiente; vence sin respuesta (se corrige) o, corregido, rige cuando toca.
- `static verificar(nom: Nombramientos, evento_id: String, idx: int) -> Dictionary` — ¿Se puede responder el reparo con esa opción? {ok} o {ok:false, razon}.
- `static decidir(m: MotorTurno, nom: Nombramientos, idx: int) -> Dictionary` — Tu respuesta al reparo (ya verificada y registrada por NombramientosSenado.actuar).
- `static pendiente(nom: Nombramientos) -> Dictionary` — El reparo vigente (para la interfaz): {} si no hay.
- `static evento_pendiente(m: MotorTurno, nom: Nombramientos) -> Dictionary` — El reparo que espera tu respuesta, armado para la pestaña de instituciones ({} si no hay o ya respondiste).

## `TratadosExterior` (`sim/tratados_exterior.gd`)

- `cfg() -> Dictionary` — leyes.json › exterior › tratado (reglas comunes).
- `tratado(id: String) -> Dictionary` — Ficha de un tratado ({} si no existe).
- `lista(iso: String = "") -> Array` — Tratados (de un vecino, o todos) con su situación: [{…ficha, estado: "libre"|"negociando"|"vigente"|"fracaso"|"rechazado"}].
- `negociacion() -> Dictionary` — Negociación en curso ({id, ronda, fin, post, fallos}) o {}.
- `prob_ronda(post: String = "") -> float` — Probabilidad de cerrar la ronda en curso con la postura `post` («» = la elegida).
- `verificar(id: String) -> Dictionary` — ¿Se puede empezar a negociar el tratado? {ok} o {ok:false, razon}.
- `negociar(id: String) -> Dictionary` — Abre la negociación (primera ronda, postura «equilibrio»). {ok, fin} o {ok:false, razon} sin cambiar nada.
- `postura(post: String) -> Dictionary` — Cambia la postura de la ronda en curso. {ok} o {ok:false, razon}.
- `amanecer() -> void` — Cierra la ronda que vence: la postura aplica su efecto, la ronda resulta o no, y con todas cerradas vota el Congreso.
- `reproducir(ent: Dictionary) -> void` — Replay de las entradas «tratado» y «postura» del módulo «exterior».

## `TratoMinistros` (`sim/trato_ministros.gd`)

- `static cfg(m: MotorTurno, accion: String) -> Dictionary` — {lealtad, partido} de una acción: meta, subir, bajar, errores o acelerar ({} si la sección no existe).
- `static quien(m: MotorTurno, accion: String, cual: Variant = null) -> String` — Ministro que lo ejecuta ("" si no hay): el titular del sector de la meta o del índice, el de la carta de la obra, o quien peor ejecuta.
- `static aliado_de(m: MotorTurno, slot: String) -> String` — Partido de tu coalición que tiene ese ministerio como cuota ("" si ninguno).
- `static prever(m: MotorTurno, accion: String, cual: Variant = null) -> Dictionary` — Lo que de verdad cambiaría (solo lectura): {ministro, cartera, hoy, lealtad, aliado, partido}; {} si nadie lo ejecuta.
- `static aplicar(m: MotorTurno, accion: String, cual: Variant = null) -> Dictionary` — Aplica el cambio de trato de un movimiento ya pagado y devuelve lo que cambió (lo de prever).

## `TrazoLinea` (`sim/trazo_linea.gd`)

- `static radio(a: Vector2, b: Vector2, c: Vector2, esc: Vector2) -> float` — Radio en metros de la curva más amplia que cabe en el vértice b, usando hasta la mitad de cada lado; INF si va derecho.
- `static limpiar(tramos: Array[PackedVector2Array], mo: Dictionary, esc: Vector2) -> float` — Quita de cada tramo los quiebres que ese tipo no puede doblar, si cortar por ahí no lo aleja más de `corta_m` de la calle. Las
- `static curvar(tramos: Array[PackedVector2Array], mo: Dictionary, esc: Vector2) -> Dictionary` — El recorrido con sus curvas, pasando por las estaciones: {pts, km_tramos, km, cerradas: [{p, m, i: estación anterior}], radios}.
- `static minutos(kms: PackedFloat32Array, radios: PackedFloat32Array, ma: Dictionary) -> float` — Minutos de punta a punta. `ma`: {kmh: velocidad máxima, acel: m/s², parada_s, cruces_s: segundos por km en semáforos, lateral: m/s² que se

## `UmbralEleccion` (`sim/umbral_eleccion.gd`)

- `static de_ronda(m: MotorTurno, ronda: int = 0) -> float` — Umbral de la vuelta `ronda` (1 o 2); con 0, el de la vuelta que se juega ahora.
- `static gana(m: MotorTurno, voto: float, ronda: int = 0) -> bool` — ¿El voto `voto` gana esa vuelta (0: la que se juega ahora)? 1ª: llega al umbral del juego; 2ª: pasa del 50 %.
- `static vuelta(m: MotorTurno) -> int` — La vuelta contra la que se miden la encuesta y los avisos: la que se juega; en una partida empezada antes, siempre la primera.

## `UnidadFiscal` (`sim/unidad_fiscal.gd`)

- `static a_musd(leyes: Dictionary, puntos: float) -> float` — Millones de dólares (ilustrativos) que representan `puntos` del índice fiscal.
- `static a_pct_pib(leyes: Dictionary, puntos: float) -> float` — Porcentaje del PIB (ilustrativo) que representan `puntos` del índice fiscal.
- `static rotulo(leyes: Dictionary) -> String` — Rótulo que acompaña a toda cifra traducida («cifra ilustrativa»).
- `static texto(leyes: Dictionary, puntos: float) -> String` — «−3 de fiscal ≈ US$990 M (0,3 % del PIB; cifra ilustrativa)», con coma decimal y punto de miles, para la interfaz.

## `ValidarGuardado` (`sim/validar_guardado.gd`)

- `static partido_valido(p: Variant) -> bool` — true si el partido guardado tiene los indicadores y los tipos que usa el motor.
- `static entrada_valida(e: Variant) -> bool` — true si la entrada tiene un tipo conocido y las claves obligatorias de ese tipo con su tipo.
- `static guardado_valido(g: Variant) -> bool` — true si el guardado completo (versión, semilla, partido y entradas) tiene la forma esperada; se usa antes de reproducir.

## `VotoRegional` (`sim/voto_regional.gd`)

- `static ruido(semilla: int, ciclo: int, ronda: int, id: String, r: float) -> float` — eps_i de una región: uniforme en [−r, r] y fijo para esa semilla, ciclo, vuelta y región.
- `static calcular(regiones: Regiones, aprobacion_regional: Dictionary, desplazamiento: float, tope_min: float, tope_max: float, umbral: float, ruido_regional: float = 0.0, semilla: int = 0, ciclo: int = 1, ronda: int = 1, pisos: Dictionary = {}, mas_de: bool = true) -> Dictionary` — `mas_de`: en la 2ª vuelta se gana con más del umbral (en una partida de antes de ReglasGuardado.CONTENIDO bastaba con llegar), como en UmbralEleccion.gana.

## `VozBases` (`sim/voz_bases.gd`)

- `static calcular(v: VozRegional, s: Dictionary) -> PackedFloat64Array` — Relación de partida de los gobernadores en ejercicio y luego de los alcaldes (ver VozRegional.bases).

## `VozCiudadana` (`sim/voz_ciudadana.gd`)

- `cfg() -> Dictionary` — data/voz_ciudadana.json, dentro de leyes ({} si no existe: el módulo queda apagado).
- `estado() -> Dictionary` — Solo lectura; {} si todavía no hay.
- `activo() -> bool` — ¿Llegan cartas en esta partida? (en gobierno y con el calendario de hoy: no en los gobiernos de época)
- `azar(sal: String) -> float` — Azar propio de 0 a 1 con la semilla y `sal`.
- `palabra() -> float` — Tu palabra, de 0 a 100.
- `tramo() -> String` — «baja», «media» o «alta» según tu palabra.
- `ficha(t: String, id: String) -> Dictionary` — Los datos de una carta o contingencia.
- `abiertas() -> Array[Dictionary]` — Lo que espera respuesta, lo que vence antes primero: [{t, id, sem, vence, av, quedan, datos}].
- `compromisos() -> Array[Dictionary]` — Los compromisos vigentes: [{id, sem, vence, quedan, datos}].
- `opiniones() -> Array[Dictionary]` — Tus posturas a favor o en contra que todavía se pueden comparar con una carta: [{id, p, sem, cam, hace, datos}], la más nueva primero.
- `amanecer() -> void` — Cada semana de gobierno: vence lo que no respondiste, se comparan tus dichos con las cartas nuevas y, si toca, llega algo.
- `static nombre_limpio(t: String, largo: int) -> String` — El nombre que escribiste, sin espacios de más; «» si es vacío, muy largo o tiene signos que no van en un letrero.
- `revisar(accion: String, id: String, b: String = "") -> Dictionary` — ¿Se puede? {ok} o {ok: false, razon}. Acciones: resolver, comprometer, derivar, explicar (exigencia concreta), averiguar y elegir (carta
- `escribe_nombre() -> bool` — en el desafío de la semana no: el código que se comparte no lleva texto escrito por el jugador
- `actuar(accion: String, id: String, b: String = "") -> Dictionary` — Tu respuesta (ver revisar): {ok, r: resultado, k: opción, ciegas, nombre, pal: cuánto cambió tu palabra} o {ok: false, razon}.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta.
- `noticias() -> Array[Dictionary]` — Lo que pasó solo esta semana (compromisos, contradicciones, silencios) y todavía no abres.
- `leer() -> void` — La persona abrió el panel: las noticias dejan de contar.

## `VozCiudadanaLectura` (`sim/voz_ciudadana_lectura.gd`)

- `static sirve(m: MotorTurno, jugada: Dictionary, region_pedida: String) -> bool` — ¿Esta carta jugada llega al vecino que la pidió? Las nacionales, siempre; las regionales, solo si las jugaste en su región.
- `static a_la_vista(m: MotorTurno, f: Dictionary) -> bool` — ¿Puede llegar esta carta? Las que piden un tramo de la vitrina, solo con esa área en ese tramo (docs/VITRINA.md).
- `static contra(m: MotorTurno, carta_id: String) -> int` — Semanas desde que dijiste en público lo contrario de lo que hace esta carta; -1 si no te contradice.
- `static nombres(m: MotorTurno, region: String = "") -> Array[Dictionary]` — Los lugares con el nombre que propusiste o votaron los vecinos: todos o los de una región.
- `static contradicciones(m: MotorTurno) -> Array[Dictionary]` — Las veces que hiciste lo contrario de lo que habías dicho en este gobierno: [{titulo, dicho, hace, turno}].

## `VozNativo` (`sim/voz_nativo.gd`)

- `pase(v: VozRegional, ahora: int) -> bool` — = VozRegional._pase por la ruta nativa; false si no hay ruta nativa (sin binario, SIM_SIN_NATIVO=1 o datos que el núcleo no sabe

## `VozRegional` (`sim/voz_regional.gd`)

- `cfg() -> Dictionary` — Sección leyes.json › regiones_voz ({} si no existe: el módulo queda apagado).
- `activo() -> bool` — ¿Están encendidas las voces regionales (hay datos y sección activa en leyes.json)?
- `cargar(p_datos: Variant) -> void` — Lee data/regiones_voz.json y arma las fichas por región (después de cargar el elenco ampliado, del que toma cinco alcaldes).
- `bases(s: Dictionary) -> PackedFloat64Array` — Relación de partida (ver base) de los 16 gobernadores en ejercicio y luego de los 48 alcaldes.
- `st() -> Dictionary` — Estado guardado del módulo ({} hasta el primer pase de gobierno).
- `autoridad(id: String) -> Dictionary` — Ficha de datos de una autoridad (gobernador o alcalde) por id; {} si no existe.
- `gobernador(i: int) -> Dictionary` — Gobernador en ejercicio de la región i (titular o relevo).
- `relacion(id: String) -> float` — Relación (0 a 100) de una autoridad con el gobierno; antes del primer pase, la de partida.
- `base(f: Dictionary) -> float` — Relación de partida de una autoridad: afinidad ideológica de su partido con el tuyo, más el bono si su partido es de tu coalición.
- `aliado(partido: String) -> bool` — ¿El partido es el tuyo o uno de tu coalición?
- `animo(id: String) -> String` — Ánimo de la autoridad: «contento», «molesto», «preocupado» (aprobación de su región baja) o «neutral».
- `amanecer() -> void` — Amanecer de gobierno: cada `cada_semanas` semanas, el pase (trato, deriva, efectos, declaraciones y candidatos a evento).
- `cooperacion() -> Dictionary` — {región: fracción de velocidad extra de sus obras} (la lee MotorObras.avanzar; vacío antes del primer pase).
- `eventos_semana(ocurridos: Array) -> Array[Dictionary]` — Paso 2 del turno, con el cupo de la semana (sim/ritmo_eventos.gd): a lo más un evento de las voces regionales (VozRegionalEventos).
- `vencer() -> void` — Cada semana de gobierno, aunque no haya cupo: si nadie respondió a tiempo la decisión pendiente, vence (un desaire).
- `decidir(evento_id: String, idx: int) -> Dictionary` — Tu respuesta a un evento de una autoridad regional (ids «vrg_», desde MotorEventos.decidir).
- `reproducir(ent: Dictionary) -> void` — Replay de una entrada «ext» del módulo «voz».
- `reaccion(evento_id: String, idx: int) -> Dictionary` — Lo que dice la autoridad tras tu respuesta (mismo formato que AgendasElenco.reaccion; {} si no es un evento suyo).
- `vista(region: String) -> Dictionary` — Solo salida, para la ficha de la región: {gobernador, alcaldes[], declaraciones[], lugar}; {} si la región no tiene voces.

## `VozRegionalEventos` (`sim/voz_regional_eventos.gd`)

- `static contraer(t: String) -> String` — «de el Maule» -> «del Maule», «a el Biobío» -> «al Biobío» (los lugares con artículo van dentro de frases hechas).
- `lugar(i: int) -> String` — Cómo nombra la gente a la región i en una frase («el Maule», «la Región Metropolitana»).
- `ficha(id: String) -> Dictionary` — {id, nombre, rol, grupo, retrato, temperamento, partido, lugar, region} para la interfaz.
- `linea(id: String, situacion: String, sal: String, lugar_ya: String = "") -> String` — Una línea del banco de la autoridad (su temperamento o, si es del elenco, sus propias frases), elegida con la semilla y `sal`.
- `relevo(s: Dictionary) -> void` — Tras las regionales de la partida (estado.intermedias), el gobernador de cada región pasa a ser el de su bloque: con «oficialismo»
- `declarar(s: Dictionary, ahora: int) -> void` — Cuando la relación de una autoridad cambió al menos `cambio_min` desde su última declaración, deja una nueva (apoyo o crítica).
- `anotar(s: Dictionary, i: int, aut: String, situacion: String, ahora: int) -> void` — Agrega una declaración a la región i (las más recientes primero, hasta `max`).
- `candidatos(s: Dictionary, ahora: int) -> void` — Cola de eventos posibles hasta el próximo pase: crisis, protestas, pedidos y respaldos, cada grupo del más urgente al menos
- `semana(ocurridos: Array) -> Array[Dictionary]` — A lo más un evento por semana desde la cola del pase (ver el encabezado). Vence la decisión pendiente si pasó su plazo.
- `decidir(evento_id: String, idx: int) -> Dictionary` — Tu respuesta al evento pendiente: aplica la opción y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
- `reproducir(ent: Dictionary) -> void` — Replay de una respuesta.
- `reaccion(evento_id: String, idx: int) -> Dictionary` — Lo que dice la autoridad tras tu respuesta (la última resuelta): {quien, cargo, grupo, retrato, personaje, texto, emocion, gesto}; {} si no.
- `vista(region: String) -> Dictionary` — Para la ficha de la región: gobernador y alcaldes (ficha, relación, ánimo y lo que piden) y sus declaraciones recientes.
