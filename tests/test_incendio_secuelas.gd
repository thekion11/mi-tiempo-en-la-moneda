extends SceneTree
## Repaso conjunto 2, B2 y B10: si el incendio forestal se apaga a tiempo («Cortafuegos…» o «Arrendar aviones cisterna», que
## resuelven la cuenta regresiva), el fuego no llega a las casas y no puede llegar «Volver a donde estaba la casa» ni «Se quema otra
## vez el mismo cerro» (evt_cad_inc_repite). Si no se apaga, llega «El fuego llega a las casas» y las secuelas siguen llegando.
## Antes, 42 de 44 incendios apagados traían igual «Volver a donde estaba la casa» cinco semanas después.

const INICIO := "evt_cri_incendio"
const URBANO := "evt_cad_incendio_urbano"
const VOLVER := "evt_cad_inc_volver"
const REPITE := "evt_cad_inc_repite"

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _avanzar_a(m: MotorTurno, semana: int) -> void:
	## Lleva el reloj a esa semana (sin jugar turnos: solo el paso del tiempo que miran las cadenas).
	m.estado.turno_actual += maxi(0, semana - m.eventos.semana_abs())


func _incendio(m: MotorTurno, primera: int, rng: RandomNumberGenerator, olvidar: bool, forzar: Dictionary = {}) -> Array[String]:
	## Juega un incendio entero respondiendo `primera` al primer aviso y al azar después (o lo que diga `forzar` por evento).
	## Devuelve los capítulos que llegaron, en orden, con las semanas reales de cada enlace y de la cuenta regresiva.
	var cs: Dictionary = m.catalogo_leyes["crisis_largas"]["crisis"]["incendio"]
	m.estado.pendientes.clear()
	if olvidar:
		for e in cs["eventos"]:
			m.estado.eventos_ocurridos.erase(String(e))
			m.estado.decisiones.erase(String(e))
	m.estado.decisiones.erase(INICIO)  # un incendio nuevo llega sin respuesta (las de los capítulos de otro incendio quedan anotadas)
	var vistos: Array[String] = []
	var evs: Array[Dictionary] = [m.eventos.aplicar_evento(m.eventos._por_id[INICIO])]
	var vueltas := 0
	while vueltas < 20:
		vueltas += 1
		for ev in evs:
			if not ev.has("opciones"):
				continue
			var id := String(ev["id"])
			vistos.append(id)
			var n := (ev["opciones"] as Array).size()
			var idx := primera if id == INICIO else int(forzar.get(id, rng.randi() % n))
			_check(bool(m.eventos.decidir(id, idx)["ok"]), "%s: se puede responder" % id)
		if m.estado.pendientes.is_empty():
			break
		var prox := 1 << 30
		for p in m.estado.pendientes:
			prox = mini(prox, int(p["semana"]))
		_avanzar_a(m, prox)
		evs = m.eventos._cumplir_pendientes()
	_check(m.estado.pendientes.is_empty(), "el incendio termina (%s)" % [vistos])
	return vistos


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var apagados := 0
	var con_casas := 0
	var volver_tras_casas := 0
	var repite_tras_casas := 0
	var largo_apagado := 0
	for sd in [11, 29, 47, 63]:
		var m := AyudaV2.gobierno(datos, sd)
		m.eventos._indice()
		var rng := RandomNumberGenerator.new()
		for i in range(30):
			rng.seed = sd * 1000 + i
			for primera in [0, 1, 2]:
				var v := _incendio(m, primera, rng, true)
				if primera < 2:  # apagado a tiempo: resuelve la cuenta regresiva
					apagados += 1
					largo_apagado = maxi(largo_apagado, v.size())
					_check(not v.has(URBANO), "semilla %d/%d, opción %d: el fuego apagado no llega a las casas %s" % [sd, i, primera, v])
					_check(not v.has(VOLVER), "semilla %d/%d, opción %d: incendio apagado sin «Volver a donde estaba la casa» %s" % [sd, i, primera, v])
					_check(not v.has(REPITE), "semilla %d/%d, opción %d: incendio apagado sin «Se quema otra vez el mismo cerro» %s" % [sd, i, primera, v])
				else:  # no apagado: las casas se queman y las secuelas siguen
					con_casas += 1
					_check(v.has(URBANO), "semilla %d/%d: sin apagar, el fuego llega a las casas %s" % [sd, i, v])
					volver_tras_casas += 1 if v.has(VOLVER) else 0
					repite_tras_casas += 1 if v.has(REPITE) else 0
					if v.has(REPITE):
						_check(int(m.estado.decisiones.get(VOLVER, -1)) == 2, "semilla %d/%d: «sin permiso» solo si cada familia reconstruyó por su cuenta" % [sd, i])
		LiberarMotor.liberar(m)
	_check(apagados == 240 and con_casas == 120, "se jugaron 240 incendios apagados y 120 sin apagar (%d, %d)" % [apagados, con_casas])
	_check(volver_tras_casas == con_casas, "con casas quemadas siempre llega «Volver a donde estaba la casa» (%d de %d)" % [volver_tras_casas, con_casas])
	_check(repite_tras_casas > 0, "con casas quemadas puede volver a quemarse el cerro (%d de %d)" % [repite_tras_casas, con_casas])
	_check(largo_apagado >= 3, "la crisis larga sigue con el incendio apagado (hasta %d capítulos)" % largo_apagado)
	# otro gobierno: un incendio anterior quemó casas y cada familia reconstruyó por su cuenta; el de ahora se apaga a tiempo
	var m2 := AyudaV2.gobierno(datos, 5)
	m2.eventos._indice()
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 5
	var antes := _incendio(m2, 2, rng2, true, {VOLVER: 2, "evt_cad_inc_culpa": 0})
	_check(antes.has(VOLVER) and antes.has(REPITE), "el primer incendio quema casas y se repite %s" % [antes])
	_avanzar_a(m2, m2.eventos.semana_abs() + 60)
	for primera in [0, 1]:
		var despues := _incendio(m2, primera, rng2, false, {"evt_cad_inc_culpa": 2})
		_check(not despues.has(VOLVER) and not despues.has(REPITE), "opción %d: un incendio apagado no hereda las casas de otro %s" % [primera, despues])
		_avanzar_a(m2, m2.eventos.semana_abs() + 60)
	LiberarMotor.liberar(m2)
	print("apagados: %d (secuelas de casas 0), sin apagar: %d (volver %d, repite %d)" % [apagados, con_casas, volver_tras_casas, repite_tras_casas])
	print("test_incendio_secuelas: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLÓ", _fallos])
	quit(1 if _fallos > 0 else 0)
