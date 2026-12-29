extends SceneTree
## Una partida empezada antes de sumar contenido sigue con los datos de entonces (DatosAntes, data/antes/N.json): se rehace igual, sin perder
## decisiones. tests/oro/partidas_v23.json son dos partidas jugadas con el juego de la versión 23 del guardado, con la huella que tenían allá.

var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DATOS ANTES: ", m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	_parches()
	_check(is_same(DatosAntes.para(datos, {}), datos), "una partida de hoy usa los datos de hoy, sin copias")
	var viejos := DatosAntes.para(datos, {ReglasGuardado.MARCA: 23})
	var ids: Array = (viejos["eventos"] as Array).map(func(e: Dictionary) -> String: return String(e["id"]))
	_check(ids.size() < (datos["eventos"] as Array).size() and not ids.has("evt_cad_inc_libre") and ids.has("evt_cri_incendio"), "los eventos nuevos no están en la de antes")
	_check((datos["eventos"] as Array).any(func(e: Dictionary) -> bool: return e["id"] == "evt_cad_inc_libre"), "y los datos compartidos no se tocan")
	_check(is_same(DatosAntes.para(datos, {ReglasGuardado.MARCA: 23}), viejos), "se arman una sola vez")
	_check(is_same(DatosAntes.para(datos, {ReglasGuardado.MARCA: "x"}), datos), "una marca sin sentido no cambia nada")
	var t0 := Time.get_ticks_msec()
	DatosAntes.para(datos, {ReglasGuardado.MARCA: -2000000000})
	_check(Time.get_ticks_msec() - t0 < 1000, "ni una negativa detiene el juego")
	for x in Datos.leer_json("res://tests/oro/partidas_v23.json")["partidas"]:
		var r := Partida.migrar(datos, x["guardado"])
		var m: MotorTurno = r["motor"]
		var quien := "semilla %d" % int(x["guardado"]["semilla"])
		_check((r["perdidas"] as Array).is_empty() and int(r["fijadas"]) == 0, "%s: no pierde decisiones (%d)" % [quien, (r["perdidas"] as Array).size()])
		_check(m.estado.turno_actual == int(x["turno"]) and _huella(m) == String(x["huella"]), "%s: queda como estaba en la versión 23" % quien)
		var inst := Instantanea.restaurar(datos, int(x["guardado"]["semilla"]), Instantanea.leer(Instantanea.tomar(m, "", "")))
		for y in [m, inst]:
			y.terminar_turno()
		_check(m.estado.calcular_huella() == inst.estado.calcular_huella() and m.catalogo_eventos.size() == inst.catalogo_eventos.size(), "%s: al seguir donde quedó también usa los datos de entonces" % quien)
		m.terminar_turno()
		_pantallas(m, quien)
		_segunda_vuelta(m, quien)
		_familia(m, quien)
		LiberarMotor.liberar(inst)
		LiberarMotor.liberar(m)
	if _fallos == 0:
		print("DATOS ANTES OK")
	quit(0 if _fallos == 0 else 1)


func _pantallas(m: MotorTurno, quien: String) -> void:
	## La ficha de cada empresa se arma entera con los datos de entonces (el segundo revisor la halló rota).
	for em in m.mod.empresas.empresas():
		var f := FichaEmpresa.crear(m, em)
		_check(f != null, "%s: ficha de %s" % [quien, em["id"]])
		if f == null:
			continue
		var textos := " ".join(f.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
		for a in ["Aporte de capital", "Expansión", "Modernización"] if String(em["control"]) == "total" else []:
			_check(textos.contains(a), "%s: la ficha de %s ofrece «%s»" % [quien, em["id"], a])
		f.free()


func _segunda_vuelta(m: MotorTurno, quien: String) -> void:
	## Con 51 en la segunda vuelta: hoy va adelante (se gana con más de 50); una de antes se sigue midiendo contra el umbral de la primera.
	var marca: Variant = m.estado.partido[ReglasGuardado.MARCA]
	var ronda := m.estado.ronda_electoral
	m.estado.ronda_electoral = 2
	_check(not UmbralEleccion.gana(m, 51.0, UmbralEleccion.vuelta(m)) and UmbralEleccion.gana(m, 50.0), "%s: de antes, contra la primera vuelta y con el 50 justo" % quien)
	m.estado.partido.erase(ReglasGuardado.MARCA)
	_check(UmbralEleccion.gana(m, 51.0, UmbralEleccion.vuelta(m)) and not UmbralEleccion.gana(m, 50.0), "%s: de hoy, contra la suya" % quien)
	m.estado.partido[ReglasGuardado.MARCA] = marca
	# quienes la usan: la encuesta, la franja «adelante / detrás» y el conteo por región
	var etapa := m.estado.etapa
	var encuestas := m.estado.encuestas.duplicate(true)
	var aprob := m.estado.ind("aprobacion")
	m.estado.etapa = "campana"
	for hoy in [false, true]:
		if hoy:
			m.estado.partido.erase(ReglasGuardado.MARCA)
		Encuestas.registrar(m)
		_check(is_equal_approx(float(m.estado.encuestas.back()["umbral"]), snappedf(UmbralEleccion.de_ronda(m, 2 if hoy else 1), 0.1)), "%s, de hoy %s: umbral de la encuesta (%s)" % [quien, hoy, m.estado.encuestas.back()["umbral"]])
		m.estado.encuestas.clear()
		m.estado.indicadores["aprobacion"] = 51.0
		_check(String(m.mod.campana.momento()["situacion"]) == ("adelante" if hoy else "detras"), "%s, de hoy %s: con 51 en la segunda vuelta" % [quien, hoy])
		var mitad := {}
		for id in m.estado.aprobacion_regional:
			mitad[id] = 50.0
		var det := VotoRegional.calcular(m.regiones, mitad, 0.0, 0.0, 100.0, 50.0, 0.0, 0, 1, 2, {}, ReglasGuardado.rige(m.estado, ReglasGuardado.CONTENIDO))
		_check(bool(det["regiones"][0]["gana_gobierno"]) != hoy, "%s, de hoy %s: una región con el 50 justo" % [quien, hoy])  # el total nacional redondea
	m.estado.etapa = etapa
	m.estado.encuestas.assign(encuestas)
	m.estado.indicadores["aprobacion"] = aprob
	m.estado.partido[ReglasGuardado.MARCA] = marca
	m.estado.ronda_electoral = ronda


func _familia(m: MotorTurno, quien: String) -> void:
	## Una partida de antes que trajera la familia de la Carrera no se rompe por los datos que entonces no existían.
	var c: Dictionary = m.catalogo_leyes["noche_moneda"]
	m.estado.partido["vida"] = {"familia": {"padres": "contigo", "casa": "bien", "roles": {"hijo": {"nombre": "Ana", "fem": true, "edad": 3}}}}
	_check(not (c["familia"] as Dictionary).has("carrera") and NocheFamilia.inicial(m, c) == c["familia"]["inicial"], "%s: la cercanía de siempre" % quien)
	_check(NocheFamilia.en_publico(m, "hijo", 1, c), "%s: el hijo de siempre sale en las escenas" % quien)
	m.estado.partido.erase("vida")


func _huella(m: MotorTurno) -> String:
	## Huella del estado sin la marca de la versión, que en su momento la partida no llevaba.
	var marca: Variant = m.estado.partido[ReglasGuardado.MARCA]
	m.estado.partido.erase(ReglasGuardado.MARCA)
	var h := m.estado.calcular_huella()
	m.estado.partido[ReglasGuardado.MARCA] = marca
	return h


func _parches() -> void:
	var antes := {"a": 1.0, "nota": "x", "l": [{"id": "p", "v": 1.0, "titulo": "Viejo"}, {"id": "q", "v": 2.0}], "s": [1.0, 2.0], "d": {"x": {"y": 1.0}}}
	var hoy := {"a": 2.0, "nota": "z", "n": 5.0, "l": [{"id": "q", "v": 2.0}, {"id": "r", "v": 9.0}, {"id": "p", "v": 3.0, "titulo": "Nuevo"}], "s": [2.0], "d": {"x": {"y": 1.0, "z": 3.0}}}
	var copia := hoy.duplicate(true)
	var p := DatosAntes.diferencia(hoy, antes)
	var r: Dictionary = DatosAntes.aplicar(hoy, p)
	_check(DatosAntes.diferencia(r, antes).is_empty() and (r["l"] as Array).map(func(o: Dictionary) -> String: return o["id"]) == ["p", "q"], "el parche vuelve a lo de antes, con su orden (%s)" % [r])
	_check(String(r["l"][0]["titulo"]) == "Nuevo" and String(r["nota"]) == "z" and not r.has("n"), "sin tocar textos ni notas")
	_check(hoy == copia, "y sin cambiar los datos de hoy")
	_check(DatosAntes.diferencia(hoy, hoy).is_empty(), "sin cambios no hay parche")
