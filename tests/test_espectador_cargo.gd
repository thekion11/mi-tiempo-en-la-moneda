extends SceneTree
## De espectador a otro cargo público (26-dic-2026; dueño: «Sí, pídelo»; diseño «Qué ser al dejar La Moneda» §9). Tras mirar desde fuera
## los 8 trimestres de «Después de La Moneda», el destino «Buscar otro cargo público» vuelve a la Carrera dos años después de salir: tras
## un mandato completo, en el primer semestre de un año ≡ 0 (mod 4), cuando abre la inscripción municipal; con la reputación de la etapa,
## su bono en el legado, el gobierno que te sucede fijado al salir y sin la dieta de esos semestres. Mandato completo y caída, con y sin
## Carrera previa; guardar y reproducir; un guardado de antes (sin la espera) se reproduce igual.

const OC := preload("res://tests/test_otro_cargo.gd")
var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _fin(datos: Dictionary, semilla: int, etapa: String, partido: Dictionary, semanas: int = 0) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.estado.partido = EstadoSimulacion.normalizar(partido)
	if semanas > 0:
		m.estado.turno_actual = semanas + 1
	m.mandato.finalizar(etapa)
	return m


func _mirar(m: MotorTurno) -> void:
	## Los 8 trimestres de espectador: «Solo mirar» cada vez (sin cierres pendientes).
	var ex := m.mod.expres
	ex.iniciar()
	for _i in range(int(ex.cfg()["trimestres"])):
		var r := ex.enfocar(Expresidente.MIRAR)
		if not bool(r["ok"]) and ex.pide_cierre() != "":
			ex.cerrar_camino("colaborar")
			ex.enfocar(Expresidente.MIRAR)


func _candidata(cat: Dictionary, coal: Array, semilla: int) -> CarreraVida:
	## = test_otro_cargo._candidata: una vida que inscribe su candidatura presidencial a los 35.
	var v := CarreraVida.crear(cat, coal, semilla, {"nombre": "Inés Arancibia Soto", "region": "valparaiso", "origen": "medios"})
	v.afiliar("laborismo_austral")
	while not (v.edad(int(v.st["t"]) + 1) >= 35 and CarreraPolitica.inscripcion_abierta(v, "presidencial")) and not v.terminada():
		OC.avanzar(v)
	CarreraRed.agregar(v, "mentor")
	CarreraRed.crear_rival(v)
	CarreraPresidencia.cerrar(v, "partido")
	return v


func _misma(cat: Dictionary, coal: Array, v: CarreraVida, msg: String) -> void:
	var g: Variant = JSON.parse_string(JSON.stringify(v.exportar("x")))
	_check(CarreraGuardado.valido(g), "%s: el guardado es válido" % msg)
	var v2 := CarreraGuardado.reproducir(cat, coal, g)
	_check(v2 != null and JSON.stringify(v2.st) == JSON.stringify(v.st), "%s: guardar y reproducir da la misma vida" % msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cat: Dictionary = datos["carrera_vida"]
	var coal: Array = datos["coalicion"]
	var cfg: Dictionary = datos["leyes"]["expresidente"]["otro_cargo"]
	var spa := int(cat["semestres_por_anio"])
	var espera := int(cfg["semestres_espectador"])
	_check(espera * 2 == int(datos["leyes"]["expresidente"]["trimestres"]), "8 trimestres de espectador son 4 semestres")
	var gen := GeneradorPartido.construir_partido_afiliado("existente", coal[0], "Partido Uno", "PU", "maule", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	gen["personaje"] = {"nombre": "Tomás Fuenzalida"}

	# 1) Sin Carrera previa, mandato completo.
	var m := _fin(datos, 5101, "fin_mandato", gen)
	var directa := CarreraMoneda.desde_motor(m)  # la salida directa, para comparar
	var vd := CarreraVida.crear(cat, coal, int(directa["semilla"]), directa["inicio"])
	_mirar(m)
	var ids := m.mod.expres.destinos().map(func(d: Dictionary) -> String: return String(d["id"]))
	_check(ids.has("otro_cargo"), "tras mirar los 8 trimestres se ofrece buscar otro cargo (%s)" % [ids])
	var dest: Dictionary = m.mod.expres.destinos().filter(func(d: Dictionary) -> bool: return String(d["id"]) == "otro_cargo")[0]
	_check(bool(dest["ok"]) and String(dest["texto"]) == String(m.mod.expres.cfg()["destinos"].filter(func(d: Dictionary) -> bool: return String(d["id"]) == "otro_cargo")[0]["texto"]), "sin mínimo de reputación ni de influencia, con su texto")
	_check(bool(m.mod.expres.elegir_destino("otro_cargo")["ok"]) and m.mod.expres.a_carrera() and not m.mod.expres.vuelve(), "elegirlo lleva a la Carrera, no a la oposición")
	var rep_ex := float(m.mod.expres.estado()["rep"])
	var bono := float(m.estado.resultado_final["bono_expres"])
	var x := CarreraMoneda.desde_motor(m)
	var v := CarreraVida.crear(cat, coal, int(x["semilla"]), x["inicio"])
	_check(int(v.st["t"]) == int(vd.st["t"]) + espera and int(v.st["moneda"]["espera"]) == espera, "vuelves %d semestres después de salir (t %d, al salir %d)" % [espera, int(v.st["t"]), int(vd.st["t"])])
	_check(v.edad() == int(cfg["edad_sin_carrera"]) + 2 and v.anio() % 4 == 0 and v.semestre_anio() == 0, "sin Carrera previa vuelves a los 54, primer semestre de un año ≡ 0 (edad %d, año %d)" % [v.edad(), v.anio()])
	_check(CarreraPolitica.inscripcion_abierta(v, "municipal") and int(CarreraMoneda.proximas(v)["municipal"]) == 0, "ese semestre abre la inscripción municipal y regional")
	_check(bool(CarreraPolitica.requisitos(v, "alcalde")["ok"]) or String(CarreraPolitica.requisitos(v, "alcalde")["razon"]) != "fuera_de_plazo", "a alcalde ya no es «fuera de plazo»")
	_check(is_equal_approx(float(v.st["reputacion"]), rep_ex), "la reputación es la de la etapa de expresidente (%.2f)" % rep_ex)
	var fila: Dictionary = (x["inicio"]["moneda"]["carrera"] as Array).back()
	_check(fila.has("bono_expres") and is_equal_approx(float(fila["bono_expres"]), bono), "el bono de la etapa va en la fila del legado")
	_check(JSON.stringify(v.st["moneda"]["bloques"]) == JSON.stringify(vd.st["moneda"]["bloques"]), "el gobierno que te sucede es el mismo que al salir")
	_check(is_equal_approx(float(v.st["ahorros"]), float(vd.st["ahorros"])), "no se pagan dietas por los semestres de espectador")
	_check(CarreraMoneda.dieta(v) > 0.0, "la dieta sigue desde que vuelves")
	_misma(cat, coal, v, "sin Carrera, mandato completo")
	for _i in range(3):
		OC.avanzar(v)
	_misma(cat, coal, v, "sin Carrera, mandato completo, tres semestres después")

	# 2) Sin Carrera previa, gobierno caído a las 100 semanas: el bloque se fija con el semestre de salida.
	var m2 := _fin(datos, 5102, "crisis", gen, 100)
	var d2 := CarreraMoneda.desde_motor(m2)
	var vd2 := CarreraVida.crear(cat, coal, int(d2["semilla"]), d2["inicio"])
	_mirar(m2)
	_check(bool(m2.mod.expres.elegir_destino("otro_cargo")["ok"]), "tras una caída también se puede")
	var x2 := CarreraMoneda.desde_motor(m2)
	var v2 := CarreraVida.crear(cat, coal, int(x2["semilla"]), x2["inicio"])
	_check(int(v2.st["t"]) == int(vd2.st["t"]) + espera, "tras una caída también vuelves %d semestres después" % espera)
	_check(JSON.stringify(v2.st["moneda"]["bloques"]) == JSON.stringify(vd2.st["moneda"]["bloques"]), "tras una caída el bloque fijo es el del semestre de salida")
	_check(is_zero_approx(CarreraMoneda.dieta(v2)), "tras una caída no hay dieta")
	_misma(cat, coal, v2, "sin Carrera, caída")

	# 3) Con Carrera previa.
	var cand := _candidata(cat, coal, 4242)
	var res := CarreraPresidencia.resumen_presidencial(cand, datos["leyes"])
	var pc := GeneradorPartido.construir_partido_afiliado("existente", coal[0], "X", "X", "valparaiso", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	MotorPersonaje.crear(pc, res["personaje"], datos["leyes"])
	CarreraPresidencia.aplicar_a_partido(pc, res)
	for etapa in ["fin_mandato", "crisis"]:
		var m3 := _fin(datos, 5200, etapa, pc, 60 if etapa == "crisis" else 0)
		var d3 := CarreraMoneda.desde_motor(m3)
		var vd3 := CarreraVida.crear(cat, coal, int(d3["semilla"]), d3["inicio"])
		_mirar(m3)
		_check(bool(m3.mod.expres.elegir_destino("otro_cargo")["ok"]), "[%s] con Carrera previa se puede" % etapa)
		var x3 := CarreraMoneda.desde_motor(m3)
		var v3 := CarreraVida.crear(cat, coal, int(x3["semilla"]), x3["inicio"])
		_check(int(v3.st["t"]) == int(vd3.st["t"]) + espera and v3.semilla == 4242 and String(v3.inicio["nombre"]) == "Inés Arancibia Soto", "[%s] tu vida sigue %d semestres después" % [etapa, espera])
		_check(String(v3.st["rival"].get("nombre", "")) == String(cand.st["rival"]["nombre"]), "[%s] tu rival sigue" % etapa)
		_check(etapa == "crisis" or CarreraPolitica.inscripcion_abierta(v3, "municipal"), "[%s] tras un mandato completo abre la inscripción municipal" % etapa)
		_misma(cat, coal, v3, "con Carrera, " + etapa)

	# 4) Un guardado de antes (salida directa, sin «espera») se reproduce igual; y en un escenario el destino no aparece.
	var gv := vd.exportar("x")
	_check(not (gv["inicio"]["moneda"] as Dictionary).has("espera"), "la salida directa no trae la espera")
	_misma(cat, coal, vd, "salida directa")
	var mh := _fin(datos, 5400, "fin_mandato", gen)
	mh.estado.partido["escenario"] = {"id": "x"}
	mh.mod.expres.iniciar()
	_check(not mh.mod.expres.destinos().any(func(d: Dictionary) -> bool: return String(d["id"]) == "otro_cargo"), "con escenario no se ofrece buscar otro cargo")
	print("test_espectador_cargo: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
