class_name CarreraFamilia
extends RefCounted
## Tu familia en el modo «Carrera desde cero» (docs/DECISIONES.md § «La familia de tu Carrera llega a La Moneda»): quiénes son (nombres
## ficticios fijos para la semilla, con Huella.fnv32: no consumen ningún sorteo) y en qué está cada uno. `st.familia` = {pareja, hijo, ex,
## padres}: pareja, hijo y ex son {} o {nombre, fem} (el hijo o la hija, además, «t»: el semestre en que nació); padres, "", «contigo» o
## «residencia». La escribe la clave «familia» de cada opción de data/carrera_vida.json › eventos: pareja, hijo, hijo_antes (ya había nacido:
## vidas de antes de esta regla), separacion, padres_contigo, padres_residencia y al_dia. Tras separarte, la marca «familia» sigue: la hija o el
## hijo sigue a tu cargo (a la separación solo se llega con uno); quien deja de estar es la pareja.
## «reglas» (inicio.reglas) separa las vidas nuevas de las guardadas antes: los eventos y las condiciones nuevas solo valen desde REGLAS,
## así un guardado viejo sortea lo mismo que ayer y se reproduce entero. No sabe nada del género de quien juega. Cifras en data › familia.

const REGLAS := 2  # 1: vidas guardadas antes del 29-dic-2026 (sin la clave); 2: eventos nuevos y condición de edad de la hija o el hijo
const ROLES: Array[String] = ["pareja", "hijo", "madre", "amistad"]  # orden en que se reparten los nombres, sin repetir


static func estado_inicial() -> Dictionary:
	## `st.familia` de una vida nueva.
	return {"pareja": {}, "hijo": {}, "ex": {}, "padres": ""}


static func reglas(v: CarreraVida) -> int:
	## Con qué reglas se sortean los eventos de esta vida.
	return int(v.inicio.get("reglas", 1))


static func persona(v: CarreraVida, rol: String) -> Dictionary:
	## {nombre, fem} de un rol (pareja, hijo, madre o amistad) para esta semilla, exista ya o no. La madre es siempre mujer; el resto, según
	## la semilla y sin mirar nada de quien juega.
	var f: Dictionary = v.cat["familia"]
	var usados: Array[String] = []
	var out := {}
	for r in ROLES:
		var fem := r == "madre" or Huella.fnv32("%d|familia|%s|genero" % [v.semilla, r]) / 16 % 2 == 0
		var lista: Array = f["nombres_madre"] if r == "madre" else (f["nombres_fem"] if fem else f["nombres_masc"])
		var i := Huella.fnv32("%d|familia|%s" % [v.semilla, r]) % lista.size()
		while usados.has(String(lista[i])):
			i = (i + 1) % lista.size()
		usados.append(String(lista[i]))
		if r == rol:
			out = {"nombre": String(lista[i]), "fem": fem}
			break
	return out


static func nombres(v: CarreraVida) -> Dictionary:
	## {pareja}, {hijo} y {madre} para los textos: los guardados en el estado; si aún no están, los que tocarían.
	var fam: Dictionary = v.st.get("familia", {})
	var out := {}
	for rol in ["pareja", "hijo", "madre"]:
		var p: Dictionary = fam.get(rol, {})
		if p.is_empty() and rol == "pareja":
			p = fam.get("ex", {})
		out[rol] = String(_o(p, v, rol)["nombre"])
	return out


static func edad_hijo(v: CarreraVida) -> int:
	## Años de tu hija o hijo (-1 si no hay).
	var h: Dictionary = v.st["familia"]["hijo"]
	return -1 if h.is_empty() else (int(v.st["t"]) - int(h["t"])) / int(v.cat["semestres_por_anio"])


static func cumple(v: CarreraVida, c: Dictionary) -> bool:
	## Condiciones «hijo_edad_min» y «hijo_edad_max» de un evento (vidas con las reglas de antes: no se mira, sortean lo mismo que siempre).
	return reglas(v) < REGLAS or (edad_hijo(v) >= int(c["hijo_edad_min"]) and edad_hijo(v) <= int(c.get("hijo_edad_max", edad_hijo(v))))


static func al_decidir(v: CarreraVida, que: String, t: int) -> void:
	## Lo que una decisión del semestre `t` cambia en tu familia (clave «familia» de la opción).
	var f: Dictionary = v.st["familia"]
	match que:
		"pareja":
			f["pareja"] = persona(v, "pareja")
		"hijo", "hijo_antes":
			if (f["hijo"] as Dictionary).is_empty():
				f["hijo"] = persona(v, "hijo")
				f["hijo"]["t"] = t - (int(v.cat["familia"]["edad_hijo_antes"]) * int(v.cat["semestres_por_anio"]) if que == "hijo_antes" else 0)
		"separacion":
			f["ex"] = f["pareja"]
			f["pareja"] = {}
		"padres_contigo", "padres_residencia":
			f["padres"] = que.trim_prefix("padres_")
		"al_dia":  # cumpliste en casa: tampoco quedan las ausencias
			(v.st["flags"] as Array).erase("ausente")


static func valida(f: Variant) -> bool:
	## ¿`f` tiene la forma de st.familia? Una copia dañada se rehace desde «Tu historia» (CarreraMoneda.armar).
	if not (f is Dictionary) or not ["", "contigo", "residencia"].has(f.get("padres")):
		return false
	for r in ["pareja", "hijo", "ex", "madre"]:
		var p: Variant = f.get(r, {} if r == "madre" else null)
		if not (p is Dictionary) or not ((p as Dictionary).is_empty() or (p.get("nombre") is String and p.get("fem") is bool)):
			return false
	var h: Dictionary = f["hijo"]
	return h.is_empty() or h.get("t") is int or h.get("t") is float


static func de_siempre(v: CarreraVida, t0: int) -> void:
	## Gobernaste sin haber jugado la Carrera: al volver a tu vida sigue la familia que te esperaba en La Moneda (data › familia › de_siempre),
	## y ya no puedes formarla de nuevo. Vidas guardadas antes de esta regla: nada, se reproducen igual. `t0`: semestre en que asumiste.
	if reglas(v) < REGLAS:
		return
	var d: Dictionary = v.cat["familia"]["de_siempre"]
	var f := estado_inicial()
	for rol in d:
		f[rol] = _limpia(d[rol])
	f["hijo"]["t"] = t0 - int(d["hijo"]["edad"]) * int(v.cat["semestres_por_anio"])
	v.st["familia"] = f
	v.st["flags"].append("familia")
	v.st["vistos"].append_array(["pareja", "hijo"])


static func rehacer(v: CarreraVida) -> void:
	## Arma `st.familia` desde «Tu historia»: para una vida que vuelve de La Moneda y se copió antes de que existiera esta clave.
	v.st["familia"] = estado_inicial()
	for h in v.st["historia"]:
		if String(h["k"]) != "evento":
			continue
		var ops: Array = v.evento(String(h["a"])).get("opciones", [])
		if int(h["b"]) < ops.size():
			al_decidir(v, String(ops[int(h["b"])].get("familia", "")), int(h["t"]))


static func herencia(v: CarreraVida) -> Dictionary:
	## Lo que va a partido.vida.familia al inscribir la candidatura presidencial: {roles: {pareja, hijo, madre, amistad: {nombre, fem[, edad]}},
	## separado, padres, tensa}. Sin pareja, te acompaña una amistad de siempre; la madre está mientras tu edad lo hace creíble; los padres,
	## «contigo» o «residencia» solo si ella está. `tensa`: 2 si prometiste en casa y seguiste igual, 1 si sigues ausente, 0 si no.
	var f: Dictionary = v.st["familia"]
	var c: Dictionary = v.cat["familia"]
	var flags: Array = v.st["flags"]
	var roles := {}
	if not (f["pareja"] as Dictionary).is_empty():
		roles["pareja"] = _limpia(f["pareja"])
	if not (f["hijo"] as Dictionary).is_empty():
		roles["hijo"] = _limpia(f["hijo"])
		roles["hijo"]["edad"] = maxi(0, edad_hijo(v))
	var con_madre := v.edad() <= int(c["madre_edad_max" if String(f["padres"]) == "" else "madre_edad_max_cuidas"])
	if con_madre:
		roles["madre"] = _limpia(_o(f.get("madre", {}), v, "madre"))
	if not roles.has("pareja"):
		roles["amistad"] = _limpia(persona(v, "amistad"))
	return {"roles": roles, "separado": not (f["ex"] as Dictionary).is_empty(), "padres": String(f["padres"]) if con_madre else "",
		"tensa": 0 if not flags.has("familia") else (2 if flags.has("familia_tensa") else (1 if flags.has("ausente") else 0))}


static func _o(p: Dictionary, v: CarreraVida, rol: String) -> Dictionary:
	return persona(v, rol) if p.is_empty() else p


static func _limpia(p: Dictionary) -> Dictionary:
	return {"nombre": String(p["nombre"]), "fem": bool(p["fem"])}
