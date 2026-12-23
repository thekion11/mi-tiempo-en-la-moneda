extends SceneTree
## Baños en estaciones de Metro (dueño, 15-dic-2026, «Apruebo el plan»): un evento de comisión con dos modelos y una cadena que
## semanas después muestra cómo quedó la obra (bien hecha, recorte, sobreprecio o abandono). Cada paso lleva su maqueta 3D.

var _fallos := 0

func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _esperar(m: MotorTurno, semanas: int, id: String) -> Dictionary:
	## Avanza hasta que ocurre el evento `id` (o se acaban las semanas) y devuelve lo que mostró la interfaz.
	for _w in range(semanas):
		m.estado.indicadores["aprobacion"] = maxf(m.estado.ind("aprobacion"), 40.0)  # §R12: un gobierno que no hace nada cae antes de la semana 28
		m.terminar_turno()
		for ev: Dictionary in m.ultimos_eventos:
			if String(ev.get("id", "")) == id:
				return ev
	return {}


func _evt(datos: Dictionary, id: String) -> Dictionary:
	return datos["eventos"].filter(func(e: Dictionary) -> bool: return String(e["id"]) == id)[0]


func _init() -> void:
	var datos := Datos.cargar_todo()
	var claves: Array[String] = []
	for mod: String in Banos3D.MODELOS:
		for ver: String in Banos3D.VERSIONES:
			claves.append(mod + "-" + ver)
	# los datos solo piden maquetas que existen, y cada maqueta se arma con piezas y su leyenda
	for e: Dictionary in datos["eventos"]:
		for c in e.get("modelo_3d", []):
			_check(claves.has(String(c)), "%s pide una maqueta que existe (%s)" % [e["id"], c])
	for c in claves:
		var p := BanosPiezas.construir(c)
		_check(p.cajas.size() > 25 and not p.textos.is_empty(), "la maqueta %s tiene piezas (%d)" % [c, p.cajas.size()])
		_check(String(Banos3D.LEYENDAS.get(c, "")) != "", "la maqueta %s tiene leyenda" % c)
	# el evento llega solo, en gobierno, y trae los dos modelos para comparar
	var m := AyudaV2.gobierno(datos, 41)
	var ev := _esperar(m, 60, "evt_banos_metro")
	_check(not ev.is_empty(), "el evento de los baños llega en el primer año")
	_check(Array(ev.get("modelo_3d", [])) == ["universal-bien", "tradicional-bien"], "el evento ofrece las dos maquetas")
	# universal y recorte: la cadena muestra la versión recortada (desde el inicio del gobierno, lejos de la elección parlamentaria)
	var m1 := AyudaV2.gobierno(datos, 44)
	m1.eventos.aplicar_evento(_evt(datos, "evt_banos_metro"))
	_check(bool(m1.eventos.decidir("evt_banos_metro", 0)["ok"]), "se elige el modelo universal")
	var g := _esperar(m1, 6, "evt_cad_banos_gestion_u")
	_check(Array(g.get("modelo_3d", [])) == ["universal-bien"], "un mes después llega la decisión de cómo ejecutar la obra")
	_check(bool(m1.eventos.decidir("evt_cad_banos_gestion_u", 1)["ok"]), "se recorta el presupuesto")
	var r := _esperar(m1, 10, "evt_cad_banos_u_recorte")
	_check(Array(r.get("modelo_3d", [])) == ["universal-recorte"], "dos meses después se ve la obra recortada")
	_check(_esperar(m1, 6, "evt_cad_banos_u_bien").is_empty(), "no llega otra versión de la misma obra")
	# tradicional y abandono: tarda más en notarse
	var m2 := AyudaV2.gobierno(datos, 42)
	m2.eventos.aplicar_evento(_evt(datos, "evt_banos_metro"))
	m2.eventos.decidir("evt_banos_metro", 1)
	_check(not _esperar(m2, 6, "evt_cad_banos_gestion_t").is_empty(), "el modelo tradicional también sigue su cadena")
	var ahora := m2.eventos.semana_abs()
	m2.eventos.decidir("evt_cad_banos_gestion_t", 3)
	var agenda: Array = m2.estado.pendientes.filter(func(p: Dictionary) -> bool: return String(p.get("evento", "")) == "evt_cad_banos_t_abandono")
	_check(agenda.size() == 1 and int(agenda[0]["semana"]) == ahora + 30, "el abandono se nota recién a las 30 semanas")
	var a := m2.eventos.aplicar_evento(_evt(datos, "evt_cad_banos_t_abandono"))
	_check(Array(a.get("modelo_3d", [])) == ["tradicional-abandono"], "al final se ve el baño abandonado")
	# postergar no agenda nada
	var m3 := AyudaV2.gobierno(datos, 43)
	m3.eventos.aplicar_evento(_evt(datos, "evt_banos_metro"))
	m3.eventos.decidir("evt_banos_metro", 2)
	_check(_esperar(m3, 6, "evt_cad_banos_gestion_u").is_empty() and _esperar(m3, 1, "evt_cad_banos_gestion_t").is_empty(), "postergar no abre la cadena")
	print("test_banos_metro: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)
