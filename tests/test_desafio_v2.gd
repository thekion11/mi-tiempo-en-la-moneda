extends SceneTree
## Desafío de la semana v2 (24-dic-2026, docs/DECISIONES.md › «Desafío de la semana v2»): semana en hora de Chile y cambio de semana,
## rotación del escenario, crisis central programada, código verificable (ida y vuelta, determinismo, rechazo de códigos alterados, de
## otra semana, de otra versión, sin terminar o con trucos), tabla local de la semana, racha y pantallas (desafío, hoja de la tabla y fin).

var _fallos := 0
var datos: Dictionary
var hd := ""


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _unix(y: int, mo: int, d: int, h: int, mi: int = 0) -> int:
	return DesafioSemanal.dias_civiles(y, mo, d) * 86400 + h * 3600 + mi * 60


func _hora() -> Dictionary:
	return datos["leyes"]["desafio_semanal"]["hora_chile"]


func _semana_chile() -> void:
	var h := _hora()
	_check(DesafioSemanal.desfase_chile(_unix(2026, 12, 24, 12), h) == -3 * 3600, "en diciembre Chile está en UTC−3")
	_check(DesafioSemanal.desfase_chile(_unix(2026, 7, 1, 12), h) == -4 * 3600, "en julio Chile está en UTC−4")
	_check(DesafioSemanal.desfase_chile(_unix(2026, 4, 5, 2, 59), h) == -3 * 3600 and DesafioSemanal.desfase_chile(_unix(2026, 4, 5, 3), h) == -4 * 3600, "fin del horario de verano: domingo 5-abr-2026 a las 03:00 UTC")
	_check(DesafioSemanal.desfase_chile(_unix(2026, 9, 6, 3, 59), h) == -4 * 3600 and DesafioSemanal.desfase_chile(_unix(2026, 9, 6, 4), h) == -3 * 3600, "inicio del horario de verano: domingo 6-sep-2026 a las 04:00 UTC")
	# cambio de semana: el lunes 28-dic-2026 a las 00:00 de Chile son las 03:00 UTC
	var antes := DesafioSemanal.semana_de_unix(_unix(2026, 12, 28, 2, 59), h)
	var despues := DesafioSemanal.semana_de_unix(_unix(2026, 12, 28, 3), h)
	_check(antes["clave"] == "2026-W52" and despues["clave"] == "2026-W53", "la semana cambia el lunes a las 00:00 de Chile (%s, %s)" % [antes["clave"], despues["clave"]])
	_check(DesafioSemanal.semana_de_unix(_unix(2026, 12, 28, 1), h)["clave"] == "2026-W52", "a la 01:00 UTC del lunes en Chile todavía es domingo")
	_check(DesafioSemanal.segundos_al_cambio(_unix(2026, 12, 27, 3), h) == 86400, "del domingo 00:00 al lunes 00:00 de Chile falta un día")
	_check(DesafioSemanal.segundos_al_cambio(_unix(2026, 12, 28, 2, 59), h) == 60, "un minuto antes del cambio faltan 60 s")
	_check(DesafioSemanal.segundos_al_cambio(_unix(2026, 12, 28, 3), h) == 7 * 86400, "justo al cambiar falta una semana entera")
	_check(DesafioSemanal.segundos_al_cambio(_unix(2026, 7, 6, 4), h) == 7 * 86400, "en invierno el cambio es a las 04:00 UTC")
	var c1 := DesafioSemanal.condiciones(antes["clave"], datos["leyes"], datos["regiones"], datos["ideologia"])
	var c2 := DesafioSemanal.condiciones(despues["clave"], datos["leyes"], datos["regiones"], datos["ideologia"])
	_check(c1["semilla"] != c2["semilla"] and c1["rotacion"] != c2["rotacion"], "al cambiar la semana cambian la semilla y el escenario")
	_check(PantallaDesafio.cuenta(3 * 86400 + 4 * 3600 + 59) == "3 d 4 h" and PantallaDesafio.cuenta(5 * 3600 + 12 * 60) == "5 h 12 min" and PantallaDesafio.cuenta(30) == "1 min", "cuenta regresiva en palabras")
	# claves de semana
	_check(DesafioSemanal.semana_vecina("2026-W53", 1) == "2027-W01" and DesafioSemanal.semana_vecina("2027-W01", -1) == "2026-W53", "semana siguiente y anterior cruzando el año")
	_check(DesafioSemanal.numero_semana("2027-W01") == DesafioSemanal.numero_semana("2026-W53") + 1, "semanas seguidas dan números seguidos")
	_check(DesafioSemanal.semana_de_clave("2025-W53").is_empty() and DesafioSemanal.semana_de_clave("hola").is_empty() and DesafioSemanal.semana_de_clave("2026-W5").is_empty(), "claves que no existen se rechazan")
	for w in range(1, 54):
		var k := "2026-W%02d" % w
		_check(DesafioSemanal.semana_de_clave(k)["clave"] == k, "ida y vuelta de la clave " + k)


func _rotacion() -> void:
	var rot: Array = datos["leyes"]["desafio_semanal"]["rotacion"]
	var vistos := {}
	var clave := "2027-W01"
	var previo := ""
	for i in range(rot.size()):
		var c := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
		var id := String(c["rotacion"]["id"])
		_check(id != previo, "dos semanas seguidas no repiten escenario (%s)" % clave)
		vistos[id] = true
		var cr: Dictionary = c["crisis"]
		var rango: Array = datos["leyes"]["desafio_semanal"]["crisis_semanas"]
		_check(int(cr["semana"]) >= int(rango[0]) and int(cr["semana"]) <= int(rango[1]) and (datos["leyes"]["sala_crisis"]["tipos"] as Dictionary).has(String(cr["tipo"])), "crisis de %s en rango: %s" % [clave, cr])
		var p := DesafioSemanal.partido(c, datos)
		# la crisis del partido es la sorteada o, en un gobierno de época donde no existía, una de su familia que sí cabe (SalaCrisis.equivalente)
		var cr_p := DesafioSemanal.crisis_de_la_semana(c, datos, p.get("escenario", {}))
		_check(p.has("escenario") and String(p["escenario"].get("inicio", "")) == "gobierno" and p["duracion"] == "corta" and p["desafio"]["crisis"] == cr_p and int(cr_p["semana"]) == int(cr["semana"]), "el partido de %s lleva el escenario (desde el gobierno), la partida corta y la crisis" % clave)
		if String(cr_p["tipo"]) != String(cr["tipo"]):
			print("%s (%s): la crisis %s no existía; va %s" % [clave, id, cr["tipo"], cr_p["tipo"]])
		_check(ValidarGuardado.partido_valido(Partida.partido_nuevo(p, datos["leyes"])), "el partido de %s es válido para el guardado" % clave)
		_check(Escenario.errores(p["escenario"], datos, false).is_empty(), "el escenario %s pasa la seguridad" % id)
		previo = id
		clave = DesafioSemanal.semana_vecina(clave, 1)
	_check(vistos.size() == rot.size(), "en %d semanas se juegan los %d escenarios de la rotación" % [rot.size(), rot.size()])
	var juego := 0
	var epoca := 0
	for r in rot:
		juego += 1 if String(r["tipo"]) == "juego" else 0
		epoca += 1 if String(r["tipo"]) == "epoca" else 0
	_check(juego >= 3 and epoca >= 2 and rot.any(func(r: Dictionary) -> bool: return String(r["id"]) == "chile_2025"), "la rotación mezcla la partida normal, escenarios de muestra y gobiernos de época")


func _jugar(clave: String, semilla_bot: int, trucos := false, tope := 80) -> MotorTurno:
	var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
	var m := Partida.crear(datos, int(cond["semilla"]), Partida.partido_nuevo(DesafioSemanal.partido(cond, datos), datos["leyes"]))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla_bot
	var n := 0
	while m.estado.etapa in MotorTurno.ETAPAS_JUEGO and n < tope:
		if trucos and n == 3:
			m.mod.trucos.aplicar("aprobacion", 5.0)
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		n += 1
	return m


func _crisis_y_codigo() -> Dictionary:
	var clave := "2027-W03"
	var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
	var m := _jugar(clave, 11)
	var sala: Dictionary = m.mod.sala.estado()
	var hist: Array = sala.get("hist", [])
	_check(hist.size() == 1 and String(hist[0]["tipo"]) == String(cond["crisis"]["tipo"]), "la crisis central estalla una vez y es la de la semana (%s)" % [hist])
	var abiertas := m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a.get("tipo", "")) == "sala_crisis" and String(a["detalle"].get("fase", "")) == "inicio")
	_check(abiertas.size() == 1 and int(abiertas[0]["turno"]) == int(cond["crisis"]["semana"]), "una sola crisis de la sala, en la semana programada (%s)" % [abiertas.map(func(a: Dictionary) -> int: return int(a["turno"]))])
	_check(m.estado.etapa in DesafioVerificar.FINALES and m.estado.ciclo == 1, "la partida del bot termina el desafío (%s)" % m.estado.etapa)
	var carga := DesafioVerificar.carga(m, datos, hd)
	var cod := CodigoDesafio.codigo(carga)
	_check(cod.begins_with("MAM1:") and cod.length() < 12000, "el código empieza con MAM1: y es corto (%d caracteres)" % cod.length())
	var leida: Variant = CodigoDesafio.leer("Miren mi gobierno:\n" + cod + "\nSaludos")
	_check(leida is Dictionary and JSON.stringify(leida) == JSON.stringify(JSON.parse_string(JSON.stringify(carga))), "ida y vuelta del código (también dentro de un texto)")
	var v := CodigoDesafio.validar_texto(cod, datos, clave)
	_check(bool(v["ok"]) and int(v["resumen"]["puntaje"]) == int(m.estado.resultado_final["puntaje"]), "un código bueno se valida reproduciendo la partida: %s" % v.get("texto", ""))
	var res := DesafioVerificar.resumen(m)
	_check(JSON.stringify(v["resumen"]) == JSON.stringify(res), "el resumen validado es el mismo de la partida original")
	_check(not (res["crisis"] as Dictionary).is_empty() and (res["crisis"]["opciones"] as Array).size() == 4, "el resumen trae las cuatro decisiones de la crisis")
	# determinismo: la misma partida dos veces da el mismo código
	var m2 := _jugar(clave, 11)
	_check(CodigoDesafio.codigo(DesafioVerificar.carga(m2, datos, hd)) == cod, "dos partidas con las mismas entradas dan el mismo código")
	m2.cerrar()
	# texto para Reddit
	var t := CodigoDesafio.texto_reddit(res, datos["leyes"], CodigoDesafio.titulo_escenario(clave, datos), cod)
	_check(t.contains(clave) and t.contains(Tema.miles(int(res["puntaje"]))) and t.contains(cod) and t.contains("Crisis:"), "el texto para Reddit trae semana, puntaje, crisis y código")
	_check(not t.contains(String(m.estado.partido.get("nombre", "??"))) and not cod.contains(String(m.estado.partido.get("nombre", "??"))), "ni el texto ni el código llevan el nombre del partido")
	_check(t.split("\n").size() <= 10, "el texto es corto (%d líneas)" % t.split("\n").size())
	var out := {"clave": clave, "cod": cod, "carga": carga, "puntaje": int(m.estado.resultado_final["puntaje"]), "motor": m}
	return out


func _rechazos(base: Dictionary) -> void:
	var clave := String(base["clave"])
	var carga: Dictionary = JSON.parse_string(JSON.stringify(base["carga"]))
	var mal := func(cambio: Callable) -> Dictionary:
		var c: Dictionary = carga.duplicate(true)
		cambio.call(c)
		return CodigoDesafio.validar_texto(CodigoDesafio.codigo(c), datos, clave)
	_check(String(mal.call(func(c: Dictionary) -> void: c["puntaje"] = int(c["puntaje"]) + 100)["motivo"]) == "alterado", "puntaje cambiado: alterado")
	_check(String(mal.call(func(c: Dictionary) -> void: c["huella"] = "0000000000000000")["motivo"]) == "alterado", "huella cambiada: alterado")
	_check(String(mal.call(func(c: Dictionary) -> void: c["final"] = "fin_mandato" if c["final"] != "fin_mandato" else "crisis")["motivo"]) == "alterado", "final cambiado: alterado")
	var quitar_carta := func(c: Dictionary) -> void:
		var e: Array = c["entradas"]
		for i in range(e.size()):
			if String(e[i]["tipo"]) == "jugar":
				e.remove_at(i)
				return
	_check(String(mal.call(quitar_carta)["motivo"]) == "alterado", "una entrada quitada: la partida reproducida no calza")
	_check(String(mal.call(func(c: Dictionary) -> void: c["semana"] = DesafioSemanal.semana_vecina(clave, 1))["motivo"]) in ["alterado", "otra_semana"], "semana cambiada a mano: se rechaza")
	_check(String(mal.call(func(c: Dictionary) -> void: c["datos"] = "000000000000")["motivo"]) == "otra_version", "otros datos del juego: otra versión")
	_check(String(mal.call(func(c: Dictionary) -> void: c["partido"] = "00000000")["motivo"]) == "otra_version", "otro partido inicial (otras reglas del desafío): otra versión")
	_check(String(mal.call(func(c: Dictionary) -> void: c["entradas"] = (c["entradas"] as Array).slice(0, (c["entradas"] as Array).size() / 2))["motivo"]) == "sin_terminar", "partida cortada a la mitad: sin terminar")
	_check(String(mal.call(func(c: Dictionary) -> void: c["entradas"] = [{"tipo": "jugar"}])["motivo"]) == "danado", "entradas sin forma: dañado")
	_check(String(mal.call(func(c: Dictionary) -> void: c["v"] = 99)["motivo"]) == "formato", "otra versión del formato: formato")
	var otra := CodigoDesafio.validar_texto(String(base["cod"]), datos, DesafioSemanal.semana_vecina(clave, 1))
	_check(String(otra["motivo"]) == "otra_semana" and String(otra["texto"]).contains(clave), "un código de otra semana se rechaza y lo dice: " + String(otra["texto"]))
	var cod: String = base["cod"]
	_check(String(CodigoDesafio.validar_texto(cod.left(cod.length() / 2), datos, clave)["motivo"]) == "danado", "código cortado: dañado")
	var roto := cod.substr(0, 40) + ("A" if cod[40] != "A" else "B") + cod.substr(41)
	_check(not bool(CodigoDesafio.validar_texto(roto, datos, clave)["ok"]), "un carácter cambiado no pasa")
	_check(String(CodigoDesafio.validar_texto("hola", datos, clave)["motivo"]) == "formato", "texto sin código: formato")
	var esc: Dictionary = Datos.leer_json("res://data/escenarios/dos_bloques.json")
	_check(String(CodigoDesafio.validar_texto(AlmacenEscenarios.codigo(esc), datos, clave)["motivo"]) == "formato", "el código de un escenario no es un resultado")
	var imp := AlmacenEscenarios.importar(cod, datos)
	_check(not bool(imp["ok"]) and String(imp["errores"][0]).contains("desafío"), "el importador de escenarios avisa que es el resultado de un desafío")
	for r in DesafioVerificar.RAZONES:
		_check(CodigoDesafio.razon_texto(String(r), {"semana": "2026-W52"}) != "", "toda razón de rechazo tiene texto (%s)" % r)
	var mt := _jugar(clave, 11, true)
	var vt := CodigoDesafio.validar_texto(CodigoDesafio.codigo(DesafioVerificar.carga(mt, datos, hd)), datos, clave)
	_check(String(vt["motivo"]) == "trucos", "una partida con trucos no entra a la tabla (%s)" % vt["motivo"])
	mt.cerrar()
	var mc := _jugar(clave, 11, false, 20)
	_check(String(CodigoDesafio.validar_texto(CodigoDesafio.codigo(DesafioVerificar.carga(mc, datos, hd)), datos, clave)["motivo"]) == "sin_terminar", "una partida a medias no se valida")
	mc.cerrar()


func _tabla(base: Dictionary) -> void:
	var clave := String(base["clave"])
	TablaDesafio.ruta = "user://prueba_tabla_desafio.json"
	RankingDesafio.ruta = "user://prueba_ranking_v2.json"
	for r in [TablaDesafio.ruta, RankingDesafio.ruta]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	var r := TablaDesafio.agregar(String(base["cod"]), "  Ana \n la del sur  ", datos, clave)
	_check(bool(r["ok"]) and not bool(r["repetido"]) and String(r["fila"]["alias"]) == "Ana la del sur", "un código bueno entra a la tabla con su apodo limpio")
	var r2 := TablaDesafio.agregar(String(base["cod"]), "Ana", datos, clave)
	_check(bool(r2["repetido"]) and TablaDesafio.filas(clave).size() == 1 and String(TablaDesafio.filas(clave)[0]["alias"]) == "Ana", "el mismo código no se repite: actualiza el apodo")
	var r3 := TablaDesafio.agregar(String(base["cod"]), "X", datos, DesafioSemanal.semana_vecina(clave, 1))
	_check(not bool(r3["ok"]) and TablaDesafio.filas(DesafioSemanal.semana_vecina(clave, 1)).is_empty(), "un código de otra semana no entra a esa tabla")
	_check(TablaDesafio.limpiar_alias("") == "Amigo" and TablaDesafio.limpiar_alias("x".repeat(80)).length() == TablaDesafio.ALIAS_MAX, "apodo vacío o largo")
	var archivo := FileAccess.get_file_as_string(TablaDesafio.ruta)
	_check(not archivo.contains("MAM1:") and archivo.contains("Ana"), "la tabla guarda el resumen, no el código")
	# tu intento aparece como «Tú» y no se repite si también pegaste tu propio código
	var m: MotorTurno = base["motor"]
	var mio := RankingDesafio.registrar(m, 10, datos)
	_check(String(mio.get("codigo", "")).begins_with("MAM1:") and String(mio["codigo"]) == String(base["cod"]), "tu intento guarda el mismo código verificable")
	var filas := TablaDesafio.filas(clave)
	_check(filas.size() == 1 and bool(filas[0]["propia"]) and String(filas[0]["alias"]) == "Tú", "tu propio resultado pegado aparece una vez, como «Tú»")
	TablaDesafio.quitar(clave, String(r["fila"]["huella"]))
	_check(TablaDesafio.leer().is_empty(), "quitar borra la fila")
	# orden: mayor puntaje primero
	var lista := [{"semana": clave, "huella": "a", "alias": "A", "puntaje": 10, "final": "crisis", "aprobacion": 20.0, "crisis": "malo"},
		{"semana": clave, "huella": "b", "alias": "B", "puntaje": 99999, "final": "fin_mandato", "aprobacion": 70.0, "crisis": "bueno"}]
	var f := FileAccess.open(TablaDesafio.ruta, FileAccess.WRITE)
	f.store_string(JSON.stringify(lista))
	f.close()
	var fs := TablaDesafio.filas(clave)
	_check(fs.size() == 3 and String(fs[0]["alias"]) == "B" and String(fs[2]["alias"]) == "A", "la tabla se ordena por puntaje")


func _racha() -> void:
	RankingDesafio.ruta = "user://prueba_racha.json"
	var lista := []
	for s in ["2026-W40", "2026-W41", "2026-W50", "2026-W51", "2026-W52", "2026-W53"]:
		lista.append({"semana": s, "modificador": "x", "puntaje": 1, "resultado": "fin_mandato", "aprobacion": 1.0, "huella": s, "fecha": "2026-12-01"})
	lista.append({"semana": "2026-W30", "modificador": "x", "puntaje": 1, "resultado": "fin_mandato", "aprobacion": 1.0, "huella": "w30", "fecha": "2026-07-01"})
	var f := FileAccess.open(RankingDesafio.ruta, FileAccess.WRITE)
	f.store_string(JSON.stringify(lista))
	f.close()
	var r := RankingDesafio.racha("2026-W53")
	_check(int(r["actual"]) == 4 and bool(r["esta_semana"]) and int(r["mejor"]) == 4, "racha de 4 semanas seguidas cruzando W52-W53: %s" % r)
	var r2 := RankingDesafio.racha("2027-W01")
	_check(int(r2["actual"]) == 4 and not bool(r2["esta_semana"]), "la racha sigue viva hasta el lunes siguiente: %s" % r2)
	var r3 := RankingDesafio.racha("2027-W02")
	_check(int(r3["actual"]) == 0 and int(r3["mejor"]) == 4, "si se salta una semana la racha se corta: %s" % r3)


func _textos(raiz: Node) -> Array[String]:
	var r: Array[String] = []
	for n in raiz.find_children("*", "Control", true, false):
		if n is Label:
			r.append((n as Label).text)
		elif n is Button:
			r.append((n as Button).text)
	return r


func _pantallas(base: Dictionary) -> void:
	var clave := String(base["clave"])
	TablaDesafio.ruta = "user://prueba_tabla_ui.json"
	RankingDesafio.ruta = "user://prueba_ranking_ui.json"
	for r in [TablaDesafio.ruta, RankingDesafio.ruta]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	var menu := PantallaMenu.new()
	menu.datos = datos
	root.add_child(menu)
	await process_frame
	var bm := menu.find_child("DesafioSemana", true, false) as Button
	_check(bm != null and bm.tooltip_text.contains("Nuevo desafío en"), "el botón del menú dice cuándo cambia el desafío")
	menu.queue_free()
	var pd := PantallaDesafio.new()
	pd.datos = datos
	pd.semana = DesafioSemanal.semana_de_clave(clave)
	pd.ahora = _unix(2027, 1, 23, 3)  # sábado 00:00 de Chile de esa semana: faltan 2 días
	root.add_child(pd)
	await process_frame
	var txt := _textos(pd)
	var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
	_check((pd.find_child("CuentaRegresiva", true, false) as Label).text.contains("2 d 0 h"), "cuenta regresiva al lunes: " + (pd.find_child("CuentaRegresiva", true, false) as Label).text)
	_check(txt.has(CodigoDesafio.nombre_crisis(String(cond["crisis"]["tipo"]), datos["leyes"]) + ", en la semana %d de gobierno" % int(cond["crisis"]["semana"])), "la ficha muestra la crisis y su semana")
	_check(txt.has(CodigoDesafio.titulo_escenario(clave, datos)) and txt.has("Chile"), "la ficha muestra el país y el escenario")
	_check(txt.has("En La Moneda, semana 1 de gobierno") and txt.has("52 semanas de gobierno"), "las reglas fijas dicen dónde empieza y cuánto dura")
	_check(pd.find_child("Racha", true, false) != null and txt.has("Racha: todavía ninguna"), "la racha se ve aunque no haya")
	_check(txt.any(func(x: String) -> bool: return x.contains("no se envía nada")), "la pantalla dice que todo es local")
	var recibido := []
	pd.jugar.connect(func(p: Dictionary, s: int) -> void: recibido.append([p, s]))
	(pd.find_child("JugarDesafio", true, false) as Button).pressed.emit()
	_check(recibido.size() == 1 and int(recibido[0][1]) == int(cond["semilla"]) and recibido[0][0].has("escenario") and recibido[0][0]["desafio"].has("crisis"), "«Jugar el desafío» entrega el partido con escenario y crisis")
	for b in pd.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree():
			_check((b as Button).get_global_rect().size.y >= 44.0, "botón %s con zona táctil de 44 px" % b.name)
	(pd.find_child("AgregarCodigo", true, false) as Button).pressed.emit()
	await process_frame
	var hoja := pd.find_child("HojaTablaDesafio", true, false) as HojaTablaDesafio
	_check(hoja != null, "«Agregar el código de un amigo» abre la hoja")
	if hoja != null:
		(hoja.find_child("TextoCodigo", true, false) as TextEdit).text = "hola"
		await hoja.comprobar()
		_check((hoja.find_child("EstadoCodigo", true, false) as Label).text.contains("MAM1:"), "un texto sin código explica qué pegar")
		(hoja.find_child("TextoCodigo", true, false) as TextEdit).text = "Mi resultado:\n" + String(base["cod"])
		(hoja.find_child("AliasAmigo", true, false) as LineEdit).text = "Beto"
		await hoja.comprobar()
		await process_frame
		_check(_textos(pd).any(func(x: String) -> bool: return x.contains("Beto")), "el código comprobado aparece en la tabla de la semana")
	pd.queue_free()
	await process_frame
	# fin de una partida de desafío: texto para Reddit y código
	var f := PantallaFin.new()
	f.motor = base["motor"]
	f.datos = datos
	root.add_child(f)
	await process_frame
	_check(f.find_child("CopiarResultado", true, false) != null and f.find_child("CopiarCodigo", true, false) != null, "el fin ofrece copiar para Reddit y solo el código")
	(f.find_child("CopiarCodigo", true, false) as Button).pressed.emit()
	_check(DisplayServer.clipboard_get() == "" or bool(CodigoDesafio.validar_texto(DisplayServer.clipboard_get(), datos, clave)["ok"]), "el código copiado se valida")
	_check(_textos(f).any(func(x: String) -> bool: return x.contains("MAM1:") and x.contains("KB")), "el fin muestra el código abreviado")
	f.queue_free()
	await process_frame


func _ingles() -> void:
	Idioma.aplicar("en")
	var t := CodigoDesafio.texto_reddit({"semana": "2026-W52", "modificador": "cobre_baja", "puntaje": 1234, "final": "fin_mandato", "semanas": 52, "aprobacion": 40.0,
		"crisis": {"tipo": "terremoto", "calidad": "bueno", "auto": false, "opciones": ["evacuar"]}}, datos["leyes"], "Chile", "MAM1:x.")
	_check(t.contains("Challenge of the week") and t.contains("Score") and not t.contains("Puntaje"), "el texto para Reddit sale en inglés: " + t.left(120))
	_check(PantallaDesafio.cuenta(90000) == "1 d 1 h", "la cuenta regresiva en inglés")
	Idioma.aplicar("es")


func _correr() -> void:
	datos = Datos.cargar_todo()
	hd = CodigoDesafio.huella_datos(datos)
	_semana_chile()
	_rotacion()
	var base := _crisis_y_codigo()
	_rechazos(base)
	_tabla(base)
	_racha()
	await _pantallas(base)
	_ingles()
	(base["motor"] as MotorTurno).cerrar()
	if _fallos == 0:
		print("test_desafio_v2: OK")
	else:
		print("test_desafio_v2: %d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)
