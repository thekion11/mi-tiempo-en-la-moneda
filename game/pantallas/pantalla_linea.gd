class_name PantallaLinea
extends ColorRect
## Construcción libre de líneas de transporte (dueño, 27-dic-2026: «hay un sistema de construcion libre con sus analisis»; 28-dic: «que sea
## estilo cartas y que no se vea como un formulario»). El mapa manda. En la mano se elige el tipo de línea; después acompañan la carta del
## proyecto, que cambia con cada toque, y las cartas de consejo, que se juegan. Al presentarla se eligen las decisiones de la obra y queda la
## carta final, que se aprueba. Sin tope de líneas.

signal cerrada
signal aprobada(r: Dictionary)

const ESPERA_CONSEJOS := 0.25  # segundos quieto antes de buscar qué la mejoraría

var motor: MotorTurno
var l: LineasLibres
var mapa: EditorLinea
var mesa: MesaObra
var modo := "metro"
var ritmo := "normal"
var dec: Dictionary = {}  # lo decidido al presentarla: {decisión: opción}
var linea := ""  # la que se amplía; "" = nueva
var fase := "tipo"  # tipo · mias (cuál ampliar) · traza · decide · carta
var estudio: Dictionary = {}
var veredicto: Dictionary = {}  # LineasLibres.verificar del plan en pantalla
var consejos: Array = []  # MejorasLinea.mejores del trazado en pantalla
var pendiente := ""  # el mejor consejo que quedó sin jugar al presentarla
var nombre := ""
var nombres: Dictionary = {}  # número de la estación (EditorLinea.ids) -> nombre que le puso el jugador: no se corre al mover, intercalar o quitar
var _busca: MejorasLinea
var _quieto := 0.0
var _botones: BotonesLinea
var _ancha := false
var guia: GuiaLinea  # el tutorial, mientras está en pantalla
var _hoja: HojaProyecto  # la carta final, encima de todo
var presenta: PresentarLinea
var _abierta := false  # ya se mostró un trazado: al cambiar de línea hay que guardarlo


static func crear(p_motor: MotorTurno, p_linea: String = "") -> PantallaLinea:
	## Pantalla lista para agregar encima de todo; `p_linea`: la línea propia que se va a ampliar.
	var p := PantallaLinea.new()
	p.motor = p_motor
	p.l = p_motor.mod.lineas
	p.linea = p_linea
	Tapa.cubrir(p)
	return p


static func abrir(dia: PantallaDia) -> void:
	## La abre sobre la pantalla del día; al aprobar, avisa y vuelve al Comité.
	var p := crear(dia.motor)
	p.aprobada.connect(func(r: Dictionary) -> void: dia._avisar(TextosLinea.aprobada(dia.motor, r)); dia.accion_hecha.emit(); dia._refrescar(); dia._abrir_panel("comite"))
	dia._capa.add_child(p)


func _init() -> void:
	color = Tema.OCEANO
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	set_meta("atras", _atras)
	UrbanoBase.propias = motor.estado.lineas_jugador
	UrbanoBase.fecha_iso = Barras.fecha_iso(motor.catalogo_leyes, motor.estado.etapa, motor.estado.turno_actual, motor.estado.dia_actual, motor.estado.ciclo, motor.estado.dias_carrera, bool(motor.estado.partido.get("semana_partido", false)))
	UrbanoBase.aperturas = LineasReales.aperturas(motor)
	UrbanoBase.ocultas.clear()  # aquí se ven siempre todas: lo que no se ve no se puede esquivar
	_ancha = Disposicion.activa()
	presenta = PresentarLinea.new(self)
	mapa = EditorLinea.new(l)
	mapa.extra = func() -> Dictionary: return {"modo": modo}
	mapa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _ancha:
		mapa.offset_right = -MesaObra.ANCHO
	add_child(mapa)
	mesa = MesaObra.crear(_ancha)
	mesa.poner(self)
	mesa.seguir.connect(_seguir)
	mesa.elegida.connect(_al_elegir_carta)
	mesa.cambio_alto.connect(_tapar)
	_botones = BotonesLinea.crear(self)
	add_child(_botones)
	_tapar()
	mapa.cambiado.connect(_al_cambiar)
	mapa.elegida.connect(func(_i: int) -> void: _botones.pintar())
	mapa.arrastrando.connect(_al_arrastrar)
	mapa.tocado.connect(_al_tocar_fijo)
	mapa.repuesto.connect(func(x: Dictionary) -> void: modo = x.get("modo", modo))
	_elegir_linea(linea)
	_ir_a("traza" if linea != "" or not mapa.est.is_empty() else "tipo")
	if GuiaLinea.toca() and linea == "" and not has_meta("reto"):
		GuiaLinea.alternar(self)


func _tapar() -> void:
	var abajo := (0.0 if _ancha else mesa.size.y) + (guia.alto() if guia != null else 0.0)
	mapa.tapar(Tema.margen_superior() + 56.0, abajo)
	if _botones != null and mapa.size.y > 0.0:
		_botones.acomodar(mapa.size.y - (0.0 if _ancha else abajo))


func _ir_a(f: String) -> void:
	fase = f
	mapa.fijo = f != "traza"
	mesa.mano.pintar([], "")
	_pintar()


func _elegir_linea(id: String) -> void:
	if _abierta:
		BorradorLinea.guardar(self)
	_abierta = true
	linea = id
	nombre = ""
	nombres = {}
	var puntas := PackedVector2Array()
	if id != "":
		var ln := l.linea(id)
		modo = l.modo_de(ln)
		var est := AnalisisLinea.puntos_de(ln["estaciones"])
		puntas = PackedVector2Array([est[0], est[est.size() - 1]])
	mapa.vaciar(puntas)
	BorradorLinea.retomar(self)


# ---------------------------------------------------------------- análisis
func plan() -> Dictionary:
	## El plan en pantalla, como lo pide LineasLibres.
	return {"modo": modo, "ritmo": ritmo, "est": mapa.est.duplicate(), "linea": linea, "desde": "ini" if not mapa.puntas.is_empty() and mapa.punta == mapa.puntas[0] else "fin", "dec": dec}


func color_actual() -> Color:
	return ColoresLinea.de(linea if linea != "" else "P%d" % (motor.estado.lineas_jugador.size() + 1))


func nombre_linea() -> String:
	## El nombre que se ve en la carta: el que escribió el jugador, el de la línea que amplía o el que tocaría.
	if linea != "":
		return tr("Ampliación de %s") % TextosLinea.propia(l.linea(linea))
	return nombre.strip_edges() if nombre.strip_edges() != "" else tr("Línea P%d") % (motor.estado.lineas_jugador.size() + 1)


func _al_cambiar() -> void:
	## Cambió el trazado: lo decidido para el anterior ya no vale.
	if not presentando():
		dec = {}
		ritmo = "normal"
		if not mapa.est.is_empty() and fase != "traza":
			_ir_a("traza")
	analizar()


func analizar() -> void:
	## Estudia el plan en pantalla y repinta.
	mapa.modo = modo
	veredicto = l.verificar(plan())
	estudio = veredicto.get("estudio", {})
	if estudio.is_empty():
		estudio = l.estudiar(plan())  # no se puede aprobar, pero el análisis igual orienta
	mapa.color = color_actual()
	mapa.elevada = bool(l.cfg()["modos"][modo]["elevada"])
	mapa.recorrido = estudio.get("pts", PackedVector2Array())
	mapa.pierde = estudio.get("pierde", [])
	mapa.trechos.assign(estudio.get("trechos_juntos", []) if float(estudio.get("superpuesta", 0.0)) > 0.1 else [])
	mapa.combina = {}
	for c in estudio.get("combinaciones", []):
		mapa.combina[int(c["i"])] = String(c["n"])
	mapa.queue_redraw()
	consejos = []
	_busca = null
	_quieto = 0.0
	set_process(not estudio.is_empty() and not presentando())
	if not presentando():
		_pintar()


func _process(delta: float) -> void:
	## Con el trazado quieto un momento, busca los consejos: un cambio por cuadro, para que el mapa no se trabe.
	if estudio.is_empty() or presentando() or mapa._arrastre >= 0:
		return
	_quieto += delta
	if _quieto < ESPERA_CONSEJOS:
		return
	if _busca == null:
		_busca = MejorasLinea.new(l, plan(), veredicto if not (veredicto.get("estudio", {}) as Dictionary).is_empty() else veredicto.merged({"estudio": estudio}))
	if _busca.seguir():
		return
	set_process(false)
	consejos = _busca.mejores()
	_pintar()


func _al_arrastrar() -> void:
	## Mientras se arrastra: el recorrido y la nota del lugar donde quedaría.
	var antes := float(estudio.get("nota", 0.0))
	var a := l.estudiar(plan())
	if a.is_empty():
		return
	mapa.recorrido = a["pts"]
	mapa.globo = TextosLinea.globo(a, mapa._arrastre + (0 if mapa.punta == Vector2.INF else 1), antes, GenteLinea.en(l, mapa.est[mapa._arrastre], modo))


func por_que_no() -> String:
	## Por qué no se puede aprobar, con la cifra o la línea que lo explica; vacío si se puede.
	return TextosLinea.por_que_no(self)


# ---------------------------------------------------------------- la mesa
func presentando() -> bool:
	## Ya se está decidiendo la obra o mirando la carta final: el trazado no cambia.
	return fase in ["decide", "carta"]


func _pintar() -> void:
	var sel := mesa.mano.seleccion()
	match fase:
		"tipo":
			var frase := tr("Precio por kilómetro; las estaciones van aparte. No hay tope de líneas: limitan la caja y las obras a la vez.")
			if sel == "ampliar":
				frase = tr("Sigue una línea tuya desde cualquiera de sus puntas.")
			elif CartasDeLinea.TIPOS.has(sel):
				frase = tr(String(CartasDeLinea.TIPOS[sel]))
			if sel == "" and guia != null:
				frase = ""  # ya habla el tutorial, y en un teléfono chico falta el lugar
			mesa.mostrar({"titulo": tr("¿Qué vas a construir?"), "frase": frase, "cartas": CartasDeLinea.tipos(l, color_actual()), "sel": sel, "en_mesa": true,
					"boton": tr("Elige una carta") if sel == "" else (tr("Elegir cuál") if sel == "ampliar" else tr("Trazar en el mapa")), "activo": sel != ""})
		"mias":
			mesa.mostrar({"titulo": tr("¿Cuál vas a ampliar?"), "frase": tr("La ampliación sigue con el mismo tipo de línea."), "cartas": CartasDeLinea.mias(l), "sel": sel, "en_mesa": true,
					"boton": tr("Trazar en el mapa"), "activo": sel != ""})
		"traza":
			_pintar_traza(sel)
		"decide":
			mesa.mostrar(presenta.mesa(sel))
	_botones.pintar()
	if mesa.vivo != null:
		for h in mesa.vivo.get_children():
			mesa.vivo.remove_child(h)
			h.queue_free()
		if fase in ["traza", "decide"] and not estudio.is_empty():
			mesa.vivo.add_child(CartaProyecto.crear(self, false))
		elif fase == "traza":
			mesa.vivo.add_child(Tema.imagen(CartasDeLinea.ARTE % ("modo_" + modo), 250.0, 16.0))


func _pintar_traza(sel: String) -> void:
	var falta := por_que_no()
	if estudio.is_empty():
		mapa.resalte = {}
		mesa.mostrar({"frase": _guia(), "cartas": [] if _ancha else CartasDeLinea.tipos(l, color_actual()).filter(func(c: Dictionary) -> bool: return String(c["id"]) == modo),
				"boton": falta if not mapa.est.is_empty() else tr("Toca el mapa para partir"), "activo": false})
		return
	var cartas: Array = [CartasDeLinea.proyecto(estudio, nombre_linea(), color_actual())]
	for k in range(consejos.size()):
		cartas.append(CartasDeLinea.consejo(consejos[k], estudio, k))
	var c := _consejo(sel)
	mapa.resalte = {"p": c["p"], "quita": String(c["clave"]) == "quitar"} if c.has("p") else {}
	mapa.queue_redraw()
	if not c.is_empty():
		mesa.mostrar({"frase": CartasDeLinea.frase_consejo(c, estudio), "cartas": cartas, "sel": sel, "boton": tr("Jugar esta carta")})
		return
	var pocas := String(veredicto["razon"]) == "linea_pocas_estaciones"
	var malo := falta != "" and not pocas
	mesa.mostrar({"frase": falta if malo else TextosLinea.observacion(estudio["obs"][0], estudio), "malo": malo, "cartas": cartas, "sel": "proyecto",
			"boton": falta if pocas else tr("Presentar el proyecto"), "activo": veredicto.has("estudio") and not MejorasLinea.TRAZADO.has(String(veredicto["razon"]))})  # la caja y el capital pueden alcanzar según lo que se decida


func _guia() -> String:
	if guia != null:
		return ""  # ya lo dice el tutorial
	if mapa.est.size() == 1 and linea == "":
		return tr("Bien. Ahora la siguiente: el recorrido busca solo las calles.")
	if linea != "":
		return tr("Toca donde sigue la línea: se une a su punta más cercana, marcada en el mapa.")
	return tr("Toca el mapa y pon la primera estación. Lo más rojo es gente sin Metro cerca.")


func _consejo(id: String) -> Dictionary:
	return consejos[int(id)] if id.begins_with("c") and id.substr(1).is_valid_int() and int(id) < consejos.size() else {}


func _al_elegir_carta(_id: String) -> void:
	_pintar()


func _seguir() -> void:
	## El botón, o jugar la carta elegida: lo que toca según dónde se esté.
	var sel := mesa.mano.seleccion()
	match fase:
		"tipo":
			if sel == "ampliar":
				_ir_a("mias")
				return
			if linea != "":
				_elegir_linea("")
			_cambiar_tipo(sel)
		"mias":
			_elegir_linea(sel.trim_prefix("l:"))
			_ir_a("traza")
			mapa.encuadrar(mapa.puntas)
		"traza":
			var c := _consejo(sel)
			if c.is_empty():
				_presentar()
			else:
				_jugar(c)
		"decide":
			_botones.vuela(mesa.mano.donde(sel))
			Feedback.vibrar(20)
			presenta.decidir(sel)


func _cambiar_tipo(id: String) -> void:
	if id != modo and not mapa.est.is_empty():
		mapa.guardar_paso()
	modo = id
	_ir_a("traza")
	dec = {}
	analizar()


func _jugar(c: Dictionary) -> void:
	## Aplica un consejo: cambia el trazado o el tipo, y se puede deshacer.
	var pl: Dictionary = c["plan"]
	if guia != null:
		guia.jugo_consejo()
	Feedback.vibrar(20)
	if String(pl["modo"]) != modo:
		_cambiar_tipo(String(pl["modo"]))
	else:
		mapa.aplicar(pl["est"])


# ---------------------------------------------------------------- presentar: decisiones y carta final
func _presentar() -> void:
	mapa.seleccion = -1
	pendiente = "" if consejos.is_empty() else "%s (%s)" % [CartasDeLinea.titulo_consejo(consejos[0], estudio), Tema.dec_signo(float(consejos[0]["sube"]), 1)]
	_ir_a_decidir()
	presenta.empezar()


func _ir_a_decidir() -> void:
	fase = "decide"
	mapa.fijo = true


func _al_tocar_fijo(donde: Vector2) -> void:
	## Tocar el mapa con una carta elegida parte con esa carta; sin elegir, lo dice.
	if not fase in ["tipo", "mias"]:
		return
	var sel := mesa.mano.seleccion()
	if sel == "" or sel == "ampliar":
		mapa.avisar(tr("Elige primero una carta."))
		return
	_seguir()
	mapa._toque(donde)


func carta_final() -> void:
	## Decidido todo: la carta del proyecto, para aprobarla.
	fase = "carta"
	_botones.pintar()
	_poner_hoja(HojaProyecto.crear(self))


func _volver_al_mapa() -> void:
	## De las decisiones o de la carta final, a seguir trazando.
	_quitar_hoja()
	presenta.limpiar()
	_ir_a("traza")
	analizar()


func _poner_hoja(h: HojaProyecto) -> void:
	_quitar_hoja()
	_hoja = h
	mesa.hide()  # tapada: sin esto el teclado llegaba a sus botones
	add_child(h)


func _quitar_hoja() -> void:
	mesa.show()
	if _hoja != null:
		_hoja.queue_free()
		remove_child(_hoja)
	_hoja = null


# ---------------------------------------------------------------- nombres, aprobar y salir
func nombre_propio(i: int) -> String:
	## El nombre que escribió el jugador para la estación i, tal como se guardaría; vacío si no le puso.
	return LineasJugador.limpiar_nombre(String(nombres.get(mapa.id_de(i), "")), 26)


func nombrar(i: int, texto: String) -> void:
	## Guarda el nombre que escribe el jugador para la estación i.
	nombres[mapa.id_de(i)] = texto


func nombres_finales() -> Dictionary:
	## Los nombres que escribió el jugador; los vacíos, con la sugerencia que ve en gris.
	var sug := NombrarLinea.sugeridos(self)
	var fin: Array = []
	for i in range(mapa.est.size()):
		var propio := nombre_propio(i)
		fin.append(propio if propio != "" else sug[i])
	return {"linea": nombre, "estaciones": fin}


func _aprobar() -> void:
	var r := l.aprobar(plan(), nombres_finales())
	if not bool(r["ok"]):
		analizar()
		return
	BorradorLinea.olvidar(linea)
	var fin := func() -> void:
		aprobada.emit(r)
		cerrada.emit()
		queue_free()
	if _hoja == null:
		fin.call()
	else:
		_hoja.timbrar(fin)


func volver() -> bool:
	## ¿«Atrás» lleva a un paso anterior (true) o cierra la pantalla?
	return fase in ["mias", "decide", "carta"] or (fase == "tipo" and not mapa.est.is_empty())


func _atras() -> void:
	if _hoja != null and (_hoja.timbrada or _hoja.cerrar_detalle()):
		return
	match fase:
		"carta":
			_quitar_hoja()
			_ir_a_decidir()
			presenta.atras()
		"decide":
			if not presenta.atras():
				_volver_al_mapa()
		"mias":
			_ir_a("tipo")
		"tipo" when not mapa.est.is_empty():
			_ir_a("traza")
		_:
			_salir()


func _salir() -> void:
	BorradorLinea.guardar(self)
	cerrada.emit()
	queue_free()
