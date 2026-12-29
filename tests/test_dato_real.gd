extends SceneTree
## #148 y #196 (MEJORAS_PRUEBA_03DIC): la ficha ampliada de una carta muestra su línea «Dato real» con la fuente (data/fuentes.json)
## y rotula las cifras del juego como nota al pie (FilasUI.nota). Las cartas diseñadas traen el dato escrito (dato_real + dato_fuente);
## las de proyectos reales lo arman con su ficha (boletín y fecha de corte, o la obra con su estado y mandante).

var _fallos := 0
var _n := 0


func _check(c: bool, msg: String) -> void:
	_n += 1
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var fuentes := {}
	for f in Datos.leer_json("res://data/fuentes.json"):
		fuentes[String(f["id"])] = f
	var por_id := {}
	var con_dato := 0
	var reales_sin := 0
	for c in datos["cartas"]:
		por_id[String(c["id"])] = c
		var d := FichaCarta.dato_real(c)
		if c.has("dato_real"):
			con_dato += 1
			var fid := String(c["dato_fuente"]).get_slice("#", 1)
			_check(fuentes.has(fid) and not bool(fuentes[fid]["es_ilustrativa"]), "%s: el dato real cita una fuente real (%s)" % [c["id"], fid])
			_check(d.begins_with("Dato real: ") and d.contains("Fuente: "), "%s: la línea dice «Dato real» y su fuente" % c["id"])
		if String(c["id"]).begins_with("real_") and d == "":
			reales_sin += 1
		_check(FichaCarta.cifras_ilustrativas(c), "%s: sus cifras van rotuladas como ilustrativas" % c["id"])
	_check(con_dato >= 40, "hay cartas diseñadas con dato real (%d)" % con_dato)
	_check(reales_sin == 0, "toda carta de proyecto real arma su dato con su ficha (%d sin dato)" % reales_sin)
	var bol := FichaCarta.dato_real(por_id["real_ley_14773_02"])
	_check(bol.contains("boletín 14773-02") and bol.contains("4 ene 2022") and bol.contains("23 nov 2026"), "proyecto de ley: boletín y fechas («%s»)" % bol)
	var obra := FichaCarta.dato_real(por_id["real_obra_conc_accesos_a_valdivia"])
	_check(obra.contains("en licitación") and obra.contains("Concesiones"), "obra: estado y mandante («%s»)" % obra)
	_check(FichaCarta.dato_real(por_id["pol_gira_presidencial"]).contains("115 bis"), "la gira cita al delegado presidencial (art. 115 bis, #194)")
	_check(FichaCarta.dato_real({"id": "x", "fuente": "fuentes.json#ficticio_2026"}) == "", "sin dato real no hay línea")
	# la ficha ampliada lo muestra y la nota legal va al pie
	var f := FichaAmpliada.crear(por_id["opo_comision"], 3, datos["leyes"])
	root.add_child(f)
	await process_frame
	await process_frame
	var dato := f.find_child("DatoReal", true, false) as Label
	_check(dato != null and dato.text.contains("art. 52"), "la ficha muestra el dato real")
	var notas := f.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.has_meta("nota_legal") and l.text == "Cifras ilustrativas")
	_check(notas.size() == 1, "la ficha rotula las cifras como nota al pie")
	f.queue_free()
	# en una época, un dato posterior al gobierno no se muestra: la carta entra en 1990, su ley no (dato_desde)
	var vieja: Dictionary = por_id["seg_inteligencia"]
	_check(int(vieja.get("dato_desde", 0)) > 1990 and FichaCarta.dato_real(vieja, 1990) == "" and FichaCarta.dato_real(vieja, 2026) != "", "el dato posterior calla en 1990 y sale hoy")
	for par in [["1990-03-11", false], ["2026-03-11", true]]:
		var l: Dictionary = (datos["leyes"] as Dictionary).duplicate()
		l["calendario"] = (l["calendario"] as Dictionary).merged({"fecha_inicio_mandato": par[0]}, true)
		var fe := FichaAmpliada.crear(vieja, 3, l)
		root.add_child(fe)
		await process_frame
		_check((fe.find_child("DatoReal", true, false) != null) == bool(par[1]), "la ficha en %s: dato %s" % [par[0], "visible" if par[1] else "oculto"])
		fe.queue_free()
	if _fallos == 0:
		print("DATO REAL OK (%d comprobaciones, %d cartas diseñadas con dato real)" % [_n, con_dato])
	quit(1 if _fallos > 0 else 0)
