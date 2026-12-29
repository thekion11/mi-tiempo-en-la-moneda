extends SceneTree
## La ficha del Comité promete lo que después llega (repaso del 29-dic-2026: «el tren rápido dice 8 años y +7 de aprobación; llega en 4,6 años y
## da +2,8»): plazo con el ritmo de las obras, y efectos recortados a lo que la caja alcanza a pagar, en las 15 variantes.

var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO COMITE PLAZOS: ", m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, datos["ideologia"])
	var n := 0
	var orden := {}
	for p in datos["propuestas"]:
		for v in p["variantes"]:
			n += 1
			var quien := "%s %s" % [p["id"], v["id"]]
			var m := Partida.crear(datos, 5, partido)
			m.estado.etapa = "gobierno"
			m.estado.pa_actual = 10
			m.estado.indicadores["fiscal"] = 95.0
			m.estado.indicadores["capital"] = 90.0
			m.estado.propuestas_abiertas.append(String(p["id"]))
			var dice := PanelComite.lo_que_llega(m, m.catalogo_propuestas[p["id"]], p["id"], v)
			var antes := {"fiscal": float(m.estado.indicadores["fiscal"]), "riesgo_ejecucion": float(m.estado.indicadores["riesgo_ejecucion"])}
			var r := m.aprobar_propuesta(p["id"], v["id"])
			_check(bool(r["ok"]) and is_equal_approx(float(r["ratio"]), float(dice["parte"])), "%s: la parte que se construye es la que dice" % quien)
			if not bool(r["ok"]):
				continue
			var ob: Dictionary = m.estado.obras_en_curso[-1]
			var sem := int(ObrasVista.estimacion(m, ob)["semanas"])
			_check(absi(sem - int(dice["obra"]["semanas"])) <= maxi(2, sem / 50), "%s: dice %d semanas y la obra parte con %d" % [quien, dice["obra"]["semanas"], sem])
			var llega := 0.0
			for ef in ob["efectos_final"]:
				llega += float(ef["delta"])
			for ef in dice["efectos"]:
				if ef["ind"] == "aprobacion":
					_check(is_equal_approx(llega, float(ef["delta"])), "%s: dice %.2f de aprobación y llega %.2f" % [quien, ef["delta"], llega])
				elif absf(float(ef["delta"])) < 20.0:
					_check(absf(float(m.estado.indicadores[ef["ind"]]) - float(antes[ef["ind"]]) - float(ef["delta"])) < 0.6, "%s: %s mueve lo que dice" % [quien, ef["ind"]])
			orden[quien] = float(dice["obra"]["anios"])
			var frase := TextosLinea.cuando_abre(dice["obra"])
			_check(frase != "" and not frase.contains("%"), "%s: dice cuándo abre (%s)" % [quien, frase])
			print("%s: %.1f años en la carpeta, %.1f de verdad; %s" % [quien, v["plazo_anios"], dice["obra"]["anios"], frase])
	var tren := {"id": "obra_x", "nombre": "Tren rápido Santiago–Valparaíso · Alta velocidad completa", "propuesta": "prop_tren_valparaiso", "variante": "A"}
	_check(FamiliaObra.de(tren) == "tren_rapido" and FamiliaObra.de(tren.merged({"primer_tramo": true})) == "tren", "el primer tramo del tren no celebra la llegada al mar")
	_check(n == 15, "se revisaron las 15 variantes")
	if _fallos == 0:
		print("COMITE PLAZOS OK")
	quit(0 if _fallos == 0 else 1)
