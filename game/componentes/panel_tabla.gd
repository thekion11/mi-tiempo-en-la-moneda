class_name PanelTabla
extends Control
## Tabla del Congreso y comisiones (ronda 17, 22-dic-2026; dueño: «profunidzar en mecanicas»). Hoja sobre la pantalla del día: qué se vota
## esta semana y qué espera (cupo de la sala), los proyectos en comisión con quién la preside y su informe (favorable, desfavorable o
## congelado), con sus decisiones (aceptar indicaciones, urgencia suma o discusión inmediata), las presidencias del año y el abuso de
## urgencias. Se abre desde Congreso y desde el Despacho. Solo presentación: todo lo decide TablaCongreso.

const INFORMES := {"fav": "Informe favorable", "desf": "Informe desfavorable", "neu": "Informe sin objeciones"}

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _pie: VBoxContainer


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelTabla:
	var p := PanelTabla.new()
	p.name = "PanelTabla"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func estado_corto(m: MotorTurno) -> String:
	## Una frase: cuántos proyectos hay congelados y cuántos vota la sala esta semana.
	var tb := m.mod.tabla
	var cong := tb.en_comision().filter(func(x: Dictionary) -> bool: return bool(x["congelado"])).size()
	var sala := tb.sala()
	var entran := sala.filter(func(x: Dictionary) -> bool: return bool(x["entra"])).size()
	var txt := Idioma.t("Esta semana la sala vota %d de %d proyectos.") % [entran, sala.size()] if not sala.is_empty() else Idioma.t("Esta semana no hay votaciones en la sala.")
	return txt + (" " + Idioma.t("%s en comisión.") % Tema.cuantos(cong, "congelado", "congelados") if cong > 0 else "")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			queue_free())
	add_child(velo)
	_col = FilasUI.col(8)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pie = FilasUI.col(6)
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(_col)
	var marco := FilasUI.col(8)
	marco.add_child(sc)
	marco.add_child(_pie)
	var tarjeta := FilasUI.tarjeta(marco)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_armar()


func _armar() -> void:
	for h in _col.get_children() + _pie.get_children():
		h.get_parent().remove_child(h)
		h.queue_free()
	var tb := motor.mod.tabla
	_col.add_child(Tema.etiqueta(Idioma.t("CONGRESO POR DENTRO"), 10, Tema.ORO, true))
	_col.add_child(Tema.etiqueta(Idioma.t("Tabla y comisiones"), 18, Tema.TEXTO, true))
	if not tb.activo():
		_col.add_child(Tema.etiqueta(Idioma.t("La tabla y las comisiones se ven mientras gobiernas."), 12, Tema.TEXTO_SUAVE))
		_pie.add_child(_cerrar())
		return
	var c := tb.cfg()
	_col.add_child(Tema.etiqueta(Idioma.t("Cada proyecto pasa por la comisión de su área. Si la preside una bancada que lo rechaza, puede congelarlo o informarlo en contra. La sala vota a lo más %d proyectos por semana: los urgentes y los más antiguos primero.") % int(c["cupo_sala"]), 12, Tema.TEXTO_SUAVE))
	_col.add_child(Tema.etiqueta(Idioma.t("Con indicaciones el proyecto rinde menos, pero la comisión lo informa a favor. Con urgencia debe despacharlo, pero lo informa en contra y la bancada lo recuerda."), 11, Tema.TEXTO_SUAVE))
	_col.add_child(_sala(tb))
	var lista := tb.en_comision()
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _problema(a) > _problema(b))  # los congelados y los informados en contra, primero
	if not lista.is_empty():
		_col.add_child(Tema.etiqueta(Idioma.t("Proyectos en comisión"), 15, Tema.TEXTO, true))
		for x in lista:
			_col.add_child(_tarjeta_proyecto(x))
	_col.add_child(_urgencias(tb))
	_col.add_child(_presidencias(tb))
	_col.add_child(FilasUI.nota("Comisiones de la Cámara agrupadas para el juego; bancadas ficticias; cifras ilustrativas."))
	_pie.add_child(_cerrar())


func _sala(tb: TablaCongreso) -> Control:
	var caja := FilasUI.col(4)
	var sala := tb.sala()
	caja.add_child(Tema.etiqueta(Idioma.t("Tabla de esta semana"), 14, Tema.TEXTO, true))
	if sala.is_empty():
		caja.add_child(Tema.etiqueta(Idioma.t("Ningún proyecto llega a votación esta semana."), 12, Tema.TEXTO_SUAVE))
	for x in sala:
		var estado := Idioma.t("Congelado en comisión") if bool(x["congelado"]) else (Idioma.t("Se vota esta semana") if bool(x["entra"]) else Idioma.t("Espera una semana: no cabe en la tabla"))
		var urg := String(x["urgencia"])
		var et := Tema.etiqueta("%s\n%s%s" % [Idioma.t(String(x["titulo"])), estado, (" · " + Idioma.t("urgencia %s") % _nombre_urgencia(urg).to_lower()) if urg != "" and urg != "simple" else ""], 12,
				Tema.bien() if bool(x["entra"]) else Tema.mal())
		et.name = "Sala_" + String(x["carta_id"])
		caja.add_child(et)
	return FilasUI.tarjeta(caja, FilasUI.HONDO)


func _nombre_urgencia(id: String) -> String:
	return Idioma.t(String(motor.agenda.urgencia(id).get("nombre", id)))


func _tarjeta_proyecto(x: Dictionary) -> Control:
	var caja := FilasUI.col(4)
	caja.add_child(Tema.etiqueta(Idioma.t(String(x["titulo"])), 13, Tema.TEXTO, true))
	var quien := Idioma.t("tu oficialismo") if bool(x["gob"]) else String(x["sigla"])
	caja.add_child(Tema.etiqueta(Idioma.t("Comisión de %s · la preside %s") % [Idioma.t(String(x["nombre_comision"])), quien], 11, Tema.TEXTO_SUAVE))
	var cong := bool(x["congelado"])
	var inf := Idioma.t("Congelado hace %s: si pasan %d semanas, se archiva.") % [Tema.cuantos(int(x["semanas"]), "semana", "semanas"), int(motor.mod.tabla.cfg()["congelar"]["semanas_max"])] if cong else Idioma.t(String(INFORMES.get(String(x["informe"]), "")))
	if bool(x["indicaciones"]):
		inf += " · " + Idioma.t("con tus indicaciones aceptadas")
	var et := Tema.etiqueta(inf, 12, Tema.mal() if cong or String(x["informe"]) == "desf" else Tema.bien(), true)
	et.name = "Informe_" + String(x["carta_id"])
	caja.add_child(et)
	if int(x["postergado"]) > 0:
		caja.add_child(Tema.etiqueta(Idioma.t("Esperó %s por falta de cupo en la sala.") % Tema.cuantos(int(x["postergado"]), "semana", "semanas"), 11, Tema.TEXTO_SUAVE))
	if _problema(x) > 0:
		caja.add_child(_botones(x))
	var retirar := PanelRetiro.boton(motor, String(x["carta_id"]), al_cambio, _armar)
	if retirar != null:
		caja.add_child(retirar)
	return FilasUI.tarjeta(caja, FilasUI.HONDO, Tema.mal() if cong else Color(0, 0, 0, 0))


static func _problema(x: Dictionary) -> int:
	## 2 si está congelado, 1 si la comisión lo informa en contra, 0 si no hay nada que decidir.
	return 2 if bool(x["congelado"]) else (1 if String(x["informe"]) == "desf" else 0)


func _botones(x: Dictionary) -> Control:
	var grilla := FilasUI.col(6)
	var cid := String(x["carta_id"])
	var c: Dictionary = motor.mod.tabla.cfg()
	var ops := [["indicaciones", "", Idioma.t("Aceptar indicaciones (−%d %%, %s)") % [roundi(float(x["recorte"]) * 100.0), Tema.cuantos(int(c["indicaciones"]["movimientos"]), "mov.", "mov.")]],
		["urgencia", "suma", Idioma.t("Urgencia suma (capital %s)") % Tema.dec(float(motor.agenda.urgencia("suma")["costo_capital"]))],
		["urgencia", "inmediata", Idioma.t("Discusión inmediata (capital %s)") % Tema.dec(float(motor.agenda.urgencia("inmediata")["costo_capital"]))]]
	for op in ops:
		var accion := String(op[0])
		var urg := String(op[1])
		var razon := String(x["puede"]["indicaciones" if accion == "indicaciones" else urg])
		var b := Tema.boton(String(op[2]), Tema.ORO, Tema.TINTA, 12, 44) if accion == "indicaciones" else Tema.boton_secundario(String(op[2]), Tema.CREMA, 44)
		b.name = "%s_%s_%s" % [accion.capitalize(), urg, cid]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.custom_minimum_size.x = 0.0
		b.disabled = razon != ""
		if razon != "":
			b.tooltip_text = Razones.texto({"razon": razon})
		b.pressed.connect(func() -> void:
			var r := motor.mod.tabla.decidir(accion, cid, urg)
			Feedback.sonar("decision")
			_avisar(Razones.texto(r) if not bool(r.get("ok", false)) else (Idioma.t("Aceptaste las indicaciones: la comisión lo informa a favor.") if accion == "indicaciones" else Idioma.t("Urgencia puesta: el proyecto se vota antes.")))
			_armar())
		grilla.add_child(b)
	return grilla


func _urgencias(tb: TablaCongreso) -> Control:
	var a: Dictionary = tb.cfg()["abuso"]
	var n := tb.urgencias_recientes()
	var caja := FilasUI.col(4)
	caja.add_child(Tema.etiqueta(Idioma.t("Urgencias"), 14, Tema.TEXTO, true))
	var t := Idioma.t("Usaste %d en las últimas %d semanas; el Congreso tolera %d sin reclamar.") % [n, int(a["ventana"]), int(a["libres"])]
	if tb.abuso() > 0.0:
		t += " " + Idioma.t("Ahora reclama por abuso: todos tus proyectos pierden %d %% de apoyo.") % roundi(tb.abuso() * 100.0)
	var et := Tema.etiqueta(t, 12, Tema.mal() if tb.abuso() > 0.0 else Tema.TEXTO)
	et.name = "Abuso"
	caja.add_child(et)
	return FilasUI.tarjeta(caja, FilasUI.HONDO)


func _presidencias(tb: TablaCongreso) -> Control:
	var caja := FilasUI.col(2)
	caja.add_child(Tema.etiqueta(Idioma.t("Presidencias de comisión de este año"), 14, Tema.TEXTO, true))
	var pres := tb.presidencias()
	var propias := pres.filter(func(p: Dictionary) -> bool: return bool(p["gob"])).size()
	caja.add_child(Tema.etiqueta(Idioma.t("Tu oficialismo preside %d de %d. Se reparten de nuevo cada marzo según los escaños.") % [propias, pres.size()], 11, Tema.TEXTO_SUAVE))
	for p in pres:
		var fila := HBoxContainer.new()
		var nom := Tema.etiqueta(Idioma.t(String(p["nombre"])), 12, Tema.TEXTO)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(nom)
		fila.add_child(Tema.etiqueta_corta(Idioma.t("Oficialismo") if bool(p["gob"]) else String(p["sigla"]), 12, Tema.bien() if bool(p["gob"]) else Tema.ORO, true))
		caja.add_child(fila)
	return FilasUI.tarjeta(caja, FilasUI.HONDO)


func _cerrar() -> Button:
	var b := Tema.boton_secundario(Idioma.t("Cerrar"), Tema.TEXTO, 48.0)
	b.name = "Cerrar"
	b.pressed.connect(queue_free)
	return b


func _avisar(t: String) -> void:
	if al_cambio.is_valid():
		al_cambio.call(t)
