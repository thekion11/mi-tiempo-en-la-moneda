extends SceneTree
## Camino inicial de la Hoja de ruta (sim/escenario_ruta.gd › EscenarioRuta; semana del 29-dic-2026, ítem 69): el campo «camino_ruta» se
## valida (seguridad y política, con su plantilla traducida); con él, el primer gobierno parte con ese camino elegido y los otros cerrados,
## se empieza su primer paso, se puede cambiar una vez como siempre; el gobierno siguiente elige libre; replay e instantánea iguales; sin el
## campo, todo como antes.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _con(campos: Dictionary) -> Dictionary:
	var e: Dictionary = (Datos.leer_json("res://data/escenarios/chile_2025.json") as Dictionary).duplicate(true)
	e.merge(campos, true)
	return e


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Ruta", "RUT", "metropolitana", respuestas, datos["ideologia"])
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _hasta_apertura(m: MotorTurno, semilla: int) -> void:
	## Juega con el bot hasta la semana en que se abre la Hoja de ruta (el bot no la toca).
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	while m.estado.etapa == "gobierno" and not m.mod.ruta.abierta():
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()


func _tiene_boton_cambio(m: MotorTurno) -> bool:
	## La pestaña de la Hoja de ruta, armada sin árbol de escena: ¿trae el botón «Cambiar de camino»?
	var sec := SeccionRuta.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var hay := sec.find_child("CambiarCamino", true, false) != null
	sec.free()
	return hay


func _init() -> void:
	_correr.call_deferred()  # Idioma y la traducción, con el árbol listo (como test_escenario_pulido)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_errores(datos)
	_partida(datos)
	_sin_campo(datos)
	print("test_escenario_ruta: %d fallos" % fallos if fallos > 0 else "test_escenario_ruta OK")
	quit(1 if fallos > 0 else 0)


func _errores(datos: Dictionary) -> void:
	var caminos := EscenarioRuta.caminos(datos["leyes"]["hoja_de_ruta"])
	_check(caminos == ["estado", "emprende", "regiones", "acuerdo"], "los cuatro caminos que se excluyen, sin las ramas (%s)" % str(caminos))
	for c in caminos:
		var e := _con({"camino_ruta": c})
		_check(Escenario.forma_valida(e) and Escenario.errores(e, datos).is_empty(), "«camino_ruta»: «%s» es válido (%s)" % [c, str(Escenario.errores(e, datos))])
	for malo: Variant in ["nada", "vida", "", 3, null, ["estado"]]:
		var e := _con({"camino_ruta": malo})
		var errs := Escenario.errores(e, datos, false)
		_check(errs.size() == 1 and errs[0].begins_with("«camino_ruta» va como uno de los caminos"), "«camino_ruta» = %s: error de seguridad (%s)" % [str(malo), str(errs)])
	_check(not Escenario.forma_valida(_con({"camino_ruta": 3})), "forma: un número no es un camino")
	var epoca := _con({"camino_ruta": "estado", "calendario": {"inicio_mandato": "1990-03-11"}})
	_check(Escenario.errores(epoca, datos, false).is_empty(), "con «calendario» la seguridad lo deja pasar (la Hoja de ruta se apaga sola)")
	var pol := Escenario.errores(epoca, datos)
	_check(pol.size() == 1 and pol[0].contains("no sirve en una época"), "con «calendario» la política lo rechaza (%s)" % str(pol))
	var ep := _con({"camino_ruta": "estado", "id": Epoca.PREFIJO + "prueba"})
	_check(Escenario.errores(ep, datos, false).is_empty(), "con id «ep_» la seguridad lo deja pasar")
	var pol_ep := Escenario.errores(ep, datos)
	_check(pol_ep.size() == 1 and pol_ep[0] == pol[0], "con id «ep_» (época sin «calendario») la política lo rechaza igual (%s)" % str(pol_ep))
	Idioma.aplicar("en")
	var en := ErroresEscenario.texto(Escenario.errores(_con({"camino_ruta": "vida"}), datos)[0])
	_check(en == "«camino_ruta» must be one of the Roadmap paths («estado», «emprende», «regiones», «acuerdo»).", "el error en inglés (%s)" % en)
	_check(ErroresEscenario.texto(pol[0]).begins_with("«camino_ruta» does not work"), "el error de la época en inglés")
	Idioma.aplicar("es")


func _partida(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["hoja_de_ruta"]
	var esc := _con({"inicio": "gobierno", "camino_ruta": "acuerdo"})
	var m := Partida.crear(datos, 17, _partido(datos, esc))
	_check(m.estado.partido.has("escenario") and m.estado.etapa == "gobierno", "el escenario con camino se aplica y empieza en el gobierno")
	var hr: HojaDeRuta = m.mod.ruta
	_check(hr.camino() == "acuerdo", "el primer gobierno parte con el camino del escenario (%s)" % hr.camino())
	_check(not m.estado.extra.has(HojaDeRuta.MODULO), "leer el camino no crea la hoja de ruta en el estado")
	m.estado.indicadores["capital"] = maxf(m.estado.ind("capital"), -float(cfg["cambio_de_camino"]["capital"]))
	_check(String(hr.verificar_cambio("estado").get("razon", "")) == "ruta_aun_no", "antes de abrir no se cambia de camino")
	var cap0 := m.estado.ind("capital")
	_check(String(hr.cambiar("estado").get("razon", "")) == "ruta_aun_no" and hr.camino() == "acuerdo" and hr.espera() == 0 and hr.cambios_restantes() == 1 \
		and m.estado.ind("capital") == cap0 and not m.estado.extra.has(HojaDeRuta.MODULO), "cambiar antes de abrir no cobra, no gasta el cambio ni corre la espera")
	_check(not _tiene_boton_cambio(m), "antes de abrir la pantalla no ofrece «Cambiar de camino»")
	_hasta_apertura(m, 17)
	_check(hr.abierta(), "se abre la Hoja de ruta")
	_check(_tiene_boton_cambio(m), "abierta, la pantalla ofrece «Cambiar de camino»")
	_check(hr.estado_de("est_1") == "cerrado" and hr.estado_de("emp_1") == "cerrado" and hr.estado_de("reg_1") == "cerrado", "los otros tres caminos quedan cerrados")
	_check(hr.estado_de("acu_1") == "disponible" and hr.estado_de("vid_1") == "disponible", "el primer paso del camino y las ramas, disponibles")
	_check(String(hr.iniciar("est_1").get("razon", "")) == "ruta_cerrado", "no se empieza otro camino")
	_check(bool(hr.iniciar("acu_1")["ok"]) and hr.activo() == "acu_1" and hr.camino() == "acuerdo", "se empieza el primer paso del camino del escenario")
	m.estado.indicadores["capital"] = maxf(m.estado.ind("capital"), -float(cfg["cambio_de_camino"]["capital"]))
	_check(bool(hr.verificar_cambio("estado")["ok"]), "se puede cambiar de camino una vez, como siempre")
	var copia := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos)))))
	var cap1 := copia.estado.ind("capital")
	var cc: Dictionary = cfg["cambio_de_camino"]
	_check(bool(copia.mod.ruta.cambiar("estado")["ok"]) and copia.mod.ruta.espera() == int(cc["semanas_espera"]) and copia.mod.ruta.cambios_restantes() == 0, "abierta, el cambio deja la espera entera")
	_check(copia.estado.ind("capital") < cap1, "el cambio cobra su capital, como siempre")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for _s in range(6):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "el guardado con «camino_ruta» valida")
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella() and rep.mod.ruta.camino() == "acuerdo", "el replay es idéntico y conserva el camino")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m) and rest.mod.ruta.camino() == "acuerdo", "la instantánea restaura lo mismo")
	m.estado.ciclo += 1
	_check(hr.camino() == "", "el gobierno siguiente elige libre (el camino solo fija el primero)")
	var m2 := Partida.crear(datos, 17, _partido(datos, _con({"inicio": "gobierno", "camino_ruta": "regiones", "calendario": {"inicio_mandato": "1990-03-11"}})))
	_check(not m2.mod.ruta.hay(), "en una época la Hoja de ruta está apagada aunque el escenario traiga camino")


func _sin_campo(datos: Dictionary) -> void:
	## Sin el campo, la partida es exactamente la de antes: el jugador elige y nada más cambia.
	var a := Partida.crear(datos, 23, _partido(datos, _con({"inicio": "gobierno"})))
	_check(a.mod.ruta.camino() == "", "sin «camino_ruta», ningún camino elegido de antemano")
	var b := Partida.crear(datos, 23, _partido(datos, _con({"inicio": "gobierno"})))
	_hasta_apertura(a, 23)
	_hasta_apertura(b, 23)
	_check(_foto(a) == _foto(b) and not a.estado.extra.has(HojaDeRuta.MODULO), "sin el campo, misma partida y sin hoja de ruta en el estado")
