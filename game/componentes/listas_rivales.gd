class_name ListasRivales
extends RefCounted
## §R13: nombres de las listas rivales de la elección parlamentaria con los partidos de la partida (antes «Lista rival A, B y C»). Los
## partidos que no son tuyos se agrupan por bloque ideológico (eje económico) y cada bloque rival forma una lista que lleva la sigla de su
## partido más grande en ideas y su bloque: «Lista FTO y aliados (derecha)». La lista A es el bloque más lejano a ti (la oposición
## principal), la B el siguiente y la C el más cercano; si faltan bloques, independientes. Solo presentación: el reparto de escaños no cambia.

const BLOQUES := [[-1.01, -0.33, "izquierda"], [-0.33, -0.1, "centroizquierda"], [-0.1, 0.1, "centro"], [0.1, 0.33, "centroderecha"], [0.33, 1.01, "derecha"]]


static func bloque(eco: float) -> String:
	for b in BLOQUES:
		if eco >= float(b[0]) and eco < float(b[1]):
			return String(b[2])
	return "centro"


static func nombres(motor: MotorTurno) -> Array[String]:
	## [Tu lista, lista A, lista B, lista C] con nombre e ideología de la partida.
	var p := motor.estado.partido
	var mi_eco := float(p.get("eje_eco", 0.0))
	var mio := bloque(mi_eco)
	var base := String(p.get("partido_base", ""))
	var por_bloque := {}  # bloque -> [sigla, distancia al centro del bloque]
	var ids: Array = motor.coalicion.partidos.keys()
	ids.sort()
	for id in ids:
		var q: Dictionary = motor.coalicion.partidos[id]
		if String(id) == base:
			continue
		var eco := float((q.get("ideologia", {}) as Dictionary).get("eco", 0.0))
		var b := bloque(eco)
		if b == mio:
			continue
		var cand: Array = por_bloque.get(b, [])
		if cand.is_empty() or absf(eco) > float(cand[1]):  # la sigla del partido más definido del bloque
			por_bloque[b] = [String(q.get("sigla", id)), absf(eco), eco]
	var orden: Array = por_bloque.keys()
	orden.sort_custom(func(a: String, b: String) -> bool:
		var da := absf(float(por_bloque[a][2]) - mi_eco)
		var db := absf(float(por_bloque[b][2]) - mi_eco)
		return da > db if not is_equal_approx(da, db) else a < b)
	var res: Array[String] = [Idioma.t("Tu lista")]
	for b in orden.slice(0, 3):
		res.append(Idioma.t("Lista %s y aliados (%s)") % [String(por_bloque[b][0]), Idioma.t(String(b))])
	while res.size() < 4:
		res.append(Idioma.t("Independientes"))
	return res
