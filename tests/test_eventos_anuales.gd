extends SceneTree
## D8 y ceremonias anuales (dueño, 9-dic-2026): eventos programados de los años 2 a 4 en su fecha real, cortos y con decisión de efecto chico;
## Cuenta Pública el 1 de junio (la decisión son sus anuncios en cadena nacional, ronda 13); cadena nacional en las emergencias; D5 opción 2: beneficio diferido en las 6 cartas de Estado de menor costo.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO EVENTOS ANUALES: ", msg)


func _fecha(dia: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string("2026-03-11T00:00:00") + (dia - 1) * 86400)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var por_id := {}
	for e in datos["eventos"]:
		por_id[String(e["id"])] = e
	# clave -> [mes, día]; años 2 a 4 (la vuelta a clases del año 4 cae en la última semana y no va)
	var anuales := {"incendios_temporada": [1, 10], "receso_legislativo": [2, 2], "vuelta_clases": [3, 4], "aniversario_fach": [3, 21],
			"aniversario_carabineros": [4, 27], "glorias_navales": [5, 21], "temporal_invierno": [7, 8], "te_deum_evangelico": [9, 13],
			"asamblea_onu": [9, 22], "teleton": [12, 1], "licenciaturas": [12, 10], "anio_nuevo": [12, 31]}
	var n := 0
	for clave in anuales:
		for a in range(2, 5):
			var id := "evt_%s_a%d" % [clave, a]
			if clave == "vuelta_clases" and a == 4:
				_check(not por_id.has(id), "la vuelta a clases del año 4 no entra (última semana)")
				continue
			_check(por_id.has(id), "%s existe" % id)
			if not por_id.has(id):
				continue
			n += 1
			var e: Dictionary = por_id[id]
			var f := _fecha(int(e["dia_objetivo"]))
			var anio_cal := 2025 + a + (0 if int(anuales[clave][0]) * 100 + int(anuales[clave][1]) >= 311 else 1)
			_check(int(f["month"]) == int(anuales[clave][0]) and int(f["day"]) == int(anuales[clave][1]) and int(f["year"]) == anio_cal, "%s cae en su fecha (%s)" % [id, str(f)])
			_check(e["tipo"] == "programado" and e["etapa"] == "gobierno" and int(e["dia_objetivo"]) > 365, "%s: programado, de gobierno y después del año 1" % id)
			var ops: Array = e.get("opciones", [])
			_check(ops.size() >= 2 and ops.size() <= 3, "%s: dos o tres opciones" % id)
			for o in ops:
				for ef in o["efectos"]:
					_check(absf(float(ef["delta"])) <= 2.0, "%s: efecto chico (%s)" % [id, str(ef)])
	for id in ["evt_cumbre_apec_a2", "evt_cumbre_celac_a3", "evt_cumbre_mercosur_a4", "evt_mitad_mandato_a3", "evt_eco_litio_record"]:
		_check(por_id.has(id), "%s existe" % id)
	_check(n >= 12, "al menos 12 eventos anuales nuevos en los años 2 a 4 (%d)" % n)
	for a in range(2, 5):
		var cp: Dictionary = por_id["evt_cuenta_publica_a%d" % a]
		var f := _fecha(int(cp["dia_objetivo"]))
		_check(int(f["month"]) == 6 and int(f["day"]) == 1 and not cp.has("opciones") and String(cp["descripcion"]).contains("anuncias"), "la Cuenta Pública del año %d es el 1 de junio y su decisión son los anuncios (ronda 13)" % a)
	for id in ["evt_ext_terremoto", "evt_ext_incendio"]:
		_check((por_id[id]["opciones"] as Array).any(func(o: Dictionary) -> bool: return String(o["texto"]).begins_with("Cadena nacional")), "%s ofrece cadena nacional y visita" % id)
	# D5 opción 2
	var con_dif := 0
	for c in datos["cartas"]:
		if String(c.get("categoria", "")) != "estado":
			continue
		var sub := String(c["meta"]["subtipo"])
		if sub == "expropiacion":
			_check(not c.has("diferido"), "%s: las expropiaciones quedan como estaban" % c["id"])
		else:
			con_dif += 1
			_check(c.has("diferido") and int(c["diferido"]["semanas"]) >= 12 and (c["diferido"]["efectos"] as Array).size() > 0, "%s: beneficio diferido" % c["id"])
	_check(con_dif == 6, "6 cartas de Estado con beneficio diferido (%d)" % con_dif)
	print("EVENTOS ANUALES: %s (%d anuales)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, n])
	quit(1 if _fallos > 0 else 0)
