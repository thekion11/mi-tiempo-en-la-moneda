extends SceneTree
## Cáscara de época, duración real y finales históricos (R2-epocas_cascara, 23-dic-2026; sim/escenario_cascara.gd, sim/escenario_finales.gd,
## sim/epoca_cascara.gd, «calendario.fin_mandato» de sim/escenario_calendario.gd; docs/EPOCAS.md › Cáscara de época):
## - 1891 tiene los 6 ministerios de la época (Interior, Relaciones Exteriores, Justicia e Instrucción Pública, Hacienda, Guerra y Marina,
##   Industria y Obras Públicas), la Colonia sus cargos coloniales, 2022 sin Seguridad Pública y 2026 los 25 de hoy; el gabinete y la mano siguen funcionando.
## - el territorio de la época: regiones fuera con población 0 (no pesan en la aprobación); sistemas de hoy ocultos por año; elenco filtrado.
## - cada gobierno dura lo que duró (mínimo 8 semanas); Allende no sigue hasta 1974; el plebiscito termina en 1988.
## - finales evitables (golpe de 1924 y 1973, guerra civil de 1891, renuncia de 1931, plebiscito de 1988): caen con la condición, se evitan
##   sin ella, solo en el primer periodo; replay igual; campos malos rechazados en GDScript y en Python.

const MODERNOS := ["fiscal_alarcon", "bc_wenzel"]

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if esc != null:
		partido["escenario"] = esc
	return partido


func _motor(datos: Dictionary, gob: String, semilla := 13) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos, _esc(datos, gob)))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _cortos(esc: Dictionary) -> Array:
	## Nombre corto de cada cargo de la época (el id si lleva el nombre de hoy).
	var out: Array = []
	for mi in EscenarioCascara.de(esc).get("ministerios", []):
		out.append(String(mi.get("corto", mi["id"])))
	return out


func _carteras(datos: Dictionary, esc: Dictionary) -> String:
	## Las carteras de la época en una línea (con el nombre de hoy si el escenario no trae otro).
	var hoy := {}
	for m in datos["ministros"]:
		hoy[String(m["ministerio"])] = String(m["cartera"])
	var out: Array = []
	for mi in EscenarioCascara.de(esc).get("ministerios", []):
		out.append(String(mi.get("cartera", hoy[String(mi["id"])])))
	return " | ".join(out)


func _campos(datos: Dictionary) -> void:
	var e91 := _esc(datos, "gob_jorge_montt_1891")
	var c91 := EscenarioCascara.de(e91)
	_check(Escenario.errores(e91, datos).is_empty(), "1891 válido (%s)" % str(Escenario.errores(e91, datos)))
	_check((c91.get("ministerios", []) as Array).size() == 6, "1891: 6 ministerios (%s)" % str(_cortos(e91)))
	_check(not JSON.stringify(_esc(datos, "gob_presidencia_2022")).contains("Ministerio de Salud"), "2022: los cargos con el nombre de hoy no repiten su nombre")
	var carteras := _carteras(datos, e91)
	for n in ["Interior", "Relaciones Exteriores", "Justicia e Instrucción Pública", "Hacienda", "Guerra y Marina", "Industria y Obras Públicas"]:
		_check(carteras.contains(n), "1891: «%s» en el gabinete (%s)" % [n, carteras])
	for k in ["mundo", "empresas", "comite", "redes", "fees", "nombramientos", "ciencia"]:
		_check(EscenarioCascara.oculto(e91, k), "1891: «%s» oculto" % k)
	_check(EscenarioCascara.oculto(e91, "continente"), "1891: sin el panel de vecinos de hoy (Estado Plurinacional, Colchane)")
	_check(not EscenarioCascara.oculto(_esc(datos, "gob_presidencia_2010"), "continente"), "2010: el panel de vecinos")
	_check(not EscenarioCascara.regiones_fuera(e91).has("antofagasta") and not EscenarioCascara.regiones_fuera(e91).has("tarapaca"), "1891: el norte ya es territorio")
	var e41 := _esc(datos, "gob_valdivia_1541")
	_check(Escenario.errores(e41, datos).is_empty(), "1541 válido (%s)" % str(Escenario.errores(e41, datos)))
	_check(_cortos(e41).has("Gobierno") and (EscenarioCascara.de(e41).get("ministerios", []) as Array).size() <= 5, "1541: cargos coloniales (%s)" % str(_cortos(e41)))
	var fuera := EscenarioCascara.regiones_fuera(e41)
	for r in ["arica", "antofagasta", "magallanes", "araucania"]:
		_check(fuera.has(r), "1541: «%s» fuera del territorio" % r)
	_check(not fuera.has("metropolitana"), "1541: Santiago es territorio")
	var qe: Array = EscenarioCascara.de(e41).get("quitar_elenco", [])
	for p in MODERNOS:
		_check(qe.has(p), "1541: sin «%s» en el elenco" % p)
	var e90 := _esc(datos, "gob_aylwin_1990")
	_check(not EscenarioCascara.oculto(e90, "mundo") and not EscenarioCascara.oculto(e90, "comite") and EscenarioCascara.oculto(e90, "fees") and EscenarioCascara.oculto(e90, "redes"), "1990: Mundo y Comité sí; FEES y redes no")
	var e22 := _esc(datos, "gob_presidencia_2022")
	_check(_cortos(e22).size() == 24 and String(EscenarioCascara.de(e22).get("absorbe", {}).get("min_seguridad", "")) == "min_interior", "2022: sin Ministerio de Seguridad Pública (2025), lo lleva Interior")
	_check(EscenarioCascara.de(_esc(datos, "gob_presidencia_2026")).is_empty(), "2026: la cáscara de hoy (sin campo)")
	var e73 := _esc(datos, "gob_allende_1970")
	_check(_cortos(e73).size() >= 13 and not EscenarioCascara.oculto(e73, "comite") and EscenarioCascara.oculto(e73, "redes"), "1970: gabinete de la época y Comité del Metro (%d)" % _cortos(e73).size())


func _aplicado(datos: Dictionary) -> void:
	var m := _motor(datos, "gob_jorge_montt_1891")
	var cargos := {}
	for id in m.catalogo_ministros:
		cargos[String(m.catalogo_ministros[id]["ministerio"])] = String(m.catalogo_ministros[id].get("corto", ""))
	_check(cargos.size() == 6 and cargos.get("min_defensa", "") == "Guerra", "1891: el catálogo tiene 6 cargos con nombre de época (%s)" % str(cargos))
	_check(m.estado.gabinete.size() == 6 and int(m.catalogo_leyes["gabinete"]["tamano"]) == 6, "1891: gabinete de 6 (%d)" % m.estado.gabinete.size())
	_check(not m.mod.exterior.activo() and not m.redes.activa() and bool(datos["leyes"]["redes"]["activo"]), "1891: vecinos y redes apagados en la copia, no en los datos")
	for _i in range(6):
		m.terminar_turno()
	_check(m.estado.etapa == "gobierno" and not m.estado.mano.is_empty(), "1891: se juega con la mano llena")
	m.cerrar()
	var m41 := _motor(datos, "gob_valdivia_1541")
	var con_peso := 0
	for r in m41.regiones.catalogo:
		if float(r["poblacion_miles"]) > 0.0:
			con_peso += 1
	_check(con_peso <= 6 and con_peso >= 1, "1541: pocas regiones con peso (%d)" % con_peso)
	m41.cerrar()
	var hoy := Partida.crear(datos, 13, _partido(datos, null))
	_check(hoy.catalogo_ministros.size() == datos["ministros"].size() and hoy.mandato.turnos_mandato() == 208, "sin escenario: los ministros y los 4 años de hoy")
	hoy.cerrar()


func _duracion(datos: Dictionary) -> void:
	var al := _esc(datos, "gob_allende_1970")
	_check(String(al["calendario"].get("fin_mandato", "")) == "1976-11-03", "Allende: fin constitucional 1976 si evita el golpe (%s)" % str(al["calendario"]))
	var fa := EscenarioFinales.de(al)
	_check(fa.size() == 1 and String(fa[0]["id"]) == "golpe_1973", "Allende: final del 11 de septiembre")
	var m := _motor(datos, "gob_allende_1970")
	var sem := int(fa[0]["semana"])
	_check(sem >= 140 and sem <= 150 and m.mandato.turnos_mandato() > sem, "Allende: golpe en la semana %d de %d" % [sem, m.mandato.turnos_mandato()])
	m.cerrar()
	var pl := _motor(datos, "gob_plebiscito_1988")
	var tp := pl.mandato.turnos_mandato()
	_check(tp >= 8 and tp <= 11, "plebiscito: termina en 1988 (%d semanas)" % tp)
	pl.cerrar()
	var a24 := _motor(datos, "gob_alessandri_1924")
	_check(a24.mandato.turnos_mandato() >= 8, "un gobierno de días dura al menos 8 semanas (%d)" % a24.mandato.turnos_mandato())
	a24.cerrar()
	var va := _motor(datos, "gob_valdivia_1541")
	_check(va.mandato.turnos_mandato() > 208, "Valdivia gobernó más de 4 años (%d)" % va.mandato.turnos_mandato())
	va.cerrar()
	var n := 0
	for ep in Epoca.indice().get("epocas", []):
		for g in ep["gobiernos"]:
			var e := _esc(datos, String(g["id"]))
			var err := Escenario.errores(e, datos)
			_check(err.is_empty(), "%s válido (%s)" % [g["id"], str(err).left(200)])
			n += 1
	_check(n == 79, "79 gobiernos revisados (%d)" % n)


func _final(datos: Dictionary, gob: String, caer: bool) -> MotorTurno:
	var m := _motor(datos, gob)
	var f: Dictionary = EscenarioFinales.de(m.estado.partido["escenario"])[0]
	m.estado.turno_actual = EscenarioFinales.semana_de(m, f)
	for s in f["si"]:
		m.estado.indicadores[String(s["ind"])] = float(s["bajo"]) - 10.0 if caer else float(s["bajo"]) + 20.0
	m.mandato.evaluar_crisis()
	return m


func _finales(datos: Dictionary) -> void:
	for par in [["gob_allende_1970", "golpe_1973"], ["gob_balmaceda_1886", "guerra_civil_1891"], ["gob_ibanez_1927", "renuncia_1931"], ["gob_alessandri_1920", "golpe_1924"], ["gob_plebiscito_1988", "plebiscito_1988"]]:
		var m := _final(datos, par[0], true)
		_check(m.estado.etapa == "crisis" and String(m.estado.resultado_final.get("final_historico", "")) == par[1], "%s: termina con «%s» si se cumple la condición" % par)
		_check(String(EscenarioFinales.historico(m).get("fuente", "")) != "", "%s: el final trae su fuente" % par[0])
		_check(SeccionHistoria.resultado(m).contains("Como en la historia real"), "%s: «Cambiar la historia» dice que llegó como en la historia (%s)" % [par[0], SeccionHistoria.resultado(m)])
		m.cerrar()
		var ev := _final(datos, par[0], false)
		var termina: bool = par[1] == "plebiscito_1988"  # R25: si gana el Sí, el periodo termina ahí (final alternativo, sin gobierno después)
		_check(ev.estado.etapa == ("fin_mandato" if termina else "gobierno") and (ev.estado.extra.get(EscenarioFinales.EXTRA, []) as Array).has(par[1]), "%s: «%s» evitado %s" % [par[0], par[1], "termina el periodo" if termina else "sigue gobernando"])
		_check(not termina or String(ev.estado.resultado_final.get("final_alternativo", "")) == par[1], "%s: el final alternativo queda en el resultado" % par[0])
		_check(EscenarioFinales.evitados(ev).size() == 1, "%s: un final evitado" % par[0])
		_check(SeccionHistoria.resultado(ev).contains(String(EscenarioFinales.evitados(ev)[0]["evitado"]).left(30)), "%s: el final evitado se cuenta al terminar" % par[0])
		ev.cerrar()
	var c2 := _motor(datos, "gob_allende_1970")
	c2.estado.ciclo = 2
	var f2: Dictionary = EscenarioFinales.de(c2.estado.partido["escenario"])[0]
	c2.estado.turno_actual = int(f2["semana"])
	c2.estado.indicadores["aprobacion"] = 5.0
	EscenarioFinales.evaluar(c2)
	_check(c2.estado.etapa == "gobierno", "el final histórico solo vale en el primer periodo")
	c2.cerrar()
	_check(EscenarioFinales.de(_esc(datos, "gob_aylwin_1990")).is_empty(), "Aylwin no trae finales")


func _replay(datos: Dictionary) -> void:
	var fotos: Array = []
	for _i in range(2):
		var m := _motor(datos, "gob_balmaceda_1886", 7)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for _s in range(30):
			Bots.jugar_turno(m, "azar", rng)
			m.terminar_turno()
		fotos.append(JSON.stringify(m.estado.indicadores) + str(m.estado.gabinete) + str(m.estado.turno_actual))
		m.cerrar()
	_check(fotos[0] == fotos[1], "1891: replay idéntico con la cáscara")


func _invalidos(datos: Dictionary) -> void:
	var base := _esc(datos, "gob_jorge_montt_1891")
	var malos := [
		{"ministerios": [{"id": "min_hacienda", "cartera": "Hacienda", "corto": "Hacienda"}]},
		{"ministerios": [{"id": "min_inventado", "cartera": "X", "corto": "X"}, {"id": "min_interior", "cartera": "I", "corto": "I"}, {"id": "min_hacienda", "cartera": "H", "corto": "H"}]},
		{"ministerios": [{"id": "min_interior", "cartera": "I", "corto": "I"}, {"id": "min_hacienda", "cartera": "H", "corto": "H"}]},
		{"regiones_fuera": (datos["regiones"] as Array).map(func(r: Dictionary) -> String: return String(r["id"]))},
		{"ocultar": ["congreso"]}, {"quitar_elenco": ["nadie"]}, {"otra": 1}, {"ministerios": "todos"},
		{"ministerios": [{"id": "min_interior", "cartera": "Interior"}, {"id": "min_hacienda"}], "absorbe": {}}]
	for malo in malos:
		var e := base.duplicate(true)
		e[EscenarioCascara.CAMPO] = malo
		_check(not Escenario.errores(e, datos).is_empty(), "cáscara mala rechazada: %s" % str(malo).left(120))
	var f0: Dictionary = EscenarioFinales.de(_esc(datos, "gob_allende_1970"))[0]
	var al := _esc(datos, "gob_allende_1970")
	for cambio in [{"semana": 0}, {"semana": 99999}, {"si": []}, {"si": [{"ind": "inventado", "bajo": 30}]}, {"si": [{"ind": "aprobacion", "bajo": 500}]}, {"extra": 1}, {"titulo": ""}]:
		var e := al.duplicate(true)
		var f := f0.duplicate(true)
		f.merge(cambio, true)
		e[EscenarioFinales.CAMPO] = [f]
		_check(not Escenario.errores(e, datos).is_empty(), "final malo rechazado: %s" % str(cambio))
	for cal in [{"inicio_mandato": "1970-11-03", "fin_mandato": "1970-01-01"}, {"inicio_mandato": "1970-11-03", "fin_mandato": "2010-01-01"}, {"inicio_mandato": "1970-11-03", "fin_mandato": "1973-02-30"}]:
		var e := al.duplicate(true)
		e["calendario"] = cal
		_check(not Escenario.errores(e, datos).is_empty(), "calendario malo rechazado: %s" % str(cal))
	var dir := OS.get_user_data_dir().path_join("cascara_py")
	DirAccess.make_dir_recursive_absolute(dir)
	var rutas: Array = [ProjectSettings.globalize_path("res://tools/validar_escenarios.py")]
	for gob in ["gob_valdivia_1541", "gob_pinto_1827", "gob_perez_1861", "gob_balmaceda_1886", "gob_jorge_montt_1891", "gob_ibanez_1927", "gob_allende_1970", "gob_plebiscito_1988", "gob_aylwin_1990"]:
		var ruta := dir.path_join(gob + ".json")
		var fa := FileAccess.open(ruta, FileAccess.WRITE)
		fa.store_string(JSON.stringify(_esc(datos, gob)))
		fa.close()
		rutas.append(ruta)
	var salida: Array = []
	var rc := OS.execute("python3", rutas, salida, true)
	_check(rc == 0, "Python valida los escenarios de época con cáscara y finales (código %d): %s" % [rc, "".join(salida).left(600)])


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_campos(datos)
	_aplicado(datos)
	_duracion(datos)
	_finales(datos)
	_replay(datos)
	_invalidos(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_cascara: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_cascara OK")
	quit(0)
