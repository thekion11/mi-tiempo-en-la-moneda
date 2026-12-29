extends SceneTree
## Eventos de gobierno por rasgo del personaje e historias propias de región (29-dic-2026, contenido perdido, entradas 30 y 33).
## (1) Los eventos «evt_ras_*»: cada rasgo tiene al menos dos y ninguna opción es peor o igual que otra en todo. (2) Solo salen con su
## rasgo; sin él no son candidatos y el sorteo no gasta azar. (3) Cada historia regional se abre en su región, sus efectos caen ahí, sus
## tres respuestas se resuelven y los textos no traen marcadores «{» en español ni en inglés. (4) Ni unos ni otras salen en épocas donde
## no calzan. (5) Un mandato con rasgos trae alguno de sus eventos y el guardado se reproduce igual.

const HISTORIAS := {"marea_roja": "loslagos", "cierre_aceria": "biobio", "frontera_norte": "arica", "aluvion": "atacama", "helada_frutal": "ohiggins",
	"aire_irrespirable": "metropolitana"}

var _fallos := 0
var datos: Dictionary = {}


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO RASGO Y REGIÓN: ", msg)


func _init() -> void:
	datos = Datos.cargar_todo()
	_contenido()
	_solo_con_su_rasgo()
	_historias()
	_epocas()
	_mandato_y_replay()
	IdiomaDatos.soltar()  # las plantillas del inglés tienen script: registradas al cerrar, Godot aborta
	print("test_eventos_rasgo_region: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _partido(rasgos: Array) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Rasgo", "RAS", "metropolitana", resp, datos["ideologia"])
	if not rasgos.is_empty():
		var c: Dictionary = datos["leyes"]["personaje"]
		var r := MotorPersonaje.crear(partido, {"nombre": "Prueba", "etapas": (c["trayectorias"] as Dictionary).values()[0], "rasgos": rasgos,
			"estilo": c["estilo_defecto"]}, datos["leyes"])
		_check(bool(r["ok"]), "personaje de prueba válido (%s)" % str(r))
	return partido


func _gobierno(semilla: int, rasgos: Array) -> MotorTurno:
	## Partida que llega al gobierno con el bot codicioso; null si pierde.
	var m := Partida.crear(datos, semilla, _partido(rasgos))
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	while m.estado.etapa in ["previa", "campana"] and not m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m if Bots.elegir(m, datos, "codicioso", rng) else null


func _de_rasgo() -> Array:
	return (datos["eventos"] as Array).filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("evt_ras_"))


func _domina(a: Dictionary, b: Dictionary) -> bool:
	## ¿La opción `a` es igual o mejor que `b` en todo? Las que traen riesgo o continuación tienen otro costo: no se comparan.
	if a.has("riesgo") or a.has("cadena"):
		return false
	var d := {}
	for par in [[a, 1.0], [b, -1.0]]:
		for ef in par[0]["efectos"]:
			var signo := -1.0 if String(ef["ind"]) == "riesgo_ejecucion" else 1.0
			d[ef["ind"]] = float(d.get(ef["ind"], 0.0)) + float(ef["delta"]) * float(par[1]) * signo
	return d.values().all(func(x: float) -> bool: return x >= 0.0)


func _contenido() -> void:
	var por_rasgo := {}
	for e in _de_rasgo():
		var ops: Array = e["opciones"]
		_check(ops.size() in [2, 3], "%s tiene 2 o 3 opciones" % e["id"])
		if String(e["tipo"]) != "cadena":
			var r := String(e.get("requiere", {}).get("rasgo", ""))
			_check(datos["leyes"]["personaje"]["rasgos"].has(r), "%s pide un rasgo que existe (%s)" % [e["id"], r])
			por_rasgo[r] = int(por_rasgo.get(r, 0)) + 1
		for i in range(ops.size()):
			for j in range(ops.size()):
				_check(i == j or not _domina(ops[i], ops[j]), "%s: la opción %d no deja sin sentido a la %d" % [e["id"], i, j])
	var crisis: Dictionary = datos["leyes"]["regiones_voz"]["crisis"]
	for k in crisis:  # las crisis regionales: la relación con la región también cuenta
		var lista: Array = []
		for op in (crisis[k]["opciones"] as Dictionary).values():
			var o: Dictionary = (op as Dictionary).duplicate(true)
			o["efectos"].append({"ind": "relacion", "delta": op.get("relacion", 0)})
			lista.append(o)
		for i in range(lista.size()):
			for j in range(lista.size()):
				_check(i == j or not _domina(lista[i], lista[j]), "%s: la opción %d no deja sin sentido a la %d" % [k, i, j])
	for r in datos["leyes"]["personaje"]["rasgos"]:
		_check(int(por_rasgo.get(r, 0)) >= 2, "«%s» tiene al menos dos eventos de gobierno (%d)" % [r, int(por_rasgo.get(r, 0))])


func _solo_con_su_rasgo() -> void:
	var m := _gobierno(100, [])
	_check(m != null, "la semilla 100 llega al gobierno")
	if m == null:
		return
	var grupo: Dictionary = m.eventos._por_etapa["gobierno"]
	m.eventos.director._dec_sem.clear()
	m.estado.eventos_ocurridos.clear()
	var antes := m.rng.state
	_check(m.eventos.director.elegir_reserva(grupo, "rasgo", 1.0).is_empty() and m.rng.state == antes, "sin rasgos no hay candidatos y el azar no se mueve")
	for r in datos["leyes"]["personaje"]["rasgos"]:
		m.estado.partido["personaje"] = {"rasgos": [r]}
		var vistos := {}
		for _k in range(40):
			var ev := m.eventos.director.elegir_reserva(grupo, "rasgo", 1.0)
			vistos[String(ev.get("id", ""))] = String(ev.get("requiere", {}).get("rasgo", ""))
		_check(vistos.size() >= 2 and vistos.values().all(func(x: String) -> bool: return x == r), "con «%s» salen solo los suyos (%s)" % [r, str(vistos)])
	m.cerrar()


func _historias() -> void:
	var cfg: Dictionary = datos["leyes"]["regiones_voz"]["crisis"]
	for clave in HISTORIAS:
		_check(cfg.has(clave) and cfg[clave]["regiones"] == [HISTORIAS[clave]], "«%s» es de %s" % [clave, HISTORIAS[clave]])
	var m := _gobierno(100, [])
	if m == null:
		return
	var v := m.mod.voz
	m.terminar_turno()  # el primer pase deja armado el estado de las voces
	var s: Dictionary = m.estado.extra.get("voz_regional", {})
	_check(not s.is_empty(), "las voces regionales están activas")
	if s.is_empty():
		return
	for clave in HISTORIAS:
		var region: String = HISTORIAS[clave]
		var i := v.ids.find(region)
		for idx in range(3):
			s["pend"] = {}
			var a0 := _aprob(m)
			var ev := v.eventos._abrir(s, ["crisis", String(v.gobernador(i)["id"]), i, clave, 0.0, 0], m.eventos.semana_abs())
			_check(String(ev["region"]) == region and (ev["opciones"] as Array).size() == 3, "«%s» se abre en su región con tres respuestas" % clave)
			_mas_en(m, a0, i, "«%s» al abrirse" % clave)
			if idx == 0:
				_textos(ev, clave)
			a0 = _aprob(m)
			var r := m.eventos.decidir(String(ev["id"]), idx)
			_check(bool(r.get("ok", false)), "«%s»: la respuesta %d se resuelve (%s)" % [clave, idx, str(r)])
			if not (r["efectos"] as Array).any(func(ef: Dictionary) -> bool: return String(ef.get("alcance", "")) == "nacional"):
				_mas_en(m, a0, i, "«%s», respuesta %d" % [clave, idx])
			m.estado.decisiones.erase(String(ev["id"]))
	m.cerrar()


func _aprob(m: MotorTurno) -> Array:
	return Array(m.regiones.aprobaciones(m.estado))


func _mas_en(m: MotorTurno, antes: Array, i: int, que: String) -> void:
	## La región `i` es la que más se movió (el resto solo recibe el derrame).
	var ahora := _aprob(m)
	var mio := absf(float(ahora[i]) - float(antes[i]))
	for j in range(ahora.size()):
		if j != i and absf(float(ahora[j]) - float(antes[j])) >= mio:
			_check(false, "%s mueve sobre todo su región (%.2f contra %.2f en otra)" % [que, mio, absf(float(ahora[j]) - float(antes[j]))])
			return


func _textos(ev: Dictionary, clave: String) -> void:
	var es: Array = [ev["titulo"], ev["descripcion"]] + (ev["opciones"] as Array).map(func(o: Dictionary) -> String: return String(o["texto"]))
	for t in es:
		_check(not String(t).contains("{") and not String(t).contains(" de el "), "«%s»: texto sin marcadores (%s)" % [clave, t])
	Idioma.aplicar("en")
	for t in es:
		var en := Idioma.t(String(t))
		_check(en != String(t) and not en.contains("{") and not en.contains("}"), "«%s»: en inglés y sin marcadores (%s)" % [clave, en])
	Idioma.aplicar("es")


func _epocas() -> void:
	Idioma.aplicar("en")
	for e in _de_rasgo():
		for t in [e["titulo"], e["descripcion"]] + (e["opciones"] as Array).map(func(o: Dictionary) -> String: return String(o["texto"])):
			var en := Idioma.t(String(t))
			_check(en != String(t) and not en.contains("{") and not String(t).contains("{"), "%s: traducido y sin marcadores (%s)" % [e["id"], t])
	Idioma.aplicar("es")
	for g in ["gob_valdivia_1541", "gob_jorge_montt_1891", "gob_aguirre_cerda_1938"]:
		var esc := Epoca.a_escenario(datos, Epoca.epoca_de(g), g)
		var d := Escenario.aplicar(datos, esc)
		_check(not (d["eventos"] as Array).any(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("evt_ras_")), "%s no trae eventos de rasgo" % g)
		var anio := int(String(d["leyes"]["calendario"]["fecha_inicio_mandato"]).left(4))
		for clave in HISTORIAS:
			_check(int(datos["leyes"]["regiones_voz"]["crisis"][clave]["desde"]) > anio, "«%s» no puede salir en %s" % [clave, g])
	# el filtro de «desde» de la cola: la misma partida con todas las regiones molestas, hoy y con el calendario de 1938
	var m := _gobierno(100, [])
	if m == null:
		return
	m.terminar_turno()
	var s: Dictionary = m.estado.extra["voz_regional"]
	for k in range((s["g"] as Array).size()):
		s["g"][k] = 1.0
	var leyes: Dictionary = m.catalogo_leyes
	var cal: Dictionary = leyes["calendario"]
	_check(_claves(m, s).any(func(c: String) -> bool: return HISTORIAS.has(c)), "hoy hay historias propias en la cola (%s)" % str(_claves(m, s)))
	leyes["calendario"] = cal.duplicate(true)
	leyes["calendario"]["fecha_inicio_mandato"] = "1938-12-24"
	_check(not _claves(m, s).any(func(c: String) -> bool: return HISTORIAS.has(c)), "en 1938 ninguna (%s)" % str(_claves(m, s)))
	leyes["calendario"] = cal
	m.cerrar()


func _claves(m: MotorTurno, s: Dictionary) -> Array:
	m.mod.voz.eventos.candidatos(s, m.eventos.semana_abs())
	return (s["cand"] as Array).filter(func(x: Array) -> bool: return String(x[0]) == "crisis").map(func(x: Array) -> String: return String(x[3]))


func _mandato_y_replay() -> void:
	var total := 0
	for sem in [100, 101]:
		var m := _gobierno(sem, ["tuitero", "caudillo"])
		if m == null:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = sem
		while m.estado.etapa == "gobierno":
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		for id in m.estado.eventos_ocurridos:
			if String(id).begins_with("evt_ras_"):
				total += 1
				var ev: Dictionary = m.eventos._por_id[String(id)]
				_check(String(ev["tipo"]) == "cadena" or String(ev["requiere"]["rasgo"]) in ["tuitero", "caudillo"], "%s es de un rasgo del personaje" % id)
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
		var r := Partida.reproducir(datos, g)
		_check(r != null and r.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da la misma huella (semilla %d)" % sem)
		if r != null:
			r.cerrar()
		m.cerrar()
	_check(total >= 1, "en dos mandatos con rasgos sale al menos un evento de rasgo (%d)" % total)
