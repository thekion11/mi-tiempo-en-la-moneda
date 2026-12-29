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
	if m.mod.voz.activo() and not m.regiones.catalogo.is_empty() and not m.mod.voz.vista(String(m.regiones.catalogo[0]["id"])).is_empty():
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
	mapa.queue_redraw()
	if mapa._vivo != null:
		mapa._vivo.queue_redraw()


static func _nueva() -> Dictionary:
	return {"colores": {}, "textos": {}, "valores": {}, "leyenda": [], "resumen": ""}


static func _obras(m: MotorTurno) -> Dictionary:
	var c := _nueva()
	var en := {}
	var fin := {}
	for o in m.estado.obras_en_curso:
		en[String(o["region"])] = int(en.get(String(o["region"]), 0)) + 1
	for o in m.estado.obras_terminadas:
		fin[String(o["region"])] = int(fin.get(String(o["region"]), 0)) + 1
	for r in m.regiones.catalogo:
		var id := String(r["id"])
		var a := int(en.get(id, 0))
		var b := int(fin.get(id, 0))
		c["colores"][id] = Tema.ORO if a > 0 else (Tema.bien() if b > 0 else SIN_DATO)
		c["textos"][id] = str(a + b)
		c["valores"][id] = float(a + b)
	c["leyenda"] = [[Tema.ORO, "En construcción"], [Tema.bien(), "Terminadas"], [SIN_DATO, "Sin obras"]]
	c["resumen"] = Tema.cuantos(m.estado.obras_en_curso.size(), "en curso", "en curso")
	return c


static func _color_trato(m: MotorTurno, rel: float) -> Color:
	## Rojo y verde solo para quien está en contra o contigo; al medio, del naranja al amarillo verdoso según cuánto falta para cada lado.
	var a: Dictionary = m.mod.voz.cfg()["animo"]
	return _color_tramo(rel, float(a["molesto"]), float(a["contento"]))


static func _color_tramo(v: float, bajo: float, alto: float) -> Color:
	if v >= alto:
		return Tema.color_aprobacion(60.0)
	return Tema.color_aprobacion(30.0) if v < bajo else Tema.color_aprobacion(remap(v, bajo, alto, 38.0, 49.0))


static func _leyenda_trato() -> Array:
	return [[Tema.color_aprobacion(60.0), "Contigo"], [Tema.color_aprobacion(45.0), "Ni contigo ni en contra"], [Tema.color_aprobacion(30.0), "En contra"]]


static func _gobernadores(m: MotorTurno) -> Dictionary:
	## Cómo se lleva contigo quien gobierna cada región (0 a 100). Es la relación que acelera o frena sus obras.
	var c := _nueva()
	var contigo := 0
	for r in m.regiones.catalogo:
		var id := String(r["id"])
		var rel := float(m.mod.voz.vista(id)["gobernador"]["relacion"])
		_poner(c, id, rel, "%d" % roundi(rel), _color_trato(m, rel))
		contigo += 1 if rel >= float(m.mod.voz.cfg()["animo"]["contento"]) else 0
	c["leyenda"] = _leyenda_trato()
	c["resumen"] = Idioma.t("%d de %d contigo") % [contigo, m.regiones.catalogo.size()]
	return c


static func _alcaldes(m: MotorTurno) -> Dictionary:
	## Antes de las municipales de tu gobierno, el trato promedio con las alcaldías de cada región; después, cuántas ganó tu sector.
	var c := _nueva()
	var res: Dictionary = m.intermedias.resultado()
	var gano := {}
	for f in res.get("regiones", []):
		if f.has("alcaldias_oficialismo") and int(f["alcaldias_total"]) > 0:
			gano[String(f["id"])] = f
	var contigo := 0
	for r in m.regiones.catalogo:
		var id := String(r["id"])
		if gano.has(id):
			var a := int(gano[id]["alcaldias_oficialismo"])
			var t := int(gano[id]["alcaldias_total"])
			var p := 100.0 * float(a) / float(t)
			_poner(c, id, p, "%d/%d" % [a, t], _color_tramo(p, 45.0, 55.0))
			continue
		var suma := 0.0
		var lista: Array = m.mod.voz.vista(id)["alcaldes"]
		for a in lista:
			suma += float(a["relacion"])
		var rel := suma / float(maxi(1, lista.size()))
		_poner(c, id, rel, "%d" % roundi(rel), _color_trato(m, rel))
		contigo += 1 if rel >= float(m.mod.voz.cfg()["animo"]["contento"]) else 0
	if gano.is_empty():
		c["leyenda"] = _leyenda_trato()
		c["resumen"] = Idioma.t("%d de %d regiones contigo") % [contigo, m.regiones.catalogo.size()]
	else:
		c["leyenda"] = [[Tema.color_aprobacion(60.0), "La mayoría es de tu sector"], [Tema.color_aprobacion(45.0), "Parejo"], [Tema.color_aprobacion(30.0), "La mayoría es opositora"]]
		c["resumen"] = Idioma.t("%d de %d de tu sector") % [int(res["alcaldias_oficialismo"]), int(res["alcaldias_total"])]
	return c


static func _poner(c: Dictionary, id: String, valor: float, texto: String, color: Color) -> void:
	c["colores"][id] = color
	c["textos"][id] = texto
	c["valores"][id] = valor
