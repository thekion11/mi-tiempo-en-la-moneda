extends SceneTree
## §FB (#228 y #232): un componente atado con ProcesoVisible deja de procesar oculto y vuelve al verse; RitmoCuadros da 60 fps
## en el día y 30 en menús en el teléfono, ninguno en el escritorio y el de ahorro con «Ahorro de batería».

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var caja := Control.new()
	root.add_child(caja)
	var p := PersonajePixel.new()
	caja.add_child(p)
	await process_frame
	_check(p.is_processing(), "visible, el personaje procesa")
	caja.visible = false
	await process_frame
	_check(not p.is_processing(), "con su contenedor oculto deja de procesar")
	caja.visible = true
	await process_frame
	_check(p.is_processing(), "al verse vuelve a procesar")
	caja.free()
	_check(RitmoCuadros.tope(true, false, true) == RitmoCuadros.FPS_MAPA, "día en el teléfono: 60")
	_check(RitmoCuadros.tope(false, false, true) == RitmoCuadros.FPS_MENU, "menú en el teléfono: 30")
	_check(RitmoCuadros.tope(true, false, false) == 0 and RitmoCuadros.tope(false, false, false) == 0, "escritorio: sin tope")
	_check(RitmoCuadros.tope(true, true, true) == Ajustes.FPS_AHORRO and RitmoCuadros.tope(false, true, false) == Ajustes.FPS_AHORRO, "ahorro de batería: su tope")
	print("RENDIMIENTO FB ", "OK" if _fallos == 0 else "CON FALLOS")
	quit(1 if _fallos > 0 else 0)
