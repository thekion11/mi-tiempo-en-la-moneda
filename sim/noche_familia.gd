class_name NocheFamilia
extends RefCounted
## Quién te espera de noche en La Moneda (NocheMoneda): si la partida viene del modo «Carrera desde cero», la familia que formaste allá
## (partido.vida.familia, CarreraFamilia.herencia: pareja, hija o hijo con su edad, madre y, sin pareja, una amistad de siempre); si no,
## la de siempre (pareja, hijo y madre de data/lineas_personajes.json › noche › nombres), con las mismas escenas y cifras. También dice con
## qué cercanía empieza cada uno y si se cumplen las condiciones de familia de una escena. Solo lectura del partido: no hay estado nuevo.
## Cifras en leyes.json › noche_moneda › familia › carrera.

const SIEMPRE: Array[String] = ["pareja", "hijo", "madre"]
const ORDEN: Array[String] = ["pareja", "hijo", "madre", "amistad"]
const _NADA := {}


static func de(m: MotorTurno) -> Dictionary:
	## La familia que llegó de la Carrera ({} si la partida no viene de una, o viene de un guardado de antes).
	return (m.estado.partido.get("vida", _NADA) as Dictionary).get("familia", _NADA)


static func roles(m: MotorTurno) -> Array[String]:
	## Los roles que existen en esta partida, en orden fijo.
	var f := de(m)
	if f.is_empty():
		return SIEMPRE
	return ORDEN.filter(func(r: String) -> bool: return (f["roles"] as Dictionary).has(r))


static func persona(m: MotorTurno, rol: String) -> Dictionary:
	## {nombre, fem[, edad]} de un rol que llegó de la Carrera ({} si no).
	return (de(m).get("roles", _NADA) as Dictionary).get(rol, _NADA)


static func inicial(m: MotorTurno, c: Dictionary) -> Dictionary:
	## Cercanía con que empieza cada rol: la de siempre, o la de la Carrera según cómo quedó tu casa y si tus padres viven contigo.
	var ini: Dictionary = c["familia"]["inicial"]
	var f := de(m)
	if f.is_empty() or not (c["familia"] as Dictionary).has("carrera"):
		return ini.duplicate()
	var k: Dictionary = c["familia"]["carrera"]
	var out := {}
	for r in roles(m):
		var x := float(ini.get(r, k["amistad"]))
		if r == "pareja" or r == "hijo":
			x += float(k["tensa"][int(f["tensa"])])
		elif r == "madre" and String(f["padres"]) == "contigo":
			x += float(k["padres_contigo"])
		out[r] = clampf(x, 0.0, 100.0)
	return out


static func edad_hijo(m: MotorTurno, sem: int, c: Dictionary) -> int:
	## Años de tu hija o hijo en la semana `sem` de la carrera presidencial (-1 si no hay o no se sabe).
	var h := persona(m, "hijo")
	return -1 if h.is_empty() else int(h["edad"]) + sem / int(c["umbrales"]["semanas_anio"])


static func cumple(m: MotorTurno, cond: String, sem: int, c: Dictionary) -> bool:
	## Condiciones de familia de una escena. Sin Carrera, las que solo descartan casos de la Carrera («hijo_edad», «madre_aparte»,
	## «madre_casa») se cumplen siempre, y las que piden uno («hijo_edad_de», «separado», «padres_contigo»), nunca.
	var f := de(m)
	var p := cond.split(":")
	match p[0]:
		"hijo_edad", "hijo_edad_de":
			if f.is_empty():
				return p[0] == "hijo_edad"
			var e := edad_hijo(m, sem, c)
			return e >= int(p[1]) and e <= int(p[2])
		"madre_aparte":
			return f.is_empty() or String(f["padres"]) != "contigo"
		"madre_casa":
			return f.is_empty() or String(f["padres"]) == ""
		"padres_contigo":
			return not f.is_empty() and String(f["padres"]) == "contigo"
		"separado":
			return not f.is_empty() and bool(f["separado"])
	return false


static func en_publico(m: MotorTurno, rol: String, sem: int, c: Dictionary) -> bool:
	## ¿Ese rol puede salir en las escenas que valen para cualquiera de la familia (la revista, la once)? Una hija o un hijo chico, no.
	if de(m).is_empty():
		return true
	if rol == "madre":
		return String(de(m)["padres"]) != "residencia"  # esas escenas son en tu casa
	if rol != "hijo":
		return true
	var k: Dictionary = (c["familia"] as Dictionary).get("carrera", _NADA)  # sin eso, una partida empezada antes: el hijo es de siempre
	return k.is_empty() or edad_hijo(m, sem, c) >= int(k["hijo_publico_edad"])
