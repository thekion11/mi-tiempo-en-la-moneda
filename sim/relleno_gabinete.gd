class_name RellenoGabinete
extends RefCounted
## Costo del botón «Rellenar» del gabinete (PR-05). Dueño, 7-dic-2026: la «máxima eficacia» «sip debe costar»: el modo que
## prioriza el rendimiento puro cobra capital político (`leyes.json › gabinete.relleno.modos.<modo>.costo_capital`); el
## equilibrado es gratis. El cobro queda en el guardado como entrada «ext» (módulo «relleno») para que el replay lo repita.


static func costo(m: MotorTurno, modo: String) -> float:
	## Capital político que cuesta rellenar con ese modo (0 si el modo no cobra o no existe).
	var modos: Dictionary = m.catalogo_leyes["gabinete"]["relleno"]["modos"]
	return float(modos.get(modo, {}).get("costo_capital", 0.0))


static func cobrar(m: MotorTurno, modo: String) -> Dictionary:
	## Descuenta el costo del modo antes de rellenar. Sin capital suficiente no cobra y devuelve ok = false.
	var c := costo(m, modo)
	if c <= 0.0:
		return {"ok": true, "costo": 0.0}
	if m.estado.ind("capital") < c:
		return {"ok": false, "razon": "capital_insuficiente", "costo": c}
	m.estado.registrar_entrada("ext", {"modulo": "relleno", "accion": modo, "a": "", "b": ""})
	aplicar(m, modo)
	return {"ok": true, "costo": c}


static func aplicar(m: MotorTurno, modo: String) -> void:
	## Aplica el cobro sin registrar la entrada (también lo usa el replay).
	m.fx.sumar_ind("capital", -costo(m, modo), "gabinete de máxima eficacia")


static func semanas_reembolso(m: MotorTurno, modo: String) -> int:
	## Semanas en que se devuelve el costo al deshacer el relleno (dueño, 7-dic-2026: «si se devuelve pero no de gol´pe»).
	var modos: Dictionary = m.catalogo_leyes["gabinete"]["relleno"]["modos"]
	return maxi(1, int(modos.get(modo, {}).get("semanas_reembolso", 1)))


static func devolver(m: MotorTurno, modo: String) -> Dictionary:
	## «Deshacer» un relleno pagado: agenda la devolución del capital en cuotas iguales, una por amanecer. Queda en el guardado.
	var c := costo(m, modo)
	if c <= 0.0:
		return {"ok": false, "costo": 0.0, "semanas": 0}
	m.estado.registrar_entrada("ext", {"modulo": "relleno", "accion": modo, "a": "devolver", "b": ""})
	aplicar_devolucion(m, modo)
	return {"ok": true, "costo": c, "semanas": semanas_reembolso(m, modo)}


static func aplicar_devolucion(m: MotorTurno, modo: String) -> void:
	## Agenda las cuotas sin registrar la entrada (también lo usa el replay).
	var n := semanas_reembolso(m, modo)
	var cuotas: Array = m.estado.extra.get("reembolso_relleno", [])
	cuotas.append({"por_semana": costo(m, modo) / float(n), "semanas": n})
	m.estado.extra["reembolso_relleno"] = cuotas


static func reproducir(m: MotorTurno, ent: Dictionary) -> void:
	## Replay de la entrada «ext» del módulo «relleno»: cobro o devolución agendada.
	if String(ent.get("a", "")) == "devolver":
		aplicar_devolucion(m, String(ent["accion"]))
	else:
		aplicar(m, String(ent["accion"]))


static func amanecer(m: MotorTurno) -> void:
	## Paga una cuota de cada devolución pendiente; las terminadas salen de la lista.
	var cuotas: Array = m.estado.extra.get("reembolso_relleno", [])
	if cuotas.is_empty():
		return
	var quedan: Array = []
	for q in cuotas:
		m.fx.sumar_ind("capital", float(q["por_semana"]), "devolución del gabinete de máxima eficacia")
		if int(q["semanas"]) > 1:
			quedan.append({"por_semana": q["por_semana"], "semanas": int(q["semanas"]) - 1})
	if quedan.is_empty():
		m.estado.extra.erase("reembolso_relleno")
	else:
		m.estado.extra["reembolso_relleno"] = quedan


static func vueltas(m: MotorTurno, claves: Array, base: PackedFloat64Array, cats: PackedStringArray, cargos: PackedStringArray, w_cob: float,
		actuales: Array[String], slots: Dictionary, cubiertas: Dictionary, tam: int) -> Array[Dictionary]:
	## Vueltas de MotorGabinete.rellenar: en cada una entra el candidato de mayor puntaje (base + cobertura si su área no tiene ministro) de
	## un ministerio libre, con desempate por id. Ministerio y categoría van como índices, con banderas de «ocupado» y «cubierta»: el
	## recorrido no busca textos en diccionarios (por_defecto lo corre en cada partida nueva). Mismo orden, puntajes y desempate que antes.
	var res: Array[Dictionary] = []
	var ids := PackedStringArray()
	var i_slot := PackedInt32Array()
	var i_cat := PackedInt32Array()
	var n_slot := {}
	var n_cat := {}
	for i in range(claves.size()):
		ids.append(String(claves[i]))
		if not n_slot.has(cargos[i]):
			n_slot[cargos[i]] = n_slot.size()
		if not n_cat.has(cats[i]):
			n_cat[cats[i]] = n_cat.size()
		i_slot.append(int(n_slot[cargos[i]]))
		i_cat.append(int(n_cat[cats[i]]))
	var ocupado := PackedByteArray()
	ocupado.resize(n_slot.size())
	var cub := PackedByteArray()
	cub.resize(n_cat.size())
	for i in range(claves.size()):
		ocupado[i_slot[i]] = 1 if slots.has(cargos[i]) else 0
		cub[i_cat[i]] = 1 if cubiertas.has(cats[i]) else 0
	while actuales.size() < tam:
		var mejor := ""
		var mejor_i := -1
		var mejor_p := -INF
		for i in range(ids.size()):
			if ocupado[i_slot[i]] == 1:
				continue
			var pts := base[i] + (0.0 if cub[i_cat[i]] == 1 else w_cob)
			if pts > mejor_p or (is_equal_approx(pts, mejor_p) and ids[i] < mejor):
				mejor_p = pts
				mejor = ids[i]
				mejor_i = i
		if mejor == "":
			break
		var mm: Dictionary = m.catalogo_ministros[mejor]
		var nueva_cat := cub[i_cat[mejor_i]] == 0
		actuales.append(mejor)
		ocupado[i_slot[mejor_i]] = 1
		cub[i_cat[mejor_i]] = 1
		res.append({"id": mejor, "motivo": "%s: %s (%s)" % [mm["cartera"], String(mm.get("rasgo", "mejor rendimiento disponible")), "cubre un área sin ministro" if nueva_cat else "mejor puntaje"]})
	return res
