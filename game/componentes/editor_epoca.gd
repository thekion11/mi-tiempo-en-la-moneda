class_name EditorEpoca
extends RefCounted
## Pestaña «Época» del editor de escenarios (R2-editor, 23-dic-2026; evaluación: «el editor no edita calendario, economía, congreso,
## jugador, rival ni historia_siguiente»). Arma con controles táctiles los campos de la raíz que ya existen en el formato:
## `calendario.inicio_mandato` (EscenarioCalendario), `congreso` o `sin_congreso` (EscenarioCamaras), `economia` con la inflación inicial
## y media, el informe y el contexto (EscenarioEconomia), y los modos `jugador`, `rival` e `historia_siguiente` (EscenarioModos). Solo
## escribe lo que cambia: cada sección se apaga con su casilla y entonces el campo sale del escenario. La validación es la de siempre
## (Escenario.errores, pestaña Revisar).

const INFLACION := "inflacion"
const FECHA_EJEMPLO := "1990-03-11"


static func construir(ed: PantallaEditorEscenario) -> void:
	var c := ed.cuerpo
	var e := ed.escenario
	var r := Escenario.reglas(ed.datos)
	c.add_child(Tema.etiqueta("Lo que hace distinta a tu época: cuándo empieza el mandato, cómo es el Congreso, la economía y a quién encarnas.", 11, Tema.TEXTO_SUAVE))
	_calendario(ed, c, e)
	_congreso(ed, c, e)
	_economia(ed, c, e, r)
	_personajes(ed, c, e, r)


static func _calendario(ed: PantallaEditorEscenario, c: VBoxContainer, e: Dictionary) -> void:
	EditorCampos.seccion(c, Idioma.t("Calendario"))
	var hay := EscenarioCalendario.hay(e)
	EditorCampos.casilla(c, "CalendarioPropio", "El mandato empieza en otra fecha", hay, func(v: bool) -> void:
		if v:
			e[EscenarioCalendario.CAMPO] = {"inicio_mandato": FECHA_EJEMPLO}
		else:
			e.erase(EscenarioCalendario.CAMPO)
		ed.cambio()
		ed.ir("epoca"))
	if not hay:
		c.add_child(Tema.etiqueta(Idioma.t("El mandato empieza el %s, como en el juego.") % String(ed.datos["leyes"]["calendario"]["fecha_inicio_mandato"]), 11, Tema.TEXTO_SUAVE))
		return
	var cal: Dictionary = e[EscenarioCalendario.CAMPO]
	var aviso := Tema.etiqueta("", 11, Tema.mal())
	var revisar := func(t: String) -> void:
		aviso.text = "" if EscenarioCalendario.fecha_valida(t) else Idioma.t("Escribe la fecha como AAAA-MM-DD, por ejemplo 1990-03-11.")
		aviso.visible = aviso.text != ""
	EditorCampos.texto(c, "InicioMandato", "Primer día del mandato (AAAA-MM-DD)", str(cal.get("inicio_mandato", "")), 10, func(t: String) -> void:
		cal["inicio_mandato"] = t.strip_edges()
		revisar.call(t.strip_edges())
		ed.cambio(), FECHA_EJEMPLO)
	revisar.call(str(cal.get("inicio_mandato", "")))
	c.add_child(aviso)
	c.add_child(Tema.etiqueta("Con otra fecha, la campaña se corre igual y no hay elecciones de mitad de mandato ni cumbres de hoy.", 11, Tema.TEXTO_SUAVE))


static func _congreso(ed: PantallaEditorEscenario, c: VBoxContainer, e: Dictionary) -> void:
	EditorCampos.seccion(c, Idioma.t("Congreso"))
	var hc: Dictionary = ed.datos["leyes"]["hemiciclo"]
	var modo := "sin" if EscenarioCamaras.es_sin(e) else ("propio" if e.get(EscenarioCamaras.CAMPO) is Dictionary else "hoy")
	var opciones := [["hoy", Idioma.t("Congreso de hoy (%d senadores y %d diputados)") % [int(hc["total_senadores"]), int(hc["total_diputados"])]],
		["propio", "Cámaras de otro tamaño"], ["sin", "Sin Congreso: se gobierna por decreto"]]
	EditorCampos.selector(c, "ModoCongreso", "", opciones, modo, func(v: Variant) -> void:
		poner_congreso(e, String(v), int(hc["total_senadores"]), int(hc["total_diputados"]))
		ed.cambio()
		ed.ir("epoca"))
	if modo == "propio":
		var cam: Dictionary = e[EscenarioCamaras.CAMPO]
		for par in [["senadores", "Senadores", "total_senadores"], ["diputados", "Diputados", "total_diputados"]]:
			var k := String(par[0])
			EditorCampos.numero(c, "Camara_" + k, String(par[1]), float(cam.get(k, hc[par[2]])), 1.0, float(hc[par[2]]), 1.0, func(x: float) -> void:
				cam[k] = int(x)
				ed.cambio())
		c.add_child(Tema.etiqueta("Los escaños de los partidos y tu bancada se miden contra estas cámaras: ajústalos en Partidos.", 11, Tema.TEXTO_SUAVE))
	elif modo == "sin":
		c.add_child(Tema.etiqueta("Las leyes se promulgan sin votación ni Tribunal Constitucional, y no hay elección parlamentaria.", 11, Tema.TEXTO_SUAVE))


static func poner_congreso(e: Dictionary, modo: String, sen: int, dip: int) -> void:
	## «hoy» quita los dos campos; «propio» parte de las cámaras de hoy; «sin» marca sin Congreso (y quita la bancada fija, que no vota).
	e.erase(EscenarioCamaras.CAMPO)
	e.erase(EscenarioCamaras.SIN)
	if modo == "propio":
		e[EscenarioCamaras.CAMPO] = {"senadores": sen, "diputados": dip}
	elif modo == "sin":
		e[EscenarioCamaras.SIN] = true


static func _economia(ed: PantallaEditorEscenario, c: VBoxContainer, e: Dictionary, r: Dictionary) -> void:
	EditorCampos.seccion(c, Idioma.t("Economía"))
	var eco: Dictionary = e.get(EscenarioEconomia.CAMPO, {}) if e.get(EscenarioEconomia.CAMPO) is Dictionary else {}
	var defs := {}
	for d in ed.datos["leyes"]["economia"]["indicadores"]:
		defs[String(d["id"])] = d
	var inf: Dictionary = defs.get(INFLACION, {})
	var tiene := (eco.get("indicadores", {}) as Dictionary).has(INFLACION) if eco.get("indicadores") is Dictionary else false
	EditorCampos.casilla(c, "InflacionPropia", "Inflación propia de la época", tiene, func(v: bool) -> void:
		var inds: Dictionary = eco.get("indicadores", {}) if eco.get("indicadores") is Dictionary else {}
		if v:
			inds[INFLACION] = {"inicial": float(inf.get("inicial", 0.0)), "media": float(inf.get("media", 0.0))}
		else:
			inds.erase(INFLACION)
		EditorCampos.poner(eco, "indicadores", inds)
		EditorCampos.poner(e, EscenarioEconomia.CAMPO, eco)
		ed.cambio()
		ed.ir("epoca"))
	if tiene and not inf.is_empty():
		var x: Dictionary = eco["indicadores"][INFLACION]
		var hi := EscenarioEconomia.techo(inf)
		for par in [["inicial", "Inflación al empezar (%)"], ["media", "Inflación a la que vuelve (%)"]]:
			var k := String(par[0])
			EditorCampos.numero(c, "Inflacion_" + k, String(par[1]), float(x.get(k, inf.get(k, 0.0))), float(inf["min"]), hi, 0.5, func(v: float) -> void:
				x[k] = v
				ed.cambio(), 1)
		c.add_child(Tema.etiqueta(Idioma.t("De %s a %s %%. La aprobación y la caja se mueven con la distancia a la media.") % [Tema.dec(float(inf["min"])), Tema.dec(hi)], 11, Tema.TEXTO_SUAVE))
	EditorCampos.casilla(c, "Informe", "Informe económico trimestral", eco.get("informe", true) != false, func(v: bool) -> void:
		if v:
			eco.erase("informe")
		else:
			eco["informe"] = false
		EditorCampos.poner(e, EscenarioEconomia.CAMPO, eco)
		ed.cambio())
	EditorCampos.parrafo(c, "ContextoEconomia", "La economía de la época (opcional; Hacienda lo muestra)", str(eco.get("contexto", "")), int(r.get("max_contexto_economia", 0)), func(t: String) -> void:
		EditorCampos.poner(eco, "contexto", t)
		EditorCampos.poner(e, EscenarioEconomia.CAMPO, eco)
		ed.cambio(), "Cifras de la época y su fuente")


static func _personajes(ed: PantallaEditorEscenario, c: VBoxContainer, e: Dictionary, r: Dictionary) -> void:
	EditorCampos.seccion(c, Idioma.t("Personajes e historia"))
	var partidos: Array = []
	for p in ed.catalogo():
		partidos.append([String(p["id"]), "%s · %s" % [String(p["sigla"]), Idioma.t(String(p["nombre"]))]])
	var primero := String(partidos[0][0]) if not partidos.is_empty() else ""
	var j: Dictionary = e.get(EscenarioModos.JUGADOR, {}) if e.get(EscenarioModos.JUGADOR) is Dictionary else {}
	EditorCampos.casilla(c, "JugadorFijo", "Quien juega entra a un partido del escenario, con nombre propio", not j.is_empty(), func(v: bool) -> void:
		if v:
			e[EscenarioModos.JUGADOR] = {"partido": primero}
		else:
			e.erase(EscenarioModos.JUGADOR)
		ed.cambio()
		ed.ir("epoca"))
	if not j.is_empty():
		EditorCampos.selector(c, "JugadorPartido", "Partido", partidos, str(j.get("partido", "")), func(v: Variant) -> void:
			j["partido"] = String(v)
			ed.cambio())
		for par in [["nombre", "Nombre (opcional)", "max_alias"], ["cargo", "Cargo al empezar (opcional)", "max_cargo_jugador"]]:
			var k := String(par[0])
			EditorCampos.texto(c, "Jugador_" + k, String(par[1]), str(j.get(k, "")), int(r.get(par[2], 0)), func(t: String) -> void:
				EditorCampos.poner(j, k, t)
				ed.cambio())
		EditorCampos.parrafo(c, "Jugador_resena", "Quién es (opcional)", str(j.get("resena", "")), int(r.get("max_resena_jugador", 0)), func(t: String) -> void:
			EditorCampos.poner(j, "resena", t)
			ed.cambio())
	var rv: Dictionary = e.get(EscenarioModos.RIVAL, {}) if e.get(EscenarioModos.RIVAL) is Dictionary else {}
	EditorCampos.casilla(c, "RivalFijo", "Rival con nombre en la campaña", not rv.is_empty(), func(v: bool) -> void:
		if v:
			e[EscenarioModos.RIVAL] = {"nombre": Idioma.t("Rival")}
		else:
			e.erase(EscenarioModos.RIVAL)
		ed.cambio()
		ed.ir("epoca"))
	if not rv.is_empty():
		EditorCampos.texto(c, "Rival_nombre", "Nombre del rival", str(rv.get("nombre", "")), int(r.get("max_alias", 0)), func(t: String) -> void:
			rv["nombre"] = t
			ed.cambio())
		EditorCampos.selector(c, "RivalPartido", "Partido del rival", [["", "Sin partido"]] + partidos, str(rv.get("partido", "")), func(v: Variant) -> void:
			EditorCampos.poner(rv, "partido", String(v))
			ed.cambio())
		EditorCampos.texto(c, "Rival_estilo", "Cómo debate (opcional)", str(rv.get("estilo", "")), int(r.get("max_texto_evento", 0)), func(t: String) -> void:
			EditorCampos.poner(rv, "estilo", t)
			ed.cambio())
	EditorCampos.parrafo(c, "HistoriaSiguiente", "Lo que vino después en la historia (opcional; sale al final)", str(e.get(EscenarioModos.HISTORIA, "")), int(r.get("max_historia_siguiente", 0)), func(t: String) -> void:
		EditorCampos.poner(e, EscenarioModos.HISTORIA, t)
		ed.cambio())
