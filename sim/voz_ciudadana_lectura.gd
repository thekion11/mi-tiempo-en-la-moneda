class_name VozCiudadanaLectura
extends RefCounted
## Consultas sobre las cartas ciudadanas (docs/DECISIONES.md §VC) para otras partes del juego: qué carta cumple un compromiso, qué carta te
## contradice, qué lugares llevan un nombre tuyo y qué contradicciones puede cobrar un debate. Solo lee el estado de VozCiudadana.


static func sirve(m: MotorTurno, jugada: Dictionary, region_pedida: String) -> bool:
	## ¿Esta carta jugada llega al vecino que la pidió? Las nacionales, siempre; las regionales, solo si las jugaste en su región.
	var ca: Dictionary = m._cartas_por_id.get(String(jugada["id"]), {})
	var reg := String(jugada.get("region", ""))
	return reg == "" or reg == region_pedida or not (ca.get("efectos", []) as Array).any(func(e: Dictionary) -> bool: return String(e.get("alcance", "")) == "regional")


static func a_la_vista(m: MotorTurno, f: Dictionary) -> bool:
	## ¿Puede llegar esta carta? Las que piden un tramo de la vitrina, solo con esa área en ese tramo (docs/VITRINA.md).
	## «vitrina» ({area, tramos}): los vecinos reclaman por la cancha cuando el deporte está olvidado (registro del 29-dic, punto 49). Sin la
	## sección de la vitrina en los datos, esas cartas no llegan.
	var v: Dictionary = f.get("vitrina", {})
	if v.is_empty():
		return true
	var vi := m.mod.vitrina
	return vi.hay() and (v["tramos"] as Array).has(String(vi.tramo(vi.nivel(String(v["area"]))).get("id", "")))


static func contra(m: MotorTurno, carta_id: String) -> int:
	## Semanas desde que dijiste en público lo contrario de lo que hace esta carta; -1 si no te contradice.
	if m.estado.etapa != "gobierno" or not m.mod.ciudadanos.activo():
		return -1
	for o in m.mod.ciudadanos.opiniones():
		if String(o["p"]) == "contra" and (o["datos"]["cartas_a_favor"] as Array).has(carta_id):
			return int(o["hace"])
	return -1


static func nombres(m: MotorTurno, region: String = "") -> Array[Dictionary]:
	## Los lugares con el nombre que propusiste o votaron los vecinos: todos o los de una región.
	var res: Array[Dictionary] = []
	for x in (m.estado.extra.get(VozCiudadana.MODULO, {}) as Dictionary).get("nom", []):
		if region == "" or String(m.mod.ciudadanos.ficha("nombres", String(x["id"])).get("region", "")) == region:
			res.append(x)
	return res


static func contradicciones(m: MotorTurno) -> Array[Dictionary]:
	## Las veces que hiciste lo contrario de lo que habías dicho en este gobierno: [{titulo, dicho, hace, turno}].
	var res: Array[Dictionary] = []
	var reg := m.estado.registro_acciones
	for i in m.mod.reg_idx.posiciones(reg, VozCiudadana.MODULO):
		var d: Dictionary = reg[i]["detalle"]
		if String(d["fase"]) == "contradiccion":
			var f := m.mod.ciudadanos.ficha("contingencias", String(d["id"]))
			res.append({"titulo": String(f["titulo"]), "dicho": String(f["posturas"]["contra"]["texto"]).trim_prefix("«").trim_suffix("»"), "hace": int(d["k"]), "turno": int(reg[i]["turno"])})
	return res
