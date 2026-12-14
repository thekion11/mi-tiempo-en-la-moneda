extends SceneTree
## §CW: el informe económico «como el real». Resumen por temas con plantillas completas, tabla a uno, dos y tres años con rangos que se abren,
## corredor de la tasa en múltiplos del paso y con banda creciente, escenarios a ambos lados y balance de riesgos; todo de solo lectura.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO INFORME: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["economia"]
	var r: Dictionary = cfg["informe_real"]
	var ids: Array = (cfg["indicadores"] as Array).map(func(i: Dictionary) -> String: return String(i["id"]))
	# 0) Datos: todo lo que el informe nombra existe y cada tema tiene texto para cada estado.
	for id in r["tabla"]:
		_check(ids.has(String(id)), "la tabla nombra un indicador que existe (%s)" % id)
	for id in r["riesgos"]["pesos"].keys():
		_check(ids.has(String(id)), "el balance de riesgos nombra un indicador que existe (%s)" % id)
	for tema in r["resumen"]["temas"]:
		var estados: Array = ["sobre_meta", "en_meta", "bajo_meta"] if String(tema["indicador"]) == "inflacion" else ["sobre", "en", "bajo"]
		for es in estados:
			_check(String(tema["textos"].get(es, "")).contains("{valor}"), "%s tiene texto con su cifra para «%s»" % [tema["id"], es])
	var m := AyudaV2.gobierno(datos, 9, [])
	var e := m.estado
	# 1) Solo lectura.
	var h0 := e.calcular_huella()
	var inf := m.economia.informe()
	_check(e.calcular_huella() == h0, "pedir el informe no cambia el estado")
	# 2) Resumen: un párrafo por tema más la política monetaria, sin llaves sin rellenar.
	_check((inf["resumen"] as Array).size() == (r["resumen"]["temas"] as Array).size() + 2, "el resumen trae todos los temas, la política monetaria y las finanzas públicas")
	for p in inf["resumen"]:
		var t := InformeSecciones.texto_resumen(p)
		_check(not t.contains("{") and not t.contains("}") and t.length() > 40, "párrafo de %s completo: %s" % [p["tema"], t])
		_check(not RegEx.create_from_string("\\d\\.\\d").search(t), "párrafo de %s con coma decimal: %s" % [p["tema"], t])
	# 3) Tabla: tres horizontes; el rango se abre con el tiempo y respeta los límites del indicador.
	_check((inf["tabla"] as Array).size() == (r["tabla"] as Array).size(), "la tabla trae sus filas")
	for f in inf["tabla"]:
		var rg: Array = f["rangos"]
		_check(rg.size() == (r["horizontes_semanas"] as Array).size(), "%s: un rango por horizonte" % f["id"])
		var d: Dictionary = (cfg["indicadores"] as Array).filter(func(i: Dictionary) -> bool: return String(i["id"]) == String(f["id"]))[0]
		for k in range(rg.size()):
			_check(float(rg[k]["min"]) <= float(rg[k]["max"]) and float(rg[k]["min"]) >= float(d.get("min", -INF)) and float(rg[k]["max"]) <= float(d.get("max", INF)), "%s: rango ordenado y dentro de sus límites" % f["id"])
			if k > 0:
				_check(float(rg[k]["max"]) - float(rg[k]["min"]) >= float(rg[k - 1]["max"]) - float(rg[k - 1]["min"]) - 0.0001, "%s: más lejos, más incertidumbre" % f["id"])
	_check(is_equal_approx(float(inf["tabla"][0]["rangos"][0]["min"]), float(m.economia.proyeccion(String(inf["tabla"][0]["id"]))["min"])), "el primer horizonte coincide con la proyección a un año de siempre")
	# 4) Corredor: en múltiplos del paso, centro dentro de la banda, banda creciente; se acerca a la tasa neutral.
	var paso := float(cfg["paso_tasa"])
	var cor: Array = inf["corredor"]
	_check(cor.size() == int(r["corredor"]["trimestres"]), "el corredor trae sus trimestres")
	var media := float((cfg["indicadores"] as Array).filter(func(i: Dictionary) -> bool: return String(i["id"]) == "tasa")[0]["media"])
	for k in range(cor.size()):
		var c: Dictionary = cor[k]
		_check(is_equal_approx(snappedf(float(c["centro"]), paso), float(c["centro"])) and float(c["min"]) <= float(c["centro"]) and float(c["centro"]) <= float(c["max"]), "trimestre %d: centro en múltiplos del paso y dentro de la banda" % (k + 1))
		if k > 0:
			_check(absf(float(c["centro"]) - media) <= absf(float(cor[k - 1]["centro"]) - media) + 0.0001, "el corredor se acerca a la tasa neutral")
	# 5) Trayectoria coherente con el corredor; los escenarios quedan a ambos lados.
	var hoy := float(inf["tasa"]["valor"])
	var fin := float(cor.back()["centro"])
	_check(String(inf["trayectoria"]) == ("estable" if absf(fin - hoy) < paso else ("al_alza" if fin > hoy else "a_la_baja")), "la trayectoria dice lo que muestra el corredor")
	var tasas: Array = (inf["escenarios"] as Array).map(func(x: Dictionary) -> float: return float(x["tasa"]))
	_check(tasas.max() >= fin and tasas.min() <= fin and tasas.max() > tasas.min(), "hay un escenario con la tasa más alta y otro con la tasa más baja")
	# 6) Balance de riesgos: reacciona a lo que empuja los precios.
	var v: Dictionary = e.economia["valores"] if e.economia.has("valores") else {}
	if not v.is_empty():
		var dol: Dictionary = (cfg["indicadores"] as Array).filter(func(i: Dictionary) -> bool: return String(i["id"]) == "dolar")[0]
		var pet: Dictionary = (cfg["indicadores"] as Array).filter(func(i: Dictionary) -> bool: return String(i["id"]) == "petroleo")[0]
		v["dolar"] = float(dol["media"]) + 3.0 * float(dol["banda"])
		v["petroleo"] = float(pet["media"]) + 3.0 * float(pet["banda"])
		_check(String(m.economia.informe()["riesgos"]["sesgo"]) == "alza", "dólar y petróleo altos: riesgos al alza")
		v["dolar"] = float(dol["media"]) - 3.0 * float(dol["banda"])
		v["petroleo"] = float(pet["media"]) - 3.0 * float(pet["banda"])
		_check(String(m.economia.informe()["riesgos"]["sesgo"]) == "baja", "dólar y petróleo bajos: riesgos a la baja")
	else:
		_check(false, "no se encontró el diccionario de valores de la economía (claves: %s)" % str(e.economia.keys()))
	# 7) La pantalla arma todas las secciones.
	var ui := InformeEconomico.crear(m.economia.informe())
	for nombre in ["ResumenInforme", "CorredorTasa", "TablaProyecciones", "EscenariosRiesgos"]:
		_check(ui.find_child(nombre, true, false) != null, "la pantalla tiene la sección %s" % nombre)
	# 8) #178: exportaciones por sector bajo la fila de exportaciones, rotuladas como ilustrativas, con fuente y sumando 100.
	_check(ui.find_child("ExportacionesSector", true, false) != null, "la pantalla tiene el desglose de exportaciones por sector")
	for f in m.economia.informe()["filas"]:
		if String(f["id"]) == "exportaciones":
			var sec: Dictionary = f.get("sectores", {})
			var suma := 0.0
			for p in sec.get("partes", []):
				suma += float(p["pct"])
			_check(is_equal_approx(suma, 100.0) and String(sec.get("titulo", "")).contains("ilustrativo") and String(sec.get("fuente", "")).begins_with("fuentes.json#"), "desglose ilustrativo con fuente que suma 100 (%.1f)" % suma)
	ui.free()
	print("OK: informe económico ampliado" if _fallos == 0 else "FALLOS: %d" % _fallos)
	quit(1 if _fallos > 0 else 0)
