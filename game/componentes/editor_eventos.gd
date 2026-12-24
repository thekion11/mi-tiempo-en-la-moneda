class_name EditorEventos
extends RefCounted
## Pestaña «Eventos» del editor de escenarios (R2-editor, 23-dic-2026): arma los eventos programados propios del escenario (`eventos`,
## sim/escenario_eventos.gd) sin escribir JSON. Cada evento lleva título, descripción, la semana del mandato en que llega, de 2 a 4
## opciones con sus efectos (los indicadores que permite el formato, con el tope ±max_delta_evento de data/escenarios/reglas.json), lo
## que pasó en la realidad y la fuente. Los ids se ponen solos («esc_ev_N»). Un evento de otra etapa (copiado de una época) se edita igual
## y conserva su etapa. La validación es la de siempre (Escenario.errores, pestaña Revisar).

const PREFIJO := "esc_ev_"
const INDICADORES := [["aprobacion", "Aprobación"], ["capital", "Capital político"], ["cohesion", "Cohesión"], ["fiscal", "Caja fiscal"], ["riesgo_ejecucion", "Riesgo de ejecución"]]
const FAMILIAS := [["politica", "Política"], ["economia", "Economía"], ["social", "Social"], ["institucion", "Instituciones"], ["externo", "Exterior"], ["naturaleza", "Naturaleza"], ["partido", "Partidos"], ["descentralizacion", "Regiones"]]
const MIN_OPCIONES := 2
const ETAPAS := {"gobierno": "Gobierno", "campana": "Campaña", "previa": "Etapa previa", "oposicion": "Oposición"}


static func lista(ed: PantallaEditorEscenario) -> Array:
	if not (ed.escenario.get("eventos") is Array):
		ed.escenario["eventos"] = []
	return ed.escenario["eventos"]


static func construir(ed: PantallaEditorEscenario) -> void:
	var evs := lista(ed)
	if ed.item_abierto >= 0 and ed.item_abierto < evs.size() and evs[ed.item_abierto] is Dictionary:
		_formulario(ed, evs[ed.item_abierto])
		return
	ed.item_abierto = -1
	var c := ed.cuerpo
	var r := Escenario.reglas(ed.datos)
	c.add_child(Tema.etiqueta(Idioma.t("Hechos que llegan en una semana fija del mandato, con opciones y sus efectos. Hasta %d.") % int(r.get("max_eventos", 0)), 11, Tema.TEXTO_SUAVE))
	for i in evs.size():
		var ev: Variant = evs[i]
		var tit := str((ev as Dictionary).get("titulo", "")) if ev is Dictionary else ""
		var dia := int((ev as Dictionary).get("dia_objetivo", 1)) if ev is Dictionary else 1
		var b := Tema.boton("%s\n%s" % [tit if tit != "" else Idioma.t("Evento sin título"), Idioma.t("Semana %d · %s") % [semana(dia), Idioma.t(String(ETAPAS.get(str((ev as Dictionary).get("etapa", "gobierno")) if ev is Dictionary else "", "")))]], Tema.PANEL, Tema.TEXTO, 13, 60)
		b.name = "Evento_%d" % i
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Tema.estilo_tarjeta(b)
		b.pressed.connect(func() -> void:
			ed.item_abierto = i
			ed.ir("eventos"))
		c.add_child(b)
	if evs.is_empty():
		c.add_child(Tema.etiqueta("Aún no hay eventos propios.", 13, Tema.TEXTO_SUAVE))
	if evs.size() < int(r.get("max_eventos", 0)):
		var ag := Tema.boton(Idioma.t("Agregar evento"), Tema.ORO, Tema.TINTA, 14, 48)
		ag.name = "AgregarEvento"
		ag.pressed.connect(func() -> void:
			ed.item_abierto = agregar(ed)
			ed.ir("eventos"))
		c.add_child(ag)


static func semana(dia: int) -> int:
	@warning_ignore("integer_division")
	return (maxi(1, dia) - 1) / 7 + 1


static func id_libre(ed: PantallaEditorEscenario) -> String:
	var usados := {}
	for ev in lista(ed):
		if ev is Dictionary:
			usados[str(ev.get("id", ""))] = true
	var n := 1
	while usados.has(PREFIJO + str(n)):
		n += 1
	return PREFIJO + str(n)


static func agregar(ed: PantallaEditorEscenario) -> int:
	## Agrega un evento de gobierno en la semana 10 con dos opciones de ejemplo; devuelve su lugar en la lista.
	var evs := lista(ed)
	evs.append({"id": id_libre(ed), "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 64, "titulo": Idioma.t("Nuevo evento"),
		"descripcion": Idioma.t("Qué pasa y por qué importa."), "familia": "politica",
		"opciones": [{"texto": Idioma.t("Ceder"), "efectos": [{"ind": "capital", "delta": -2}]}, {"texto": Idioma.t("Resistir"), "efectos": [{"ind": "cohesion", "delta": -2}]}]})
	ed.cambio()
	return evs.size() - 1


static func borrar(ed: PantallaEditorEscenario, i: int) -> void:
	var evs := lista(ed)
	if i >= 0 and i < evs.size():
		evs.remove_at(i)
	if evs.is_empty():
		ed.escenario.erase("eventos")
	ed.cambio()


static func _formulario(ed: PantallaEditorEscenario, ev: Dictionary) -> void:
	var c := ed.cuerpo
	var r := Escenario.reglas(ed.datos)
	EditorCampos.texto(c, "Evento_titulo", "Título", str(ev.get("titulo", "")), int(r.get("max_titulo_evento", 0)), func(t: String) -> void:
		ev["titulo"] = t
		ed.cambio())
	EditorCampos.parrafo(c, "Evento_descripcion", "Qué pasa", str(ev.get("descripcion", "")), int(r.get("max_texto_evento", 0)), func(t: String) -> void:
		ev["descripcion"] = t
		ed.cambio())
	var etapa := str(ev.get("etapa", "gobierno"))
	var dias := EscenarioEventos.dias_etapa(EscenarioCamaras.datos_con(ed.datos, ed.escenario)["leyes"], etapa)
	var fecha := Tema.etiqueta("", 11, Tema.TEXTO_SUAVE)
	var mostrar := func() -> void:
		var inicio := String(ed.escenario[EscenarioCalendario.CAMPO]["inicio_mandato"]) if EscenarioCalendario.hay(ed.escenario) else String(ed.datos["leyes"]["calendario"]["fecha_inicio_mandato"])
		fecha.text = Idioma.t("Día %d del mandato (%s)") % [int(ev.get("dia_objetivo", 1)), EscenarioCalendario.correr(inicio, int(ev.get("dia_objetivo", 1)) - 1)] if etapa == "gobierno" and EscenarioCalendario.fecha_valida(inicio) \
				else Idioma.t("Día %d de la etapa") % int(ev.get("dia_objetivo", 1))
	EditorCampos.numero(c, "Evento_semana", "Semana", float(semana(int(ev.get("dia_objetivo", 1)))), 1.0, float(semana(dias)), 1.0, func(x: float) -> void:
		ev["dia_objetivo"] = mini(dias, (int(x) - 1) * 7 + 1)
		mostrar.call()
		ed.cambio())
	mostrar.call()
	c.add_child(fecha)
	EditorCampos.selector(c, "Evento_familia", "Tema", FAMILIAS, str(ev.get("familia", "politica")), func(v: Variant) -> void:
		ev["familia"] = String(v)
		ed.cambio())
	_opciones(ed, c, ev, r)
	EditorCampos.parrafo(c, "Evento_historia", "Qué pasó en la realidad (opcional; se muestra después de decidir)", str(ev.get("historia", "")), int(r.get("max_texto_evento", 0)), func(t: String) -> void:
		EditorCampos.poner(ev, "historia", t)
		ed.cambio())
	EditorCampos.texto(c, "Evento_fuente", "Fuente (opcional: institución y título, sin enlaces)", str(ev.get("fuente", "")), int(r.get("max_fuente_evento", 0)), func(t: String) -> void:
		EditorCampos.poner(ev, "fuente", t)
		ed.cambio())
	var listo := Tema.boton(Idioma.t("Listo"), Tema.ORO, Tema.TINTA, 14, 48)
	listo.name = "ListoEvento"
	listo.pressed.connect(ed.volver)
	c.add_child(listo)
	var bo := Tema.boton_secundario(Idioma.t("Borrar este evento"), Tema.BAJA, 46)
	bo.name = "BorrarEvento"
	bo.pressed.connect(func() -> void:
		borrar(ed, ed.item_abierto)
		ed.item_abierto = -1
		ed.ir("eventos"))
	c.add_child(bo)


static func _opciones(ed: PantallaEditorEscenario, c: VBoxContainer, ev: Dictionary, r: Dictionary) -> void:
	if ev.get("memoria") == true:  # aviso de memoria (épocas): sin opciones ni efectos
		c.add_child(Tema.etiqueta("Aviso de memoria: se muestra sin opciones ni efectos.", 12, Tema.CREMA))
		return
	if not (ev.get("opciones") is Array):
		ev["opciones"] = []
	ev.erase("efectos_base")  # con opciones no se aplica
	var ops: Array = ev["opciones"]
	var tope := float(r.get("max_delta_evento", 0))
	for k in ops.size():
		var op: Dictionary = ops[k]
		var caja := PanelContainer.new()
		caja.name = "Opcion_%d" % k
		caja.add_theme_stylebox_override("panel", Tema.caja(Color("#123A58"), 12, Color("#2E6490"), 1))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		caja.add_child(v)
		EditorCampos.texto(v, "Opcion_texto", Idioma.t("Opción %d") % (k + 1), str(op.get("texto", "")), int(r.get("max_opcion_evento", 0)), func(t: String) -> void:
			op["texto"] = t
			ed.cambio())
		EditorEfectos.filas(ed, v, op, "efectos", INDICADORES, func(_ind: String) -> float: return tope, 1.0, int(r.get("max_efectos_evento", 0)), "eventos")
		if ops.size() > MIN_OPCIONES:
			var q := Tema.boton_secundario(Idioma.t("Quitar esta opción"), Tema.BAJA, 44)
			q.name = "QuitarOpcion"
			q.pressed.connect(func() -> void:
				ops.remove_at(k)
				ed.cambio()
				ed.ir("eventos"))
			v.add_child(q)
		c.add_child(caja)
	if ops.size() < int(r.get("max_opciones_evento", 0)):
		var ag := Tema.boton_secundario(Idioma.t("Agregar opción"), Tema.ORO, 46)
		ag.name = "AgregarOpcion"
		ag.pressed.connect(func() -> void:
			ops.append({"texto": Idioma.t("Otra salida"), "efectos": [{"ind": "capital", "delta": -1}]})
			ed.cambio()
			ed.ir("eventos"))
		c.add_child(ag)
