extends SceneTree
## Congreso por época, segunda vuelta (repaso conjunto 2, 29-dic-2026: informe-2 #325 e I-leyes M5-M7; R1 «E4 / F-G2»).
## 1. Entre 1811 y 1851 el Congreso solo podía despachar «Nuevo feriado nacional» y Prieto lo recibía unas 85 veces: en 1831 caben
##    varias mociones de la época (con fuente) y, en un gobierno, ninguna llega más de N = 1 vez. N = 1 porque antes de todas_desde una
##    moción ya resuelta (promulgada, vetada o tácita) no vuelve en el mismo gobierno; si no queda ninguna, no llega nada.
## 2. La paridad en directorios de grandes empresas no llega antes del proyecto que la pide para todas (boletín 12.091-03, 12-sep-2018;
##    el boletín 9.858-03, de 14-ene-2015, la pedía solo en las empresas públicas, y ambos se refundieron en la Ley 21.356). Desde la
##    Ley 21.356 (3-jul-2021, tope de 60 % por sexo en las empresas del Estado) la versión parcial «solo en empresas del Estado» dice que
##    lleva ese tope a la paridad, y desde la Ley 21.757 (19-ago-2025, tope sugerido en las sociedades anónimas abiertas) la moción la
##    vuelve obligatoria.
## 3. Nada de lo que ya es ley: las del siglo XIX llegan hasta el día antes de su ley, y las de hoy que ya son ley (teletrabajo de
##    cuidadores, prioridad del agua, 40 horas desde 2028) muestran su ampliación.
## 4. Sin Congreso (régimen militar 1973-1990 y las juntas de 1924-25 y 1932): ni cartas de Congreso o bancadas en el mazo ni en la
##    mano, ni Cuenta Pública ante el Congreso Pleno, ni «El Congreso solo podrá reducirlo», ni la Comisión de Hacienda, ni mociones en
##    el veto; el mazo corto sigue dando una mano completa (Escenario.errores revisa el piso de EscenarioCartas.reservar).

const N_REPETICIONES := 1
const PARIDAD_DESDE := "2018-09-12"
const EVENTOS_CONGRESO := ["evt_cuenta_publica_a1", "evt_cuenta_publica_a2", "evt_cuenta_publica_a3", "evt_cuenta_publica_a4",
	"evt_presup_decision_a1", "evt_presup_decision_a2", "evt_presup_decision_a3", "evt_presup_decision_a4", "evt_comision_hacienda",
	"evt_acusacion"]
const CARTAS_CONGRESO := ["pol_acuerdo", "cur_politica_mesa_oposicion", "cur_politica_protocolo_comites", "cur_politica_agenda_senado",
	"cur_politica_acuerdo_legislatura", "cur_social_pensiones_aporte"]
const SIN_CONGRESO := ["gob_junta_altamirano_1924", "gob_junta_bello_1925", "gob_alessandri_1925", "gob_republica_socialista_1932",
	"gob_davila_1932", "gob_blanche_1932", "gob_junta_1973", "gob_reformas_1975", "gob_crisis_1981", "gob_apertura_1985"]
var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CONGRESO_EPOCA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	if esc != null:
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = esc
	return partido


func _motor(datos: Dictionary, gob: String, semilla: int) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos, Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _jugar(m: MotorTurno, semilla: int, semanas: int, al_cerrar: Callable) -> void:
	## Juega con el bot experto hasta `semanas` o el fin del gobierno; `al_cerrar(m)` mira cada semana antes de cerrarla.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for _s in range(semanas):
		if m.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(m, "experto", rng)
		al_cerrar.call(m)
		m.terminar_turno()


func _prieto(datos: Dictionary) -> void:
	## 1. Prieto (1831-1841), todo el gobierno: varias mociones distintas al empezar y ninguna más de N veces.
	var m := _motor(datos, "gob_prieto_1831", 5)
	var al_empezar := {}
	for mo in m.mod.veto._vigentes(3):
		al_empezar[String(mo["id"])] = true
	_check(al_empezar.size() > 1, "en 1831 cabe más de una moción (caben %s)" % str(al_empezar.keys()))
	var cuentas := {}
	var vistos := {}
	_jugar(m, 5, 600, func(mm: MotorTurno) -> void:
		var p := mm.mod.veto.pendiente()
		if not p.is_empty() and not vistos.has(int(p["inicio"])):
			vistos[int(p["inicio"])] = true
			var id := String(p["mocion"]["id"])
			cuentas[id] = int(cuentas.get(id, 0)) + 1)
	var peor := 0
	for id in cuentas:
		peor = maxi(peor, int(cuentas[id]))
	print("CONGRESO_EPOCA,prieto,mociones %s" % str(cuentas))
	_check(cuentas.size() > 1, "Prieto recibe más de una moción distinta (%s)" % str(cuentas))
	_check(peor <= N_REPETICIONES, "ninguna moción llega más de %d vez en un gobierno (peor: %d, %s)" % [N_REPETICIONES, peor, str(cuentas)])
	LiberarMotor.liberar(m)


func _texto(vt: MotorVeto, mo: Dictionary, f: String) -> Dictionary:
	## Lo que la tarjeta del veto muestra de `mo` en la fecha `f` (MotorVeto._con_variante; sin variantes, el texto del catálogo).
	return vt.call("_con_variante", mo, f) if vt.has_method("_con_variante") else mo


func _fechas(datos: Dictionary) -> void:
	## 2 y 3. Al empezar cada gobierno con Congreso: la paridad no cabe antes de su proyecto y nada cabe después de ser ley.
	var n := 0
	for e in Epoca.indice().get("epocas", []):
		for g in e["gobiernos"]:
			var m := _motor(datos, String(g["id"]), 3)
			if not m.legal.sin_congreso():
				var f: String = m.mod.veto._fecha(3)
				for mo in m.mod.veto._vigentes(3):
					n += 1
					_check(String(mo["id"]) != "mo_cuotas_genero" or f >= PARIDAD_DESDE, "%s: la paridad en directorios cabe el %s" % [g["id"], f])
					_check(not mo.has("hasta") or f <= String(mo["hasta"]), "%s: %s cabe el %s, cuando ya es ley" % [g["id"], mo["id"], f])
			LiberarMotor.liberar(m)
	_check(n > 0, "se revisaron mociones de época (%d)" % n)
	var hoy := Partida.crear(datos, 9, _partido(datos, null))  # partida de hoy (2026): las de hoy que ya son ley muestran su ampliación
	var cat := {}
	for mo in datos["leyes"]["veto"]["mociones"]:
		cat[String(mo["id"])] = mo
	for id in ["mo_teletrabajo", "mo_agua_derecho"]:
		var mo := _texto(hoy.mod.veto, cat[id], hoy.mod.veto._fecha(3))
		_check(String(mo["detalle"]) != String(cat[id]["detalle"]), "%s: en 2026 ya es ley y debe mostrar su ampliación" % id)
	_check(String(_texto(hoy.mod.veto, cat["mo_40_horas"], "2028-05-01")["titulo"]) != String(cat["mo_40_horas"]["titulo"]), "40 horas: desde 2028 ya no hay nada que adelantar")
	_check(String(_texto(hoy.mod.veto, cat["mo_40_horas"], "2027-05-01")["titulo"]) == String(cat["mo_40_horas"]["titulo"]), "40 horas: antes de 2028 sigue igual")
	var par: Dictionary = cat["mo_cuotas_genero"]
	for caso in [["2020-06-01", false, false], ["2021-07-03", true, false], ["2025-08-18", true, false], ["2025-08-19", true, true],
			[hoy.mod.veto._fecha(3), true, true]]:
		var v := _texto(hoy.mod.veto, par, String(caso[0]))
		_check((String(v["parcial"]["texto"]) != String(par["parcial"]["texto"])) == bool(caso[1]),
			"paridad el %s: la parcial %s la Ley 21.356 (%s)" % [caso[0], "amplía" if caso[1] else "aún no cita", v["parcial"]["texto"]])
		_check((String(v["detalle"]) != String(par["detalle"])) == bool(caso[2]),
			"paridad el %s: el detalle %s la Ley 21.757 (%s)" % [caso[0], "amplía" if caso[2] else "aún no cita", v["detalle"]])
	_check(not String(_texto(hoy.mod.veto, cat["mo_40_horas"], hoy.mod.veto._fecha(3))["parcial"]["texto"]).contains("primer paso"),
		"40 horas: hoy el primer paso (44 horas, 2024) ya pasó")
	for mo in hoy.mod.veto._vigentes(3):
		_check(not mo.has("hasta"), "%s: hoy ya es ley y no cabe" % mo["id"])
	LiberarMotor.liberar(hoy)


func _sin_congreso(datos: Dictionary) -> void:
	## 4. Gobiernos sin Congreso: escenario (eventos y mazo) y partida entera con el bot (mano, eventos y veto).
	for gob in SIN_CONGRESO:
		var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
		_check(bool(esc.get(EscenarioCamaras.SIN, false)), "%s: es un gobierno sin Congreso" % gob)
		_check(Escenario.errores(esc, datos).is_empty(), "%s: el escenario es válido y el piso del mazo da una mano completa (%s)" % [gob, str(Escenario.errores(esc, datos))])
		var quitar: Array = esc.get("quitar_eventos", [])
		for id in EVENTOS_CONGRESO:
			_check(quitar.has(id), "%s: quita %s" % [gob, id])
		var mazo := {}
		for c in EscenarioCartas.armar(datos, esc)[0]:
			mazo[String(c["id"])] = true
		for id in CARTAS_CONGRESO:
			_check(not mazo.has(id), "%s: la carta %s no está en el mazo" % [gob, id])
		var m := _motor(datos, gob, 7)
		var vistos := {"mano": {}, "eventos": {}, "veto": 0}
		_jugar(m, 7, 120, func(mm: MotorTurno) -> void:
			for c in mm.estado.mano:
				if CARTAS_CONGRESO.has(String(c["id"])):
					vistos["mano"][String(c["id"])] = true
			for ev in mm.ultimos_eventos:
				if EVENTOS_CONGRESO.has(String(ev.get("id", ""))):
					vistos["eventos"][String(ev["id"])] = true
			if not mm.mod.veto.pendiente().is_empty():
				vistos["veto"] = int(vistos["veto"]) + 1)
		_check((vistos["mano"] as Dictionary).is_empty(), "%s: cartas de Congreso en la mano %s" % [gob, str(vistos["mano"])])
		_check((vistos["eventos"] as Dictionary).is_empty(), "%s: eventos del Congreso %s" % [gob, str(vistos["eventos"])])
		_check(int(vistos["veto"]) == 0, "%s: el veto recibe mociones (%d semanas)" % [gob, int(vistos["veto"])])
		_check((m.estado.extra.get("veto", {"res": {}})["res"] as Dictionary).is_empty(), "%s: sin Congreso nada se promulga solo" % gob)
		print("CONGRESO_EPOCA,%s,semanas %d,mazo %d" % [gob, m.estado.turno_actual, mazo.size()])
		LiberarMotor.liberar(m)
	var allende := Epoca.a_escenario(datos, Epoca.epoca_de("gob_allende_1970"), "gob_allende_1970")  # control: con Congreso se quedan
	var mazo_a := {}
	for c in EscenarioCartas.armar(datos, allende)[0]:
		mazo_a[String(c["id"])] = true
	_check(mazo_a.has("cur_politica_agenda_senado") and not (allende.get("quitar_eventos", []) as Array).has("evt_comision_hacienda"),
		"Allende (con Congreso) conserva las cartas y eventos del Congreso")


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_prieto(datos)
	_fechas(datos)
	_sin_congreso(datos)
	print("CONGRESO_EPOCA: ", "OK" if _fallos == 0 else "FALLO", " (%d fallos)" % _fallos)
	quit(1 if _fallos > 0 else 0)
