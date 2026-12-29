class_name ReglasGuardado
extends RefCounted
## Con qué reglas sigue una partida. Una empezada antes de un cambio de reglas termina con las de antes, y así su historial se rehace sin perder
## decisiones: al cargarla queda en el partido `reglas` = la versión del guardado en que partió (Partida._crear_para_reproducir). Una partida
## nueva no lleva la marca y juega con las de hoy. Para sumar un cambio: subir ValidarGuardado.VERSION y preguntar aquí por esa versión. Si lo que
## cambia son datos (eventos, cartas, cifras), no hace falta preguntar: DatosAntes los deshace con data/antes/N.json.

const MARCA := "reglas"
const TRANSPORTE := 22  # 29-dic-2026: el Tribunal Ambiental revisa líneas y dicta su fallo, el tren a Valparaíso abre por tramos y once variantes del Comité suman estaciones

const EXTERIOR := 23  # 29-dic-2026: los acuerdos comerciales se suspenden si la relación cae (SuspensionAcuerdos)
const CONTENIDO := 24  # 29-dic-2026: contenido nuevo (sus datos los deshace DatosAntes) y la segunda vuelta medida con su propio umbral
const GABINETE := 25  # 29-dic-2026: lo que le pides a un ministro mueve su lealtad, y quien asume una cartera no hereda la del anterior; el presupuesto extra acelera investigaciones y sigue con las demás al terminar lo marcado
const COSTOS := 26  # 29-dic-2026: el plazo de una obra del Comité se cumple entero (los precios y plazos de entonces los pone data/antes/25.json)


static func rige(e: EstadoSimulacion, version: int) -> bool:
	## ¿Vale en esta partida lo que cambió en esa versión?
	return not e.partido.has(MARCA) or int(e.partido[MARCA]) >= version


static func marcar(partido: Dictionary, version: int) -> Dictionary:
	## El partido de un guardado, con la marca si viene de antes (una copia; el mismo si no hace falta).
	return partido.merged({MARCA: version}) if version < ValidarGuardado.VERSION and not partido.has(MARCA) else partido


static func catalogo(m: MotorTurno) -> void:
	## En una partida de antes, las propuestas del Comité con sus estaciones de entonces (`estaciones_antes`), para el panel y para la obra: el
	## mismo mapa que se ve es el que se construye. Copia lo que cambia; los datos compartidos no se tocan.
	if rige(m.estado, TRANSPORTE) or not m.grafo.listo() or m.grafo.demanda().is_empty():
		return
	for id in m.catalogo_propuestas:
		var p: Dictionary = m.catalogo_propuestas[id]
		if not (p["variantes"] as Array).any(func(v: Dictionary) -> bool: return v.has("estaciones_antes")):
			continue
		m.catalogo_propuestas[id] = p.merged({"variantes": p["variantes"].map(func(v: Dictionary) -> Dictionary:
			if not v.has("estaciones_antes"):
				return v
			var x := v.merged({"estaciones": v["estaciones_antes"], "trazado": m.mod.lineas.trazado_comite(String(id), String(v["id"]), v["estaciones_antes"])}, true)
			x.erase("estaciones_antes")
			return x)}, true)
