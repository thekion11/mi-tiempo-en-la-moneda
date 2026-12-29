class_name ConsecuenciasGabinete
extends RefCounted
## Consecuencias de un cambio de gabinete confirmado (CrisisGabinete) y sus efectos semanales. Cifras en leyes.json › crisis_gabinete.
## - Por ministerio cambiado: asume el elegido en el mismo cargo (si es una figura del elenco, entra al catálogo del motor), se anota
##   «remocion_ministro» (la profundidad de personajes lo lee como despido: sus aliados en el gabinete lo recuerdan), el nuevo parte sin
##   historia con los eventos de su ministerio, recibe el hecho «nombramiento» en su ficha viva y tiene luna de miel (`luna_nuevos`).
## - El aliado dueño de la cuota del ministerio (estado.coalicion[*].ministros) cambia su satisfacción: `cuotas › satisfaccion_cambio`
##   más `satisfaccion_por_afinidad` × (afinidad del que entra − la del que sale) con su ideología.
## - Cohesión: `cohesion_por_afinidad` × la suma de (afinidad con tu partido del que entra − la del que sale).
## - Capital: `costo_por_cartera` por cada cambio. Aprobación: con crisis, un bono por el cambio (base + por cartera, con tope); sin
##   crisis, `voluntario_base`; desde `exceso_desde` carteras, cada una de más resta `exceso_por_cartera` (señal de desorden).
## - El que sale: con ambición alta y lealtad baja se pasa a la oposición (cohesión y capital de golpe y un goteo de aprobación); con mala
##   relación o rasgo polémico, filtrador o ambicioso critica desde afuera (goteo de aprobación); si no, se retira en silencio.

const _NADA := {}


static func aprobacion(c: Dictionary, n: int, con_crisis: bool) -> float:
	## Puntos de aprobación por cambiar `n` ministerios (con o sin crisis abierta).
	var a: Dictionary = c["aprobacion"]
	var r := minf(float(a["con_crisis_base"]) + float(a["con_crisis_por_cartera"]) * float(n), float(a["con_crisis_tope"])) if con_crisis else float(a["voluntario_base"])
	if n >= int(a["exceso_desde"]):
		r += float(a["exceso_por_cartera"]) * float(n - int(a["exceso_desde"]) + 1)
	return r


static func reaccion(m: MotorTurno, c: Dictionary, sale: String) -> String:
	## Qué hace el ministro que sale: «oposicion», «critico» o "" (se retira en silencio), según su ficha viva.
	var v := m.mod.profundidad.estado_de(sale)
	if v.is_empty():
		return ""
	var o: Dictionary = c["salientes"]["oposicion"]
	var k: Dictionary = c["salientes"]["critico"]
	if float(v["ambicion"]) >= float(o["ambicion_min"]) and float(v["lealtad"]) <= float(o["lealtad_max"]):
		return "oposicion"
	if float(v["relacion"]) <= float(k["relacion_max"]) or (k["rasgos"] as Array).has(String(v["rasgo"])):
		return "critico"
	return ""


static func previa(m: MotorTurno, mod: CrisisGabinete, st: Dictionary) -> Dictionary:
	## Lo que costaría confirmar el cambio en curso: {n, capital, aprobacion, cohesion}.
	var c := mod.cfg()
	var cb: Dictionary = st["cambio"]
	if cb.is_empty():
		return {"n": 0, "capital": 0.0, "aprobacion": 0.0, "cohesion": 0.0}
	var n := 0
	var coh := 0.0
	var cap := 0.0
	var opo := 0.0
	for slot in cb["slots"]:
		var entra := String(cb["elegidos"].get(slot, ""))
		var sale := m.gabinete.de_ministerio(String(slot))
		if entra == "" or sale == "" or m.estado.gabinete.has(entra):
			continue
		n += 1
		coh += float(EntrevistasGabinete.datos(m, slot, entra)["afinidad"]) - float(EntrevistasGabinete.datos(m, slot, sale)["afinidad"])
		if reaccion(m, c, sale) == "oposicion":  # el que sale se pasa a la oposición: también cuenta en lo que verás
			cap += float(c["salientes"]["oposicion"].get("capital", 0.0))
			opo += float(c["salientes"]["oposicion"].get("cohesion", 0.0))
	return {"n": n, "capital": float(c["costo_por_cartera"].get("capital", 0.0)) * float(n) + cap,
		"aprobacion": aprobacion(c, n, not (st["crisis"] as Dictionary).is_empty()) if n > 0 else 0.0, "cohesion": coh * float(c["cohesion_por_afinidad"]) + opo}


static func aplicar(m: MotorTurno, mod: CrisisGabinete, st: Dictionary) -> Dictionary:
	## Confirma el cambio en curso (ver la cabecera). Devuelve {ok, cambios: [{slot, sale, entra, reaccion}], aprobacion, cohesion, capital}.
	var c := mod.cfg()
	var cb: Dictionary = st["cambio"]
	var sem := m.eventos.semana_abs()
	var con_crisis := not (st["crisis"] as Dictionary).is_empty()
	var cambios: Array = []
	var coh := 0.0
	var prof := m.mod.profundidad
	var luna: Dictionary = st["luna"]
	var salientes: Dictionary = st["salientes"]
	for slot in cb["slots"]:
		var entra := String(cb["elegidos"].get(slot, ""))
		var sale := m.gabinete.de_ministerio(String(slot))
		if entra == "" or sale == "" or m.estado.gabinete.has(entra):
			continue
		var d_sale := EntrevistasGabinete.datos(m, slot, sale)
		var d_entra := EntrevistasGabinete.datos(m, slot, entra)
		var r := reaccion(m, c, sale)
		prof.estado_de(entra, true)  # la ficha viva del elenco se crea antes de entrar al catálogo: conserva sus valores
		if not m.catalogo_ministros.has(entra):
			EntrevistasGabinete.inyectar(m, slot, entra)
			st["elenco"][entra] = slot
		if not m.catalogo_ministros.has(entra):
			continue
		m.estado.gabinete[m.estado.gabinete.find(sale)] = entra
		m.mod.consultas.nuevo_ministro(String(slot))
		for evt in m.catalogo_eventos:  # el nuevo ministro empieza sin historia contigo (como MotorGabinete.revisar_renuncia)
			if evt.has("actor") and String(evt["actor"]["id"]) == String(slot):
				m.estado.decisiones.erase(String(evt["id"]))
		m.estado.registrar_accion("remocion_ministro", {"sale": sale, "entra": entra, "crisis": true}, true)
		coh += float(d_entra["afinidad"]) - float(d_sale["afinidad"])
		var pid := String(d_entra.get("aliado_id", ""))
		if pid != "" and m.estado.coalicion.has(pid):
			var q: Dictionary = c["cuotas"]
			var sat := float(q["satisfaccion_cambio"]) + float(q["satisfaccion_por_afinidad"]) * (float(d_entra["afinidad_aliado"]) - float(d_sale["afinidad_aliado"]))
			m.estado.coalicion[pid]["satisfaccion"] = clampf(float(m.estado.coalicion[pid]["satisfaccion"]) + sat, 0.0, 100.0)
		var v := prof.estado_de(entra, true)
		v.erase("fuera")
		prof.hecho(entra, "nombramiento", String(d_entra["cargo"]))
		luna[entra] = sem + int(c["luna_nuevos"]["semanas"])
		luna.erase(sale)
		salientes.erase(entra)
		if r != "":
			_salir(m, mod, c, salientes, sale, r, d_sale, sem)
		cambios.append({"slot": slot, "sale": sale, "entra": entra, "reaccion": r})
	var n := cambios.size()
	var res := {"ok": true, "cambios": cambios, "aprobacion": 0.0, "cohesion": 0.0, "capital": 0.0}
	if n > 0:
		res["capital"] = float(c["costo_por_cartera"].get("capital", 0.0)) * float(n)
		res["aprobacion"] = aprobacion(c, n, con_crisis)
		res["cohesion"] = coh * float(c["cohesion_por_afinidad"])
		m.fx.sumar_ind("capital", float(res["capital"]), "cambio de gabinete")
		m.fx.sumar_ind("aprobacion", float(res["aprobacion"]), "cambio de gabinete")
		m.fx.sumar_ind("cohesion", float(res["cohesion"]), "afinidad de los ministros nuevos")
	mod.cerrar_crisis(sem)
	st["cambio"] = {}
	m.estado.registrar_accion("cambio_gabinete", {"n": n, "crisis": con_crisis, "cambios": cambios.duplicate(true)}, true)
	m.mazo.refiltrar_mano()
	return res


static func _salir(m: MotorTurno, mod: CrisisGabinete, c: Dictionary, salientes: Dictionary, sale: String, r: String, d: Dictionary, sem: int) -> void:
	var o: Dictionary = c["salientes"][r]
	salientes[sale] = {"tipo": r, "hasta": sem + int(o["semanas"]), "nombre": String(d["nombre"]), "cargo": String(d["cargo"])}
	var efs: Array = []
	for k in ["cohesion", "capital"]:
		if o.has(k):
			m.fx.sumar_ind(k, float(o[k]), "%s se pasa a la oposición" % String(d["nombre"]))
			efs.append({"ind": k, "delta": float(o[k])})
	var t: Dictionary = FichasPersonajes.lineas().get("entrevista", _NADA).get("salientes", _NADA).get(r, _NADA)
	var t_es: Dictionary = FichasPersonajes.lineas_es().get("entrevista", _NADA).get("salientes", _NADA).get(r, _NADA)
	mod.anunciar({"id": "crisis_gab_sale_%s_%d" % [sale, sem], "titulo": String(t.get("titulo", "")).replace("{nombre}", String(d["nombre"])),
		"titulo_es": String(t_es.get("titulo", "")).replace("{nombre}", String(d["nombre"])),
		"descripcion": String(t.get("descripcion", "")).replace("{nombre}", String(d["nombre"])).replace("{cargo}", String(d["cargo"])),
		"hora": "18:00", "votacion": null, "efectos": efs, "menor": false, "saliente": sale})
	m.estado.registrar_accion("ex_ministro", {"id": sale, "tipo": r}, true)


static func semana(m: MotorTurno, st: Dictionary, sem: int) -> void:
	## Efectos semanales: luna de miel de los ministros nuevos (decae hasta su fin; con tope) y goteo de los que critican o se pasaron a la
	## oposición (con tope). Borra lo vencido.
	var c: Dictionary = m.catalogo_leyes["crisis_gabinete"]
	var luna: Dictionary = st["luna"]
	var l: Dictionary = c["luna_nuevos"]
	var bono := 0.0
	for id in luna.keys():
		var fin := int(luna[id])
		if fin <= sem or not m.estado.gabinete.has(String(id)):
			luna.erase(id)
			continue
		bono += float(l["aprobacion_semana"]) * float(fin - sem) / float(l["semanas"])
	if bono > 0.0:
		m.fx.sumar_ind("aprobacion", minf(bono, float(l["tope_semana"])), "luna de miel de los ministros nuevos")
	var sal: Dictionary = st["salientes"]
	var goteo := 0.0
	for id in sal.keys():
		if int(sal[id]["hasta"]) <= sem or m.estado.gabinete.has(String(id)):
			sal.erase(id)
			continue
		goteo += float(c["salientes"][String(sal[id]["tipo"])]["aprobacion_semana"])
	if goteo < 0.0:
		m.fx.sumar_ind("aprobacion", maxf(goteo, -float(c["salientes"]["tope_semana"])), "ex ministros que critican al gobierno")
