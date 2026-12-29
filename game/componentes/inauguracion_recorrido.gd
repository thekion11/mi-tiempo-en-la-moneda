class_name InauguracionRecorrido
extends Control
## La inauguración de una línea del jugador en el juego (dueño, 26-dic-2026: «debe dibujarse basándose en el proyecto real»): tras
## cortar la cinta, el recorrido sobre el mapa 3D de Gran Santiago (RecorridoObra3D y RecorridoCapa) con su trazado, sus
## estaciones con nombre, su vehículo, el Metro abierto a la fecha y las líneas que el jugador ya inauguró. Reemplaza a la
## cinemática de la maqueta (CinematicaObra) cuando la obra es una línea del Comité. Un toque lo salta; al terminar sigue la
## semana. Solo presentación.

const ESPERA_FINAL := 2.5  # segundos en la vista final antes de seguir solo

var mapa: RecorridoObra3D
var capa: RecorridoCapa
var al_terminar: Callable
var _fin := 0.0
var _hecho := false
var _al_verse := Callable()


static func mostrar(padre: Control, motor: MotorTurno, obra: Dictionary, fin: Callable, al_verse := Callable()) -> bool:
	## La pone sobre `padre` si la obra es una línea del jugador y hay animaciones; devuelve falso si no (y no llama a `fin`).
	## al_verse: se llama cuando el recorrido ya se ve (la ceremonia quita su maqueta recién ahí, sin cuadros vacíos entre medio).
	var datos := linea_de(motor, obra)
	if datos.is_empty() or not Movimiento.activo():
		return false
	var est := motor.estado  # el Metro abierto a la fecha de la partida, como en el mapa urbano
	UrbanoBase.fecha_iso = Barras.fecha_iso(motor.catalogo_leyes, est.etapa, est.turno_actual, est.dia_actual, est.ciclo, est.dias_carrera,
			bool(est.partido.get("semana_partido", false)))
	var c := InauguracionRecorrido.new()
	c.name = "InauguracionRecorrido"
	c.al_terminar = fin
	c._al_verse = al_verse
	padre.add_child(c)
	padre.move_child(c, 0)  # detrás de la ceremonia hasta que el mapa ya pintó (invisible no se pintaba: salía un cuadro oscuro)
	c._poner(datos)
	return true


static func linea_de(motor: MotorTurno, obra: Dictionary) -> Dictionary:
	## {linea, color, previas, info} para RecorridoObra3D.poner_linea, de la línea que construyó la obra; {} si no es una línea.
	var ln := FamiliaObra.linea_de(obra, motor)
	if ln.is_empty() or (ln.get("trazado", []) as Array).size() < 2:
		return {}
	var prop: Dictionary = motor.catalogo_propuestas.get(String(ln.get("prop", "")), {})
	var variante: Dictionary = {}
	for v in prop.get("variantes", []):
		if String(v.get("id", "")) == String(ln.get("variante", "")):
			variante = v
	var tipo := RecorridoVehiculo.tipo_de(String(ln.get("prop", "")), String(variante.get("nombre", "")))
	var elevada := bool(variante.get("elevada", false))
	var texto: String = {"tranvia": "Tranvía a nivel", "tren": "Tren en viaducto" if elevada else "Tren", "bus": "Corredor de buses"}.get(tipo,
			"Metro en viaducto" if elevada else "Metro subterráneo")
	var dias := float(obra.get("dias_totales", 0)) + float(obra.get("retrasos", 0)) * float(motor.estado.dias_por_turno)
	var linea := {"nombre": String(ln.get("nombre", "")), "trazado": ln["trazado"], "estaciones": ln.get("estaciones", []),
			"nombres_estaciones": ln.get("nombres_estaciones", []), "elevada": elevada, "tipo": tipo}
	var previas: Array = []
	var indice := 0
	for i in range(motor.estado.lineas_jugador.size()):
		var otra: Dictionary = motor.estado.lineas_jugador[i]
		if String(otra.get("id", "")) == String(ln["id"]):
			indice = i
		elif String(otra.get("estado", "")) == "operativa":  # las ya inauguradas se ven quietas, con su color
			previas.append({"linea": otra, "color": _color(otra, i)})
	var info := {"subtitulo": "Variante %s · %s" % [variante.get("id", ""), variante.get("nombre", "")] if not variante.is_empty() else "",
			"ficha": RecorridoTrazado.ficha((linea["estaciones"] as Array).size(), texto, float(variante.get("costo_musd", 0.0)), dias / 365.0, -1,
				String(ln.get("prop", ""))), "banos": -1, "tipo": tipo}
	return {"linea": linea, "color": _color(ln, indice), "previas": previas, "info": info}


static func _color(ln: Dictionary, indice: int) -> Color:
	## El color que el jugador eligió para la línea, o el que le toca por orden (tonos distintos de las líneas existentes).
	return Color(String(ln["color"])) if ln.has("color") else RecorridoTrazado.color_de(indice)


func _poner(d: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mapa = RecorridoObra3D.new()
	mapa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(mapa)
	capa = RecorridoCapa.new()
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.mapa = mapa
	add_child(capa)
	set_meta("atras", terminar)  # botón Atrás de Android: salta el recorrido
	await get_tree().process_frame  # con el tamaño ya puesto: el encuadre depende de la forma de la pantalla
	mapa.poner_linea(d["linea"], d["color"], bool(d["linea"]["elevada"]), d["previas"], d["info"])
	mapa.empezar()
	for _i in range(3):  # pinta unos cuadros detrás de la ceremonia y recién entonces pasa adelante
		await RenderingServer.frame_post_draw
	if get_parent() != null:
		get_parent().move_child(self, -1)
	if _al_verse.is_valid():
		_al_verse.call()


func _process(delta: float) -> void:
	if mapa == null or _hecho:
		return
	capa.queue_redraw()
	if float(mapa.get("_t")) >= 1.0:
		_fin += delta
		if _fin >= ESPERA_FINAL:
			terminar()


func _gui_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		terminar()


func terminar() -> void:
	if _hecho:
		return
	_hecho = true
	queue_free()
	if al_terminar.is_valid():
		al_terminar.call()
