class_name CharlaPersonajes
extends RefCounted
## Charla con ida y vuelta (dueño, 15-dic-2026: «los diálogos son muy básicos y con solo una voz, ¿dónde quedan las personalidades y las
## voces de cada uno?»). Tras oír a un ministro, asesor o personaje del elenco en el Despacho, el jugador responde de tres maneras:
## reconocer, exigir o escuchar. Cada respuesta aplica el hecho «charla_<tono>» de leyes.json › personajes_profundidad › hechos (con los
## multiplicadores de su rasgo), por el ajuste de charla › ajuste[tono][ánimo antes de responder]: escuchar a quien está molesto rinde
## más; reconocer a quien está molesto, menos. Una respuesta por personaje cada charla › semanas_entre semanas (la semana queda en su
## estado vivo, clave «charla»). Se guarda como entrada «ext» (módulo «personajes», acción «charla») y se reproduce igual. Sin RNG.
## Los textos de la charla los arma la interfaz (VozEscrita); aquí solo vive la consecuencia en la relación.

const TONOS: Array[String] = ["reconocer", "exigir", "escuchar"]


static func cfg(m: MotorTurno) -> Dictionary:
	## Sección leyes.json › personajes_profundidad › charla ({} si no existe: no hay respuestas).
	return m.catalogo_leyes.get("personajes_profundidad", {}).get("charla", {})


static func verificar(m: MotorTurno, id: String, tono: String) -> Dictionary:
	## ¿Se puede responder ahora a `id` con `tono`? {ok, razon}: sin_charla, etapa, tono_invalido, sin_personaje o ya_hablaron.
	var c := cfg(m)
	if c.is_empty() or not m.mod.profundidad.activo():
		return {"ok": false, "razon": "sin_charla"}
	if m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "etapa"}
	if not TONOS.has(tono):
		return {"ok": false, "razon": "tono_invalido"}
	if FichasPersonajes.base(m, id).is_empty():
		return {"ok": false, "razon": "sin_personaje"}
	var ult := int(m.mod.profundidad.estado_de(id).get("charla", -1000))
	if m.eventos.semana_abs() - ult < int(c.get("semanas_entre", 1)):
		return {"ok": false, "razon": "ya_hablaron"}
	return {"ok": true, "razon": ""}


static func puede(m: MotorTurno, id: String) -> bool:
	## ¿Acepta hoy una respuesta de charla? (cualquier tono).
	return bool(verificar(m, id, "escuchar")["ok"])


static func veces(m: MotorTurno, id: String, tono: String) -> float:
	## Multiplicador del hecho según el ánimo del personaje antes de responder (charla › ajuste; 1 si falta).
	return float(cfg(m).get("ajuste", {}).get(tono, {}).get(m.mod.profundidad.animo(id), 1.0))


static func efecto(m: MotorTurno, id: String, tono: String) -> Dictionary:
	## Vista previa de la respuesta: {relacion, lealtad, humor} que sumaría hoy (con su rasgo y su ánimo). Solo lectura.
	var pp: Dictionary = m.catalogo_leyes.get("personajes_profundidad", {})
	var h: Dictionary = pp.get("hechos", {}).get("charla_" + tono, {})
	var r: Dictionary = pp.get("rasgos", {}).get(String(m.mod.profundidad.estado_de(id).get("rasgo", "")), {})
	var n := veces(m, id, tono)
	var res := {}
	for k in ["relacion", "lealtad", "humor"]:
		var dl := float(h.get(k, 0.0))
		var mult := float(r.get("humor", 1.0)) if k == "humor" else float(r.get("pos" if dl >= 0.0 else "neg", 1.0))
		res[k] = dl * mult * n
	return res


static func responder(m: MotorTurno, id: String, tono: String) -> Dictionary:
	## Respuesta del jugador en la charla: la registra (entrada «ext») y aplica su efecto. {ok, razon, tono, animo_antes, animo, relacion}.
	var v := verificar(m, id, tono)
	if not bool(v["ok"]):
		return v
	m.estado.registrar_entrada("ext", {"modulo": "personajes", "accion": "charla", "a": id, "b": tono})
	return aplicar(m, id, tono)


static func aplicar(m: MotorTurno, id: String, tono: String) -> Dictionary:
	## Aplica la respuesta sin registrarla (la usan responder y el replay). Sin recuerdo en la memoria: la charla es cotidiana.
	var pr := m.mod.profundidad
	var antes := pr.animo(id)
	var rel0 := pr.relacion(id)
	pr.hecho(id, "charla_" + tono, "", false, veces(m, id, tono))
	var st := pr.estado_de(id, true)
	st["charla"] = m.eventos.semana_abs()
	return {"ok": true, "razon": "", "tono": tono, "animo_antes": antes, "animo": pr.animo(id), "relacion": pr.relacion(id) - rel0}


static func reproducir(m: MotorTurno, ent: Dictionary) -> void:
	## Replay de una entrada «ext» de charla (si hoy se puede, como al jugarla).
	if bool(verificar(m, String(ent["a"]), String(ent["b"]))["ok"]):
		aplicar(m, String(ent["a"]), String(ent["b"]))
