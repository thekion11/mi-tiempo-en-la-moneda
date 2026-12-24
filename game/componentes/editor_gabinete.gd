class_name EditorGabinete
extends RefCounted
## Pestaña «Gabinete» del editor de escenarios (antes dentro de PantallaEditorEscenario; R2-editor, 23-dic-2026: evaluación «no se puede
## elegir el gabinete sugerido; son 25 tarjetas sin buscador»). Un buscador por cartera o nombre y la lista plegable de los ministerios:
## al abrir uno se elige su ministro sugerido (`gabinete_sugerido`, InicioEscenario: el gabinete parte con él y se puede cambiar) y se
## cambian el alias y el partido de cada candidato (`ministros`).

static var filtro := ""  # lo escrito en el buscador (se recuerda al rearmar la pestaña)
const CERRADO := "-"  # ningún ministerio abierto (al entrar por primera vez se abre el primero)


static func carteras(datos: Dictionary) -> Array:
	## [[ministerio, nombre de la cartera]] en el orden de data/ministros.json.
	var out: Array = []
	var vistos := {}
	for m in datos.get("ministros", []):
		var k := String(m["ministerio"])
		if not vistos.has(k):
			vistos[k] = true
			out.append([k, Idioma.t(String(m["cartera"]))])
	return out


static func alias_de(ed: PantallaEditorEscenario, m: Dictionary) -> String:
	var c: Dictionary = (ed.escenario.get("ministros", {}) as Dictionary).get(String(m["id"]), {})
	return str(c.get("alias", m.get("alias", "")))


static func poner_sugerido(e: Dictionary, ministerio: String, mid: String) -> void:
	## Fija (o quita, con "") el ministro sugerido de un ministerio.
	var g: Dictionary = e.get("gabinete_sugerido", {}) if e.get("gabinete_sugerido") is Dictionary else {}
	if mid == "":
		g.erase(ministerio)
	else:
		g[ministerio] = mid
	EditorCampos.poner(e, "gabinete_sugerido", g)


static func construir(ed: PantallaEditorEscenario) -> void:
	var c := ed.cuerpo
	var mins: Array = ed.datos.get("ministros", []) as Array
	var g: Dictionary = ed.escenario.get("gabinete_sugerido", {}) if ed.escenario.get("gabinete_sugerido") is Dictionary else {}
	if ed.ministerio == "" and not mins.is_empty():
		ed.ministerio = String(mins[0]["ministerio"])
	c.add_child(Tema.etiqueta(Idioma.t("Ministros sugeridos: %d de %d. Los demás se llenan solos y el jugador puede cambiarlos al empezar.") % [g.size(), carteras(ed.datos).size()], 12, Tema.CREMA, false, 600))
	var busca := Tema.campo(Idioma.t("Buscar cartera o ministro"), 40, filtro)
	busca.name = "BuscarMinisterio"
	busca.text_changed.connect(func(t: String) -> void:
		filtro = t
		_lista(ed, c.get_node("Carteras") as VBoxContainer, mins, g))
	c.add_child(busca)
	var caja := VBoxContainer.new()
	caja.name = "Carteras"
	caja.add_theme_constant_override("separation", 6)
	c.add_child(caja)
	_lista(ed, caja, mins, g)


static func _lista(ed: PantallaEditorEscenario, caja: VBoxContainer, mins: Array, g: Dictionary) -> void:
	for h in caja.get_children():
		caja.remove_child(h)
		h.queue_free()
	var f := filtro.strip_edges().to_lower()
	var hay := false
	for par in carteras(ed.datos):
		var k := String(par[0])
		var cands: Array = mins.filter(func(m: Dictionary) -> bool: return String(m["ministerio"]) == k)
		if f != "" and not String(par[1]).to_lower().contains(f) and not cands.any(func(m: Dictionary) -> bool: return alias_de(ed, m).to_lower().contains(f)):
			continue
		hay = true
		var sug := ""
		for m in cands:
			if String(m["id"]) == str(g.get(k, "")):
				sug = alias_de(ed, m)
		var abierto := ed.ministerio == k
		var b := Tema.boton("%s\n%s" % [String(par[1]), Idioma.t("Sugerido: %s") % sug if sug != "" else Idioma.t("Relleno automático")], Tema.PANEL, Tema.TEXTO, 13, 56)
		b.name = "Cartera_" + k
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Tema.estilo_tarjeta(b)
		if abierto:
			b.add_theme_stylebox_override("normal", Tema.caja(Color("#1A4C73"), 16, Tema.ORO, 2))
		b.pressed.connect(func() -> void:
			ed.ministerio = CERRADO if abierto else k
			ed.ir("gabinete"))
		caja.add_child(b)
		if abierto:
			_ministerio(ed, caja, k, cands, g)
	if not hay:
		caja.add_child(Tema.etiqueta("Ninguna cartera coincide con la búsqueda.", 12, Tema.TEXTO_SUAVE))


static func _ministerio(ed: PantallaEditorEscenario, caja: VBoxContainer, k: String, cands: Array, g: Dictionary) -> void:
	var ops: Array = [["", "Relleno automático"]]
	for m in cands:
		ops.append([String(m["id"]), "%s · %s" % [alias_de(ed, m), Idioma.t(String(m.get("rasgo", "")))]])
	EditorCampos.selector(caja, "Sugerido", "Ministro sugerido", ops, str(g.get(k, "")), func(v: Variant) -> void:
		poner_sugerido(ed.escenario, k, String(v))
		ed.cambio()
		ed.ir("gabinete"))
	var partidos := ed.catalogo()
	var cambios: Dictionary = ed.escenario.get("ministros", {})
	for m in cands:
		var mid := String(m["id"])
		var tarjeta := PanelContainer.new()
		tarjeta.name = "Ministro_" + mid
		tarjeta.add_theme_stylebox_override("panel", Tema.caja(Color("#123A58"), 12, Color("#2E6490"), 1))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		tarjeta.add_child(v)
		v.add_child(Tema.etiqueta(Idioma.t(String(m.get("rasgo", ""))), 11, Tema.TEXTO_SUAVE))
		var c: Dictionary = cambios.get(mid, {})
		var al := Tema.campo(Idioma.t("Alias"), 60, String(c.get("alias", m.get("alias", ""))))
		al.name = "Alias"
		al.text_changed.connect(func(t: String) -> void: ed.poner_ministro(mid, "alias", t))
		v.add_child(al)
		var pops: Array = [[Escenario.SIN_MILITANCIA, "Independiente"]]
		for p in partidos:
			pops.append([String(p["id"]), "%s · %s" % [String(p["sigla"]), Idioma.t(String(p["nombre"]))]])
		EditorCampos.selector(v, "PartidoMinistro", "", pops, String(c.get("partido", m.get("partido", ""))), func(x: Variant) -> void: ed.poner_ministro(mid, "partido", String(x)))
		caja.add_child(tarjeta)
