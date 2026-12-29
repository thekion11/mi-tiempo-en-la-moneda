extends SceneTree
## Falla del camino «sucesor» (27-dic-2026): el epílogo de «Después de La Moneda» decía «Tu sucesor ganó con tu apoyo en la campaña»
## mientras la línea de arriba y la Carrera mostraban al otro sector gobernando (SucesionCarrera.sector_propio). La etapa dura 2 años y la
## próxima presidencial es a los 4: el camino es ahora la carrera de tu delfín por la candidatura de tu sector, sin decir quién ganó la
## presidencia. Prueba, con tu sector gobernando y sin él, y con los dos cierres sorteados (bien y mal): ninguna línea del epílogo afirma que
## alguien ganó o perdió una elección presidencial, y la línea de quién gobierna sigue a SucesionCarrera.
## Repaso 29-dic, «Qué fue de ellos» de la pantalla de fin (en español y en inglés): si quien te dio la espalda es tu ministro de Hacienda,
## su tarjeta dice el destino «traicion» y no uno de Hacienda que contradiga al epílogo; si el traidor es un ministro de Hacienda que ya
## salió del gabinete, aparece como extitular y no con la misma cartera que el titular de hoy.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO SUCESOR: ", msg)


func _caso(datos: Dictionary, aprob: float) -> Array:
	## Gobierno terminado con esa aprobación; tres trimestres apoyando al primer candidato y cierre «campana». [sector_propio, lineas, cierre]
	var m := AyudaV2.gobierno(datos, 7301)
	m.estado.indicadores["aprobacion"] = aprob
	m.mandato.finalizar("fin_mandato")
	var ex := m.mod.expres
	_check(bool(ex.iniciar()["ok"]), "la etapa se abre (%.0f %%)" % aprob)
	var cand := String(ex.candidatos()[0]["id"])
	while ex.pide_cierre() == "":
		_check(bool(ex.enfocar("sucesor", cand)["ok"]), "apoyar al sucesor")
	var r := ex.cerrar_camino("campana")
	return [SucesionCarrera.sector_propio(m), ex.epilogo()["lineas"], String(r.get("resultado", "")), HojaQueSer.quien_gobierna(m)]


func _init() -> void:
	_correr.call_deferred()  # Idioma.aplicar("en") dentro de _init cierra el proceso: las pruebas en inglés van diferidas


func _fin_con_traidor(datos: Dictionary, traidor_de: Callable) -> Array:
	## Periodo terminado con un portazo de quien elija `traidor_de` (recibe el motor): [motor, id del traidor, final del periodo].
	var m := AyudaV2.gobierno(datos, 7301)
	m.mandato.finalizar("fin_mandato")
	var tr := String(traidor_de.call(m))
	m.estado.extra["personajes_arcos"] = {"cursor": 0, "ult": -1000, "pend": {}, "vividos": {str(m.estado.ciclo): {tr: ["traicion"]}}, "prom": {}, "acum": {}}
	return [m, tr, m.mandato.epilogo()]


func _hacienda(m: MotorTurno, en_gabinete: bool) -> String:
	for id in m.catalogo_ministros:
		if String(m.catalogo_ministros[id].get("ministerio", "")) == "min_hacienda" and m.estado.gabinete.has(id) == en_gabinete:
			return String(id)
	return ""


func _destinos_coherentes(datos: Dictionary, idioma: String) -> void:
	Idioma.aplicar(idioma)
	var tx := Desenlaces.textos()
	var a := _fin_con_traidor(datos, func(m: MotorTurno) -> String: return _hacienda(m, true))
	var nombre := String(TranslationServer.translate(String(FichasPersonajes.base(a[0], String(a[1]))["nombre"])))
	var trai := String(tx["personas"]["traicion"]).format({"traicion": nombre})
	_check(String(a[1]) != "" and "\n".join(a[2]["parrafos"]).contains(trai), "[%s] el epílogo cuenta que tu ministro de Hacienda te dio la espalda" % idioma)
	for d in a[2]["destinos"]:
		if String(d["id"]) == String(a[1]):
			_check(String(d["clave"]) == "traicion", "[%s] el ministro de Hacienda que te traicionó tiene el destino del traidor, no %s (%s)" % [idioma, d["clave"], d["texto"]])
	_check((a[2]["destinos"] as Array).any(func(d: Dictionary) -> bool: return String(d["id"]) == String(a[1])), "[%s] el traidor aparece en «Qué fue de ellos»" % idioma)
	var b := _fin_con_traidor(datos, func(m: MotorTurno) -> String: return _hacienda(m, false))
	var cartera := String(b[0].catalogo_ministros[_hacienda(b[0], true)]["cartera"])
	var ex := String(tx["cargos"]["extitular"]).format({"cartera": TranslationServer.translate(cartera)})
	var cargos: Array = (b[2]["destinos"] as Array).map(func(d: Dictionary) -> String: return String(d["cargo"]))
	_check(cargos.count(cartera) == 1 and cargos.has(ex), "[%s] el exministro de Hacienda que te traicionó sale como «%s», no con la cartera del titular (%s)" % [idioma, ex, cargos])
	_check(ex == TranslationServer.translate(cartera) + (" · dejó el cargo" if idioma == "es" else " · left the post"), "[%s] forma de extitular (%s)" % [idioma, ex])
	_extitular_sin_articulo(tx, ["Secretaría de Hacienda"] + _carteras_epoca(), idioma)


func _carteras_epoca() -> Array:
	## Los nombres de cartera de la cáscara de épocas (tools/epocas_cascara.json › ministerios › nombres), que no empiezan con «Ministerio».
	var c: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://tools/epocas_cascara.json")) as Dictionary)
	var out: Array = []
	for k in c["ministerios"]:
		for n in c["ministerios"][k].get("nombres", []):
			if String(n.get("cartera", "")) != "":
				out.append(String(n["cartera"]))
	return out


func _extitular_sin_articulo(tx: Dictionary, carteras: Array, idioma: String) -> void:
	## Repaso 29-dic (B1): «Extitular del Secretaría de Hacienda», «Former head of the Field Marshal General of the Realm»; la forma no
	## lleva artículo y se lee bien con cualquier cartera, de hoy o de época.
	_check(carteras.size() > 5, "[%s] hay carteras de época que probar (%d)" % [idioma, carteras.size()])
	for cartera in carteras:
		var nom := String(TranslationServer.translate(String(cartera)))
		var ex := String(tx["cargos"]["extitular"]).format({"cartera": nom})
		var malo := false
		for p in ["del Secretaría", "del la", "del Real", "del Escribanía", "del Justicia", "del Maestre", "the Field", "the Royal", "the Chief"]:
			malo = malo or ex.contains(p)
		_check(not malo and ex.begins_with(nom), "[%s] el extitular de «%s» se lee bien (%s)" % [idioma, cartera, ex])
		_check(idioma == "es" or nom != String(cartera), "[en] la cartera de época «%s» tiene traducción (%s)" % [cartera, nom])


func _correr() -> void:
	Idioma.aplicar("es")
	var datos := Datos.cargar_todo()
	var c: Dictionary = datos["leyes"]["sucesion"]
	var vistos := {}
	for aprob in [float(c["umbral_gana"]) + 5.0, float(c["umbral_renida"]) - 5.0]:
		var res := _caso(datos, aprob)
		var propio: bool = res[0]
		vistos[res[2]] = true
		_check(String(res[3]).begins_with("Gobierna tu sector") == propio, "la línea de arriba sigue a SucesionCarrera (%s)" % res[3])
		for l in res[1]:
			var t := String(l)
			_check(not (t.contains("ganó") or t.contains("perdió")), "el epílogo no afirma un resultado presidencial (%s)" % t)
	for k in ["campana_bien", "campana_mal", "silencio"]:
		var t := String(datos["leyes"]["expresidente"]["lineas"][k])
		_check(t.contains("delfín") and not t.contains("ganó") and not t.contains("perdió"), "%s habla de la candidatura de tu delfín (%s)" % [k, t])
	_check(vistos.has("campana_bien") and vistos.has("campana_mal"), "se probaron los dos resultados del cierre (%s)" % [vistos.keys()])
	# repaso 27-dic: «quedó como el candidato de tu sector» chocaba con «Volver a competir» en la misma pantalla; el texto no zanja la candidatura
	_check(not String(datos["leyes"]["expresidente"]["lineas"]["campana_bien"]).contains("candidato de tu sector"), "campana_bien no zanja la candidatura (puedes volver a competir)")
	var en: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en/leyes.json")) as Dictionary)["textos"]
	for k in ["lineas.campana_bien", "lineas.campana_mal", "lineas.silencio", "titulos.campana_mal"]:
		var t := String(en.get("expresidente." + k, ""))
		_check(t != "" and not (t.contains(" won") or t.contains(" lost")), "inglés de %s sin resultado de elección (%s)" % [k, t])
	_destinos_coherentes(datos, "es")
	_destinos_coherentes(datos, "en")
	print("test_sucesor_coherente: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
