class_name ModulosExtra
extends RefCounted
## Sub-motores añadidos después del núcleo (campaña activa y los que vengan): viven aquí para no hacer crecer MotorTurno, que tiene tope de
## líneas. Cada uno guarda una referencia débil al motor y su estado va en estado.extra[<clave>].

var campana: MotorCampana
var mundo: MotorMundo
var diplomacia: MotorDiplomacia
var instituciones: MotorInstituciones
var ajustes: MotorAjustes
var canje: MotorCanjePromesa  # «Empujar una promesa» (P07-06)
var ley_presupuestos: MotorLeyPresupuestos  # Ley de Presupuestos anual (sistemas v3, G)
var debate_lp: DebatePresupuestos  # reparto por partidas y debate de la Ley de Presupuestos (V3-26 y V3-27)
var trucos: MotorTrucos  # consola de trucos escondida (P07-01)
var logros: MotorLogros  # logros con bono de aprobación (P07-02)
var sintonia: Sintonia  # aprobación ligada a partido y sector (P07-07)
var voceria: MotorVoceria  # vocería de gobierno (P07-03)
var consultas: MotorConsultas  # ministros que consultan (P07-05)
var avisos: AvisosAsesores  # asesores que avisan (P07-04)
var veto: MotorVeto  # veto presidencial a mociones del Congreso
var empresas: MotorEmpresas  # empresas del Estado (V3-04)
var subsidios: MotorSubsidios  # gasto permanente en subsidios (sistemas v3, E)
var acuerdos: MotorAcuerdos  # acuerdos comerciales y TLC (V3-13, V3-14, P07-08)
var tecnologias: MotorTecnologias  # investigación de tecnologías (sistemas v3, B)
var habilidad: MotorHabilidades  # puntos de habilidad (sistemas v3, C)
var maestria: HabilidadMaestria  # §R14: habilidad oculta y poderes del árbol de habilidades
var personaje: MotorPersonaje  # personaje del jugador (sistemas v3, A)
var evolucion: EvolucionPersonaje  # evolución del personaje en la carrera (V3-23)
var actores: MotorActores  # consecuencias del marco de actores (PR-24)
var previa: EtapaPrevia  # etapa previa a la campaña e inscripción de candidaturas (§DZ)
var adp: MotorAdp  # nombramientos de la Alta Dirección Pública (§DS)
var vecinas: EleccionesVecinas  # elecciones de Argentina, Perú y Bolivia (§EE)
var remocion: MotorRemocion  # remoción de cargos con reglas reales (§EG)
var nom: Nombramientos  # quina de la Corte Suprema para la Suprema y el Fiscal Nacional (§IN)
var partido: PartidoEstructura  # directiva, militancia, cabezas de lista y aporte por voto (§EB)
var personal: PartidoPersonal  # organigrama y currículum de los primeros empleados del partido (§R12-estructura)
var fondo: FondoEstabilizacion  # superávit guardado en el FEES (§FB)
var exigencia: ExigenciaGobierno  # ciclo y choques económicos, recortes obligados, crisis de deuda, ahorro en el FEES y reglas por dificultad (§R7)
var cola_empresas: ColaEmpresas  # cola de decisiones de las empresas del Estado (§FB)
var construccion: ConstruccionEstatal  # constructoras del Estado que aceleran las obras (§FB)
var agendas: AgendasElenco  # agendas del elenco ampliado que generan eventos (14-dic-2026)
var profundidad: ProfundidadPersonajes  # fichas, ánimo, memoria y arcos de ministros, asesores y elenco (14-dic-2026)
var crisis_gab: CrisisGabinete  # crisis y cambios de gabinete con entrevistas a candidatos (14-dic-2026)
var choques: ChoquesMinistros  # choques entre ministros y presión de la aprobación baja sobre su lealtad (16-dic-2026)
var movil: Movilizaciones  # gremios que se movilizan cuando una ley los golpea: marcha, paro y paro nacional (r13, 16-dic-2026)
var casos: CasosCorrupcion  # casos de corrupción con decisión: defender, sacar o investigar (r13, 16-dic-2026)
var prensa: MotorPrensa  # titulares semanales de medios con línea editorial y encuestadoras (14-dic-2026)
var medios: MediosAccion  # réplicas, filtraciones y avisaje estatal con cada medio (24-dic-2026)
var voz: VozRegional  # gobernadores y alcaldes con voz propia (14-dic-2026)
var cadena: CadenaNacional  # cadena nacional: tema, tono y cierre (14-dic-2026)
var debate: DebateTelevisado  # debates televisados en campaña y gobierno (14-dic-2026)
var cuenta: CuentaPublica  # Cuenta Pública con anuncios concretos que se recuerdan (ronda 13, 16-dic-2026)
var punto: PuntoPrensa  # punto de prensa con preguntas de periodistas y riesgo de frase viral (ronda 13, 16-dic-2026)
var delegados: DelegadosPresidenciales  # delegados presidenciales regionales que nombras (15-dic-2026)
var encargos: EncargosMinistros  # encargos propios de cada ministro, solo por delegación (26-dic-2026)
var autoridades: AutoridadesEstado  # jefes de instituciones que reaccionan a tus acciones (15-dic-2026)
var ejecucion_lp: EjecucionPresupuesto  # consecuencias del reparto de la Ley de Presupuestos en ministros, regiones y el año (15-dic-2026)
var sala: SalaCrisis  # sala de crisis: las primeras horas de terremotos, incendios, epidemias y estallidos (15-dic-2026)
var tendencia: TendenciaRedes  # tendencia del día del muro de redes (15-dic-2026)
var exterior: MotorExterior  # cumbres, tratados y tensiones con los vecinos (15-dic-2026)
var bancadas: Bancadas  # bancadas del Congreso y negociación de votos (15-dic-2026)
var tension: CoalicionTension  # ultimátums, rumbo, ruptura y reconciliación de la coalición (15-dic-2026)
var plebiscito: MotorPlebiscito  # plebiscitos con campaña y encuestas (15-dic-2026)
var giras: GirasRegionales  # giras regionales: apoyo local a cambio de semanas fuera de Santiago (16-dic-2026, r13)
var nemesis: RivalNemesis  # rival de oposición con nombre que crece con tus errores (16-dic-2026, r13)
var facc: FaccionesPartido  # facciones de tu partido: lealtad, demandas, díscolos en el Congreso y quiebres (r16, 22-dic-2026)
var bc: BancoCentral  # Banco Central autónomo: expectativas, tasa trimestral, presión, ancla fiscal y consejeros (r16, 22-dic-2026)
var tabla: TablaCongreso  # tabla de la sala con cupo, comisiones que congelan o informan, indicaciones y urgencias (r17, 22-dic-2026)
var glosas: GlosasPresupuesto  # glosas de la Ley de Presupuestos que piden las bancadas a cambio de votos (r17, 22-dic-2026)
var ecos: EcosMemoria  # consecuencias diferidas de las cartas que recuerdan las veces anteriores (r17, 22-dic-2026)
var expres: Expresidente  # «Después de La Moneda»: 8 trimestres de vida pública tras el mandato y qué ser al dejarla (§R21)
var foco: FocoSemana  # foco de la semana: el tema de la agenda en las semanas sin decisiones en pantalla (r17, 22-dic-2026)
var noche: NocheMoneda  # La Moneda de noche: escenas cortas y opcionales con tu familia, tu jefe de gabinete o un ministro (r18, 23-dic-2026)
var legitimidad: EscenarioLegitimidad  # legitimidad en vez de aprobación en los escenarios que la traen (R1-dictadura)
var medidor: EscenarioMedidor  # medidor de la época: polarización, rotativa, frente de guerra o garantías (ronda 2, épocas)
var campana_dec: CampanaDecisiones  # §R9: huella de campaña, rival, terreno con decisiones y apoyos de segunda vuelta
var ruta: HojaDeRuta  # §HR: hoja de ruta, metas de gobierno encadenadas (antes de las reglas: sus pasos son una fuente más)
var reglas: ReglasVigentes  # §R8: reglas que dejan reformas, habilidades y tecnologías
var sistemas: SistemasR8  # §R8: preparación ante el TC, combinaciones de cartas, comercio y vecinos
var indultos: Indultos  # carpetas de indulto (24-dic-2026, §IN)
var lineas: LineasLibres  # líneas de transporte trazadas desde cero, sin tope (27-dic-2026)
var ciudadanos: VozCiudadana  # cartas de vecinos y contingencias (24-dic-2026, §VC)
var metro: RedMetro  # pasajeros en las líneas que crea el jugador (26-dic-2026)
var imprevistos: ImprevistosObra  # hallazgos y vecinos en contra en la obra de esas líneas (27-dic-2026)
var estaciones: EstacionesIdentidad  # mural, comercio y acceso de cada estación de esas líneas (27-dic-2026)
var dias_red: DiasRed  # días difíciles en esas líneas (27-dic-2026)
var reeleccion: ReformaReeleccion  # §R19: la reforma de reelección como carta interactiva, su versión, la racha y el tope de mandatos
var opos_gob: OposicionGobierno  # oposición que actúa cuando gobiernas (23-dic-2026, §C5-2)
var vitrina: MotorVitrina  # deporte, ciencia y cultura que se notan (docs/VITRINA.md)
var sede: SedeJuegos  # ser sede de unos juegos desde Gestión › Vitrina (docs/VITRINA.md › «Ser sede»)
var indices: MotorIndices  # índices sociales con fuente oficial y foto de los indicadores por gobierno (docs/INDICES_SOCIALES.md)
var reg_idx := IndiceRegistro.new()  # índice por tipo del registro de acciones, para los lectores semanales (no es estado)


func _init(p_motor: MotorTurno) -> void:
	campana = MotorCampana.new(p_motor)
	mundo = MotorMundo.new(p_motor)
	diplomacia = MotorDiplomacia.new(p_motor)
	instituciones = MotorInstituciones.new(p_motor)
	ajustes = MotorAjustes.new(p_motor)
	ley_presupuestos = MotorLeyPresupuestos.new(p_motor)
	debate_lp = DebatePresupuestos.new(p_motor)
	trucos = MotorTrucos.new(p_motor)
	logros = MotorLogros.new(p_motor)
	sintonia = Sintonia.new(p_motor)
	voceria = MotorVoceria.new(p_motor)
	consultas = MotorConsultas.new(p_motor)
	avisos = AvisosAsesores.new(p_motor)
	veto = MotorVeto.new(p_motor)
	empresas = MotorEmpresas.new(p_motor)
	subsidios = MotorSubsidios.new(p_motor)
	tecnologias = MotorTecnologias.new(p_motor)
	canje = MotorCanjePromesa.new(p_motor)
	acuerdos = MotorAcuerdos.new(p_motor)
	habilidad = MotorHabilidades.new(p_motor)
	maestria = HabilidadMaestria.new(p_motor)
	personaje = MotorPersonaje.new(p_motor)
	evolucion = EvolucionPersonaje.new(p_motor)
	actores = MotorActores.new(p_motor)
	previa = EtapaPrevia.new(p_motor)
	adp = MotorAdp.new(p_motor)
	vecinas = EleccionesVecinas.new(p_motor)
	remocion = MotorRemocion.new(p_motor)
	nom = Nombramientos.new(p_motor)
	remocion.al_remover = nom.al_remover  # §IN: una remoción que prospera abre la vacante
	partido = PartidoEstructura.new(p_motor)
	personal = PartidoPersonal.new(p_motor)
	fondo = FondoEstabilizacion.new(p_motor)
	exigencia = ExigenciaGobierno.new(p_motor)
	cola_empresas = ColaEmpresas.new(p_motor)
	construccion = ConstruccionEstatal.new(p_motor)
	agendas = AgendasElenco.new(p_motor)
	profundidad = ProfundidadPersonajes.new(p_motor)
	crisis_gab = CrisisGabinete.new(p_motor)
	choques = ChoquesMinistros.new(p_motor)
	movil = Movilizaciones.new(p_motor)
	casos = CasosCorrupcion.new(p_motor)
	prensa = MotorPrensa.new(p_motor)
	medios = MediosAccion.new(p_motor)
	voz = VozRegional.new(p_motor)
	cadena = CadenaNacional.new(p_motor)
	debate = DebateTelevisado.new(p_motor)
	cuenta = CuentaPublica.new(p_motor)
	punto = PuntoPrensa.new(p_motor)
	delegados = DelegadosPresidenciales.new(p_motor)
	encargos = EncargosMinistros.new(p_motor)
	autoridades = AutoridadesEstado.new(p_motor)
	ejecucion_lp = EjecucionPresupuesto.new(p_motor)
	sala = SalaCrisis.new(p_motor)
	tendencia = TendenciaRedes.new(p_motor)
	exterior = MotorExterior.new(p_motor)
	bancadas = Bancadas.new(p_motor)
	tension = CoalicionTension.new(p_motor)
	plebiscito = MotorPlebiscito.new(p_motor)
	giras = GirasRegionales.new(p_motor)
	nemesis = RivalNemesis.new(p_motor)
	facc = FaccionesPartido.new(p_motor)
	bc = BancoCentral.new(p_motor)
	tabla = TablaCongreso.new(p_motor)
	glosas = GlosasPresupuesto.new(p_motor)
	ecos = EcosMemoria.new(p_motor)
	foco = FocoSemana.new(p_motor)
	noche = NocheMoneda.new(p_motor)
	legitimidad = EscenarioLegitimidad.new(p_motor)
	medidor = EscenarioMedidor.new(p_motor)
	campana_dec = CampanaDecisiones.new(p_motor)
	ruta = HojaDeRuta.new(p_motor)
	reglas = ReglasVigentes.new(p_motor)
	sistemas = SistemasR8.new(p_motor)
	expres = Expresidente.new(p_motor)
	reeleccion = ReformaReeleccion.new(p_motor)
	opos_gob = OposicionGobierno.new(p_motor)
	indultos = Indultos.new(p_motor)
	ciudadanos = VozCiudadana.new(p_motor)
	lineas = LineasLibres.new(p_motor)
	metro = RedMetro.new(p_motor)
	dias_red = DiasRed.new(p_motor)
	imprevistos = ImprevistosObra.new(p_motor)
	estaciones = EstacionesIdentidad.new(p_motor)
	indices = MotorIndices.new(p_motor)
	vitrina = MotorVitrina.new(p_motor)
	sede = SedeJuegos.new(p_motor)
	p_motor.obras.bono = construccion.bono_obras  # §FB: las constructoras del Estado aceleran las obras
	p_motor.obras.coop = voz.cooperacion  # la relación con el gobernador acelera o frena las obras de su región
	reglas.enlazar()  # §R8: velocidad de obras por reformas
	p_motor.legal.reglas = sistemas.regla_legal


func amanecer_gobierno() -> void:
	## Final del amanecer: sintonía con partido y sector (P07-07) y logros (P07-02), consultas y gasto permanente en subsidios (V3-11), después del piso y de la luna de miel.
	medidor.amanecer()  # medidor de la época (solo escenarios que lo traen): decisiones, deriva, tramos y votación
	legitimidad.amanecer()  # presiones de la semana sobre la legitimidad (solo escenarios que la traen; antes de la sintonía y los logros)
	sintonia.amanecer()
	logros.amanecer()
	consultas.amanecer()
	veto.amanecer()
	cola_empresas.amanecer()  # §FB: antes del aporte del periodo, para que una decisión en cola ya cuente
	empresas.amanecer()
	fondo.amanecer()
	exigencia.amanecer()  # §R7: después del FEES (su rescate ya ocurrió) y antes de los subsidios
	subsidios.amanecer()
	acuerdos.amanecer()
	tecnologias.amanecer()
	debate_lp.amanecer()
	ejecucion_lp.amanecer()  # año de ejecución de la última Ley de Presupuestos: deriva de los sectores
	habilidad.amanecer()
	personaje.amanecer()
	evolucion.amanecer()
	actores.amanecer()
	adp.amanecer()
	remocion.amanecer()
	nom.amanecer()  # §IN: vacantes de quina, plazo vencido y lo que trae quien nombraste (después de la remoción, que puede abrir una)
	sala.amanecer()  # sala de crisis: cierra la de la semana pasada, ecos y sorteo (antes de la profundidad, que lee sus hechos)
	crisis_gab.amanecer()  # antes de la profundidad: los cambios de la semana pasada ya están en el registro
	giras.amanecer()  # gira regional en curso: otra semana fuera (un movimiento interno menos) o la vuelta con los pendientes
	choques.amanecer()  # después de la crisis (no se pelean durante un cambio) y antes de la profundidad (lee portazos y salidas)
	movil.amanecer()  # leyes de la semana pasada que golpean a un gremio y la movilización en curso
	voz.amanecer()  # voces regionales: pase cada pocas semanas (trato, efectos, delegados y cola de eventos)
	autoridades.amanecer()  # jefes de instituciones: lo nuevo del registro empuja sus agendas
	exterior.amanecer()  # tensiones con los vecinos, decisiones vencidas y rondas de tratados
	bc.amanecer()  # r16: gasto → expectativas → inflación; tasa del trimestre y consejeros (antes de las facciones, que leen lo que hiciste con él)
	facc.amanecer()  # r16: lealtad de las facciones de tu partido, demandas, quiebres y díscolos de la semana
	cuenta.amanecer()  # anuncios de la Cuenta Pública cumplidos, caídos o vencidos (solo si hay compromisos abiertos)
	tendencia.amanecer()  # ¿se volvió viral la tendencia de la semana pasada? (antes de la prensa, que la cuenta)
	profundidad.amanecer()  # al final: lee las acciones de la semana anterior y las de este amanecer
	casos.amanecer()  # después de la profundidad: no abre un caso sobre quien ya tiene abierto su arco de escándalo
	prensa.amanecer()  # después de la profundidad: la relación con los periodistas ya está al día
	medios.amanecer()  # después de la edición: desmentidos que salen a la luz y filtraciones
	foco.amanecer()  # r17: el foco de la semana pasada no fue lo que más preocupa: descuido que el rival aprovecha
	noche.amanecer()  # r18: secuelas de noches pasadas y la escena de esta noche (después de la profundidad, la crisis y los choques)
	nemesis.amanecer()  # el rival con nombre lee la semana pasada (después de la sala de crisis, los choques y la gira)
	bancadas.amanecer()  # obras prometidas a las bancadas que vencen (solo si hay)
	tabla.amanecer()  # r17: presidencias de comisión del año, proyectos que llegan a comisión, congelados y recargos
	plebiscito.amanecer()  # campaña plebiscitaria: el «Sí» se mueve, encuestas y votación (solo si hay)
	ruta.amanecer()  # §HR: el paso en curso avanza (o se pausa sin capital); al terminar, sus reglas entran desde esta misma semana
	reglas.amanecer()  # §R8: efectos semanales de las reglas vigentes
	sistemas.amanecer()  # §R8: combinaciones de cartas, comercio y vecinos
	indultos.amanecer()  # §IN: carpetas de indulto (plazo, epílogos y la carpeta nueva)
	ciudadanos.amanecer()  # §VC: cartas de vecinos, compromisos y opiniones
	metro.amanecer()  # pasajeros de tus líneas (solo si creaste alguna): aprobación de su región y caja
	estaciones.amanecer()  # la región celebra las estaciones con identidad que abren
	dias_red.amanecer()  # una falla, un clásico o un temporal en una de ellas
	imprevistos.amanecer()  # vasijas bajo la estación o un barrio en contra: la obra se detiene
	indices.amanecer()  # índices sociales: con la economía y los cuatro de arriba ya al día
	LegadoGobierno.amanecer(veto.m)  # §R15: aliados y enemigos de tu gobierno anterior, sus primeras semanas
	BitacoraLegado.amanecer(veto.m)  # informe del legado: foto de los indicadores cada pocas semanas
	RellenoGabinete.amanecer(veto.m)  # cuotas de capital devueltas al deshacer la «máxima eficacia»


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del guardado: la entrega al módulo que la registró.
	var mo := String(ent["modulo"])
	if mo == "mundo":
		mundo.reproducir(ent)
	elif mo == "dip":
		diplomacia.reproducir(ent)
	elif mo == "inst":
		instituciones.reproducir(ent)
	elif mo == "ajustes":
		ajustes.reproducir(ent)
	elif mo == "trucos":
		trucos.reproducir(ent)
	elif mo == "voceria":
		voceria.reproducir(ent)
	elif mo == "personaje":
		personaje.reproducir(ent)
	elif mo == "relleno":
		RellenoGabinete.reproducir(veto.m, ent)  # costo de la «máxima eficacia» del gabinete y su devolución en cuotas
	elif mo == "evolucion":
		evolucion.reproducir(ent)
	elif mo == "veto":
		veto.reproducir(ent)
	elif mo == "tec":
		tecnologias.reproducir(ent)
	elif mo == "lpd":
		debate_lp.reproducir(ent)
	elif mo == "habilidad":
		habilidad.reproducir(ent)
	elif mo == "reeleccion":
		reeleccion.reproducir(ent)
	elif mo == "consultas":
		consultas.reproducir(ent)
	elif mo == "empresas":
		empresas.reproducir(ent)
	elif mo == "subsidios":
		subsidios.reproducir(ent)
	elif mo == "acuerdos":
		acuerdos.reproducir(ent)
	elif mo == "remocion":
		remocion.reproducir(ent)
	elif mo == "personajes":
		profundidad.reproducir(ent)
	elif mo == Expresidente.MODULO:
		expres.reproducir(ent)
	elif mo == "crisis_gab":
		crisis_gab.reproducir(ent)
	elif mo == "choques":
		choques.reproducir(ent)
	elif mo == Movilizaciones.MODULO:
		movil.reproducir(ent)
	elif mo == CasosCorrupcion.MODULO:
		casos.reproducir(ent)
	elif mo == "voz":
		voz.reproducir(ent)
	elif mo == MediosAccion.MODULO:
		medios.reproducir(ent)
	elif mo == "cadena":
		cadena.reproducir(ent)
	elif mo == "debate":
		debate.reproducir(ent)
	elif mo == "cuenta":
		cuenta.reproducir(ent)
	elif mo == "punto":
		punto.reproducir(ent)
	elif mo == "deleg":
		delegados.reproducir(ent)
	elif mo == EncargosMinistros.MODULO:
		encargos.reproducir(ent)
	elif mo == "sala":
		sala.reproducir(ent)
	elif mo == SedeJuegos.ENTRADA:
		sede.reproducir(ent)
	elif mo == "tendencia":
		tendencia.reproducir(ent)
	elif mo == "exterior":
		exterior.reproducir(ent)
	elif mo == "bancadas":
		bancadas.reproducir(ent)
	elif mo == "coal":
		tension.reproducir(ent)
	elif mo == "pleb":
		plebiscito.reproducir(ent)
	elif mo == GirasRegionales.MODULO:
		giras.reproducir(ent)
	elif mo == PartidoPersonal.MODULO:
		personal.reproducir(ent)
	elif mo == FaccionesPartido.MODULO:
		facc.reproducir(ent)
	elif mo == BancoCentral.MODULO:
		bc.reproducir(ent)
	elif mo == TablaCongreso.MODULO:
		tabla.reproducir(ent)
	elif mo == GlosasPresupuesto.MODULO:
		glosas.reproducir(ent)
	elif mo == FocoSemana.MODULO:
		foco.reproducir(ent)
	elif mo == NocheMoneda.MODULO:
		noche.reproducir(ent)
	elif mo == CampanaDecisiones.MODULO:
		campana_dec.reproducir(ent)
	elif mo == HojaDeRuta.MODULO:
		ruta.reproducir(ent)
	elif mo == "r8":
		sistemas.reproducir(ent)
	elif mo == LegadoGobierno.MODULO:
		LegadoGobierno.reproducir(veto.m, ent)  # §R15: sello del legado
	elif mo == OposicionGobierno.MODULO:
		opos_gob.reproducir(ent)
	elif String(ent["modulo"]) == Indultos.MODULO:
		indultos.reproducir(ent)
	elif String(ent["modulo"]) == VozCiudadana.MODULO:
		ciudadanos.reproducir(ent)
	elif mo == LineasLibres.MODULO:
		lineas.reproducir(ent)
	elif mo == RedMetro.MODULO:
		metro.reproducir(ent)
	elif mo == DiasRed.MODULO:
		dias_red.reproducir(ent)
	elif mo == ImprevistosObra.MODULO:
		imprevistos.reproducir(ent)
	elif mo == EstacionesIdentidad.MODULO:
		estaciones.reproducir(ent)


func eventos_congreso() -> Array[Dictionary]:
	## Paso 2 (tienen fecha, no gastan fichas del ritmo): obras prometidas a las bancadas que vencieron y avisos del plebiscito.
	# §HR titulares de la hoja de ruta; medidor de la época; §R14 habilidad oculta revelada; §R9 decisiones de campaña; §R7 choques, recortes, deuda y aviso del legado
	var r: Array[Dictionary] = []
	for x: Array[Dictionary] in [bancadas.eventos_semana(), nom.eventos_semana(), plebiscito.eventos_semana(), medidor.eventos_semana(), campana_dec.eventos_semana(),
			exigencia.eventos_semana(), maestria.eventos_semana(), ruta.eventos_semana()]:
		if not x.is_empty():  # casi siempre todas vacías: no se suman listas
			r.append_array(x)
	return r
