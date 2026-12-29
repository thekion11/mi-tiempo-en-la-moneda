extends SceneTree
## Ítem 51 (semana del 29-dic-2026): la pantalla de una obra en curso muestra la maqueta de su tipo de obra (antes, siempre el mismo
## edificio), levantándose de abajo hacia arriba según la etapa. Con la fase 1 se ve poco, con la 3 más y con la 5 la obra entera, con
## sus trenes o buses; lo levantado nunca baja al avanzar. El suelo, las calles y la ciudad que ya existían se ven siempre: solo la obra
## se levanta.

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
		var total: int = m.de_obra()
		var ctx := 0
		for b in m.piezas.contexto:
			ctx += b
		_check(ctx > 0 and total > 0, "%s: separa la ciudad que ya existía (%d) de la obra (%d)" % [fid, ctx, total])
		var antes := -1.0
		for f in [1.0, 2.0, 3.0, 4.0, 5.0]:
			m.fase = f
			var v := m.construido()
			_check(v >= antes, "%s: lo construido bajó en la fase %s" % [fid, f])
			antes = v
		_check(is_equal_approx(antes, 1.0) and _visibles(m) == total, "%s: en la fase 5 falta obra (%s)" % [fid, antes])
		m.fase = 1.0
		_check(m.construido() < 0.2, "%s: en la fase 1 ya se ve demasiado (%s)" % [fid, m.construido()])
		var alta := -1  # la caja más alta de la obra no puede estar terminada en la fase 1
		for i in m.piezas.cajas.size():
			if m.piezas.contexto[i] == 0 and (alta < 0 or (m.piezas.cajas[i][0] as Transform3D).basis.get_scale().y > (m.piezas.cajas[alta][0] as Transform3D).basis.get_scale().y):
				alta = i
		var t_alta: Transform3D = m.piezas.cajas[alta][0]
		_check(t_alta.basis.get_scale().y < 1.5 or float(m.get("_inicio")[alta]) + float(m.get("_peso")[alta]) > 0.05 * float(m.get("_total")), "%s: lo más alto ya está hecho en la fase 1" % fid)
		m.fase = 3.0
		_check(m.construido() > 0.2 and m.construido() < 0.95, "%s: a media obra se ve a medias (%s)" % [fid, m.construido()])
		m.fase = 3.0
		var movil: MultiMesh = m.get("_movil")
		if movil != null:
			_check(movil.visible_instance_count == 0, "%s: trenes o buses en plena obra" % fid)
			m.fase = 5.0
			_check(movil.visible_instance_count == -1, "%s: sin trenes ni buses al terminar" % fid)
		m.free()
	print("test_maqueta_obra_fase: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
