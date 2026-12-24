class_name ListasParlamentarias
extends RefCounted
## Candidaturas parlamentarias más profundas y más rápidas (ronda 12, docs/DECISIONES.md §R12-candidatos): estimación por región de
## cuántos diputados (y senadores, donde se renuevan) sacaría tu lista con la aprobación regional de hoy y cuántos puntos faltan para
## el siguiente escaño, y el plan recomendado de la secretaría general (listas completas con la cuota pareja y cabezas de lista donde
## más rinden). Solo cálculo sobre la etapa previa: estima sin el choque nacional ni el ruido de la elección (ilustrativo) y no usa el azar.


static func _voto_lista(m: MotorTurno, region: String, pisos: Dictionary, lim: Dictionary, ce: Dictionary, bono: float) -> float:
	## Voto de la lista con la fórmula de EleccionParlamentaria.calcular (§R13 de main: base_lista + arrastre_lista × voto + bono ×
	## bono_lista_mult), sin el azar por región: la estimación no lo conoce.
	var voto := clampf(maxf(float(m.estado.aprobacion_regional.get(region, 0.0)), float(pisos.get(region, 0.0))), float(lim["min"]), float(lim["max"]))
	var base_lista := float(ce.get("base_lista", 0.0))
	var base := base_lista * clampf(voto / float(ce.get("base_desde", 1.0)), 0.0, 1.0) if base_lista > 0.0 else 0.0
	return clampf(base + voto * float(ce["arrastre_lista"]) + float(ce.get("bono_lista_mult", 1.0)) * bono, 0.0, 100.0)


static func _escanos(propia: float, aportes: Array, rivales: Array, n: int, cupos: int) -> int:
	## Escaños propios de la lista con D'Hondt (como EleccionParlamentaria.calcular a nivel regional, con el pacto si lo hay).
	var lista := propia
	for a in aportes:
		lista += float(a)
	lista = clampf(lista, 0.0, 100.0)
	var votos: Array = [lista]
	for w in rivales:
		votos.append((100.0 - lista) * float(w))
	return int(EleccionParlamentaria._dentro_pacto(EleccionParlamentaria.dhondt(votos, n)[0], propia, aportes, cupos)[0])


static func _umbral(propia: float, aportes: Array, rivales: Array, n: int, cupos: int, base: int, subir: bool, pasos: int) -> float:
	## Puntos de voto que hay que sumar (subir) o que se pueden perder (bajar) para cambiar el número de escaños; -1 si no hay cambio posible.
	var lim_d := 100.0 - propia if subir else propia
	var signo := 1.0 if subir else -1.0
	if lim_d <= 0.0 or (_escanos(propia + signo * lim_d, aportes, rivales, n, cupos) == base):
		return -1.0
	var lo := 0.0
	var hi := lim_d
	for _i in pasos:
		var mid := (lo + hi) * 0.5
		if _escanos(propia + signo * mid, aportes, rivales, n, cupos) == base:
			lo = mid
		else:
			hi = mid
	return hi


static func proyectar(m: MotorTurno) -> Array[Dictionary]:
	## Estimación por región, ordenada por dónde más rinde trabajar: [{region, escanos, senadores, voto_lista, electos, electos_senado,
	## cupos, hipotetica (sin lista: estimación con lista completa), falta (pts para el siguiente diputado; -1 si no se puede), margen
	## (pts que se pueden perder sin bajar; -1 si no hay electos), tope_candidatos (el siguiente escaño pide más candidatos)}].
	var pv := m.mod.previa
	var out: Array[Dictionary] = []
	var ce: Dictionary = m.catalogo_leyes.get("congreso_electo", {})
	if ce.is_empty() or not pv.hay_previa():
		return out
	var dip := EleccionParlamentaria.diputados_del_ciclo(ce, m.estado.ciclo)
	var renovadas: Array = ce["renovacion_senado"][EleccionParlamentaria.grupo_senado(m.estado.ciclo)]
	var rivales: Array = ce["reparto_rivales"]
	var lim: Dictionary = m.catalogo_leyes["limites_indicadores"]
	var pasos := int(pv.cfg().get("delegacion", {}).get("pasos_estimacion", 12))
	var pisos := m.piso.pisos()
	var aportes: Array = pv.pacto().map(func(id: String) -> float: return pv.aporte(id))
	for rid in pv.regiones():
		var id := String(rid)
		var l := pv.lista(id)
		var hip := l.is_empty()
		var cupos := pv.cupo_max(id) if hip else int(l["m"]) + int(l["h"])
		var n := int(dip[id])
		var propia := _voto_lista(m, id, pisos, lim, ce, pv.bono_estimado(id))
		var lista := propia
		for a in aportes:
			lista += float(a)
		var e := _escanos(propia, aportes, rivales, n, cupos)
		var falta := _umbral(propia, aportes, rivales, n, cupos, e, true, pasos)
		var sin_tope := -1.0 if falta >= 0.0 or cupos >= n else _umbral(propia, aportes, rivales, n, n, e, true, pasos)
		var sen := int(ce["senadores_por_region"].get(id, 0)) if renovadas.has(id) else 0
		out.append({"region": id, "escanos": n, "senadores": sen, "voto_lista": clampf(lista, 0.0, 100.0), "electos": e, "cupos": cupos, "hipotetica": hip,
			"electos_senado": _escanos(propia, aportes, rivales, sen, cupos) if sen > 0 else 0, "falta": falta,
			"margen": _umbral(propia, aportes, rivales, n, cupos, e, false, pasos) if e > 0 else -1.0, "tope_candidatos": sin_tope >= 0.0})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _clave(a) < _clave(b) or (_clave(a) == _clave(b) and String(a["region"]) < String(b["region"])))
	return out


static func _clave(p: Dictionary) -> float:
	## Orden de trabajo: primero las regiones sin lista que darían escaños (las que más dan antes), luego las más cerca del siguiente
	## escaño; al final las que no pueden subir.
	if bool(p["hipotetica"]) and int(p["electos"]) > 0:
		return -1.0 - float(int(p["electos"]))
	return float(p["falta"]) if float(p["falta"]) >= 0.0 else 1000.0


static func aplicar_plan(m: MotorTurno) -> Dictionary:
	## Plan recomendado (no registra entradas: lo hace quien lo llama): lista completa donde no hay, con los sexos repartidos para dejar la
	## cuota nacional lo más pareja posible, y cabeza de lista donde falta: rostros nacionales hasta el tope en las regiones más cerradas
	## (si alcanza el capital) y figura local en el resto. Nunca cambia lo que ya está elegido. Devuelve {listas, rostros, locales}.
	var pv := m.mod.previa
	var res := {"listas": 0, "rostros": 0, "locales": 0}
	if not pv.inscripcion_abierta():
		return res
	var c := pv.cuota()
	var mu := int(c["mujeres"])
	var ho := int(c["hombres"])
	for rid in pv.regiones():
		var id := String(rid)
		if not pv.lista(id).is_empty():
			continue
		var n := pv.cupo_max(id)
		var mm := clampi((n + ho - mu + 1) / 2, 0, n)  # el impar va a mujeres, como en la lista completa
		if bool(pv.inscribir(id, mm, n - mm)["ok"]):
			res["listas"] = int(res["listas"]) + 1
			mu += mm
			ho += n - mm
	var po := m.mod.partido
	if not po.activa():
		return res
	for p in proyectar(m):
		var id := String(p["region"])
		if bool(p["hipotetica"]) or po.figura(id) != "":
			continue
		if float(p["falta"]) >= 0.0 and bool(po.verificar("figura", id, "nacional")["ok"]):
			po.actuar("figura", id, "nacional")
			res["rostros"] = int(res["rostros"]) + 1
		elif bool(po.actuar("figura", id, "local")["ok"]):
			res["locales"] = int(res["locales"]) + 1
	return res
