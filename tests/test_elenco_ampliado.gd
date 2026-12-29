extends SceneTree
## Elenco ampliado y sus agendas (data/elenco_ampliado.json, data/leyes.json › agendas_elenco, sim/agendas_elenco.gd):
## el archivo cumple el esquema que leen otros módulos, cada personaje tiene agenda y retrato, las agendas disparan eventos con
## decisión que nombran al personaje en partidas de bot de 208 semanas, sin avalancha (topes por semana, separación y ventana),
## con textos de 260 caracteres o menos, la reacción del personaje sale de su banco de líneas y el replay da lo mismo.

const GRUPOS := ["oposicion", "prensa", "empresarios", "sindicatos", "alcaldes", "asesores", "partido", "iglesia_sociedad_civil", "academia", "estudiantes", "delegados", "instituciones"]
const DE_EMPUJE := ["delegados", "instituciones"]  # sus agendas solo avanzan cuando la partida las empuja (tests/test_escala_chile.gd)
const SITUACIONES := ["saludo", "apoyo", "critica", "amenaza", "negociacion", "reaccion_a_tu_carta"]
const RETRATO := {"pelo": ["corto", "largo", "tomado", "rizado", "ondulado", "calvo", "rapado"], "piel": ["clara", "media", "morena", "oscura"], "barba": ["no", "bigote", "corta", "tupida"]}

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ELENCO: ", msg)


func _esquema(datos: Dictionary) -> void:
	var el: Dictionary = datos["elenco_ampliado"]
	_check(el.keys() == ["personajes"], "el archivo solo tiene «personajes»")
	var tipos: Dictionary = datos["leyes"]["agendas_elenco"]["tipos"]
	var ids := {}
	_check((el["personajes"] as Array).size() >= 30, "al menos 30 personajes (%d)" % (el["personajes"] as Array).size())
	for p in el["personajes"]:
		var id := String(p["id"])
		_check(not ids.has(id), "id repetido: " + id)
		ids[id] = true
		for k in ["id", "nombre", "rol", "grupo", "rasgo", "lealtad", "ambicion", "ideologia", "competencia", "agenda", "lineas", "retrato"]:
			_check(p.has(k), "%s sin «%s»" % [id, k])
		_check(GRUPOS.has(String(p["grupo"])), "%s: grupo desconocido %s" % [id, p["grupo"]])
		for k in ["lealtad", "ambicion", "competencia"]:
			_check(float(p[k]) >= 0.0 and float(p[k]) <= 100.0, "%s: %s fuera de 0..100" % [id, k])
		_check(absf(float(p["ideologia"]["eco"])) <= 1.0 and absf(float(p["ideologia"]["inst"])) <= 1.0, id + ": ideología fuera de -1..1")
		_check((p["agenda"] as Array).size() >= 1, id + ": sin agenda")
		for a in p["agenda"]:
			_check(a.keys().size() == 3 and a.has("tipo") and a.has("objetivo") and a.has("texto"), id + ": agenda con otras claves")
			_check(tipos.has(String(a["tipo"])), "%s: tipo de agenda desconocido %s" % [id, a["tipo"]])
			_check(String(a["texto"]).length() <= 80, id + ": texto de agenda de más de 80")
		_check((p["lineas"] as Dictionary).size() >= 3 and (p["lineas"] as Dictionary).size() <= 6, id + ": entre 3 y 6 bancos de líneas")
		for sit in p["lineas"]:
			_check(SITUACIONES.has(String(sit)), "%s: situación desconocida %s" % [id, sit])
			_check((p["lineas"][sit] as Array).size() >= 4, "%s: banco %s con menos de 4 líneas" % [id, sit])
			for t in p["lineas"][sit]:
				_check(String(t).length() <= 260 and String(t).strip_edges() != "", "%s: línea vacía o de más de 260" % id)
		var r: Dictionary = p["retrato"]
		for k in RETRATO:
			_check((RETRATO[k] as Array).has(String(r.get(k, ""))), "%s: retrato.%s inválido" % [id, k])
		_check(r.get("lentes") is bool and int(r.get("edad", 0)) >= 15 and int(r["edad"]) <= 95 and String(r.get("rasgo_visual", "")) != "", id + ": retrato incompleto")


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return GeneradorPartido.construir_partido("Elenco", "ELE", "metropolitana", resp, datos["ideologia"])


func _init() -> void:
	var datos := Datos.cargar_todo()
	_esquema(datos)
	var cfg: Dictionary = datos["leyes"]["agendas_elenco"]
	var h := Datos.huella(datos)
	# Eventos armados: uno por agenda, con nombre y rol, y textos que caben.
	var m0 := Partida.armar(datos, 5)
	var agendas := m0.mod.agendas.agendas()
	var n_ag := 0
	for p in datos["elenco_ampliado"]["personajes"]:
		n_ag += (p["agenda"] as Array).size()
	_check(agendas.size() == n_ag, "un evento por agenda (%d de %d)" % [agendas.size(), n_ag])
	_check(m0.catalogo_eventos.size() == (datos["eventos"] as Array).size() + n_ag, "los eventos de agenda se suman al catálogo del motor")
	_check((datos["eventos"] as Array).size() == (Datos.cargar_todo()["eventos"] as Array).size(), "armar no toca los datos compartidos")
	for a in agendas:
		var evt := m0.mod.agendas.evento_de(String(a["evento"]))
		var p := m0.mod.agendas.personaje(String(a["pid"]))
		_check(String(evt["titulo"]).contains(AgendasElenco.nombre_corto(String(p["nombre"]))), "%s: el título nombra al personaje" % a["evento"])
		_check(String(evt["titulo"]).length() <= 60, "%s: título de %d caracteres" % [a["evento"], String(evt["titulo"]).length()])
		_check(String(evt["descripcion"]).length() <= 260 and String(evt["descripcion"]).begins_with(String(p["rol"])), "%s: descripción con el rol y de 260 o menos" % a["evento"])
		_check((evt["opciones"] as Array).size() >= 2 and String(evt["personaje"]["nombre"]) == String(p["nombre"]), "%s: opciones y ficha del personaje" % a["evento"])
		for o in evt["opciones"]:
			_check(String(o["texto"]).length() <= 80, "%s: opción larga" % a["evento"])
	m0.cerrar()
	# Partidas de bot: 208 semanas de gobierno.
	var disparos_por_pid := {}
	var totales: Array[int] = []
	var partido := _partido(datos)
	var probo_replay := false
	for semilla in range(900, 916):  # 16 desde el 29-dic-2026 (antes 12): con pocas partidas, a 4 de 37 podía no tocarles por sorteo; en 48 salen todos, antes y después
		var m := Partida.crear(datos, semilla, partido)
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla
		Bots.jugar_previa(m)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if not Bots.elegir(m, datos, "codicioso", rng):
			m.cerrar()
			continue
		var semanas_ag: Array[int] = []
		var semanas_emp: Array[int] = []
		var n := 0
		var semanas := 0
		while m.estado.etapa == "gobierno" and m.estado.ciclo == 1:
			semanas += 1
			var ahora := m.eventos.semana_abs()
			var en_semana := 0
			var otras_decisiones := 0
			for ev in m.ultimos_eventos:
				if String(ev["id"]).begins_with("ag_"):
					en_semana += 1
					n += 1
					var pid := String(ev["personaje"]["id"])
					disparos_por_pid[pid] = int(disparos_por_pid.get(pid, 0)) + 1
					_check(String(ev["titulo"]).length() <= 60 and String(ev["descripcion"]).length() <= 260 and String(ev["linea"]).length() <= 260, "semilla %d: textos del evento %s" % [semilla, ev["id"]])
					_check(String(ev["linea"]) != "", "semilla %d: %s sin línea del personaje" % [semilla, ev["id"]])
					_check(m.estado.turno_actual > int(cfg["semana_minima"]), "semilla %d: agenda en la semana %d del mandato" % [semilla, m.estado.turno_actual])
					var lista: Array[int] = semanas_emp if DE_EMPUJE.has(String(ev["personaje"]["grupo"])) else semanas_ag  # cada fuente del cupo con su ventana
					for s in lista:
						_check(ahora - s >= int(cfg["separacion_min"]), "semilla %d: dos agendas a %d semanas" % [semilla, ahora - s])
					var en_ventana := lista.filter(func(s: int) -> bool: return ahora - s < int(cfg["ventana_semanas"])).size()
					_check(en_ventana < int(cfg["max_por_ventana"]), "semilla %d: más de %d agendas en %d semanas" % [semilla, cfg["max_por_ventana"], cfg["ventana_semanas"]])
					lista.append(ahora)
					var idx := rng.randi_range(0, (ev["opciones"] as Array).size() - 1)
					var re := m.mod.agendas.reaccion(String(ev["id"]), idx)
					_check(String(re.get("texto", "")) != "" and String(re["quien"]) == String(ev["personaje"]["nombre"]), "semilla %d: reacción de %s" % [semilla, ev["id"]])
					var d := m.eventos.decidir(String(ev["id"]), idx)
					_check(bool(d["ok"]), "semilla %d: decidir %s (%s)" % [semilla, ev["id"], d.get("razon", "")])
				elif ev.get("opciones", null) != null or ev.get("votacion", null) != null:
					otras_decisiones += 1
			_check(en_semana <= 1, "semilla %d: %d agendas en una semana" % [semilla, en_semana])
			_check(en_semana == 0 or otras_decisiones == 0, "semilla %d semana %d: agenda junto a otra decisión" % [semilla, ahora])
			if m.estado.turno_actual == 120 and not probo_replay:  # la primera partida que llega a la semana 120 (antes fija en la semilla 903; cambia con el balance)
				probo_replay = true
				var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
				var rep := Partida.reproducir(datos, g)
				_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con agendas a mitad no es idéntico")
				if rep != null:
					rep.cerrar()
			Bots.jugar_turno(m, "humano", rng)
			m.terminar_turno()
		totales.append(n)
		# Por mandato completo: un gobierno que cae antes (crisis del bot «humano») se mide a la misma tasa, llevada a 208 semanas.
		var por_mandato := roundi(float(n) * 208.0 / float(maxi(1, semanas)))
		_check(por_mandato >= 10 and por_mandato <= 34, "semilla %d: %d eventos de agenda en %d semanas (%d por mandato; esperado 10 a 34)" % [semilla, n, semanas, por_mandato])
		m.cerrar()
	_check(totales.size() >= 8, "al menos 8 partidas llegaron al gobierno (%d)" % totales.size())
	_check(probo_replay, "se probó el replay")
	# Desde la ronda 7 (15-dic-2026) el elenco tiene 71 personajes y salen unos 11 eventos de agenda por mandato: en 11 partidas
	# alguno puede no tocarle por sorteo. Se exige que aparezca al menos el 90 % de los personajes sin «empuje» y se nombran los que faltan.
	var sin_evento: Array[String] = []
	var con_agenda := 0
	for p in datos["elenco_ampliado"]["personajes"]:
		if not DE_EMPUJE.has(String(p["grupo"])):
			con_agenda += 1
			if not disparos_por_pid.has(String(p["id"])):
				sin_evento.append(String(p["id"]))
	if not sin_evento.is_empty():
		print("  sin evento en %d partidas: %s" % [totales.size(), ", ".join(sin_evento)])
	_check(float(sin_evento.size()) <= 0.10 * float(con_agenda), "%d de %d personajes nunca dispararon su agenda en %d partidas" % [sin_evento.size(), con_agenda, totales.size()])
	var suma := 0
	for t in totales:
		suma += t
	print("test_elenco_ampliado: %s (%d partidas, %s eventos de agenda por mandato, %d de %d personajes con evento)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, totales.size(), str(totales), disparos_por_pid.size(), (datos["elenco_ampliado"]["personajes"] as Array).size()])
	quit(1 if _fallos > 0 else 0)
