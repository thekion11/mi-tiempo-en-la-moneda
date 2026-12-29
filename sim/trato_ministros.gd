class_name TratoMinistros
extends RefCounted
## Los movimientos internos los ejecuta una persona, y pedirle algo cambia el trato con ella y con su partido (registro de pendientes n.º 39;
## dueño, 29-dic-2026: «esas 68 tambien agregalas»; docs/PROPUESTAS.md PR-14: «conectarlos a personas»). Lo que das (una meta de su sector,
## más énfasis) sube la lealtad de su cartera; lo que exiges o quitas (recortar, revisar su gestión, apurar una obra) la baja. La lealtad es
## la de MotorConsultas (±lealtad_tope): decide cuánto de su presupuesto sigue tus prioridades y cuánto fallan sus encargos. Si su cartera
## es cuota de un aliado, también se mueve la satisfacción de ese partido. Cifras en data/leyes.json › movimientos_internos › personas. Sin azar.

const _NADA := {}


static func cfg(m: MotorTurno, accion: String) -> Dictionary:
	## {lealtad, partido} de una acción: meta, subir, bajar, errores o acelerar ({} si la sección no existe).
	return (m.catalogo_leyes["movimientos_internos"].get("personas", _NADA) as Dictionary).get(accion, _NADA)


static func quien(m: MotorTurno, accion: String, cual: Variant = null) -> String:
	## Ministro que lo ejecuta ("" si no hay): el titular del sector de la meta o del índice, el de la carta de la obra, o quien peor ejecuta.
	if accion == "errores":
		return _peor(m)
	var sector := ""
	if accion == "meta":
		sector = String((m.movimientos.metas.get(String(cual), _NADA) as Dictionary).get("sector", ""))
	elif accion == "acelerar":
		var obras := m.estado.obras_en_curso
		var i := int(cual)
		var carta: Dictionary = m._cartas_por_id.get(String(obras[i].get("carta_id", "")), _NADA) if i >= 0 and i < obras.size() else _NADA
		sector = String(carta.get("categoria", "obras"))
	else:
		sector = String(cual)
	return m.gabinete.titular(sector) if sector != "" else ""


static func _peor(m: MotorTurno) -> String:
	## Quien peor ejecuta; a quien ya quedó muy resentido por tantas revisiones se le deja tranquilo mientras haya otra cartera que revisar.
	var res := ""
	var menos := INF
	var suelto := float(cfg(m, "errores")["no_insistir_bajo"])
	for id in m.estado.gabinete:
		var b := float(m.catalogo_ministros[id]["bono_ejecucion"]) + (1.0 if m.mod.consultas.lealtad(m.gabinete.slot_de(id)) <= suelto else 0.0)
		if b < menos:
			menos = b
			res = String(id)
	return res


static func aliado_de(m: MotorTurno, slot: String) -> String:
	## Partido de tu coalición que tiene ese ministerio como cuota ("" si ninguno).
	for pid in m.estado.coalicion:
		if (m.estado.coalicion[pid].get("ministros", []) as Array).has(slot):
			return String(pid)
	return ""


static func prever(m: MotorTurno, accion: String, cual: Variant = null) -> Dictionary:
	## Lo que de verdad cambiaría (solo lectura): {ministro, cartera, hoy, lealtad, aliado, partido}; {} si nadie lo ejecuta.
	var c := cfg(m, accion)
	var id := quien(m, accion, cual) if not c.is_empty() and ReglasGuardado.rige(m.estado, ReglasGuardado.GABINETE) else ""
	if id == "":
		return {}
	var slot := m.gabinete.slot_de(id)
	var hoy := m.mod.consultas.lealtad(slot)
	var tope := m.mod.consultas.tope()
	var aliado := aliado_de(m, slot)
	var sat := float(m.estado.coalicion[aliado]["satisfaccion"]) if aliado != "" else 0.0
	return {"ministro": id, "cartera": slot, "hoy": hoy, "lealtad": clampf(hoy + float(c["lealtad"]), -tope, tope) - hoy, "aliado": aliado,
			"partido": clampf(sat + float(c["partido"]), 0.0, 100.0) - sat if aliado != "" else 0.0}


static func aplicar(m: MotorTurno, accion: String, cual: Variant = null) -> Dictionary:
	## Aplica el cambio de trato de un movimiento ya pagado y devuelve lo que cambió (lo de prever).
	var p := prever(m, accion, cual)
	if p.is_empty():
		return p
	if float(p["lealtad"]) != 0.0:
		m.mod.consultas.sumar_lealtad(String(p["cartera"]), float(p["lealtad"]))
	if float(p["partido"]) != 0.0:
		m.estado.coalicion[p["aliado"]]["satisfaccion"] = float(m.estado.coalicion[p["aliado"]]["satisfaccion"]) + float(p["partido"])
		m.coalicion._recalcular_apoyo()  # sus votos en el Congreso cuentan desde ya, como al jugar una carta
	return p
