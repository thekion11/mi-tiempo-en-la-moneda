class_name MazoCampana
extends RefCounted
## §R13 (revisión del 23-dic-2026): mazo de eventos de campaña con sorteo. La campaña traía casi siempre los mismos eventos; ahora,
## desde la semana `semana_desde`, cada semana de campaña sin otra decisión pendiente se sortea con la semilla (prob `prob_semana`) uno
## de los eventos de data/campana_mazo.json que no haya salido antes en la carrera (hasta `max_campana` por campaña). Hay eventos de
## terreno (en una región sorteada), de medios, del rival, del comando, de temas nacionales, de la vía de entrada, de la segunda vuelta
## y de cada rasgo del personaje (`requiere.rasgo`); algunas opciones solo aparecen con un rasgo y llevan su insignia. Lo que dejan es
## huella (puntos de voto hasta la elección), nacional o en la región. Funciones puras sobre el motor: las usa CampanaDecisiones, que
## maneja la decisión pendiente, el guardado (entrada «ext» del módulo «cmpd») y el replay. Datos.cargar_todo pone el archivo en
## leyes › campana_mazo (así entra en la huella de los datos).

const TIPO := "mazo"


static func cfg(m: MotorTurno) -> Dictionary:
	## El mazo ({} si no está: no hay eventos de mazo).
	return m.catalogo_leyes.get("campana_mazo", {})


static func _rasgos(m: MotorTurno) -> Array:
	return (m.estado.partido.get("personaje", {}) as Dictionary).get("rasgos", [])


static func _usados(m: MotorTurno) -> Array:
	## Ids que ya salieron en la carrera (estado.extra.campana_mazo.usados): no se repiten mientras queden otros.
	return (m.estado.extra.get_or_add("campana_mazo", {"usados": []}) as Dictionary).get_or_add("usados", [])


static func elegibles(m: MotorTurno) -> Array:
	## Eventos que pueden salir ahora: de esta vuelta, con el rasgo y la vía de entrada que piden, sin repetir mientras queden otros.
	var e := m.estado
	var afil := String(e.partido.get("afiliacion", "propio"))
	var res: Array = []
	for ev: Dictionary in cfg(m).get("eventos", []):
		var ronda := int(ev.get("ronda", 0))
		if ronda != 0 and ronda != e.ronda_electoral:
			continue
		var req: Dictionary = ev.get("requiere", {})
		if req.has("rasgo") and not _rasgos(m).has(String(req["rasgo"])):
			continue
		if req.has("afiliacion") and String(req["afiliacion"]) != afil:
			continue
		res.append(ev)
	var nuevos := res.filter(func(ev: Dictionary) -> bool: return not _usados(m).has(String(ev["id"])))
	return nuevos if not nuevos.is_empty() else res


static func sortear(m: MotorTurno, hechos: Dictionary, desde: int) -> Dictionary:
	## Pendiente nueva del mazo para esta semana ({} si no toca): una sola tirada por semana (queda marcada en `hechos`).
	var c := cfg(m)
	var e := m.estado
	if c.is_empty() or e.etapa != "campana" or e.turno_actual < int(c["semana_desde"]):
		return {}
	var sem_clave := "mazo_sem_%d_%d_%d" % [e.ciclo, e.ronda_electoral, e.turno_actual]
	if hechos.has(sem_clave) or int(hechos.get("mazo_n", 0)) >= int(c["max_campana"]):
		return {}
	hechos[sem_clave] = true
	var h := Huella.fnv32("%d:%d:%d:%d:mazo" % [e.semilla, e.ciclo, e.ronda_electoral, e.turno_actual])
	var az := RandomNumberGenerator.new()
	az.seed = h
	if az.randf() >= float(c["prob_semana"]):
		return {}
	var lista := elegibles(m)
	if lista.is_empty():
		return {}
	var ev: Dictionary = lista[az.randi() % lista.size()]
	var region := ""
	if bool(ev.get("region", false)) and not m.regiones.catalogo.is_empty():
		region = String(m.regiones.catalogo[az.randi() % m.regiones.catalogo.size()]["id"])
	hechos["mazo_n"] = int(hechos.get("mazo_n", 0)) + 1
	_usados(m).append(String(ev["id"]))
	return {"tipo": TIPO, "region": region, "desde": desde, "id": "", "ev": String(ev["id"])}


static func opciones(m: MotorTurno, p: Dictionary) -> Array:
	## Opciones del evento pendiente (sin las de un rasgo que no tienes), en el formato que resuelve CampanaDecisiones._resolver:
	## {texto, efectos, huella, huella_region[, riesgo_inverso, huella_mal][, insignia, apuesta], vista}.
	var ev := Datos.por_id(cfg(m).get("eventos", []), String(p.get("ev", "")))
	var nombres: Dictionary = m.catalogo_leyes.get("personaje", {}).get("rasgos", {})
	var res: Array = []
	for o: Dictionary in ev.get("opciones", []):
		if o.has("rasgo") and not _rasgos(m).has(String(o["rasgo"])):
			continue
		var hu := float(o.get("huella", 0.0))
		var hr := float(o.get("huella_region", 0.0)) if String(p["region"]) != "" else 0.0
		var r := {"texto": String(o["texto"]), "efectos": (o["efectos"] as Array).duplicate(true), "huella": hu, "huella_region": hr}
		if o.has("riesgo"):
			r["riesgo_inverso"] = float(o["riesgo"])
			r["huella_mal"] = float(o["huella_mal"])
			r["apuesta"] = true
		if o.has("rasgo"):
			r["insignia"] = String(nombres.get(String(o["rasgo"]), {}).get("nombre", o["rasgo"]))
		var vista: Array = (o["efectos"] as Array).duplicate(true)
		vista.append({"ind": "aprobacion", "delta": hu + hr})  # en pantalla, lo que deja para la elección se ve como aprobación (flechas)
		r["vista"] = vista
		res.append(r)
	return res


static func evento(m: MotorTurno, p: Dictionary, rival: String) -> Dictionary:
	## Título y descripción del evento pendiente, con la región y el rival puestos. Si es de un rasgo, `insignia` lleva su nombre.
	var ev := Datos.por_id(cfg(m).get("eventos", []), String(p.get("ev", "")))
	var reg := String(Datos.por_id(m.regiones.catalogo, String(p["region"])).get("nombre", p["region"])) if String(p["region"]) != "" else ""
	var res := {"titulo": String(ev.get("titulo", "")).replace("{rival}", rival),
			"descripcion": String(ev.get("descripcion", "")).replace("{region}", reg).replace("{rival}", rival)}
	var req: Dictionary = ev.get("requiere", {})
	if req.has("rasgo"):
		res["insignia"] = String(m.catalogo_leyes.get("personaje", {}).get("rasgos", {}).get(String(req["rasgo"]), {}).get("nombre", req["rasgo"]))
	return res


static func variante(m: MotorTurno, evt: Dictionary) -> Dictionary:
	## §R15 («Campaña más viva»): un evento fijo de la campaña puede salir como una de sus versiones alternativas
	## (data/campana_variantes.json). Con la semilla, el ciclo y el id se elige el original (0) o una variante; la elegida queda en
	## estado.extra.camp_var[id] para que decidir() use sus opciones. Devuelve el evento a mostrar: el original o una copia con el título,
	## la descripción y las opciones de la variante.
	var e := m.estado
	if e.etapa != "campana" or not m.catalogo_leyes.has("campana_variantes"):
		return evt
	var lista := _variantes_de(m, String(evt["id"]))
	if lista.is_empty():
		return evt
	(e.extra.get_or_add("camp_var", {}) as Dictionary).erase(String(evt["id"]))
	var k := Huella.fnv32("%d:%d:%s:var" % [e.semilla, e.ciclo, String(evt["id"])]) % (lista.size() + 1)
	if k == 0:
		return evt
	e.extra["camp_var"][String(evt["id"])] = String(lista[k - 1]["id"])
	return con_variante(m, evt)


static func con_variante(m: MotorTurno, evt: Dictionary) -> Dictionary:
	## El evento con la variante elegida para él (estado.extra.camp_var), o el mismo evento si salió el original.
	if evt.is_empty():
		return evt
	var vid := String((m.estado.extra.get("camp_var", {}) as Dictionary).get(String(evt["id"]), ""))
	if vid == "":
		return evt
	var v := Datos.por_id(m.catalogo_leyes.get("campana_variantes", {}).get("variantes", []), vid)
	if v.is_empty():
		return evt
	var res := evt.duplicate()
	for k in ["titulo", "descripcion", "opciones"]:
		res[k] = v[k]
	return res


static func _variantes_de(m: MotorTurno, id: String) -> Array:
	var res: Array = []
	for v: Dictionary in m.catalogo_leyes.get("campana_variantes", {}).get("variantes", []):
		if String(v["base"]) == id:
			res.append(v)
	return res
