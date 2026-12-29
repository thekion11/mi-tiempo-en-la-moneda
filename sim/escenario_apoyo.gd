class_name EscenarioApoyo
extends RefCounted
## Apoyo inicial de los partidos de un escenario (semana del 29-dic-2026, ítem 64: «ser gobierno u oposición no cambia nada en los bandos
## históricos»; docs/EPOCAS.md › «Lo que falta» 7 y propuesta 6). Campo opcional de la raíz, autocontenido (viaja en partido.escenario):
##   "apoyo_inicial": {"ep_bando_x": 8, "ep_bando_y": -8}
## Puntos que se suman a coalicion.satisfaccion_inicial (data/leyes.json) cuando ese partido entra a tu coalición (MotorCoalicion.unirse) o es
## tu partido (adoptar_partido_propio): un bando que apoyaba al gobierno histórico parte más contento y uno de la oposición, menos. Después
## converge como siempre hacia su objetivo (cuotas y afinidad), así que solo inclina el comienzo. Epoca.a_escenario lo arma con la posición
## de cada bando y los pesos de data/epocas/indice.json › escenario.apoyo_posicion; sin el campo (las partidas de hoy, los escenarios del
## editor y los guardados de antes) todo parte igual que siempre. Seguridad: objeto, ids de partidos del escenario y una satisfacción
## inicial que queda entre 0 y 100. Sin azar.

const CAMPO := "apoyo_inicial"
const MARCA := "apoyo_inicial"  # la copia de cada partido del catálogo lleva sus puntos (Escenario._catalogo)


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Dictionary


static func errores(e: Dictionary, datos: Dictionary, final: Array, out: Array[String]) -> void:
	## Ids que son partidos del escenario y puntos con los que la satisfacción inicial queda entre 0 y 100.
	if not e.has(CAMPO):
		return
	if not (e[CAMPO] is Dictionary):
		out.append("«%s» debe ser un objeto." % CAMPO)
		return
	var ids := {}
	for p in final:
		ids[String(p["id"])] = true
	var s0 := float(datos["leyes"]["coalicion"]["satisfaccion_inicial"])
	for k in (e[CAMPO] as Dictionary).keys():
		var v: Variant = e[CAMPO][k]
		if not ids.has(String(k)):
			out.append("«%s»: «%s» no es un partido del escenario." % [CAMPO, String(k)])
		elif not ((v is int) or (v is float)) or not is_finite(float(v)) or s0 + float(v) < 0.0 or s0 + float(v) > 100.0:
			out.append("«%s» de «%s» va de %d a %d." % [CAMPO, String(k), -roundi(s0), roundi(100.0 - s0)])


static func marcar(final: Array, e: Dictionary) -> void:
	## Pone MARCA en las copias de `final` que nombra el escenario (ya validado).
	var a: Variant = e.get(CAMPO)
	if not (a is Dictionary):
		return
	for p in final:
		if (a as Dictionary).has(String(p["id"])):
			p[MARCA] = float(a[String(p["id"])])


static func de(partido: Dictionary) -> float:
	## Puntos de apoyo inicial del partido del catálogo (0 sin escenario o sin la marca).
	return float(partido.get(MARCA, 0.0))


static func de_bandos(cfg: Dictionary, gob_id: String, bandos: Array, partidos: Array) -> Dictionary:
	## El campo para un escenario de época (Epoca.a_escenario): puntos por partido según la posición de su bando (`partidos[i]` se armó
	## con `bandos[i]`), con los pesos de `cfg.apoyo_posicion`; `cfg.apoyo_inicio[gob_id]` corrige la posición al empezar el gobierno
	## cuando la del paquete es de otro momento. Sin los partidos de posición sin peso.
	var apoyo := {}
	var al_inicio: Dictionary = (cfg.get("apoyo_inicio", {}) as Dictionary).get(gob_id, {})
	for i in range(bandos.size()):
		var pos := String(al_inicio.get(String(bandos[i].get("id", "")), bandos[i].get("posicion", "")))
		var pts := float((cfg.get("apoyo_posicion", {}) as Dictionary).get(pos, 0.0))
		if pts != 0.0:
			apoyo[String(partidos[i]["id"])] = pts
	return apoyo
