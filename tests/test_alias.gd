extends SceneTree
## Pedido del usuario del 27-nov (DECISIONES §BN, alias con guiño): alias únicos y sin nombres reales (75 en §BN, 100 desde r7 con 4 por
## ministerio), el retrato con canas solo donde corresponde, y la ficha del candidato los trae. Desde r7 el retrato trae además pistas
## genéricas de caricatura (edad, pelo, lentes, barba), nunca un rasgo físico de una persona real. Cierra el hueco «alias únicos y retrato» de docs/TRAZABILIDAD_PEDIDOS.md.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var ms: Array = datos["ministros"]
	_check(ms.size() >= 100, "hay al menos 100 candidatos a ministro (%d)" % ms.size())
	var vistos := {}
	var canas := 0
	for mi in ms:
		var alias := String(mi["alias"])
		_check(alias.strip_edges() != "" and alias.length() <= 40, "%s: alias no vacío y de 40 caracteres o menos («%s»)" % [mi["id"], alias])
		_check(not vistos.has(alias), "%s: alias repetido «%s»" % [mi["id"], alias])
		vistos[alias] = true
		_check(alias != String(mi["cartera"]), "%s: el alias no es solo el nombre de la cartera" % mi["id"])
		if mi.has("retrato"):
			var r: Variant = mi["retrato"]
			var permitidas := ["canas", "edad", "pelo", "lentes", "barba"]
			_check(r is Dictionary and (r as Dictionary).keys().all(func(k: String) -> bool: return permitidas.has(k)), "%s: el retrato solo trae pistas genéricas (%s)" % [mi["id"], r])
			if bool((r as Dictionary).get("canas", false)):
				canas += 1
	_check(canas > 0 and canas < ms.size(), "el retrato con canas es para figuras de trayectoria larga, no para todos (%d de %d)" % [canas, ms.size()])
	# cada ministerio tiene al menos 4 candidatos y ningún alias se repite dentro de él
	var por_ministerio := {}
	for mi in ms:
		por_ministerio[String(mi["ministerio"])] = int(por_ministerio.get(String(mi["ministerio"]), 0)) + 1
	_check(por_ministerio.size() == 25 and por_ministerio.values().all(func(n: int) -> bool: return n >= 4), "25 ministerios con al menos 4 candidatos cada uno")
	# la ficha trae el alias y usa «polémica», no «escándalo», en lo que ve el jugador
	var motor := AyudaV2.gobierno(datos, 7)
	var f := motor.gabinete.ficha_candidato(String(ms[0]["id"]))
	_check(String(f["alias"]) == String(ms[0]["alias"]), "la ficha del candidato trae su alias")
	for ruta in ["res://game/pantallas/panel_gabinete.gd", "res://game/componentes/tablero_gabinete.gd", "res://game/pantallas/pantalla_gabinete.gd"]:
		if FileAccess.file_exists(ruta):
			var visibles := ""
			for linea in FileAccess.get_file_as_string(ruta).split("\n"):
				if not linea.strip_edges().begins_with("#"):
					visibles += linea.split("  #")[0] + "\n"
			_check(not visibles.to_lower().contains("\"escándalo") and not visibles.contains("Escándalo"), "%s: ningún texto visible dice «Escándalo» (se dice «Polémica»)" % ruta)
	print("ALIAS OK" if _fallos == 0 else "ALIAS FALLÓ")
	quit(1 if _fallos > 0 else 0)
