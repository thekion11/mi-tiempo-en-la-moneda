extends SceneTree
## Ítem 51 (semana del 29-dic-2026): la pantalla de una obra en curso muestra la maqueta de su tipo de obra (antes, siempre el mismo
## edificio), levantándose de abajo hacia arriba según la etapa. Con la fase 1 se ve poco, con la 3 más y con la 5 la obra entera, con
## sus trenes o buses; lo levantado nunca baja al avanzar.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _visibles(m: MaquetaObra) -> int:
	return m.levantadas()


func _init() -> void:
	for fid in ["metro_subterraneo", "corredor_buses", "hospital", "escuela", "puente"]:
		var m := MaquetaObra.crear(fid)
		_check(m != null, "sin maqueta: %s" % fid)
		if m == null:
			continue
		var total: int = m.piezas.cajas.size()
		var antes := -1
		for f in [1.0, 2.0, 3.0, 4.0, 5.0]:
			m.fase = f
			var v := _visibles(m)
			_check(v >= antes, "%s: lo levantado bajó en la fase %s" % [fid, f])
			antes = v
		_check(antes == total, "%s: en la fase 5 falta obra (%d de %d)" % [fid, antes, total])
		m.fase = 1.0
		_check(_visibles(m) < total / 4 + 1, "%s: en la fase 1 ya se ve demasiado" % fid)
		m.fase = 3.0
		var movil: MultiMesh = m.get("_movil")
		if movil != null:
			_check(movil.visible_instance_count == 0, "%s: trenes o buses en plena obra" % fid)
			m.fase = 5.0
			_check(movil.visible_instance_count == -1, "%s: sin trenes ni buses al terminar" % fid)
		m.free()
	print("test_maqueta_obra_fase: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
