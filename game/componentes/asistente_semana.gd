class_name AsistenteSemana
extends RefCounted
## Asistente de la semana (§FB, dueño 12-dic-2026: «un asistente que pueda ayudarte a resumir lo que tienes que hacer de la semana», «que los
## mensajes sean mas directos», «las consecuencias de las leyes debe verse en el dia a dia» y «cuando el fisco no tiene presupuestos los
## personajes deben buscar opciones ... siendo comentado por los personajes»). Al terminar los eventos de cada semana, la asistente de agenda
## resume en pocas frases lo que hay que hacer, lo que tus leyes hicieron y lo que viene; si la caja está en crisis habla Hacienda con opciones.
## Se apaga en Ajustes («Asistente de la semana»). Solo presentación: lee el motor y abre las pantallas de siempre.

const MAX_LINEAS := 5
const ARRIBA := 0.52  # fracción del alto donde quedan los pies de la asistente: la burbuja cae sobre el mapa, no sobre la mano
const VELO := 0.38  # velo más claro que el de los diálogos (0,74): la mano se ve detrás
static var _visto: String = ""  # «ciclo:semana» ya resumida en esta sesión (una vez por semana)


static func clave(motor: MotorTurno) -> String:
	return "%d:%d:%s" % [motor.estado.ciclo, motor.estado.turno_actual, motor.estado.etapa]


static func al_vaciar_cola(d: PantallaDia, libre: bool) -> void:
	## Lo llama PantallaDia cuando ya no quedan eventos por mostrar. Muestra el resumen una vez por semana (no en pruebas headless).
	if not libre or not Ajustes.asistente or DisplayServer.get_name() == "headless":
		return
	var k := clave(d.motor)
	if k == _visto or not MotorTurno.ETAPAS_JUEGO.has(d.motor.estado.etapa):
		return
	_visto = k
	abrir(d)


static func abrir(d: PantallaDia) -> DialogoPersonaje:
	## Abre el resumen de la semana (también desde el Despacho o las pruebas).
	var motor := d.motor
	var ops: Array = []
	for p in Pendientes.lista(motor).slice(0, 2):
		var pe := String(p["pestana"])
		ops.append({"texto": Idioma.t("Ir: ") + Idioma.t(String(p["texto"])), "detalle": Idioma.t("Lo dejaste pendiente esta semana."), "accion": func() -> void:
			if pe == "nacion":
				Despacho.ir_nacion(d, 2)
			elif pe == "dia_red":
				PanelDiaRed.abrir(d)
			elif pe == "imprevisto":
				PanelImprevisto.abrir(d)
			else:
				d._abrir_panel(pe)})
	ops.append({"texto": Idioma.t("Hablar con el equipo"), "detalle": Idioma.t("Despacho: cada área te dice lo suyo y te lleva a su menú."), "accion": func() -> void: Despacho.abrir(d)})
	ops.append({"texto": Idioma.t("A trabajar"), "detalle": Idioma.t("Cierra el resumen y vuelve al mapa."), "accion": func() -> void: pass})
	var dlg := DialogoPersonaje.abrir(d._capa, lineas(motor), ops)
	# §R13: la asistente habla de la mano y del mapa; su burbuja va sobre el mapa (los pies a media pantalla) con un velo más claro, para
	# que la mano y «Cambiar» se vean mientras los nombra, y se cierra si abres otro panel.
	dlg.set_meta("arriba", ARRIBA)
	dlg.set_meta("cerrar_al_cambiar_panel", true)
	(dlg.get_node("Velo") as ColorRect).color.a = VELO
	dlg.notification(Control.NOTIFICATION_RESIZED)  # ya está en el árbol y medido: recolocar con la meta nueva (si no, la burbuja queda abajo hasta otro cambio de tamaño)
	return dlg


static func cerrar_en(capa: Node) -> void:
	## Cierra el resumen de la semana si está abierto (PantallaDia lo llama al cambiar de panel).
	for c in capa.get_children():
		if c is DialogoPersonaje and c.has_meta("cerrar_al_cambiar_panel") and not c.is_queued_for_deletion():
			(c as DialogoPersonaje).cerrar()


static func lineas(motor: MotorTurno) -> Array:
	## Las frases del resumen, en orden de importancia, con su personaje. Siempre al menos una.
	var e := motor.estado
	var out: Array = []
	var promesas := 0
	var prom := ManoUI.promesas_pendientes(motor)
	for c in e.mano:
		promesas += 1 if prom.has(String(c["id"])) else 0
	var semana := Idioma.t("Semana %d") % e.turno_actual
	var mano := Idioma.t("tienes %s y %s en la mano") % [Tema.cuantos(e.pa_actual, "movimiento", "movimientos"), Tema.cuantos(e.mano.size(), "carta", "cartas")]
	var abre := "%s: %s%s." % [semana, mano, Idioma.t(", %d con estrella cumplen promesas de campaña") % promesas if promesas > 0 else ""]
	out.append(Elenco.linea("asistente", VozEscrita.adornar("elenco:asistente", abre, motor.eventos.semana_abs())))  # con su voz (15-dic-2026)
	var sug := SugerenciaCarta.texto(motor)  # #79: primera semana guiada, la carta marcada en verde en la mano; va segunda (antes que las rondas 14 a 17)
	if sug != "":
		out.append(Elenco.linea("asistente", sug))
	var cuenta := DiscursosUI.linea_resueltos(motor) if e.etapa == "gobierno" else ""  # ronda 14: lo anunciado en la Cuenta Pública se cobra
	if cuenta != "":
		out.append(Elenco.linea("vocera", cuenta))
	var r16 := AvisosPartidoBanco.linea(motor)  # ronda 16: facciones de tu partido y Banco Central
	if not r16.is_empty():
		out.append(r16)
	var r17 := AvisosTabla.linea(motor)  # ronda 17: comisiones, glosas, urgencias y foco de la semana
	if not r17.is_empty():
		out.append(r17)
	var ten := PanelTension.linea(motor)  # un acuerdo comercial por suspenderse (n.º 38)
	if not ten.is_empty():
		out.append(ten)
	var ind := PanelIndulto.linea(motor)  # §IN: llegó una carpeta de indulto, vence o hay noticias de una cerrada
	if not ind.is_empty():
		out.append(ind)
	var dia := PanelDiaRed.linea(motor)  # un día difícil en una de tus líneas: hay que responder esta semana
	if not dia.is_empty():
		out.append(dia)
	var imp := PanelImprevisto.linea(motor)  # la obra de una de tus líneas está detenida
	if not imp.is_empty():
		out.append(imp)
	var ciu := PanelCiudadanos.linea(motor)  # §VC: una carta nueva, una que vence o algo que pasó con lo que dijiste
	if not ciu.is_empty():
		out.append(ciu)
	var r18 := NocheTextos.linea_asistente(motor)  # ronda 18: La Moneda de noche (secuela de hoy o quién te busca esta noche)
	if not r18.is_empty():
		out.append(r18)
	var pend := Pendientes.lista(motor)
	if not pend.is_empty():
		var t: Array[String] = []
		for p in pend.slice(0, 3):
			t.append(Idioma.t(String(p["texto"])))
		out.append(Elenco.linea("asistente", Idioma.t("Te queda por hacer: %s.") % ", ".join(t)))
	var obras := ObrasVista.linea(motor)  # ronda 12: lo que avanzó o se inauguró en las obras esta semana
	if obras != "":
		out.append(Elenco.linea("asistente", obras))
	out.append_array(Hitos.linea_asistente(motor))  # #37: «Próximo hito: faltan N semanas para…»
	var hecho := carta_por_hecho(motor)
	if hecho != "":
		out.append(Elenco.linea("jefe_gabinete", VozEscrita.adornar("elenco:jefe_gabinete", hecho, motor.eventos.semana_abs())))
	var leyes := consecuencias(motor)
	if leyes != "":
		out.append(Elenco.linea("vocera", leyes))
	if e.etapa == "gobierno":
		var fis := e.ind("fiscal")
		if fis < float(motor.catalogo_leyes["dinamica"]["fiscal_critico"]):
			out.append(Elenco.linea("hacienda", sin_caja(motor), Despacho.nombre_ministro(motor, "hacienda")))
		var fondo := fondo_semana(motor)
		if fondo != "":
			out.append(Elenco.linea("hacienda", fondo, Despacho.nombre_ministro(motor, "hacienda")))
		var cola: Array[String] = motor.mod.cola_empresas.ultimos
		if not cola.is_empty():
			out.append(Elenco.linea("empresas", Idioma.t("De la cola de empresas: %s") % " ".join(cola.slice(0, 2))))
	return out.slice(0, MAX_LINEAS)


static func carta_por_hecho(motor: MotorTurno) -> String:
	## §FB: el hecho de esta semana que trajo una carta para responderlo («Por el terremoto viene a tu mano …»).
	var e := motor.estado
	for i in range(e.registro_acciones.size() - 1, -1, -1):
		var a: Dictionary = e.registro_acciones[i]
		if int(a["turno"]) != e.turno_actual:
			break
		if String(a["tipo"]) == "carta_por_hecho":
			return String(motor.catalogo_leyes["hechos_cartas"]["texto"]) % [String(a["detalle"]["titulo_evento"]), String(a["detalle"]["titulo"])]
	return ""


static func consecuencias(motor: MotorTurno) -> String:
	## §FB: lo que tus leyes y cartas están haciendo en el día a día: cambios de la semana con causa, recaudación permanente y efectos que vienen.
	var e := motor.estado
	var partes: Array[String] = []
	for f in motor.motivos_semana():
		var causa := Idioma.t(String(f["causa"]))
		if causa.begins_with("carta") or causa.contains("ley") or causa.contains("subsidio"):
			partes.append(Idioma.t("%s %s por %s") % [CartaUI._nombre_ind(String(f["ind"])).to_lower(), Tema.dec_signo(float(f["delta"])), causa])
	var rec: float = motor.economia.recaudacion_semanal() if e.etapa == "gobierno" else 0.0
	if rec > 0.0:
		partes.append(Idioma.t("tus leyes de recaudación suman %s a la caja cada semana") % Tema.dec_signo(rec, 2))
	var prox := proximo_efecto(motor)
	if prox != "":
		partes.append(prox)
	if partes.is_empty():
		return ""
	return Idioma.t("Lo que hicieron tus decisiones: %s.") % "; ".join(partes.slice(0, 3))


static func proximo_efecto(motor: MotorTurno) -> String:
	## El efecto a futuro más cercano de una carta o ley ya vigente ("" si no hay).
	var ahora := motor.eventos.semana_abs()
	var mejor: Dictionary = {}
	for p in motor.estado.pendientes:
		if String(p.get("tipo", "")) == "efecto" and bool(p.get("carta", false)) and (mejor.is_empty() or int(p["semana"]) < int(mejor["semana"])):
			mejor = p
	if mejor.is_empty():
		return ""
	var c: Dictionary = motor._cartas_por_id.get(String(mejor["origen"]), {})
	var faltan := maxi(0, int(mejor["semana"]) - ahora)
	return Idioma.t("en %s llega el efecto de «%s»") % [Tema.cuantos(faltan, "semana", "semanas"), String(c.get("titulo", mejor["origen"]))]


static func fondo_semana(motor: MotorTurno) -> String:
	## Lo que hizo el FEES esta semana ("" si nada).
	var f := motor.mod.fondo.resumen()
	if not bool(f.get("activo", false)):
		return ""
	if float(f["ultimo_rescate"]) > 0.0:
		return Idioma.t("El FEES repuso %s a la caja para sacarla de la crisis. Le quedan %s.") % [Tema.dec(float(f["ultimo_rescate"]), 1), Tema.dec(float(f["monto"]), 1)]
	if float(f["ultimo_deposito"]) > 0.0:
		return Idioma.t("La caja llegó al máximo: guardamos %s de superávit en el FEES, que ya tiene %s y rinde cada semana.") % [Tema.dec(float(f["ultimo_deposito"]), 1), Tema.dec(float(f["monto"]), 1)]
	return ""


static func sin_caja(motor: MotorTurno) -> String:
	## §FB: con la caja en crisis, Hacienda busca opciones (y avisa que llegarán menos cartas de gasto).
	var f := motor.mod.fondo.resumen()
	var opciones: Array[String] = []
	if float(f.get("monto", 0.0)) > 0.0:
		opciones.append(Idioma.t("el FEES repone la caja solo si baja de %s") % Tema.dec(float(f["rescate_bajo"]), 0))
	opciones.append(Idioma.t("subir un impuesto en Hacienda"))
	opciones.append(Idioma.t("retirar más utilidades de las empresas del Estado"))
	opciones.append(Idioma.t("recortar un subsidio flexible"))
	var sc: Dictionary = motor.catalogo_leyes["mano"].get("sin_caja", {})
	var menos := Idioma.t(" Mientras tanto te llegarán menos cartas de gasto.") if not sc.is_empty() else ""
	return Idioma.t("No hay plata para gastar. Opciones: %s.%s") % [", ".join(opciones), menos]
