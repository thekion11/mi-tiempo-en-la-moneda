extends SceneTree
## Conexiones de los hechos con las cartas (§FB, dueño 12-dic-2026: «se necesita repasar las coneciones de los hechos con las cartas»):
## toda carta que espera un hecho (disponibilidad › evento) apunta a un evento que existe, que ocurre en una etapa en que la carta se puede
## robar y antes de que la carta caduque; las cadenas de eventos, las metas, las cartas que crean empresas y los eventos con reglas propias
## en leyes.json apuntan a ids que existen.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _ids(lista: Array) -> Dictionary:
	var r := {}
	for x in lista:
		r[String(x["id"])] = x
	return r


func _buscar(o: Variant, clave: String, fuera: Array) -> void:
	if o is Dictionary:
		for k in o.keys():
			if String(k) == clave and o[k] is String:
				fuera.append(String(o[k]))
			_buscar(o[k], clave, fuera)
	elif o is Array:
		for x in o:
			_buscar(x, clave, fuera)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var cartas := _ids(datos["cartas"])
	var eventos := _ids(datos["eventos"])
	var metas := {}
	for x in (datos.get("metas", []) if datos.get("metas", []) is Array else (datos["metas"] as Dictionary).get("metas", [])):
		metas[String(x["id"])] = true
	var esperan := 0
	for id in cartas.keys():
		var d: Variant = cartas[id].get("disponibilidad", null)
		if d == null:
			continue
		if d.get("evento", null) != null:
			esperan += 1
			var ev_id := String(d["evento"])
			_check(eventos.has(ev_id), "la carta %s espera el hecho %s, que no existe" % [id, ev_id])
			if eventos.has(ev_id):
				var ev: Dictionary = eventos[ev_id]
				var etapa := String(ev.get("etapa", ""))
				_check(etapa == "" or etapa == "gobierno" or etapa == "cualquiera", "la carta %s (de gobierno) espera %s, que solo ocurre en %s" % [id, ev_id, etapa])
				if ev.get("dia_objetivo", null) != null and d.get("anio_hasta", null) != null:
					var anio_ev := int(int(ev["dia_objetivo"]) / 365) + 1
					_check(anio_ev <= int(d["anio_hasta"]), "la carta %s caduca el año %d y su hecho %s llega el año %d" % [id, int(d["anio_hasta"]), ev_id, anio_ev])
		if d.get("meta", null) != null and not metas.is_empty():
			_check(metas.has(String(d["meta"])), "la carta %s espera la meta %s, que no existe" % [id, String(d["meta"])])
	var cadenas: Array = []
	_buscar(datos["eventos"], "evento", cadenas)  # opciones › cadena › evento
	var vacias_en_ramas: Array = []  # una rama de crisis larga con evento vacío significa «ese capítulo no llega» (CrisisLargas.rama)
	_buscar(datos["eventos"].map(func(e: Dictionary) -> Variant: return e.get("ramas", [])), "evento", vacias_en_ramas)
	_check(cadenas.count("") == vacias_en_ramas.count(""), "un evento vacío solo vale en una rama de crisis larga")
	for c in cadenas:
		if c != "":
			_check(eventos.has(c), "una opción encadena el evento %s, que no existe" % c)
	var crean: Dictionary = leyes.get("empresas_estado", {}).get("propiedad", {}).get("cartas_crean", {})
	var sectores: Dictionary = leyes.get("empresas_estado", {}).get("propiedad", {}).get("sectores", {})
	for cid in crean.keys():
		_check(cartas.has(String(cid)), "cartas_crean nombra la carta %s, que no existe" % cid)
		_check(sectores.has(String(crean[cid])), "cartas_crean lleva %s al sector %s, que no existe" % [cid, String(crean[cid])])
	var con_regla := 0
	for k in _claves_evt(leyes):
		con_regla += 1
		_check(eventos.has(k), "leyes.json tiene reglas para el evento %s, que no existe" % k)
	# un hecho del gobierno trae su carta: un terremoto sube al tope del mazo una carta de vivienda u obras
	var m := AyudaV2.gobierno(datos, 5)
	var terremoto: Dictionary = eventos.get("evt_terremoto", {})
	var traida := m.mazo.por_hecho(terremoto) if not terremoto.is_empty() else ""
	_check(traida != "" and ["vivienda", "obras"].has(String(cartas[traida]["categoria"])) and String(m.estado.mazo.back()) == traida, "el terremoto trae una carta de vivienda u obras al tope del mazo (%s)" % traida)
	_check(AsistenteSemana.carta_por_hecho(m).contains("Terremoto"), "la asistente cuenta qué carta trajo el hecho: %s" % AsistenteSemana.carta_por_hecho(m))
	_check(m.mazo.por_hecho({"id": "evt_te_deum_a2", "titulo": "Te Deum"}) == "", "un hecho sin categorías ligadas no mueve el mazo")
	print("conexiones: %d cartas esperan un hecho · %d cadenas · %d cartas crean empresas · %d eventos con reglas en leyes.json" % [esperan, cadenas.size(), crean.size(), con_regla])
	print("CONEXIONES HECHOS-CARTAS ", "OK" if _fallos == 0 else "CON %d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _claves_evt(o: Variant) -> Array:
	var r: Array = []
	if o is Dictionary:
		for k in o.keys():
			if String(k).begins_with("evt_"):
				r.append(String(k))
			r.append_array(_claves_evt(o[k]))
	elif o is Array:
		for x in o:
			r.append_array(_claves_evt(x))
	return r
