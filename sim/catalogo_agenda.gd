class_name CatalogoAgenda
extends RefCounted
## Catálogo de la agenda legislativa: qué leyes puede presentar hoy el gobierno, con sus urgencias y su probabilidad. Lo arma MotorAgenda.agenda_catalogo.

var _ley_cartas: Array[Dictionary] = []  # cartas con ley del catálogo, en su orden (se rearma si el catálogo cambia de arreglo o de tamaño)
var _ley_fuente: Variant = null
var _ley_n := -1


func _con_ley(cat: Array[Dictionary]) -> Array[Dictionary]:
	if not is_same(cat, _ley_fuente) or cat.size() != _ley_n:
		_ley_cartas = cat.filter(func(c: Dictionary) -> bool: return c["requisitos"]["ley"] != null)
		_ley_fuente = cat
		_ley_n = cat.size()
	return _ley_cartas


func _circula(_m: MotorTurno, carta: Dictionary, vistas: Dictionary) -> bool:
	## MotorGabinete.disponible, con la respuesta de las cartas sin condiciones propias guardada por categoría.
	if carta.get("disponibilidad", null) != null:
		return _m.gabinete.disponible(carta)
	var cat: String = carta["categoria"]
	if not vistas.has(cat):
		vistas[cat] = _m.gabinete.disponible(carta)
	return vistas[cat]


func _descuento(_m: MotorTurno, cat: String, vistos: Dictionary) -> int:
	## Lo que MotorCartas.costo_carta descuenta por el titular del área, una vez por categoría.
	if not vistos.has(cat):
		var mi: Dictionary = _m.catalogo_ministros.get(_m.gabinete.titular(cat), {})
		vistos[cat] = int(mi["reduccion_costo_pa"]) if not mi.is_empty() and mi["categoria_afin"] == cat else 0
	return vistos[cat]


func armar(_m: MotorTurno, categoria: String = "") -> Array[Dictionary]:
	## Catálogo de proyectos que el gobierno puede presentar ahora (gabinete, ventana, etapa y quórum), aunque no estén en la mano.
	## Cada entrada: {carta_id, titulo, categoria, tipo_ley, costo_mov, urgencias:[{id, nombre, dias, costo_capital, prob, semanas, alcanza}], corrector}. Solo lectura.
	## Recorre ~1.100 leyes del catálogo: la misma regla que _bloqueo_carta, con lo que no cambia entre cartas calculado una vez (antes ~28 ms por llamada).
	## Las cartas con el mismo tipo de ley comparten `urgencias` y, si no traen corrector propio, también `corrector`.
	var res: Array[Dictionary] = []
	if _m.estado.etapa != "gobierno":
		return res
	var ag := _m.agenda
	var cfg: Dictionary = _m.catalogo_leyes["agenda"]
	var urgencias: Array = cfg["urgencias"]
	var prom := int(cfg["dias_promulgacion"])
	var prob_aviso := float(cfg["prob_aviso"])
	var est := _m.estado
	var capital := est.ind("capital")
	var tramite := {}
	for p in est.agenda:
		tramite[String(p["carta_id"])] = true
	for p in est.proyectos_ley:
		tramite[String(p["carta_id"])] = true
	var semana := _m.eventos.semana_abs()
	var rechazos: Dictionary = est.agenda_rechazos
	var cache := {}
	var por_ley := {}
	var flojas := {}  # tipo de ley -> corrector de sus cartas sin corrector propio
	var circulan := {}  # categoría -> ¿circulan sus cartas sin condiciones propias?
	var mano: Dictionary = _m.catalogo_leyes["mano"]
	var costo_min := int(mano["costo_min"])
	var costo_max := int(mano["costo_max"])
	var descuentos := {}  # categoría -> movimientos que baja su titular
	var recargo := -1  # el de gira es el mismo para todas las leyes: se pide una vez
	_m.gabinete.abrir_contexto()
	for carta in _con_ley(_m.catalogo_cartas):
		var ley_v: Variant = carta["requisitos"]["ley"]
		if ley_v == null or (categoria != "" and String(carta["categoria"]) != categoria):
			continue
		var cid := String(carta["id"])
		if tramite.has(cid) or est.cartas_ejecutadas.has(cid) or int(rechazos.get(cid, 0)) > semana or not _circula(_m, carta, circulan):
			continue
		if recargo < 0:
			recargo = _m.mod.giras.recargo_carta(carta)
		var ley := String(ley_v)
		if not por_ley.has(ley):  # las urgencias solo dependen del tipo de ley: se arman una vez por tipo
			var base: Array[Dictionary] = []
			for u in urgencias:
				var k := "%s|%s" % [ley, u["id"]]
				if not cache.has(k):
					cache[k] = ag.prob_estimada(ley, u)
				var dias := int(u["dias"]) * 2 + prom
				base.append({"id": u["id"], "nombre": u["nombre"], "dias": u["dias"], "costo_capital": u["costo_capital"], "prob": cache[k],
						"semanas": ceili(float(dias) / float(est.dias_por_turno)), "alcanza": capital >= float(u["costo_capital"])})
			por_ley[ley] = base
		var urgs: Array[Dictionary] = por_ley[ley]
		var corr := {}
		if float(urgs[0]["prob"]) < prob_aviso:
			if carta.get("corrector", null) != null:
				corr = ag.corrector_de(carta, String(urgs[0]["id"]), "apoyo_bajo", cache)
			else:
				if not flojas.has(ley):
					flojas[ley] = ag.corrector_de(carta, String(urgs[0]["id"]), "apoyo_bajo", cache)
				corr = flojas[ley]
		res.append({"carta_id": carta["id"], "titulo": carta["titulo"], "categoria": carta["categoria"], "tipo_ley": ley, "costo_mov": clampi(int(carta["costo_pa"]) - _descuento(_m, carta["categoria"], descuentos), costo_min, costo_max) + recargo,
				"urgencias": urgs, "corrector": corr})
	_m.gabinete.cerrar_contexto()
	return res
