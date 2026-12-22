class_name MovilizacionesTextos
extends RefCounted
## Textos y avisos de las movilizaciones de gremios (Movilizaciones), desde data/lineas_personajes.json › movilizaciones: nombre del
## gremio y de sus tres fases, título, descripción, la línea del dirigente y las cuatro cartas de respuesta. El aviso lleva «movilizacion»
## con lo que la escena necesita (gremio, fases, fase actual, dirigente con su cara, la ley y el costo por semana). Solo texto y
## presentación: no cambia la partida. La elección de cada línea es determinista (Huella.fnv32 de la semilla, la semana y la clave).

const _NADA := {}


static func _l(es: bool = false) -> Dictionary:
	## `es`: del original en español (lo que entra al estado de la partida no cambia con el idioma).
	return (FichasPersonajes.lineas_es() if es else FichasPersonajes.lineas()).get("movilizaciones", _NADA)


static func _elegir(m: MotorTurno, lista: Variant, clave: String) -> String:
	if not lista is Array or (lista as Array).is_empty():
		return ""
	return String(lista[Huella.fnv32("%d:%d:%s" % [m.estado.semilla, m.eventos.semana_abs(), clave]) % (lista as Array).size()])


static func _llenar(t: String, v: Dictionary) -> String:
	for k in v:
		t = t.replace("{%s}" % String(k), String(v[k]))
	return t


static func datos_gremio(g: String, es: bool = false) -> Dictionary:
	## Textos del gremio: {nombre, corto, fases: [3]}.
	return _l(es).get("gremios", _NADA).get(g, _NADA)


static func nombre_gremio(g: String, es: bool = false) -> String:
	## Nombre del gremio para los textos («los camioneros»).
	return String(datos_gremio(g, es).get("nombre", g))


static func fases(g: String, es: bool = false) -> Array:
	## Nombres de las tres fases del gremio (marcha, paro y paro nacional, o los suyos).
	var f: Variant = datos_gremio(g, es).get("fases")
	return f if f is Array and (f as Array).size() == 3 else _l(es).get("fases", ["", "", ""])


static func ref_prensa(g: String, fase: int) -> String:
	## Titular corto para la prensa: el de la fase (0 a 2) o, con fase -1, el del acuerdo («Paro en los puertos», «Acuerdo con los portuarios»).
	## Va al registro y a la prensa (estado de la partida): sale del original en español, no de la copia traducida.
	var d := datos_gremio(g, true)
	if fase < 0:
		return String(d.get("acuerdo_prensa", ""))
	var p: Variant = d.get("prensa")
	return String(p[fase]) if p is Array and fase < (p as Array).size() else String(fases(g, true)[fase])


static func lider(m: MotorTurno, mv: Movilizaciones, g: String, linea: String) -> Dictionary:
	## Quien habla por el gremio: su dirigente del elenco ampliado o, si no tiene, su vocero de data/figuras_entorno.json («gremio:<id>»).
	## {id, nombre, cargo, rol, animo, linea, retrato}.
	var lid := String(mv.gremio(g).get("lider", ""))
	if lid != "":
		var f := m.mod.profundidad.ficha(lid)
		if not f.is_empty():
			return {"id": lid, "nombre": String(f.get("nombre", lid)), "cargo": String(f.get("cargo", "")), "rol": LineasPersonajes.rol_de(f),
				"animo": "molesto", "linea": linea, "retrato": {}}
	var v: Dictionary = FichasPersonajes.entorno().get("gremio:" + g, _NADA)
	return {"id": "gremio:" + g, "nombre": String(v.get("nombre", "")), "cargo": String(v.get("rol", "")), "rol": "otro", "animo": "molesto",
		"linea": linea, "retrato": v.get("retrato", _NADA)}


static func evento(m: MotorTurno, mv: Movilizaciones, act: Dictionary) -> Dictionary:
	## Aviso con decisión de la fase abierta de la movilización `act` (Movilizaciones.activa()).
	var l := _l()
	var g := String(act["g"])
	var fase := int(act["fase"])
	var fs := fases(g)
	var carta: Dictionary = m._cartas_por_id.get(String(act["carta"]), _NADA)
	var tramite := String(act["ley"]) == "tramite"
	var v := _valores(g, fase, carta, act, false)
	var k := str(fase)
	var desc := _llenar(_elegir(m, l.get("descripcion", _NADA).get(k), "mov_d"), v)
	desc += " " + _llenar(String(l.get("ley_" + ("tramite" if tramite else "aprobada"), "")), v)
	var ops: Array = []
	var txt: Dictionary = l.get("opciones", _NADA)
	for o in Movilizaciones.OPCIONES:
		var clave := String(o)
		if o == "cambiar":
			clave = "cambiar_tramite" if tramite else "cambiar_aprobada"
		var op := {"texto": String(txt.get(clave, clave)), "efectos": mv.efectos_opcion(String(o), act)}
		var r := mv.riesgo_opcion(String(o), act)
		if not r.is_empty():
			op["riesgo"] = r
		ops.append(op)
	var costo := mv.costo_semana(act)
	var tit := _llenar(_elegir(m, l.get("titulo", _NADA).get(k), "mov_t"), v)
	var tit_es := _llenar(_elegir(m, _l(true).get("titulo", _NADA).get(k), "mov_t"), _valores(g, fase, carta, act, true))
	return {"id": String(act["id"]), "titulo": tit.left(1).to_upper() + tit.substr(1), "titulo_es": tit_es.left(1).to_upper() + tit_es.substr(1),
		"descripcion": desc.left(1).to_upper() + desc.substr(1),
		"hora": "09:30", "votacion": null, "efectos": [], "menor": false, "opciones": ops,
		"movilizacion": {"g": g, "nombre": String(datos_gremio(g).get("corto", g)), "fases": fs, "fase": fase,
			"lider": lider(m, mv, g, _elegir(m, l.get("lineas", _NADA).get(k), "mov_l")), "ley": v["ley"], "tramite": tramite,
			"semanas": m.eventos.semana_abs() - int(act["desde"]) + 1, "costo": costo, "regional": mv.costo_regional(act),
			"regiones": (mv.gremio(g).get("regiones", []) as Array).size(), "bonos": mv.bonos()}}


static func _valores(g: String, fase: int, carta: Dictionary, act: Dictionary, es: bool) -> Dictionary:
	var fs := fases(g, es)
	return {"gremio": nombre_gremio(g, es), "corto": String(datos_gremio(g, es).get("corto", g)), "fase": String(fs[fase]), "fase_min": String(fs[fase]).to_lower(),
		"ley": String(carta.get("titulo", act["carta"]))}


static func fin(m: MotorTurno, act: Dictionary, como: String) -> Dictionary:
	## Aviso breve sin decisión: el gremio se desgastó, el paro nacional se agotó, la ley cayó en el Congreso o la mesa terminó.
	var t: Dictionary = _l().get("fin", _NADA).get(como, _NADA)
	var carta: Dictionary = m._cartas_por_id.get(String(act["carta"]), _NADA)
	var v := {"gremio": nombre_gremio(String(act["g"])), "corto": String(datos_gremio(String(act["g"])).get("corto", act["g"])),
		"ley": String(carta.get("titulo", act["carta"]))}
	var t0 := _llenar(String(t.get("titulo", "")), v)
	return {"id": "mov_fin_%s_%d" % [como, m.eventos.semana_abs()], "titulo": t0.left(1).to_upper() + t0.substr(1),
		"descripcion": _llenar(String(t.get("descripcion", "")), v), "hora": "18:00", "votacion": null, "efectos": [], "menor": true}  # aviso breve: el desenlace no gasta una pantalla (ritmo de eventos)
