class_name CasosTextos
extends RefCounted
## Textos y avisos de los casos de corrupción (CasosCorrupcion), desde data/lineas_personajes.json › casos: nombre ficticio del caso,
## medio ficticio (data/prensa.json › medios), titular, la línea de quien lo destapa (periodista del elenco ampliado) y del ministro, las
## cuatro cartas y los avisos de resultado y seguimiento. Los textos nombran el ministerio, no a la persona. El aviso lleva «caso» con lo
## que la escena necesita para dibujar la portada y las dos caras. Solo texto y presentación: no cambia la partida.

const _NADA := {}


static func _l(es: bool = false) -> Dictionary:
	## `es`: del original en español (lo que entra al estado de la partida no cambia con el idioma).
	return (FichasPersonajes.lineas_es() if es else FichasPersonajes.lineas()).get("casos", _NADA)


static func _de(lista: Variant, n: int) -> String:
	if not lista is Array or (lista as Array).is_empty():
		return ""
	return String(lista[absi(n) % (lista as Array).size()])


static func _llenar(t: String, v: Dictionary) -> String:
	for k in v:
		t = t.replace("{%s}" % String(k), String(v[k]))
	return t


static func _mayuscula(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func nombre_caso(n: int, es: bool = false) -> String:
	## Nombre ficticio del caso número `n` de la partida.
	return _de(_l(es).get("nombres"), n)


static func medio(n: int, es: bool = false) -> String:
	## Nombre de un medio ficticio de data/prensa.json (o el genérico de los textos); `es`: del original en español.
	var ms: Dictionary = (TextosPrensa.datos_es() if es else TextosPrensa.datos()).get("medios", _NADA)
	if ms.is_empty():
		return String(_l(es).get("medio_generico", ""))
	var ks := ms.keys()
	ks.sort()
	return String(ms[ks[absi(n) % ks.size()]].get("nombre", ""))


static func periodista(m: MotorTurno, n: int) -> Dictionary:
	## Periodista del elenco ampliado que destapa el caso: {id, nombre, cargo, rol}.
	var ids := SectoresCadena.miembros("prensa")
	if ids.is_empty():
		return {}
	var id := ids[absi(n) % ids.size()]
	var f := m.mod.profundidad.ficha(id)
	return {"id": id, "nombre": String(f.get("nombre", id)), "cargo": String(f.get("cargo", "")), "rol": LineasPersonajes.rol_de(f), "animo": "neutral"}


static func valores(m: MotorTurno, act: Dictionary, es: bool = false) -> Dictionary:
	## Valores de los textos de un caso: {caso, medio, cargo (el ministerio)}; `es`: del original en español.
	return {"caso": nombre_caso(int(act["caso"]), es), "medio": medio(int(act["medio"]), es),
		"cargo": String(m.catalogo_ministros.get(String(act["slot"]), _NADA).get("cartera", ""))}


static func ref_limpio(m: MotorTurno, act: Dictionary) -> String:
	## Titular corto para la prensa cuando la investigación no halla responsabilidad («Caso X: sin responsables en el Ministerio de …»).
	## Va al registro y a la prensa (estado de la partida): sale de los textos en español, no de la copia traducida.
	return _mayuscula(_llenar(String(_l(true).get("prensa_limpio", "")), valores(m, act, true)))


static func ministro(m: MotorTurno, act: Dictionary, animo: String) -> Dictionary:
	## Lo que la escena muestra de quien dirige el ministerio del caso: {id, nombre, cargo, partido, rol, animo}.
	var id := String(act["min"])
	var f := m.mod.profundidad.ficha(id)
	return {"id": id, "nombre": String(f.get("nombre", m.catalogo_ministros.get(id, _NADA).get("alias", id))),
		"cargo": String(m.catalogo_ministros.get(String(act["slot"]), _NADA).get("cartera", f.get("cargo", ""))),
		"partido": ChoquesTextos.sigla(m, m.mod.choques.partido_de(id)), "rol": LineasPersonajes.rol_de(f), "animo": animo}


static func evento(m: MotorTurno, cc: CasosCorrupcion, act: Dictionary) -> Dictionary:
	## Aviso con decisión del caso abierto `act` (CasosCorrupcion.abierto()).
	var l := _l()
	var v := valores(m, act)
	var n := int(act["pj"])
	var desc := _llenar(_de(l.get("descripcion", _NADA).get(String(act["origen"])), n), v)
	var ops: Array = []
	var txt: Dictionary = l.get("opciones", _NADA)
	for o in CasosCorrupcion.OPCIONES:
		var op := {"texto": String(txt.get(o, o)), "efectos": cc.efectos_opcion(String(o))}
		var r := cc.riesgo_opcion(String(o), act)
		if not r.is_empty():
			op["riesgo"] = r
		ops.append(op)
	var pj := periodista(m, n)
	pj["linea"] = _de(l.get("linea_periodista"), n)
	var mi := ministro(m, act, "preocupado")
	mi["linea"] = _de(l.get("linea_ministro"), n >> 3)
	return {"id": String(act["id"]), "titulo": _mayuscula(_llenar(_de(l.get("titulo"), n >> 5), v)), "descripcion": desc,
		"titulo_es": _mayuscula(_llenar(_de(_l(true).get("titulo"), n >> 5), valores(m, act, true))),  # para el estado (MotorRedes.foto)
		"hora": "08:00", "votacion": null, "efectos": [], "menor": false, "opciones": ops,
		"caso": {"nombre": v["caso"], "medio": v["medio"], "titular": _mayuscula(_llenar(_de(l.get("titulares"), n >> 7), v)), "ministro": mi,
			"periodista": pj, "estado": "abierto", "nota": String(l.get("nota_ficcion", ""))}}


static func resultado(m: MotorTurno, act: Dictionary, como: String) -> Dictionary:
	## Aviso sin decisión: el resultado de la auditoría o la comisión («limpio» o «culpable»).
	var t: Dictionary = _l().get("resultado", _NADA).get(como, _NADA)
	var v := valores(m, act)
	v["quien"] = String(_l().get("quien_" + String(act["inv"]), ""))
	var v_es := valores(m, act, true)
	v_es["quien"] = String(_l(true).get("quien_" + String(act["inv"]), ""))
	return {"id": "caso_res_%d" % m.eventos.semana_abs(), "titulo": _mayuscula(_llenar(String(t.get("titulo", "")), v)),
		"titulo_es": _mayuscula(_llenar(String(_l(true).get("resultado", _NADA).get(como, _NADA).get("titulo", "")), v_es)),
		"descripcion": _llenar(String(t.get("descripcion", "")), v), "hora": "12:00", "votacion": null, "efectos": [], "menor": como == "limpio",  # ritmo (ronda 14): sin responsables es un aviso breve; si cae el ministro, pantalla completa
		"caso": {"nombre": v["caso"], "medio": v["medio"], "titular": _mayuscula(_llenar(String(t.get("titular", "")), v)),
			"ministro": ministro(m, act, "contento" if como == "limpio" else "triste"), "periodista": {}, "estado": como,
			"nota": String(_l().get("nota_ficcion", ""))}}


static func seguimiento(m: MotorTurno, s: Dictionary) -> Dictionary:
	## Aviso sin decisión: pruebas nuevas («reaparece») o el caso se archiva («archiva_def», «archiva_sac»).
	var t: Dictionary = _l().get(String(s["tipo"]), _NADA)
	var v := valores(m, s)
	return {"id": "caso_seg_%s_%d" % [String(s["tipo"]), m.eventos.semana_abs()], "titulo": _mayuscula(_llenar(String(t.get("titulo", "")), v)),
		"titulo_es": _mayuscula(_llenar(String(_l(true).get(String(s["tipo"]), _NADA).get("titulo", "")), valores(m, s, true))),
		"descripcion": _llenar(String(t.get("descripcion", "")), v), "hora": "12:00", "votacion": null, "efectos": [], "menor": String(s["tipo"]) != "reaparece",  # archivar es un aviso breve; las pruebas nuevas, pantalla completa
		"caso": {"nombre": v["caso"], "medio": v["medio"], "titular": _mayuscula(_llenar(String(t.get("titular", "")), v)), "ministro": {},
			"periodista": {}, "estado": String(s["tipo"]), "nota": String(_l().get("nota_ficcion", ""))}}
