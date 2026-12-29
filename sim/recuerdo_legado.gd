class_name RecuerdoLegado
extends RefCounted
## «Recuerdo de otro gobierno» (PR-11, U9; docs/DECISIONES.md, «Un recuerdo de otro gobierno al empezar»): al fundar una partida nueva se
## puede elegir, si se quiere, uno de los gobiernos que ya terminaste en este aparato. Sube un poco la aprobación con que parte la partida,
## según el tramo que dejó (data/leyes.json › recuerdo_legado › bono), una sola vez: no entra en la base del partido, así que las campañas
## siguientes no lo suman. Viaja en partido.recuerdo = {nombre, tramo}; sin la clave no cambia nada. Es uno solo y vale por el tramo de ese
## gobierno, no por los recuerdos que él mismo trajo: no se acumula. No vale en el desafío, el modo historia, los escenarios (épocas
## incluidas) ni en una partida que viene de la Carrera, que ya trae su propio legado: ahí se ignora.

const CLAVE := "recuerdo"
const LARGO_NOMBRE := 40
const AJENAS := ["desafio", "historia", "escenario", "previo", "vida"]  # claves del partido de las partidas donde no vale


static func permitido(partido: Dictionary) -> bool:
	## ¿Es una partida normal, donde el recuerdo vale? (Una clave vacía o nula no cuenta.)
	return AJENAS.all(func(k: String) -> bool:
		var v: Variant = partido.get(k)
		return v == null or ((v is Dictionary or v is Array) and v.is_empty()))


static func forma_valida(r: Variant) -> bool:
	## ¿{nombre, tramo} con textos cortos y nada más? (ValidarGuardado: otra forma descarta el archivo antes de tocar el motor.)
	if not (r is Dictionary) or (r as Dictionary).size() != 2 or not (r.get("nombre") is String) or not (r.get("tramo") is String):
		return false
	var n := String(r["nombre"])
	return n != "" and n.length() <= LARGO_NOMBRE and n == MotorCartas.limpiar_nombre(n, LARGO_NOMBRE) and String(r["tramo"]).length() <= LARGO_NOMBRE


static func bono_tramo(tramo: String, leyes: Dictionary) -> float:
	## Puntos de aprobación que da el recuerdo de un gobierno de ese tramo (0 si el tramo no se ofrece: «caido» o desconocido).
	return float((leyes.get("recuerdo_legado", {}) as Dictionary).get("bono", {}).get(tramo, 0.0))


static func bono(partido: Dictionary, leyes: Dictionary) -> float:
	## Puntos que suma el partido al empezar la partida: 0 sin recuerdo, con uno de otra forma o donde no vale.
	if not partido.has(CLAVE) or not forma_valida(partido[CLAVE]) or not permitido(partido):
		return 0.0
	return bono_tramo(String(partido[CLAVE]["tramo"]), leyes)


static func sin(partido: Dictionary) -> Dictionary:
	## El partido sin el recuerdo (el mismo si no trae): «Partida rápida (como la última)» no lo repite, porque se elige cada vez.
	if not partido.has(CLAVE):
		return partido
	var p := partido.duplicate()
	p.erase(CLAVE)
	return p


static func ficha(m: MotorTurno) -> Dictionary:
	## Lo que se anota en el aparato al terminar un gobierno: {nombre, tramo, puntaje, clave}. {} si no fue un gobierno completo de una partida
	## tuya: uno que cayó no se ofrece (nadie elegiría una desventaja) y el desafío, el modo historia y los escenarios empiezan con ventajas
	## o condiciones prestadas. Un gobierno que viene de la Carrera sí se anota.
	var e := m.estado
	if e.etapa != "fin_mandato" or m.mod.trucos.con_trucos() or not permitido({"desafio": e.partido.get("desafio"), "historia": e.partido.get("historia"), "escenario": e.partido.get("escenario")}):
		return {}
	var puntaje := int(e.resultado_final.get("puntaje", 0))
	var t := LegadoCarrera.tramo({"resultado": e.etapa, "puntaje": puntaje}, m.catalogo_leyes["legado_carrera"])
	var pj: Variant = e.partido.get("personaje")
	var nombre := MotorCartas.limpiar_nombre(String(pj.get("nombre", "")) if pj is Dictionary else "", LARGO_NOMBRE)
	if nombre == "":  # sin personaje: el nombre del partido
		nombre = MotorCartas.limpiar_nombre(String(e.partido.get("nombre", "")), LARGO_NOMBRE)
	if nombre == "" or is_zero_approx(bono_tramo(String(t.get("id", "")), m.catalogo_leyes)):
		return {}
	return {"nombre": nombre, "tramo": String(t["id"]), "puntaje": puntaje, "clave": "%d:%d" % [e.semilla, e.ciclo]}


static func ofrecidos(gobiernos: Variant, leyes: Dictionary) -> Array[Dictionary]:
	## De lo anotado en el aparato (un archivo que se puede dañar), los de mejor puntaje hasta max_opciones; a igual puntaje, el más reciente.
	var res: Array[Dictionary] = []
	var cfg: Dictionary = leyes.get("recuerdo_legado", {})
	if cfg.is_empty() or not (gobiernos is Array):
		return res
	for i in range((gobiernos as Array).size() - 1, -1, -1):
		var g: Variant = gobiernos[i]
		if not (g is Dictionary) or not forma_valida({"nombre": g.get("nombre"), "tramo": g.get("tramo")}) or not (g.get("clave") is String) \
				or not (g.get("puntaje") is int or g.get("puntaje") is float) or is_zero_approx(bono_tramo(String(g["tramo"]), leyes)):
			continue
		var j := 0
		while j < res.size() and int(res[j]["puntaje"]) >= int(g["puntaje"]):
			j += 1
		res.insert(j, {"nombre": String(g["nombre"]), "tramo": String(g["tramo"]), "puntaje": int(g["puntaje"]), "clave": String(g["clave"])})
	return res.slice(0, int(cfg["max_opciones"]))
