extends SceneTree
## La familia de tu Carrera al volver de La Moneda y sus bordes (docs/DECISIONES.md § «La familia de tu Carrera llega a La Moneda», segundo
## revisor): (a) quien gobernó sin jugar la Carrera vuelve a ella con Andrea, Tomás y Elena, no puede formar otra familia y llega con ellos
## a su próxima candidatura; (b) una salida guardada antes (sin «reglas») queda igual que antes; (c) cumplir la promesa borra también las
## ausencias; (d) con tus padres en una residencia, tu madre no te espera en tu cocina; (e) una familia dañada se rehace, sin errores.

var _fallos := 0
var _d: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO FAMILIA VUELTA: ", msg)
		_fallos += 1


func _init() -> void:
	_d = Datos.cargar_todo()
	var m := AyudaV2.gobierno(_d, 811)
	m.estado.partido.erase("vida")
	m.estado.etapa = "fin_mandato"
	_sin_carrera(m)
	_promesa()
	_danada(m)
	_residencia()
	m.cerrar()
	print("test_carrera_familia_vuelta: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _crear(x: Dictionary) -> CarreraVida:
	return CarreraVida.crear(_d["carrera_vida"], _d["coalicion"], int(x["semilla"]), x["inicio"])


func _sin_carrera(m: MotorTurno) -> void:
	var x := CarreraMoneda.desde_motor(m)
	var v := _crear(x)
	var noche: Dictionary = {}
	for rol in ["pareja", "hijo", "madre"]:
		noche[rol] = String(NocheTextos.persona(m, rol)["nombre"])
	var h := CarreraFamilia.herencia(v)
	for rol in ["pareja", "hijo"]:
		_check(String(h["roles"][rol]["nombre"]) == noche[rol] and String(CarreraFamilia.nombres(v)[rol]) == noche[rol], "vuelve %s, de La Moneda" % noche[rol])
	_check(String(CarreraFamilia.nombres(v)["madre"]) == noche["madre"], "y tu madre es %s" % noche["madre"])
	_check(CarreraFamilia.edad_hijo(v) >= 14, "con los años que pasaron (%d)" % CarreraFamilia.edad_hijo(v))
	for id in ["pareja", "hijo"]:
		_check(not CarreraEventos.cumple(v, v.evento(id)["cuando"]) or (v.st["vistos"] as Array).has(id), "«%s» ya no puede llegar" % id)
	var g: Variant = JSON.parse_string(JSON.stringify(v.exportar("x")))
	var r := CarreraGuardado.reproducir(_d["carrera_vida"], _d["coalicion"], g)
	_check(CarreraGuardado.valido(g) and r != null and JSON.stringify(CarreraFamilia.herencia(r)) == JSON.stringify(h), "y se reproduce igual desde el guardado")
	# Una salida guardada antes de esta regla: la vida queda como estaba
	var antes: Dictionary = x.duplicate(true)
	antes["inicio"].erase("reglas")
	var w := _crear(antes)
	_check((w.st["familia"]["pareja"] as Dictionary).is_empty() and not (w.st["flags"] as Array).has("familia"), "una salida de antes no cambia")


func _promesa() -> void:
	var v := CarreraVida.crear(_d["carrera_vida"], _d["coalicion"], 903, {"nombre": "Alex", "region": "maule", "origen": "medios", "reglas": CarreraFamilia.REGLAS})
	v.st["flags"].append_array(["familia", "familia_tensa", "ausente"])
	v.st["familia"]["pareja"] = CarreraFamilia.persona(v, "pareja")
	v.st["t"] = 34
	v.st["pendiente"] = "promesa_cobrada"
	_check(bool(CarreraEventos.decidir(v, "promesa_cobrada", 0)["ok"]) and int(CarreraFamilia.herencia(v)["tensa"]) == 0, "cumplir la promesa deja la casa en calma")
	_check(not (v.st["flags"] as Array).has("ausente"), "y ya no quedan ausencias")


func _danada(m: MotorTurno) -> void:
	_check(CarreraFamilia.valida(CarreraFamilia.estado_inicial()), "la forma inicial es válida")
	var v := CarreraVida.crear(_d["carrera_vida"], _d["coalicion"], 77, {"nombre": "Alex", "region": "maule", "origen": "medios", "reglas": CarreraFamilia.REGLAS})
	v.st["t"] = 60
	for f in [[], {}, {"pareja": 3}, {"pareja": {}, "hijo": {"nombre": "A", "fem": true}, "ex": {}, "padres": ""}, {"pareja": {}, "hijo": {}, "ex": {}, "padres": "luna"},
			{"pareja": {"nombre": 3, "fem": true}, "hijo": {}, "ex": {}, "padres": ""}]:
		_check(not CarreraFamilia.valida(f), "no es una familia: %s" % str(f))
		var copia := CarreraMoneda.copia(v)
		copia["st"]["familia"] = f
		m.estado.partido["vida"] = {"estado": copia}
		var w := _crear(CarreraMoneda.desde_motor(m))
		_check(CarreraFamilia.valida(w.st["familia"]), "y al volver se rehace: %s" % str(f))
	m.estado.partido.erase("vida")


func _residencia() -> void:
	var m := AyudaV2.gobierno(_d, 811)
	var fam := {"roles": {"madre": {"nombre": "Olga", "fem": true}}, "separado": false, "padres": "residencia", "tensa": 0}
	for caso in [["residencia", ""], ["contigo", "madre"]]:
		fam["padres"] = caso[0]
		m.estado.partido["vida"] = {"familia": fam}
		m.estado.extra.erase("noche")
		var n := m.mod.noche
		var st := n._st()
		st["fam"] = {"madre": 99.0}
		_check(NocheEscenas.quien(m, n, st, "familia_cerca", m.eventos.semana_abs(), {}) == caso[1], "padres «%s»: te espera en tu cocina «%s»" % caso)
	m.cerrar()
