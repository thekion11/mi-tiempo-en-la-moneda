class_name FichaRegion
extends Control
## Ficha de una región (issue #18, dueño 7-dic-2026: «si crea la ficha de region»): al tocar el detalle de una región que no es la
## Metropolitana se abre esta ficha con su población, su aprobación frente a la nacional y su piso, las obras en curso y terminadas
## ahí y sus alcaldías. La región queda elegida para dirigir la próxima carta. Solo presentación: lee el motor y no cambia nada.

var motor: MotorTurno
var region_id := ""
var al_nacion := Callable()
var al_gira := Callable()  # aviso y refresco tras partir o volver de una gira (r13)


static func crear(p_motor: MotorTurno, p_region: String, p_al_nacion: Callable = Callable(), p_al_gira: Callable = Callable()) -> FichaRegion:
	var f := FichaRegion.new()
	f.name = "FichaRegion"
	f.motor = p_motor
	f.region_id = p_region
	f.al_nacion = p_al_nacion
	f.al_gira = p_al_gira
	f.set_meta("atras", f.queue_free)  # botón Atrás de Android
	return f


static func datos_region(m: MotorTurno, id: String) -> Dictionary:
	## Solo salida: {nombre, poblacion_miles, pob_pct, pob_sin_datos, aprobacion, nacional, piso, obras_curso[], obras_hechas[]} de la región.
	var r := {}
	for rg in m.regiones.catalogo:
		if String(rg["id"]) == id:
			r = rg
	var curso: Array[String] = []
	var hechas: Array[String] = []
	for o in m.estado.obras_en_curso:
		if String(o.get("region", "")) == id:
			curso.append(Idioma.t("%s (fase %d de 5)") % [NombreCompuesto.de_obra(o, m.estado.lineas_jugador), MotorObras.fase_de(o)])
	for o in m.estado.obras_terminadas:
		if String(o.get("region", "")) == id:
			hechas.append(NombreCompuesto.de_obra(o, m.estado.lineas_jugador))
	return {"nombre": NombreRegion.largo(String(r.get("nombre", id))), "poblacion_miles": float(r.get("poblacion_miles", 0.0)), "pob_pct": float(r.get("pob_pct", 0.0)),
		"pob_sin_datos": sin_datos_poblacion(m, r),
		"aprobacion": float(m.estado.aprobacion_regional.get(id, 0.0)), "nacional": m.estado.ind("aprobacion"), "piso": m.regiones.piso_de(id),
		"obras_curso": curso, "obras_hechas": hechas}


static func sin_datos_poblacion(m: MotorTurno, r: Dictionary) -> bool:
	## En una partida de época (repaso conjunto 2, R1): la población de data/regiones.json es la del censo de su fuente; antes de esa fecha,
	## o fuera del territorio de la época (población 0), no hay dato para mostrar (no «0,0 mil habitantes» en 1541). La partida de hoy no cambia.
	if not EscenarioCalendario.otro_tiempo(m.estado.partido.get("escenario")):
		return false
	var corte := String(FuenteIndicador.fuente(String(r.get("fuente", ""))).get("fecha_corte", ""))
	return float(r.get("poblacion_miles", 0.0)) <= 0.0 or corte == "" or Hitos.inicio_semana(m) < corte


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
	var d := datos_region(motor, region_id)
	var col := FilasUI.col(8)
	col.add_child(Tema.etiqueta("FICHA DE LA REGIÓN", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t(String(d["nombre"])), 18, Tema.TEXTO, true))
	if bool(d["pob_sin_datos"]):
		col.add_child(Tema.etiqueta("Población en esta época: sin datos", 12, Tema.TEXTO_SUAVE))
	else:
		col.add_child(Tema.etiqueta(tr("%s mil habitantes · %s %% del país") % [Tema.dec(float(d["poblacion_miles"])), Tema.dec(float(d["pob_pct"]))], 12, Tema.TEXTO_SUAVE))
	var dif := float(d["aprobacion"]) - float(d["nacional"])
	col.add_child(Tema.etiqueta(tr("Aprobación aquí: %d %% (%s%d frente al país)") % [roundi(float(d["aprobacion"])), "+" if dif >= 0.0 else "−", absi(roundi(dif))], 14, Tema.bien() if dif >= 0.0 else Tema.mal(), true))
	col.add_child(Tema.etiqueta(tr("Piso de tu voto duro aquí: ") + Tema.pct(float(d["piso"])), 12, Tema.TEXTO_SUAVE))
	col.add_child(Tema.etiqueta("Obras", 13, Tema.TEXTO, true))
	var curso: Array = d["obras_curso"]
	var hechas: Array = d["obras_hechas"]
	if curso.is_empty() and hechas.is_empty():
		col.add_child(Tema.etiqueta("Ninguna obra tuya en esta región todavía. Juega una carta de obra con la región elegida.", 12, Tema.TEXTO_SUAVE))
	for o in curso:
		col.add_child(Tema.etiqueta(tr("En curso: %s") % String(o), 12, Tema.TEXTO))
	for o in hechas:
		col.add_child(Tema.etiqueta(tr("Terminada: %s") % String(o), 12, Tema.bien()))
	var lugares := VozCiudadanaLectura.nombres(motor, region_id)  # §VC: los nombres que quedaron puestos aquí
	if not lugares.is_empty():
		col.add_child(Tema.etiqueta("Lugares con el nombre que propusiste", 13, Tema.TEXTO, true))
	for x in lugares:
		col.add_child(Tema.etiqueta(TextosCiudadanos.lugar(motor, x), 12, Tema.TEXTO))
	var alc := AlcaldiasTexto.linea(motor, region_id)
	if alc != "":
		col.add_child(Tema.etiqueta(alc, 12, Tema.TEXTO_SUAVE))
	var tx: Dictionary = motor.mod.voz.datos.get("textos", {})
	var gob := AlcaldiasTexto.gobernador(motor, region_id) if CargoRegional.gobernador_electo(tx, CargoRegional.fecha(motor)) else ""  # mejora #137; sin gobernación electa en una partida de época
	if gob != "":
		col.add_child(Tema.etiqueta(gob, 12, Tema.TEXTO_SUAVE))
	var voz := VozRegionUI.crear(motor, region_id)  # voces regionales (14-dic-2026): gobernador y alcaldes con cara, ánimo y declaraciones
	if voz.get_child_count() > 0:
		col.add_child(voz)
	else:
		var nombres := AlcaldiasTexto.alcaldes(region_id)  # lista de bots #8: alcaldes ilustrativos (fix/rapidas-2)
		voz.queue_free()
		if nombres != "" and CargoRegional.personas_de_hoy(tx, CargoRegional.fecha(motor)):
			col.add_child(Tema.etiqueta(nombres, 12, Tema.TEXTO_SUAVE))
			col.add_child(FilasUI.nota("Alcaldes: personajes ficticios"))  # #196: rótulo al pie, no dentro de la línea
	col.add_child(Tema.etiqueta("La región queda elegida: tu próxima carta regional se dirige aquí.", 11, Tema.ORO))
	var pie := FilasUI.col(6)  # los botones quedan fijos al pie: la sección de voces regionales alarga la ficha y se desplaza
	_boton_gira(col, pie)
	if al_nacion.is_valid():
		var nac := Tema.boton("Ver todo el país", FilasUI.HONDO, Tema.TEXTO, 13, 48)
		nac.pressed.connect(func() -> void:
			queue_free()
			al_nacion.call())
		pie.add_child(nac)
	var cerrar := Tema.boton("Cerrar", Tema.PANEL, Tema.TEXTO, 13, 48)
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(queue_free)
	pie.add_child(cerrar)
	var sc := ScrollContainer.new()
	sc.name = "Desplazable"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	var marco := FilasUI.col(8)
	marco.add_child(sc)
	marco.add_child(pie)
	var tarjeta := FilasUI.tarjeta(marco)
	tarjeta.anchor_left = 0.0
	tarjeta.anchor_right = 1.0
	tarjeta.anchor_top = 0.0
	tarjeta.anchor_bottom = 1.0
	tarjeta.offset_left = 16.0
	tarjeta.offset_right = -16.0
	tarjeta.offset_top = 90.0
	tarjeta.offset_bottom = -90.0
	add_child(tarjeta)


func _boton_gira(col: VBoxContainer, pie: VBoxContainer) -> void:
	## Giras regionales (r13): en gobierno, una línea con la gira en curso y el botón para planearla o volver.
	var g := motor.mod.giras
	if motor.estado.etapa != "gobierno" or g.cfg().is_empty() or (g.cfg()["excluidas"] as Array).has(region_id):
		return
	var a := g.activa()
	if not a.is_empty() or g.semanas_para_poder() > 0:
		col.add_child(Tema.etiqueta(PanelGira.estado_corto(motor), 12, Tema.ORO))
	var b := Tema.boton(Idioma.t("Ver la gira") if not a.is_empty() else Idioma.t("Planear una gira aquí"), Tema.ORO, Tema.TINTA, 13, 48)
	b.name = "Gira"
	b.pressed.connect(func() -> void:
		var p := get_parent()
		queue_free()
		if p != null:
			p.add_child(PanelGira.crear(motor, region_id, al_gira)))
	pie.add_child(b)
