extends SceneTree
## Delegar con criterio (revisión del 24-dic-2026, evaluación 3; docs/DECISIONES.md › «Delegar con criterio»): un ministro no abre una
## obra con la capacidad de ejecución llena ni ejecuta un gasto que deja la caja bajo delegacion.reserva_fiscal; tú sí puedes jugarla.
## El panel de delegar y Razones explican por qué. Dos opciones tentadoras de la sala de crisis llevan ahora un costo oculto.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _poner(m: MotorTurno, carta: Dictionary) -> int:
	m.estado.mano.append(carta.duplicate(true))
	m.estado.pa_actual = 10  # movimientos de sobra: la prueba mira los frenos, no el costo
	return m.estado.mano.size() - 1


func _ministro_afin(m: MotorTurno, cat: String) -> String:
	for id in m.estado.gabinete:
		if String(m.catalogo_ministros[id]["categoria_afin"]) == cat:
			return String(id)
	return String(m.estado.gabinete[0])


func _correr() -> void:
	Idioma.aplicar("es")
	var datos := Datos.cargar_todo()
	var d: Dictionary = datos["leyes"]["delegacion"]
	_check(bool(d["respeta_capacidad_obras"]) and float(d["reserva_fiscal"]) > 0.0, "los dos frenos están activos en leyes.json")
	var m := AyudaV2.gobierno(datos, 2412)
	var obra_c: Dictionary = {}
	var gasto_c: Dictionary = {}
	for c in datos["cartas"]:
		var f: Array = m.cartas.fichas.de(c)
		if obra_c.is_empty() and f[FichasCartas.OBRA] != null and f[FichasCartas.LEY] == null:
			obra_c = c
		if gasto_c.is_empty() and f[FichasCartas.OBRA] == null and f[FichasCartas.LEY] == null and float(f[FichasCartas.CF]) > 0.0 and not m.es_unica(c):
			gasto_c = c
	_check(not obra_c.is_empty() and not gasto_c.is_empty(), "hay una carta de obra y una de gasto para probar")
	# 1. Capacidad de obras llena: el ministro no abre otra; tú sí puedes.
	var cap := int(datos["leyes"]["dinamica"]["max_obras_concurrentes"]) + m.mod.construccion.obras_extra()
	for i in range(cap):
		m.obras.iniciar(m.estado, "Obra de relleno %d" % i, 400, "metropolitana", "", [])
	m.estado.indicadores["fiscal"] = 90.0
	_check(FrenoDelegacion.de_carta(m, obra_c) == "capacidad_obras", "con %d obras en curso el ministro no abre otra" % cap)
	var idx := _poner(m, obra_c)
	var r := m.delegar_carta(idx, _ministro_afin(m, String(obra_c["categoria"])))
	_check(not bool(r["ok"]) and String(r["razon"]) == "capacidad_obras", "delegar la obra se rechaza por capacidad (%s)" % r)
	_check(Razones.texto(r).contains("Puedes jugarla tú mismo"), "el aviso dice qué hacer")
	var antes := m.estado.obras_en_curso.size()
	r = m.jugar_carta(idx, "", "metropolitana")
	_check(bool(r["ok"]) and m.estado.obras_en_curso.size() == antes + 1, "jugarla tú mismo abre la obra (%s)" % r)
	# 2. Caja: un gasto que deja la caja bajo la reserva no se delega.
	var m2 := AyudaV2.gobierno(datos, 2413)
	var cf := float(m2.cartas.fichas.de(gasto_c)[FichasCartas.CF])
	m2.estado.indicadores["fiscal"] = float(d["reserva_fiscal"]) + cf * 0.5
	_check(FrenoDelegacion.de_carta(m2, gasto_c) == "sin_visto_bueno_hacienda", "con la caja justa Hacienda no da el visto bueno")
	m2.estado.indicadores["fiscal"] = float(d["reserva_fiscal"]) + cf + 1.0
	_check(FrenoDelegacion.de_carta(m2, gasto_c) == "", "con caja de sobra el ministro sí la ejecuta")
	idx = _poner(m2, gasto_c)
	r = m2.delegar_carta(idx, _ministro_afin(m2, String(gasto_c["categoria"])))
	_check(bool(r["ok"]), "y delegarla funciona (%s)" % r)
	# 3. Sala de crisis: las dos opciones tentadoras tienen costo oculto y calidad −1.
	var tipos: Dictionary = datos["leyes"]["sala_crisis"]["tipos"]
	for par in [["incendio", "bono"], ["pandemia", "calma"]]:
		var op: Dictionary = {}
		for et in tipos[par[0]]["etapas"]:
			for o in et["opciones"]:
				if String(o["id"]) == par[1]:
					op = o
		_check(op.has("oculto") and int(op["calidad"]) < 0 and not op.has("eco"), "«%s» en %s tienta a la vista y cobra después" % [par[1], par[0]])
	m.cerrar()
	m2.cerrar()
	print("PRUEBA DEL FRENO A LA DELEGACIÓN ", "SUPERADA" if _fallos == 0 else "CON FALLOS")
	quit(1 if _fallos > 0 else 0)
