class_name ReglasGuardado
extends RefCounted
## Con qué reglas sigue una partida. Una empezada antes de un cambio de reglas termina con las de antes, y así su historial se rehace sin perder
## decisiones: al cargarla queda en el partido `reglas` = la versión del guardado en que partió (Partida._crear_para_reproducir). Una partida
## nueva no lleva la marca y juega con las de hoy. Para sumar un cambio: subir ValidarGuardado.VERSION y preguntar aquí por esa versión.

const MARCA := "reglas"
const TRANSPORTE := 22  # 29-dic-2026: el Tribunal Ambiental revisa líneas y dicta su fallo, el tren a Valparaíso abre por tramos y once variantes del Comité suman estaciones
const COSTOS := 23  # 29-dic-2026: los precios y plazos del Comité son los de obras reales, y el plazo se cumple entero


static func rige(e: EstadoSimulacion, version: int) -> bool:
	## ¿Vale en esta partida lo que cambió en esa versión?
	return not e.partido.has(MARCA) or int(e.partido[MARCA]) >= version


static func marcar(partido: Dictionary, version: int) -> Dictionary:
	## El partido de un guardado, con la marca si viene de antes (una copia; el mismo si no hace falta).
	return partido.merged({MARCA: version}) if version < ValidarGuardado.VERSION and not partido.has(MARCA) else partido


static func catalogo(m: MotorTurno) -> void:
	## En una partida de antes, las propuestas del Comité con los precios, plazos y textos (`antes`) y las estaciones (`estaciones_antes`) de
	## entonces, para el panel y para la obra: lo mismo que se ve es lo que se construye. Copia lo que cambia; los datos compartidos no se tocan.
	if rige(m.estado, COSTOS):
		return
	var con_mapa := m.grafo.listo() and not m.grafo.demanda().is_empty()
	for id in m.catalogo_propuestas:
		var p: Dictionary = m.catalogo_propuestas[id]
		m.catalogo_propuestas[id] = p.merged({"variantes": p["variantes"].map(func(v: Dictionary) -> Dictionary: return _de_antes(m, String(id), v, con_mapa))}, true)


static func _de_antes(m: MotorTurno, prop: String, v: Dictionary, con_mapa: bool) -> Dictionary:
	var x := v.duplicate()
	var a: Dictionary = v.get("antes", {})
	x.erase("antes")
	for k in a:
		if k != "fiscal":
			x[k] = a[k]
	if a.has("fiscal"):
		x["efectos"] = v["efectos"].map(func(ef: Dictionary) -> Dictionary: return ef.merged({"delta": a["fiscal"]}, true) if ef["ind"] == "fiscal" else ef)
	if con_mapa and v.has("estaciones_antes") and not rige(m.estado, TRANSPORTE):
		x["estaciones"] = v["estaciones_antes"]
		x["trazado"] = m.mod.lineas.trazado_comite(prop, String(v["id"]), v["estaciones_antes"])
		x.erase("estaciones_antes")
	return x
