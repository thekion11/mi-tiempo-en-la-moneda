extends SceneTree
## Falla del camino «sucesor» (27-dic-2026): el epílogo de «Después de La Moneda» decía «Tu sucesor ganó con tu apoyo en la campaña»
## mientras la línea de arriba y la Carrera mostraban al otro sector gobernando (SucesionCarrera.sector_propio). La etapa dura 2 años y la
## próxima presidencial es a los 4: el camino es ahora la carrera de tu delfín por la candidatura de tu sector, sin decir quién ganó la
## presidencia. Prueba, con tu sector gobernando y sin él, y con los dos cierres sorteados (bien y mal): ninguna línea del epílogo afirma que
## alguien ganó o perdió una elección presidencial, y la línea de quién gobierna sigue a SucesionCarrera.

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
	print("test_sucesor_coherente: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
