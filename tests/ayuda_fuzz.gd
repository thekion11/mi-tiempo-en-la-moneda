class_name AyudaFuzz
extends RefCounted
## Utilidades de los fuzzers: una acción aleatoria (válida o inválida) sobre el motor y la comparación de dos motores propiedad por propiedad.


static func accion(m: MotorTurno, rng: RandomNumberGenerator) -> void:
	var e := m.estado
	var basura := ["", "xx", "no_existe", "-1", " "]
	match rng.randi_range(0, 13):
		0, 1, 2:
			m.jugar_carta(rng.randi_range(-2, 7), "", "")
		3:
			var reg := ""
			if not m.regiones.catalogo.is_empty() and rng.randf() < 0.7:
				reg = String(m.regiones.catalogo[rng.randi_range(0, m.regiones.catalogo.size() - 1)]["id"])
			m.jugar_carta(rng.randi_range(0, 4), "", reg)
		4:
			var mins: Array = e.gabinete if not e.gabinete.is_empty() and rng.randf() < 0.8 else basura
			m.delegar_carta(rng.randi_range(-1, 6), String(mins[rng.randi_range(0, mins.size() - 1)]))
		5:
			var metas := m.movimientos.metas_disponibles()
			if not metas.is_empty() and rng.randf() < 0.7:
				m.buscar_meta(String(metas[rng.randi_range(0, metas.size() - 1)]["id"]))
			else:
				m.buscar_meta(basura[rng.randi_range(0, 4)])
		6:
			var sectores: Array = e.indices_sector.keys() + basura
			m.ajustar_sector(String(sectores[rng.randi_range(0, sectores.size() - 1)]), rng.randi_range(-2, 2))
		7:
			m.reducir_errores()
			var acc: Array = ["datos", "humor", "agradecer", "confrontar", "logro", "cercania", "equipo"] + basura  # redes sociales (§CR): válidas e inválidas
			m.redes.interactuar(rng.randi_range(-2, 4), String(acc[rng.randi_range(0, acc.size() - 1)]))
			var opo_acc: Array = ["postura", "duracion", "comision", "mesa", "criticar", "bancada"] + basura  # oposición activa (§CS): válidas e inválidas
			var opo_ids: Array = ["dura", "dialogante", "propositiva", "corta", "larga", "hacienda", "constitucion", "seguridad", "apoyo_condicionado", "levantarse", "economia", "probidad", "ordenar", "libertad"] + basura
			m.oposicion.actuar(String(opo_acc[rng.randi_range(0, opo_acc.size() - 1)]), String(opo_ids[rng.randi_range(0, opo_ids.size() - 1)]))
			var destinos: Array = ["ARG", "USA", "CHN", "ESP", "BOL", "JPN", "ZAF", "CHL"] + basura  # visitas de Estado (§CX): válidas e inválidas
			m.mod.mundo.visitar(String(destinos[rng.randi_range(0, destinos.size() - 1)]), String((["comercio", "cooperacion", "gesto"] + basura)[rng.randi_range(0, 4)]))
			var dip_acc: Array = ["ingreso", "cerrar_ingreso", "candidatura", "gestion", "votacion", "voto"] + basura  # diplomacia (§CY): válidas e inválidas
			var dip_a: Array = ["mercosur", "brics", "aie", "ocde", "África", "Asia-Pacífico", "GRULAC", "favor", "abstencion", "contra"] + basura
			m.mod.diplomacia.actuar(String(dip_acc[rng.randi_range(0, dip_acc.size() - 1)]), String(dip_a[rng.randi_range(0, dip_a.size() - 1)]))
			m.mod.instituciones.proponer(String((["contraloria_auditoria", "iniciativa_gasto", "voto_anticipado", "bc_mandato_dual", "rentas_regionales"] + basura)[rng.randi_range(0, 9)]))  # reformas institucionales (§CZ)
			var partes: Array = ["familia", "amanecer", "calle", "equipo", "propuesta", "historia", "futuro", "contraste", "lema", "himno", "plan", "ataque"] + basura  # campaña activa (§CV): válidas e inválidas
			if rng.randf() < 0.5:
				m.mod.campana.grabar_spot(String(partes[rng.randi_range(0, 3)]), String(partes[rng.randi_range(4, partes.size() - 1)]), String(partes[rng.randi_range(8, partes.size() - 1)]))
			else:
				m.mod.campana.terreno(String((["puerta", "acto", "radio"] + basura)[rng.randi_range(0, 4)]), String(m.regiones.catalogo[rng.randi_range(0, m.regiones.catalogo.size() - 1)]["id"]) if rng.randf() < 0.8 else "")
			_cambio_gabinete(m, rng, basura)
		8:
			m.acelerar_proyecto(rng.randi_range(-1, 4))
		9:
			var ids: Array = m.equipo.asesores.keys() + basura
			var id := String(ids[rng.randi_range(0, ids.size() - 1)])
			if rng.randf() < 0.5:
				m.contratar_asesor(id)
			else:
				m.despedir_asesor(id)
		10:
			var ids: Array = m.coalicion.partidos.keys() + basura
			var id := String(ids[rng.randi_range(0, ids.size() - 1)])
			if rng.randf() < 0.6:
				m.unirse_coalicion(id)
			else:
				m.salir_coalicion(id)
		11:
			var ids: Array = m.coalicion.partidos.keys() + basura
			var id := String(ids[rng.randi_range(0, ids.size() - 1)])
			var tipos := ["ministro", "asesor", "xx"]
			var vals: Array = e.gabinete + basura
			var t := String(tipos[rng.randi_range(0, 2)])
			var v := String(vals[rng.randi_range(0, vals.size() - 1)])
			if rng.randf() < 0.5:
				m.asignar_cuota(id, t, v)
			else:
				m.quitar_cuota(id, t, v)
		12:
			if not e.propuestas_abiertas.is_empty():
				var vs := ["A", "B", "C", "Z"]
				m.aprobar_propuesta(String(e.propuestas_abiertas[0]), String(vs[rng.randi_range(0, 3)]))
			else:
				m.aprobar_propuesta("no_existe", "A")
		13:
			m.impulsar_proyecto(String(basura[rng.randi_range(0, 4)]))


static func props(m: MotorTurno) -> Dictionary:
	var d := {}
	for pr in m.estado.get_property_list():
		if int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			d[pr["name"]] = Huella.texto(m.estado.get(pr["name"])).sha256_text()
	d["_rng"] = "%d:%d" % [m.rng.seed, m.rng.state]
	d["_ultimos"] = Huella.texto(m.ultimos_eventos).sha256_text()
	return d


static func diferencias(a: MotorTurno, b: MotorTurno) -> Array[String]:
	var pa := props(a)
	var pb := props(b)
	var dif: Array[String] = []
	for k in pa.keys():
		if pa[k] != pb.get(k, ""):
			dif.append(k)
	return dif


static func _cambio_gabinete(m: MotorTurno, rng: RandomNumberGenerator, basura: Array) -> void:
	## Cambio de gabinete con entrevistas (14-dic-2026): abrir, preguntar, elegir, confirmar o cancelar, con datos válidos e inválidos.
	var cg := m.mod.crisis_gab
	var slots: Array = m.estado.gabinete.map(func(x: String) -> String: return m.gabinete.slot_de(x)) + basura
	var cb := cg.cambio()
	var ternas: Dictionary = cb.get("ternas", {})
	var slot := String(ternas.keys()[rng.randi_range(0, ternas.size() - 1)]) if not ternas.is_empty() and rng.randf() < 0.8 else String(slots[rng.randi_range(0, slots.size() - 1)])
	var cands: Array = Array(ternas.get(slot, [])) + basura
	var cand := String(cands[rng.randi_range(0, cands.size() - 1)])
	match rng.randi_range(0, 4):
		0:
			cg.abrir([slots[rng.randi_range(0, slots.size() - 1)], slots[rng.randi_range(0, slots.size() - 1)]] if rng.randf() < 0.5 else [slot])
		1:
			cg.preguntar(slot, cand, String((EntrevistasGabinete.PREGUNTAS + basura)[rng.randi_range(0, 8)]))
		2:
			cg.elegir(slot, cand)
		3:
			cg.confirmar()
		4:
			if rng.randf() < 0.3:
				cg.cancelar()
