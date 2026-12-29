class_name PantallaDia
extends Control
## Día de campaña/gobierno: mapa + mano + PA, con Comité, Congreso y Gabinete como paneles.

signal accion_hecha
signal terminado
signal transicion  # ganaste: falta nombrar el gabinete antes de la primera semana de gobierno

var motor: MotorTurno
var datos: Dictionary = {}
var geo: Dictionary = {}

var _sel: int = 0
var _raiz: VBoxContainer
var _nav: Control
var _nuevas: Array = []  # ids de cartas que entraron por reposición (se animan al pintar la mano)
var _lbl_mov: Label
var _riel: RielRegiones
var _badge: Label
var _region: String = ""
var _r: Dictionary = {}  # referencias de Barras
var _mapa: MapaChile
var _mano: ManoUI
var _lbl_corrector: RichTextLabel
var _btn_jugar: Button
var _confirmar_fin: bool = false
var _fiscal_bajo: bool = false  # la caja fiscal ya está bajo el umbral crítico (el aviso sale solo al cruzarlo)
var _mano_tocada: bool = false  # ya hay una carta elegida por toque (el siguiente toque sobre ella la juega)
var _btn_deleg: Button
var _zona_panel: Control
var _capa: Control
var _toast: Toast
var _cola_eventos: Array[Dictionary] = []
var reabrir: bool = false  # el día se rearmó por un cambio de formato: no repite los eventos ya vistos
var _panel_actual := "mapa"  # pestaña abierta: se reconstruye al terminar la semana para no mostrar datos viejos

var _horizontal := false  # el formato (Disposicion) y el alto con los que se armó el día: Main lo rearma si cambian
var _baja := false


func _ready() -> void:
	_horizontal = Disposicion.activa()
	_baja = Tema.pantalla_baja()
	var raiz := VBoxContainer.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_theme_constant_override("separation", 0)
	add_child(raiz)
	raiz.add_child(Barras.cabecera(_r))
	(_r["baul"] as Button).pressed.connect(_abrir_baul)
	raiz.add_child(CuerpoDia.construir(self))  # mapa, mano, Corrector, botones y zona de paneles (cuerpo_dia.gd)
	CabeceraGobierno.conectar_pildora(_r, motor, _avisar)  # tocar la píldora explica la luna de miel o las elecciones
	(_r["ev_cab"] as Control).gui_input.connect(func(ev: InputEvent) -> void:  # el evento del día, completo
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and String(_r["ev_cab"].text) != "":
			_avisar("%s · %s. %s" % [String(_r["ev_hora"].text).replace("• ", ""), _r["ev_titulo"].text, _r["ev_sub"].text]))
	Barras.conectar_ayudas(_r, _avisar); PanelPorQue.conectar(_r, func() -> Control: return _capa, func() -> MotorTurno: return motor)  # rayo: movimientos; chips: «¿Por qué pasó esto?»
	_raiz = raiz
	_nav = Barras.nav(_abrir_panel, false, "", Callable(), tr("Coalición") if motor.estado.etapa == "oposicion" else tr("Gestión"))
	raiz.add_child(_nav); DistintivosNav.comite(_nav, motor)  # sin Comité del Metro en las épocas anteriores a 1968
	_capa = Control.new()
	_capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_capa); TransicionVista.vigilar(self, _capa, raiz)  # lo que se abra o cierre encima pasa con un fundido
	_toast = Toast.new()
	_toast.ancla = _mano.get_parent()  # R1: cinta de una línea sobre la mano, fuera del mapa (detalle en el registro de la semana)
	_capa.add_child(_toast)
	if not Disposicion.activa():  # R2-interfaz: la asistente aparece sobre la mano (no sobre la lista de regiones) y nunca tapa el botón principal
		_capa.set_meta("ancla_aviso", _mano)
	_capa.set_meta("zona_principal", _btn_jugar)
	if not reabrir:
		_cola_eventos = DilemaEntrada.primero(motor.ultimos_eventos)
	_fiscal_bajo = motor.estado.ind("fiscal") < float(datos["leyes"]["dinamica"]["fiscal_critico"])  # el aviso fiscal solo sale al cruzar el umbral, no al armar la pantalla
	_refrescar()
	if not reabrir: _aviso_salto()  # §R22: al cargar una partida en esa semana (al pasar de semana lo da _terminar_turno)
	PrimeraVez.callar_paneles = Tutorial.debe_mostrar() and motor.estado.etapa in ["campana", "previa"] and motor.estado.turno_actual == 1  # §R9: el primer día, una sola guía
	if PrimeraVez.callar_paneles:
		var tut := Tutorial.new()
		AsistenteSemana._visto = AsistenteSemana.clave(motor)  # tras el tutorial no se repite el resumen de la misma semana (revisión 16-dic, F4)
		tut.leyes = motor.catalogo_leyes; tut.umbral = UmbralEleccion.de_ronda(motor, 1)
		tut.objetivos = [Barras.boton_nav(_nav, "congreso"), _mano, _r["pa"], Barras.boton_nav(_nav, "mapa"), _btn_jugar, _r["dia"]]  # un objetivo por paso de Tutorial.PASOS, en orden (#77; ronda 9)
		_capa.add_child(tut); tut.cerrado.connect(_siguiente_evento)  # los eventos esperan al tutorial (prueba 03-dic, punto 3)
	elif Tutorial.debe_mostrar("ayuda_gobierno") and motor.estado.etapa == "gobierno" and motor.estado.turno_actual == 1 and motor.estado.ciclo == 1:
		var ayuda := Tutorial.new()  # primer día de gobierno: delegar, agenda legislativa y ahorro (una sola vez)
		ayuda.pasos = Tutorial.PASOS_GOBIERNO
		ayuda.clave = "ayuda_gobierno"
		ayuda.leyes = motor.catalogo_leyes
		ayuda.objetivos = [Barras.boton_nav(_nav, "congreso"), _btn_deleg, Barras.boton_nav(_nav, "gabinete"), Barras.boton_nav(_nav, "congreso"), _r["pa"], _r["dia"], Barras.boton_nav(_nav, "mapa")]
		_capa.add_child(ayuda); ayuda.cerrado.connect(_siguiente_evento)
	else:
		_siguiente_evento()


# ------------------------------------------------------------------ estado -> UI
func _refrescar() -> void:
	var est := motor.estado
	var sem_camp := int(datos["leyes"]["hemiciclo"]["semanas_campana"]); var pv := motor.mod.previa  # la semana del partido (§ER) va antes de las electorales
	if est.etapa in ["campana", "previa"]:
		_r["dia"].text = (tr("Semana del partido") if pv.es_semana_partido() else tr("Etapa previa · Sem. %d/%d") % [est.turno_actual, pv.semanas()]) if est.etapa == "previa" else tr("Campaña · Sem. %d/%d") % [mini(est.turno_actual, sem_camp), sem_camp]
	elif est.etapa == "oposicion":
		_r["dia"].text = tr("Oposición · Sem. %d/%d") % [est.turno_actual, PreviaCiclos.semanas_oposicion(motor)]
	else:
		_r["dia"].text = tr("Semana %d") % est.turno_actual  # 1 turno = 1 semana (dueño, 7-dic-2026: «debería decir semanas no días»)
	_r["fecha"].text = Barras.fecha_texto(motor.catalogo_leyes, est.etapa, est.turno_actual, est.dia_actual, est.ciclo, est.dias_carrera, bool(est.partido.get("semana_partido", false)))
	var cri := Barras.crisis(est, datos["leyes"]["dinamica"])  # la cuenta regresiva reemplaza la fecha, en coral
	if not cri.is_empty():
		_r["fecha"].text = Idioma.t(String(cri["corto"]))
	_r["fecha"].add_theme_color_override("font_color", Tema.mal() if not cri.is_empty() else Tema.TEXTO_SUAVE); Barras.distintivos(_nav, motor)
	var pa_txt := ManoUI.texto_pastilla(est, int(motor.movimientos.ahorro_movimientos()["tope_efectivo"]))
	Movimiento.movimientos((_r["pa"] as Control).get_parent().get_parent(), _btn_jugar, est.pa_actual, _r["pa"].text != "" and _r["pa"].text != pa_txt)
	_r["pa"].text = pa_txt
	_lbl_mov.text = ManoUI.texto_movimientos(est)
	_r["capa"] = _capa  # lo que se abre encima: la variación de un chip tapado espera a que se vea
	Barras.pintar_chips(_r, est, float(datos["leyes"]["dinamica"]["fiscal_critico"]), UmbralEleccion.de_ronda(motor))
	var fiscal_bajo := est.etapa == "gobierno" and est.ind("fiscal") < float(datos["leyes"]["dinamica"]["fiscal_critico"])
	if fiscal_bajo and not _fiscal_bajo:
		_avisar("La caja fiscal cayó a zona crítica: baja tu aprobación cada semana hasta que se recupere. Toca para ver el presupuesto.", _abrir_panel.bind("gabinete"))
	_fiscal_bajo = fiscal_bajo; Desbloqueos.anunciar(motor, _avisar)  # §DW: «Nuevo: …»
	_r["baul"].visible = est.etapa == "gobierno"  # las balas de plata solo existen en el gobierno
	if est.etapa == "gobierno":
		CifraViva.contador(_r["baul_n"], motor.balas.usos_restantes(), _r["baul"])
	CabeceraGobierno.pintar_gobierno(_r, motor)  # luna de miel y piso ideológico en la cabecera
	_mapa.bastion = String(est.partido.get("region_bastion", ""))  # obras por tipo, propuestas, fiesta, nieve e incendios (§FB):
	CapasMapa.aplicar(_mapa, motor, Barras.fecha_iso(motor.catalogo_leyes, est.etapa, est.turno_actual, est.dia_actual, est.ciclo, est.dias_carrera, bool(est.partido.get("semana_partido", false))))
	Barras.actualizar_evento(_r, motor)
	_r["ev_cab"].text = "" if String(_r["ev_hora"].text).contains("SIN EVENTOS") else "· " + String(_r["ev_titulo"].text)  # tocarlo muestra el evento completo
	_actualizar_region()
	_pintar_mano()
	_actualizar_botones(); TextoAvance.refrescar(_nav, motor)  # el botón central de Nación dice los movimientos sin usar del motor


func _actualizar_region() -> void:
	PanelesDia.pintar_region(_r, motor, datos, _region); _mapa.seleccion = _region  # contorno y línea siguen a la región elegida
	_riel.huella = motor.mod.campana_dec.regional() if motor.estado.etapa == "campana" else {}; CapasPintura.pintar(_mapa, _riel, motor); _riel.pintar(motor.estado.aprobacion_regional, _region); _mapa.accessibility_description = CapasPintura.descripcion(motor, datos["regiones"])  # §R11
	_mapa.enlace = _riel.boton(_region)  # línea punteada región → su fila del riel


func _pintar_mano() -> void:
	var n := motor.estado.mano.size()
	_sel = clampi(_sel, 0, maxi(0, n - 1))
	if not _nuevas.is_empty():
		Feedback.sonar("carta")  # §R11: entran cartas nuevas a la mano
	_mano.pintar(motor, _sel, "", _nuevas); _nuevas = []  # la delegación va por PanelDelegar: aquí siempre sin ministro
	_lbl_corrector.text = LineaCarta.texto(motor, datos["leyes"], _sel)  # carta elegida: título, costo y Corrector (linea_carta.gd)


func _actualizar_botones() -> void:
	var est := motor.estado
	var n := est.mano.size()
	var elec := est.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"]))
	_btn_jugar.text = tr("Ir a las urnas") if elec else (tr("Terminar semana") if est.pa_actual > 0 else tr("Siguiente semana"))  # los disponibles se ven en la pastilla
	_btn_jugar.disabled = false
	var max_deleg := int(motor.catalogo_leyes["delegacion"]["max_por_turno"])
	_btn_deleg.disabled = est.etapa != "gobierno" or n == 0 or est.delegadas_turno >= max_deleg
	_btn_jugar.tooltip_text = AtajosDia.AYUDA if Disposicion.escritorio else ""
	_btn_deleg.tooltip_text = "Delegar la carta elegida en un ministro (suelta la carta aquí)"
	_badge.text = str(max_deleg - est.delegadas_turno) if est.etapa == "gobierno" else ""
	var b_re := _mapa.find_child("AccesoRedes", true, false) as Button  # globo con lo pendiente del muro (dueño, 16-dic-2026)
	if b_re != null: BotonPastilla.aviso(b_re, PanelRedes.pendientes(motor))


# ------------------------------------------------------------------ interacción
func _gesto_mano(pos: Vector2) -> void:
	if _btn_deleg.get_global_rect().has_point(pos):
		_delegar()
	elif pos.y <= _mano.get_global_rect().end.y:  # soltar hacia el mapa juega; soltar más abajo (fuera del ícono) cancela
		_jugar()


func _avanzar() -> void:
	## Botón del medio. Lo que no gastes se guarda hasta el tope (pedido del usuario del 27-nov-2026: «Los movimientos deben
	## poder guardar si no los use»), así que solo pide confirmar si alguno se perdería por el tope, o si vas a votar con pocas promesas (U3).
	var est := motor.estado
	var urnas := est.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"]))
	var minimo := int(datos["leyes"]["campana"]["min_promesas"])
	var ah := motor.movimientos.ahorro_movimientos()
	var pend := "" if urnas or int(ah["se_pierden"]) > 0 else Pendientes.resumen(motor)  # lo que quedó sin hacer (dueño, 8-dic-2026)
	if not _confirmar_fin and ((urnas and est.promesas_campana.size() < minimo) or (not urnas and int(ah["se_pierden"]) > 0) or pend != ""):
		_confirmar_fin = true
		_avisar(tr("Con menos de %d promesas serás intrascendente y perderás votos. Pulsa de nuevo para votar igual.") % minimo if urnas else pend if pend != "" else tr("Llegaste al tope de %d: se guardan %d y se pierden %d. Pulsa de nuevo para terminar la semana.") % [int(ah["tope_efectivo"]), int(ah["se_guardan"]), int(ah["se_pierden"])])
		return
	_confirmar_fin = false
	_terminar_turno(); PrimeraVez.si(_capa, "mec_ahorro", not urnas and int(ah["se_guardan"]) > 0)
	if not urnas and int(ah["se_guardan"]) > 0 and not Movimiento.activo():  # con animaciones lo dice el telón
		_avisar(tr("Se guardan %s para la próxima semana.") % Tema.cuantos(int(ah["se_guardan"]), "movimiento", "movimientos"))


func _unhandled_key_input(ev: InputEvent) -> void:
	AtajosDia.ejecutar(self, ev)  # escritorio: teclas para elegir, jugar, delegar y terminar la semana


func _on_carta(i: int) -> void:
	Feedback.sonar("toque")
	if i == _sel and _mano_tocada:  # tocar de nuevo la carta elegida la juega (respaldo del gesto de deslizar)
		_jugar()
		return
	_mano_tocada = true
	_sel = i
	_pintar_mano()
	_actualizar_botones(); PrimeraVez.panel(_capa, "mec_carta")  # R2-interfaz: la primera carta elegida explica cómo se juega


func _on_region(id: String) -> void:
	_region = id
	_actualizar_region()


func _jugar() -> void:
	var n_reg := motor.estado.registro_acciones.size()
	var antes := motor.estado.indicadores.duplicate()
	var vuelo := ManoVuelo.datos(motor, _sel, _mano)  # la carta elegida (y dónde está) antes de que salga de la mano
	if HojaReeleccion.interceptar(motor, String(vuelo.get("carta", {}).get("id", "")), _capa, _jugar): return  # §R19: la reforma pregunta qué reelección
	_mano_tocada = false; var r := motor.jugar_carta(_sel, "", _region)
	if not bool(r["ok"]):
		Feedback.sonar("error")
		_avisar(Razones.texto(r))
		return
	_leer_reposicion(n_reg)
	var cambios := BarrasConsecuencia.mostrar(_capa, antes, motor.estado.indicadores)  # consecuencia visible de la carta: barras grandes un momento (estilo Reigns) y resumen corto
	var msg := (tr("«%s» en marcha.") % String(vuelo["carta"].get("titulo", "")) if vuelo.has("carta") else tr("Carta jugada.")) if not r.get("previa", false) else tr("Lista de candidaturas preparada: +%s de voto y +%s de aprobación en la región (etapa previa).") % [Tema.dec(float(r["sube"])), Tema.dec(float(r.get("apr_region", 0.0)))]
	if r.get("promesa", false):
		var donde := ""  # sin región elegida la promesa reparte por igual entre todas
		for rg in datos["regiones"]:
			if rg["id"] == _region:
				donde = String(rg["nombre"])
		msg = AvisoTextos.promesa(donde, float(r["delta_aprobacion"]), cambios == "")  # R1: frase entera por caso; R2: sin cifra si las barras ya la muestran
	elif r.get("escandalo", false):
		msg = tr("Polémica ministerial: pierdes aprobación y capital.")
	elif r.get("propuesta") != null:
		msg = tr("Propuesta abierta en el Comité de Planificación.")
		_abrir_panel("comite")
	elif r.get("proyecto") != null:
		msg = tr("«%s» ingresó al Congreso: mira la votación en la pestaña Congreso.") % String(vuelo.get("carta", {}).get("titulo", "El proyecto"))
	elif r.get("corrector", {}).get("aplica", false):
		msg = tr("Versión viable aplicada (%s).") % Tema.pct_frac(float(r["corrector"]["ratio"]))
	var abre := ObrasVista.aviso_linea_real(motor, n_reg)  # Metro real: dice cuándo abre la línea (antes solo en la nota bajo el mapa)
	msg = abre if abre != "" and not r.get("promesa", false) else msg
	_avisar((msg if cambios == "" else msg + " " + cambios) + Barras.sufijo_carta(r))
	var color := Tema.mal() if bool(r.get("salio_mal", false)) or bool(r.get("escandalo", false)) else Tema.bien()
	ManoVuelo.lanzar(_capa, vuelo, _mapa, _region, color, func(destino: Vector2) -> void:
		Feedback.tras_jugar(_capa, r, cambios, _capa.get_global_transform().affine_inverse() * destino + Vector2(-40, -30))
		if bool(r.get("escandalo", false)):  # escándalo con peso: destello rojo, titular y chips que tiemblan
			GolpePrensa.mostrar(_capa, GolpePrensa.ministro_del_escandalo(motor, n_reg), [_r["chips"]["aprobacion"].get_parent().get_parent(), _r["chips"]["capital"].get_parent().get_parent()]))
	accion_hecha.emit(); _refrescar()


func _leer_reposicion(desde: int) -> void:
	## Si el motor repuso cartas (registro `reposicion`), la mano las anima al pintarse.
	for a in motor.estado.registro_acciones.slice(desde):
		if a["tipo"] == "reposicion":
			_nuevas = a["detalle"]["ids"]


func _delegar() -> void:
	if motor.estado.mano.is_empty():
		return
	var n_reg := motor.estado.registro_acciones.size(); PrimeraVez.panel(_capa, "mec_delegar")
	_capa.add_child(TransicionVista.subir(PanelDelegar.crear(motor, _sel, _region, func(r: Dictionary) -> void:
		if not bool(r["ok"]):
			_avisar(Razones.texto(r))
			return
		_leer_reposicion(n_reg)
		_avisar(AvisoPersonaje.delegacion(_capa, r))  # §FB: quién, qué carta y cuántas delegaciones quedan; #68: el ministro asiente o niega
		accion_hecha.emit()
		_refrescar())))


func _avisar(txt: String, destino: Callable = Callable()) -> void:
	_toast.mostrar(txt, destino)


func _aviso_salto() -> bool:
	var sa := SucesionCarrera.aviso(motor)  # §R22: {} si no es la primera semana tras un salto de calendario
	if not sa.is_empty(): _avisar(Idioma.t(String(sa["texto"])).replace("{n}", str(sa["n"])).replace("{anio}", str(sa["anio"])))
	return not sa.is_empty()


func _terminar_turno() -> void:
	Feedback.sonar("turno")
	var est := motor.estado
	var sem := int(datos["leyes"]["hemiciclo"]["semanas_campana"])
	if est.eleccion_pendiente(sem):
		_resolver_eleccion()
		return
	var antes := [String(_r["dia"].text), String(_r["fecha"].text)]
	var ind_antes := est.indicadores.duplicate()
	var guardados := int(motor.movimientos.ahorro_movimientos()["se_guardan"])
	var t0 := est.turno_actual; ObrasVista.foto_previa(motor)  # ronda 12: foto de las obras para contar lo que avanzan en la semana
	var nuevos := motor.terminar_turno()
	accion_hecha.emit()
	if _panel_actual != "mapa":
		_abrir_panel(_panel_actual)  # la pestaña abierta (Congreso, Comité…) se rehace con el estado de la semana nueva
	if est.etapa == "gobierno" and bool(LunaDeMiel.vista(est, motor.catalogo_leyes)["termina_ahora"]):
		_avisar(String(motor.catalogo_leyes["luna_de_miel"]["texto_fin"]) + tr(": desde ahora tu aprobación ya no tiene ese impulso."))
	if est.eleccion_pendiente(sem):
		_avisar("Termina la campaña: toca el botón de avanzar para ir a las urnas.")
	elif not MotorTurno.ETAPAS_JUEGO.has(est.etapa):
		terminado.emit()
		return
	_cola_eventos = OverlaysDia.eventos_de_votaciones(motor)
	var cri := Barras.crisis(est, datos["leyes"]["dinamica"])
	var corte := Barras.legado(est, datos["leyes"]["legado"])
	if _aviso_salto():  # §R22: la primera semana tras el salto cuenta los años que pasaron (27-dic: antes solo salía al rearmar la pantalla)
		pass
	elif not cri.is_empty():
		_avisar(String(cri["largo"]))
	elif not corte.is_empty() and int(corte["faltan"]) <= 4:  # se acerca el corte de legado: cuánto costarán las promesas pendientes
		_avisar(Idioma.t(String(corte["texto"])))
	elif PistasDia.pista(est) != "":  # mejoras #85 y #86: sin cartas 2 semanas o aprobación cayendo 3
		_avisar(PistasDia.pista(est))
	_cola_eventos.append_array(nuevos); _refrescar()
	var telon := func() -> void: TelonSemana.mostrar(_capa, antes, [String(_r["dia"].text), String(_r["fecha"].text)], ind_antes, est.indicadores, est.etapa == "oposicion", func() -> void: Inauguracion.mostrar(_capa, motor, func() -> void: Noticiero.mostrar(_capa, _cola_eventos, _siguiente_evento)), est.encuestas if est.etapa in ["campana", "oposicion"] else [], datos["regiones"], sem, motor.motivos_semana(),
			tr("Guardaste %s: esta semana tienes %d.") % [Tema.cuantos(guardados, "movimiento", "movimientos"), est.pa_actual] if guardados > 0 else "", guardados, ObrasVista.linea(motor))
	var ri := IntermediasUI.recien_resuelta(motor, t0)  # elecciones de mitad de mandato: primero la noche electoral, después el resumen de la semana
	if ri.is_empty(): telon.call()
	else: _capa.add_child(PantallaIntermedias.crear(motor, datos["regiones"], ri, telon, geo))


func _resolver_eleccion() -> void:
	var regional := motor.estado.aprobacion_regional.duplicate()  # el desglose es el de la jornada, antes del amanecer de gobierno
	var res := motor.resolver_eleccion_presidencial()
	if res["electo"] or res["balotaje"]:
		motor.iniciar_turno()  # mismo orden que la reproducción desde guardado
	accion_hecha.emit()
	_capa.add_child(PantallaEleccion.crear(motor, datos["regiones"], regional, res, func() -> void: PantallaCongresoElecto.tras_vuelta(_capa, motor, int(res["ronda"]), func() -> void:
		if res["electo"] or res["balotaje"]:
			_cola_eventos = DilemaEntrada.primero(motor.ultimos_eventos)
			_refrescar()
			var e := motor.estado  # cambio de mando al ganar: banda presidencial antes del primer día
			var seguir := func() -> void:
				if PanelGabinete.transicion_pendiente(motor):
					transicion.emit()
				else:
					_siguiente_evento()
			if res["electo"]: CambioMando.mostrar(_capa, Barras.fecha_texto(motor.catalogo_leyes, e.etapa, e.turno_actual, e.dia_actual, e.ciclo, e.dias_carrera, bool(e.partido.get("semana_partido", false))).substr(4), String(e.partido.get("nombre", "")), seguir, String(e.partido.get("duracion", "")) == "corta")
			else: _siguiente_evento()
		else:
			terminado.emit()), geo))


func _siguiente_evento() -> void:
	if _cola_eventos.is_empty() or Tutorial.abierto(_capa):  # con el tutorial abierto, esperan: su cierre llama de nuevo
		AsistenteSemana.al_vaciar_cola(self, _cola_eventos.is_empty() and not Tutorial.abierto(_capa)); return  # §FB: resumen de la semana
	var ev: Dictionary = _cola_eventos.pop_front()
	if ev.get("menor", false):  # consecuencia de una carta: un aviso, no una pantalla completa
		_avisar(Barras.texto_consecuencia(ev), HojasGestion.abre_informe(_capa, motor) if ev.has("informe") else Callable())
		_siguiente_evento()
		return
	EventoDia.abrir(self, ev)  # hoja del evento; si es regional, «Ir a la región» y pulso en el mapa (§FB #59 y #33)


func retomar_decisiones() -> void:
	## Si Android cerró la app con un evento con decisión en pantalla, el motor lo deja pendiente (ocurrió, sin decisión):
	## al continuar se vuelve a mostrar, para que el jugador elija y lleguen sus consecuencias. Antes, el último panel abierto (#20).
	UltimoPanel.reabrir(self)
	var ahora := motor.eventos.semana_abs()
	for evt: Dictionary in motor.catalogo_eventos.map(func(x: Dictionary) -> Dictionary: return MazoCampana.con_variante(motor, x)):  # §R15: en la versión que salió
		var id := String(evt["id"])
		if evt.has("opciones") and int(motor.estado.eventos_ocurridos.get(id, -1)) == ahora and not motor.estado.decisiones.has(id):
			_cola_eventos.append({"id": id, "titulo": evt["titulo"], "descripcion": evt["descripcion"], "hora": evt["hora_etiqueta"], "votacion": null, "efectos": [], "opciones": evt["opciones"]})
	_cola_eventos.append_array(motor.mod.opos_gob.sin_responder()); _siguiente_evento()  # y la jugada de la oposición que quedó abierta (§C5-2)


func _poner_nav(nacion: bool, activo: String = "mapa") -> void:
	var nuevo := Barras.nav(_abrir_panel, nacion, TextoAvance.texto(motor), func() -> void:
		_abrir_panel("mapa")
		_terminar_turno(), tr("Coalición") if motor.estado.etapa == "oposicion" else tr("Gestión"), activo)
	var i := _nav.get_index()
	_raiz.remove_child(_nav)  # se saca antes de poner la nueva: con las dos a la vez el mapa se encogía un cuadro y repintaba su capa base
	_nav.queue_free()
	_raiz.add_child(nuevo); _raiz.move_child(nuevo, i)
	_nav = nuevo; Barras.distintivos(_nav, motor)  # pendiente rápida 23


func _abrir_panel(cual: String) -> void:
	var antes := _panel_actual; _panel_actual = cual; UltimoPanel.recordar(cual, int(get_meta("vista_nacion", 0)))  # #20: se reabre al continuar la partida
	Feedback.sonar({"prensa": "pagina", "encuestas": "encuesta"}.get(cual, "panel") as String); AsistenteSemana.cerrar_en(_capa)  # §R11: abrir un panel suena; §R13: el resumen de la semana no tapa el panel nuevo
	_poner_nav(cual == "nacion", cual)
	var reusar := CachePanel.ordenar(self, cual)  # #236: si nada cambió, el mismo panel; Congreso, Gabinete y Nación quedan guardados ocultos
	_zona_panel.visible = cual != "mapa"
	var horizontal := Disposicion.activa()
	_mapa.get_parent().visible = cual == "mapa" or (cual == "gabinete" and not horizontal)  # el panel opaco tapa la vista: no se dibuja debajo (Gabinete deja ver la fila de botones; en horizontal también la cubre)
	if cual == "mapa":
		if antes != "mapa": TransicionVista.entrar(_mapa, Vector2.ZERO)  # el mapa se funde; mano y botones no se mueven
		return
	var pie := (_btn_deleg.get_parent().get_parent() as Control).get_combined_minimum_size().y  # la fila de botones: 66 px, 58 en pantalla baja (con 66 fijos asomaba el Corrector)
	_zona_panel.offset_bottom = -pie if cual == "gabinete" and not horizontal else 0.0  # con Gabinete, la fila de Jugar/avanzar queda en su sitio
	var av := AvisoPersonaje.actual(_capa)  # §R9: la burbuja del panel anterior no tapa el nuevo (tampoco el guardado que vuelve)
	if av != null and (reusar == null or antes != cual): av.cerrar()  # (§R11: en dos líneas, gdlint no acepta «; if»)
	if reusar != null:
		TransicionVista.panel(reusar, antes, cual)
		return
	var contenido: Control
	match cual:
		"comite":
			contenido = PanelComite.crear(motor, _aprobar, _region, func(pid: String) -> void:
					motor.impulsar_proyecto(pid)
					_refrescar()
					_abrir_panel("comite"), _abrir_hito, PantallaLinea.abrir.bind(self), _zona_panel.size.y)  # ronda 12: obras del Estado arriba del Comité
		"nacion":
			contenido = PanelNacionCompleto.crear(motor, geo, datos["regiones"], "%s · %s" % [_r["ev_hora"].text.replace("• ", ""), _r["ev_titulo"].text],
					func() -> void:
						_abrir_panel("mapa")
						_terminar_turno(),
					func(t: String) -> void:
						_refrescar()
						_avisar(t), int(get_meta("vista_nacion", 0)))  # acceso directo «Mundo» del mapa (issue #100)
		"congreso":
			contenido = PanelesDia.congreso(motor, _abrir_hito, _abrir_cartera, func(msg: String) -> void:
					if msg != "": _avisar(msg)  # "" = solo refrescar (abrir o cerrar una sección)
					accion_hecha.emit()
					_refrescar()
					_abrir_panel("congreso"), String(motor.estado.mano[_sel]["id"]) if _mano_tocada and _sel < motor.estado.mano.size() else "", func(cid: String) -> void: AccionesRapidas.ir_a_promesa(self, cid), _zona_panel.size.y)  # lo que no cabe a la vista, en los cuadros siguientes
		_:
			contenido = PanelGestion.crear(motor, _avisar, func() -> void:
					accion_hecha.emit()
					_refrescar(), true)
	var m := MarcoPanel.crear(contenido, cual, horizontal, get_viewport_rect().size.x)
	_zona_panel.add_child(m); CachePanel.marcar(self, cual, m)
	TransicionVista.panel(m, antes, cual); PrimeraVez.panel(_capa, cual); GlosarioContextual.marcar.call_deferred(m)  # entra desde el lado al que se navega; #81: ayuda de primera vez; R2: siglas tocables


func _aprobar(pid: String, variante: String, custom: Dictionary = {}, nombres: Dictionary = {}) -> void:
	var r := motor.aprobar_propuesta(pid, variante, _region, custom, nombres)
	if bool(r["ok"]):
		_avisar(tr("Obra aprobada: %s de construcción.") % Tema.cuantos(ceili(float(r["dias"]) / float(maxi(1, motor.estado.dias_por_turno))), "semana", "semanas"))  # F11: semanas, no días
		accion_hecha.emit(); _refrescar(); _abrir_panel("congreso")
	else:
		_avisar(Razones.texto(r))  # el motivo y la salida, no un «no» seco (CLAUDE.md §4, Corrector)


func _abrir_cartera() -> void:
	_capa.add_child(PantallaCartera.crear(datos, motor, _region))


func _abrir_hito(obra: Dictionary) -> void:
	if ObrasLista.espera_respuesta(motor, obra): PanelImprevisto.abrir(self)  # detenida por un imprevisto: lo primero es responderlo
	else: _capa.add_child(PantallaHito.crear(obra, datos["leyes"]["fases_obra"], _refrescar, _abrir_urbano, motor.estado.lineas_jugador, motor.obras.ajuste_gobernador(motor.estado, String(obra.get("region", ""))), motor))


func _abrir_urbano() -> void:
	_capa.add_child(PantallaUrbano.crear(motor, UrbanoBase.datos(), func() -> void:  # al volver: cabecera, mano y la pestaña de antes (#14)
		_refrescar()
		if _panel_actual != "mapa": _abrir_panel(_panel_actual)
	, _abrir_hito, PantallaLinea.abrir.bind(self)))


func _abrir_baul() -> void:
	PanelBalas.abrir(_capa, _r["baul"], motor, func(msg: String) -> void:
		_avisar(msg); accion_hecha.emit(); _refrescar(), func() -> void: _abrir_panel("congreso"))  # «Presentar un proyecto» lleva a la agenda
