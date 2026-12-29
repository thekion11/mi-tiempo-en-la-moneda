class_name CapasPintura
extends RefCounted
## De qué se pinta el mapa del día: aprobación (la de siempre), obras, alcaldes o gobernadores (entrada 36 del registro, antes el punto 127
## de la prueba del 3-dic). Solo lectura: obras del estado, relación de las autoridades (VozRegional) y municipales (MotorIntermedias).
## Una capa es {colores: {id: Color}, textos: {id: String}, valores: {id: float}, leyenda: [[Color, texto]], resumen}. {} es la aprobación.

const LISTA: Array[String] = ["aprobacion", "obras", "alcaldes", "gobernadores"]
const TITULOS := {"aprobacion": "Aprobación", "obras": "Obras", "alcaldes": "Alcaldes", "gobernadores": "Gobernadores"}
const SIN_DATO := Color("#274A66")

static var capa := "aprobacion"  # la elegida: se recuerda mientras la app está abierta, como el orden del riel


static func disponibles(m: MotorTurno) -> Array[String]:
	## Capas que hoy tienen algo que mostrar: solo gobernando, y las autoridades solo en las épocas con autoridades regionales.
	var r: Array[String] = ["aprobacion"]
	if m.estado.etapa != "gobierno":
		return r
	r.append("obras")
	if m.mod.voz.activo() and not EscenarioCalendario.otro_tiempo(m.estado.partido.get("escenario")):  # las del catálogo son las de hoy: en otra época no van
		r.append_array(["alcaldes", "gobernadores"])
	return r


static func actual(m: MotorTurno) -> String:
	## La capa elegida, o la aprobación si hoy esa no existe (en campaña, por ejemplo).
	return capa if disponibles(m).has(capa) else "aprobacion"


static func datos(m: MotorTurno, cual: String) -> Dictionary:
	match cual:
		"obras":
			return _obras(m)
		"alcaldes":
			return _alcaldes(m)
		"gobernadores":
			return _gobernadores(m)
	return {}


static func resumen(m: MotorTurno, cual: String) -> String:
	## La cifra grande de cada carta del selector.
	return Idioma.t("%s en el país") % Tema.pct(m.estado.ind("aprobacion")) if cual == "aprobacion" else String(datos(m, cual)["resumen"])


static func pintar(mapa: MapaChile, riel: RielRegiones, m: MotorTurno) -> void:
	## Pone la capa elegida en el mapa y en el riel (antes de pintar el riel).
	var c := datos(m, actual(m))
	riel.capa = c
	riel.boton_capa.visible = disponibles(m).size() > 1
	mapa.colores = c.get("colores", {})
	mapa.accessibility_name = Idioma.t("Mapa de Chile por %s: toca una región o usa la lista de regiones") % Idioma.t(String(TITULOS[actual(m)])).to_lower()
	riel.boton_capa.accessibility_description = Idioma.t("Ahora: %s") % Idioma.t(String(TITULOS[actual(m)]))
	mapa.queue_redraw()
	MiniMapa.al_dia(mapa)
	if mapa._vivo != null:
		mapa._vivo.queue_redraw()


static func descripcion(m: MotorTurno, regiones: Array) -> String:
	## Lo que se ve en el mapa, en palabras y de norte a sur, para el lector de pantalla.
	if actual(m) == "aprobacion":
		return Accesible.region_resumen(m.estado.aprobacion_regional, regiones)
	var c := datos(m, actual(m))
	var partes: Array[String] = []
	for r in regiones:
		if (c["textos"] as Dictionary).has(String(r["id"])):
			partes.append("%s %s" % [Idioma.t(String(r["nombre"])), c["textos"][String(r["id"])]])
	return "%s: %s." % [Idioma.t(String(TITULOS[actual(m)])), ", ".join(partes)]


static func _nueva() -> Dictionary:
	return {"colores": {}, "textos": {}, "valores": {}, "leyenda": [], "resumen": ""}


static func _regiones(m: MotorTurno) -> Array[String]:
	## Las regiones que son parte del país en la época de la partida.
	var fuera := EscenarioCascara.regiones_fuera(m.estado.partido.get("escenario"))
	var r: Array[String] = []
	for x in m.regiones.catalogo:
		if not fuera.has(String(x["id"])):
			r.append(String(x["id"]))
	return r


static func _obras(m: MotorTurno) -> Dictionary:
	var c := _nueva()
	var en := {}
	var fin := {}
	for o in m.estado.obras_en_curso:
		en[String(o["region"])] = int(en.get(String(o["region"]), 0)) + 1
	for o in m.estado.obras_terminadas:
		fin[String(o["region"])] = int(fin.get(String(o["region"]), 0)) + 1
	var curso := 0
	for id in _regiones(m):
		var a := int(en.get(id, 0))
		var b := int(fin.get(id, 0))
		curso += a
		_poner(c, id, float(a + b), str(a + b), Tema.ORO if a > 0 else (Tema.bien() if b > 0 else SIN_DATO))
	c["leyenda"] = [[Tema.ORO, "En obra"], [Tema.bien(), "Listas"], [SIN_DATO, "Sin obras"]]
	c["resumen"] = Tema.cuantos(curso, "en curso", "en curso")
	var sin := int(en.get("", 0)) + int(fin.get("", 0))  # jugaste su carta sin elegir región: existen, pero no hay dónde pintarlas
	if sin > 0:
		c["resumen"] += Idioma.t(" · %d sin región") % sin
	return c


static func _contento(m: MotorTurno) -> float:
	return float(m.mod.voz.cfg()["animo"]["contento"])


static func _color_trato(m: MotorTurno, rel: float) -> Color:
	## Rojo y verde solo para quien está en contra o contigo; al medio, del naranja al amarillo verdoso según cuánto falta para cada lado.
	return _color_tramo(rel, float(m.mod.voz.cfg()["animo"]["molesto"]), _contento(m))


static func _color_tramo(v: float, bajo: float, alto: float) -> Color:
	if v >= alto:
		return Tema.color_aprobacion(60.0)
	return Tema.color_aprobacion(30.0) if v < bajo else Tema.color_aprobacion(remap(v, bajo, alto, 38.0, 49.0))


static func _leyenda_tramos(alto: String, medio: String, bajo: String) -> Array:
	return [[Tema.color_aprobacion(60.0), alto], [Tema.color_aprobacion(45.0), medio], [Tema.color_aprobacion(30.0), bajo]]


static func _gobernadores(m: MotorTurno) -> Dictionary:
	## Cómo se lleva contigo quien gobierna cada región (0 a 100). Es la relación que acelera o frena sus obras.
	var c := _nueva()
	var contigo := 0
	var voz := m.mod.voz
	for id in _regiones(m):
		var rel := voz.relacion(String(voz.gobernador(voz.ids.find(id))["id"]))
		_poner(c, id, rel, str(floori(rel)), _color_trato(m, rel))
		contigo += 1 if rel >= _contento(m) else 0
	c["leyenda"] = _leyenda_tramos("Contigo", "Neutral", "Contra")
	c["resumen"] = Idioma.t("%d de %d contigo") % [contigo, (c["valores"] as Dictionary).size()]
	return c


static func _alcaldes(m: MotorTurno) -> Dictionary:
	## Antes de las municipales de tu gobierno, el trato promedio con las alcaldías de cada región; después, cuántas ganó tu sector.
	var c := _nueva()
	var res: Dictionary = m.estado.intermedias
	for f in res.get("regiones", []):
		if f.has("alcaldias_oficialismo") and int(f["alcaldias_total"]) > 0:
			var a := int(f["alcaldias_oficialismo"])
			var t := int(f["alcaldias_total"])
			_poner(c, String(f["id"]), 100.0 * float(a) / float(t), "%d/%d" % [a, t], _color_tramo(100.0 * float(a) / float(t), 45.0, 55.0))
	if not (c["valores"] as Dictionary).is_empty():
		c["leyenda"] = _leyenda_tramos("Mayoría", "Parejo", "Minoría")
		c["resumen"] = Idioma.t("%d de %d de tu sector") % [int(res["alcaldias_oficialismo"]), int(res["alcaldias_total"])]
		return c
	var contigo := 0
	var voz := m.mod.voz
	for id in _regiones(m):
		var suma := 0.0
		var lista: Array = voz.alc[voz.ids.find(id)]
		for a in lista:
			suma += voz.relacion(String(a["id"]))
		var rel := suma / float(maxi(1, lista.size()))
		_poner(c, id, rel, str(floori(rel)), _color_trato(m, rel))
		contigo += 1 if rel >= _contento(m) else 0
	c["leyenda"] = _leyenda_tramos("Contigo", "Neutral", "Contra")
	c["resumen"] = Idioma.t("%d de %d regiones contigo") % [contigo, (c["valores"] as Dictionary).size()]
	return c


static func _poner(c: Dictionary, id: String, valor: float, texto: String, color: Color) -> void:
	c["colores"][id] = color
	c["textos"][id] = texto
	c["valores"][id] = valor
