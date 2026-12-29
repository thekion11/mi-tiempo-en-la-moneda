extends SceneTree
## Ítem 61 (semana del 29-dic-2026): en el mapa vivo zarpan barcos cargados cuando la economía crece (más barcos cuanto más crece
## sobre lo normal; ninguno sin crecimiento) y un bus llega a la región de una obra de transporte terminada la semana anterior.
## Solo presentación: el mapa se dibuja sin errores con barcos y llegadas, quieto o animado.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var motor := AyudaV2.gobierno(datos, 7)
	var vals: Dictionary = motor.economia.valores()
	var media := motor.economia.media("crecimiento")
	var antes := -1
	for c in [-1.0, 0.0, media - 0.5, media + 0.2, media + 1.5, media + 9.0]:
		vals["crecimiento"] = c
		var n := CapasMapa.barcos_carga(motor)
		_check(n >= antes, "más crecimiento no puede sacar menos barcos (%s: %d)" % [c, n])
		_check(n >= 0 and n <= 3, "entre 0 y 3 barcos (%d)" % n)
		antes = n
	vals["crecimiento"] = -1.0
	_check(CapasMapa.barcos_carga(motor) == 0, "sin crecimiento no zarpan barcos")
	vals["crecimiento"] = media + 9.0
	_check(CapasMapa.barcos_carga(motor) == 3, "con mucho crecimiento zarpan los tres")
	_check(CapasMapa.llegadas_transporte(motor).is_empty(), "sin obras terminadas no llega ningún bus")
	var mapa := MapaChile.new()
	mapa.size = Vector2(390, 700)
	root.add_child(mapa)
	await process_frame
	var decor := MapaDecor.new()
	decor.mapa = mapa
	decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	mapa.add_child(decor)
	if decor != null:
		decor.barcos = 3
		decor.llegadas = ["metropolitana"]
		for _i in range(4):
			await process_frame
		_check(decor.barcos == 3 and decor.llegadas == ["metropolitana"], "la capa guarda barcos y llegadas")
	print("test_mapa_carga: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
