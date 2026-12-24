class_name PrimariasPartido
extends RefCounted
## §R13 (23-dic-2026): perder debe costar. Al terminar la oposición tu partido elige a su candidato en primarias internas y las puedes
## perder (antes, tras una derrota la campaña siguiente se ganaba el 74 % de las veces y la oposición ofensiva el 83 %). El apoyo interno
## sale de la cohesión, la aprobación, la derrota anterior, lo que hiciste en la oposición (las acciones ofensivas que salen mal restan) y
## la alianza. El retador y la votación usan un azar propio (Huella.fnv32 con semilla y ciclo): no consume el de la partida y el replay da lo
## mismo. Cifras en data/leyes.json › primarias_partido. Solo GDScript (sin versión nativa).

const ACCIONES := ["fiscalizar", "investigadora", "interpelar", "acusar", "ley_alt"]


static func cfg(m: MotorTurno) -> Dictionary:
	## Sección primarias_partido de leyes.json ({} si no está: no hay primarias).
	return m.catalogo_leyes.get("primarias_partido", {})


static func aplica(m: MotorTurno) -> bool:
	## ¿Hay primarias al terminar esta oposición? Con datos, en la oposición y con partido (la vía independiente no tiene).
	return not cfg(m).is_empty() and m.estado.etapa == "oposicion" and String(m.estado.partido.get("afiliacion", "propio")) != "independiente"


static func _azar(m: MotorTurno, ronda: String, amplitud: float) -> float:
	## Uniforme en ±amplitud, fijo por semilla, ciclo y ronda.
	var u := float(Huella.fnv32("%d:primarias:%s:%d" % [m.estado.semilla, ronda, m.estado.ciclo]) % 10001) / 10000.0
	return (u * 2.0 - 1.0) * amplitud


static func registrar_accion(m: MotorTurno, st: Dictionary, accion: String, exito: bool, neutra: bool = false) -> void:
	## Lo que una acción ofensiva deja en tu apoyo interno (la llama OposicionOfensiva.actuar). neutra: ni suma ni resta.
	var w: Dictionary = cfg(m).get("oposicion", {}).get(accion, {})
	if w.is_empty() or neutra:
		return
	st["pri"] = float(st.get("pri", 0.0)) + float(w["ok"] if exito else w["mal"])


static func retador(m: MotorTurno) -> Dictionary:
	## Quién te disputa la candidatura: {nombre, perfil, fuerza} (fuerza en puntos: positiva te ayuda).
	var c := cfg(m)
	var lista: Array = c.get("retadores", [])
	if lista.is_empty():
		return {}
	var r: Dictionary = (lista[Huella.fnv32("%d:retador:%d" % [m.estado.semilla, m.estado.ciclo]) % lista.size()] as Dictionary).duplicate()
	r["fuerza"] = _azar(m, "retador", float(c["retador_fuerza"]))
	return r


static func apoyo(m: MotorTurno) -> Dictionary:
	## Tu apoyo interno estimado (sin el azar de la votación): {total, nivel (comodo|peleado|riesgo), partes: [{clave, puntos}], retador}.
	var c := cfg(m)
	var e := m.estado
	var st: Dictionary = e.opo if int(e.opo.get("ciclo", -1)) == e.ciclo else {}
	var tope := float(c["tope_oposicion"])
	var ali := String(st.get("alianza", ""))
	var ret := retador(m)
	var partes: Array[Dictionary] = [
		{"clave": "cohesion", "puntos": float(c["por_cohesion"]) * (e.ind("cohesion") - float(c["centro_cohesion"]))},
		{"clave": "aprobacion", "puntos": float(c["por_aprobacion"]) * (e.ind("aprobacion") - float(c["centro_aprobacion"]))},
		{"clave": "derrota", "puntos": float(c["por_castigo"]) * float(e.extra.get("castigo_derrota", 0.0))},
		{"clave": "oposicion", "puntos": clampf(float(st.get("pri", 0.0)), -tope, tope)},
		{"clave": "alianza", "puntos": float(c["alianza"].get(ali, 0.0))},
		{"clave": "retador", "puntos": float(ret.get("fuerza", 0.0))},
	]
	var total := float(c["base"])
	for p in partes:
		total += float(p["puntos"])
	var margen := total - float(c["umbral"])
	var nivel := "comodo" if margen >= float(c["comodo"]) else ("peleado" if margen >= float(c["riesgo"]) else "riesgo")
	return {"total": total, "nivel": nivel, "partes": partes, "retador": ret}


static func resolver(m: MotorTurno) -> Dictionary:
	## Vota las primarias: {gana, voto, umbral, retador}. Lo guarda en estado.extra["primarias"] para la interfaz y lo registra.
	var c := cfg(m)
	var a := apoyo(m)
	var voto := clampf(float(a["total"]) + _azar(m, "voto", float(c["ruido"])), 0.0, 100.0)
	var res := {"ciclo": m.estado.ciclo, "gana": voto >= float(c["umbral"]), "voto": snappedf(voto, 0.1), "umbral": float(c["umbral"]),
		"retador": String((a["retador"] as Dictionary).get("nombre", ""))}
	m.estado.extra["primarias"] = res
	m.estado.registrar_accion("primarias", res)
	return res
