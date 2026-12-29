class_name EpocaModos
extends RefCounted
## Modos de época (docs/EPOCAS.md «Modos», §FD; dueño, 22-dic-2026: «14 si pero uno decide, asi puedes ganarle al presidente real de la
## epoca y cambiar la historia o poder usar personajes reales muertos y poder vivir su historia y quizas cambiarla»). Para un gobierno de
## data/epocas/ arma lo que ofrece la hoja «Jugar» (HojaInicio) y el texto de lo que vino después; los campos que escribe en la copia del
## escenario los valida y aplica EscenarioModos (viajan en partido.escenario: el replay no lee data/epocas).
## - «Jugar como»: empieza en el gobierno con `jugador` = {partido: el bando del gobernante (gobernante.bando, que resuelve
##   tools/importar_epocas.py), nombre: el gobernante si su nombre es utilizable (gobernante.real)}; si no es utilizable, sin nombre: juegas
##   con el tuyo y la interfaz dice «el gobernante de la época». Sin bando conocido (un gobierno) no se ofrece.
## - «Enfrentar al presidente real»: solo los gobiernos que traen `eleccion` (la fecha de la elección real: los 9 de la transición y, de
##   tools/epocas_elecciones.json, las 8 elecciones de 1932 a 1970; `congreso` es true si en la historia real decidió el Congreso Pleno,
##   en 1946, 1952, 1958 y 1970: la hoja de inicio lo dice, y el juego sigue decidiendo por tu votación contra el umbral). Empieza
##   en la campaña con `rival` = {nombre: el presidente real si es utilizable, si no indice.json › escenario.modos.rival_generico («la
##   candidatura que ganó la elección real»: en 2010-2026 ganó la oposición, así que no se dice «oficialista»); partido: su bando; estilo:
##   rival_historico.presidente_real.estilo, solo si el nombre es utilizable (el estilo describe a la persona)}.
## - `historia_siguiente` (Epoca.a_escenario, en todos los gobiernos): el primer gobierno que empieza cuando este termina (con la
##   tolerancia de escenario.modos.tolerancia_dias para las fechas parciales), su forma de llegar y, si cambia, la época. Si empieza más de
##   tolerancia_dias después y ningún gobierno de la colección cubre el hueco (la Colonia: de 2 a 91 años), la plantilla «historia_salto»
##   dice que entre medio hubo otros gobernantes. Un gobernante siguiente no utilizable (gobernante.real false) se nombra por su período
##   («la presidencia 1994-2000», «siguiente_sin_nombre»), no por su descripción. Las plantillas se traducen en game/ (TextosEpoca).
## Personas reales: solo las que el paquete marca utilizables (fallecidas hace 5 años o más). Determinista: sin azar ni reloj.

const JUGAR_COMO := "jugar_como"
const ENFRENTAR := "enfrentar"


static func _cfg() -> Dictionary:
	return (Epoca.indice().get("escenario", {}) as Dictionary).get("modos", {})


static func partido_gobernante(esc: Dictionary, g: Dictionary) -> String:
	## Id, dentro del escenario, del bando del gobernante ("" si el gobierno no trae bando o el bando no quedó en el escenario).
	var b: Variant = (g.get("gobernante", {}) as Dictionary).get("bando")
	if not (b is String):
		return ""
	var id := Epoca._id(Epoca.PREFIJO + String(b), {}, Epoca.indice().get("escenario", {}))
	for p in (esc.get("partidos", {}) as Dictionary).get("agregar", []):
		if String(p.get("id", "")) == id:
			return id
	return ""


static func _nombre_partido(esc: Dictionary, pid: String) -> String:
	for p in (esc.get("partidos", {}) as Dictionary).get("agregar", []):
		if String(p.get("id", "")) == pid:
			return String(p.get("nombre", ""))
	return ""


static func info(datos: Dictionary, epoca: Dictionary, gob_id: String, esc: Dictionary) -> Dictionary:
	## Modos que ofrece el gobierno `gob_id` para su escenario `esc` (el de Epoca.a_escenario): {jugar_como: {nombre ("" si no es
	## utilizable), partido, partido_nombre} o {}, enfrentar: {nombre, real, partido, partido_nombre (o `eleccion.candidatura`), candidatura, congreso, estilo} o {}}.
	var out := {JUGAR_COMO: {}, ENFRENTAR: {}}
	var g := Epoca.gobierno(epoca, gob_id)
	var pid := partido_gobernante(esc, g)
	if g.is_empty() or pid == "":
		return out
	var r := Escenario.reglas(datos)
	var gob: Dictionary = g["gobernante"]
	var real := bool(gob.get("real", false))
	var pn := _nombre_partido(esc, pid)
	out[JUGAR_COMO] = {"nombre": Epoca._texto(String(gob["nombre"]), int(r.get("max_alias", 0)), r) if real else "", "partido": pid, "partido_nombre": pn}
	if not (g.get("eleccion") is Dictionary) or String((g["eleccion"] as Dictionary).get("fecha", "")) == "":
		return out
	var pr: Variant = (g.get("rival_historico", {}) as Dictionary).get("presidente_real")
	var prd: Dictionary = pr if pr is Dictionary else {}
	var real_pr := real and bool(prd.get("real", false))
	var cand: Variant = (g["eleccion"] as Dictionary).get("candidatura")  # 1958: Alessandri fue independiente, no militante de su bando
	out[ENFRENTAR] = {"nombre": Epoca._texto(String(prd.get("nombre", "")) if real_pr else String(_cfg().get("rival_generico", "")), int(r.get("max_alias", 0)), r),
		"real": real_pr, "partido": pid, "partido_nombre": String(cand) if cand is String and String(cand) != "" else pn, "candidatura": String(cand) if cand is String else "", "congreso": (g["eleccion"] as Dictionary).get("congreso_pleno") is Dictionary,
		"estilo": Epoca._texto(sin_notas(String(prd.get("estilo", ""))), int(r.get("max_texto_evento", 0)), r) if real_pr else ""}  # sin nombre, sin su estilo
	return out


static func sin_notas(t: String) -> String:
	## El estilo sin las oraciones que son notas del dataset sobre la regla de personas («Murió en 2024: utilizable desde 2029.»): nunca
	## llegan a un escenario. tools/importar_epocas.py ya las quita (epocas_comun.sin_notas) y --verificar lo exige; esto es el respaldo.
	var quedan: Array[String] = []
	for o in t.strip_edges().split(". ", false):
		var bajo := o.to_lower()
		if not bajo.contains("utilizable") and not bajo.contains("murió en"):
			quedan.append(o)
	var out := ". ".join(quedan).strip_edges()
	return out + "." if out != "" and not out.ends_with(".") and t.strip_edges().ends_with(".") else out


static func con_modo(esc: Dictionary, modo: String, inf: Dictionary) -> Dictionary:
	## Copia del escenario con el modo elegido: «jugar_como» empieza en el gobierno con `jugador`; «enfrentar» empieza en la campaña (sin
	## bancada propia) con `rival`. Otro modo, o uno que el gobierno no ofrece, devuelve la copia tal cual.
	var c := esc.duplicate(true)
	var m: Dictionary = inf.get(modo, {})
	if m.is_empty():
		return c
	if modo == JUGAR_COMO:
		c["inicio"] = "gobierno"
		var j := {"partido": String(m["partido"])}
		if String(m.get("nombre", "")) != "":
			j["nombre"] = String(m["nombre"])
		c[EscenarioModos.JUGADOR] = j
	elif modo == ENFRENTAR:
		c.erase("inicio")
		c.erase("bancada_propia")
		var rv := {"nombre": String(m["nombre"]), "partido": String(m["partido"])}
		if String(m.get("estilo", "")) != "":
			rv["estilo"] = String(m["estilo"])
		if String(m.get("candidatura", "")) != "":
			rv["cargo"] = String(m["candidatura"])  # en los debates, cómo se presentó en vez del nombre de su bando (EscenarioModos.leyes)
		c[EscenarioModos.RIVAL] = rv
	return c


static func historia_siguiente(datos: Dictionary, epoca: Dictionary, g: Dictionary) -> String:
	## Lo que vino después en la historia real, como texto para el escenario ("" sin un gobierno siguiente ni «en curso»).
	var cfg := _cfg()
	var ce: Dictionary = (Epoca.indice().get("escenario", {}) as Dictionary).get("eventos", {})
	var r := Escenario.reglas(datos)
	if bool(g.get("en_curso", false)):
		return Epoca._texto(String(cfg.get("historia_en_curso", "")), int(r.get("max_historia_siguiente", 0)), r)
	var tol := int(cfg.get("tolerancia_dias", 0))
	var fin := EpocaEventos._dias(String(g["hasta"]), ce)
	var s := siguiente(g)
	if s.is_empty():
		return ""
	var sig: Dictionary = s["gobierno"]
	var ep_sig: Dictionary = s["epoca"]
	var dia_sig := int(s["dia"])
	var gs := Epoca.gobierno(Epoca.cargar(String(ep_sig["id"])), String(sig["id"]))
	var como: Dictionary = cfg.get("como_llego", {})
	var t := String(cfg.get("historia_salto" if _hueco(fin, dia_sig, tol, ce) else "historia", "")).format({"siguiente": _siguiente(cfg, sig, gs),
		"como": String(como.get(String(gs.get("como_llego", "")), cfg.get("como_llego_otro", "")))})
	if String(ep_sig["id"]) != String(epoca.get("id", "")):
		t += String(cfg.get("historia_otra_epoca", "")).format({"epoca": String(ep_sig.get("titulo", ""))})
	return Epoca._texto(t, int(r.get("max_historia_siguiente", 0)), r)


static func siguiente(g: Dictionary) -> Dictionary:
	## El primer gobierno del índice que empieza cuando `g` termina (con la tolerancia de escenario.modos.tolerancia_dias):
	## {gobierno: su entrada del índice, epoca: la entrada de su época, dia}; {} sin uno (el gobierno en curso, el último de la colección).
	## Lo usan el texto de lo que vino después y «Jugar el gobierno siguiente» de la pantalla final: siempre el mismo gobierno.
	if bool(g.get("en_curso", false)) or not g.has("desde") or not g.has("hasta"):
		return {}
	var ce: Dictionary = (Epoca.indice().get("escenario", {}) as Dictionary).get("eventos", {})
	var tol := int(_cfg().get("tolerancia_dias", 0))
	var desde := EpocaEventos._dias(String(g["desde"]), ce)
	var fin := EpocaEventos._dias(String(g["hasta"]), ce)
	var out := {}
	for e in Epoca.indice().get("epocas", []):
		for x in e.get("gobiernos", []):
			var d := EpocaEventos._dias(String(x["desde"]), ce)
			if d > desde and d >= fin - tol and (out.is_empty() or d < int(out["dia"])):
				out = {"gobierno": x, "epoca": e, "dia": d}
	return out


static func gobierno_siguiente(gob_id: String) -> String:
	## Id del gobierno que sigue a `gob_id` en la historia real (siguiente); "" si no hay (hoy) o `gob_id` no es de las épocas.
	if gob_id == "":
		return ""
	var s := siguiente(Epoca.gobierno(Epoca.epoca_de(gob_id), gob_id))
	return "" if s.is_empty() else String((s["gobierno"] as Dictionary).get("id", ""))


static func _siguiente(cfg: Dictionary, x: Dictionary, gs: Dictionary) -> String:
	## «el gobierno de Patricio Aylwin Azócar, desde 1990» o, si su nombre no es utilizable (gobernante.real), «la presidencia 1994-2000».
	var d := String(x["desde"]).left(4)
	var h := String(x.get("hasta", "")).left(4)
	if bool((gs.get("gobernante", {}) as Dictionary).get("real", false)):
		return String(cfg.get("siguiente", "")).format({"gobernante": String(x["gobernante"]), "anio": d})
	return String(cfg.get("siguiente_sin_nombre", "")).format({"periodo": d if h == "" or h == d else d + "-" + h})


static func _hueco(fin: int, dia_sig: int, tol: int, ce: Dictionary) -> bool:
	## true si el gobierno siguiente empieza más de `tol` días después de `fin` y ningún gobierno de la colección cubre ese tiempo (el
	## plebiscito de 1988 termina en noviembre, pero el gobierno de 1985-1990 sigue hasta marzo de 1990: no es un hueco).
	if dia_sig - fin <= tol:
		return false
	for e in Epoca.indice().get("epocas", []):
		for x in e.get("gobiernos", []):
			if EpocaEventos._dias(String(x["desde"]), ce) <= fin and EpocaEventos._dias(String(x["hasta"]), ce) >= dia_sig - tol:
				return false
	return true


static func gobierno_del_escenario(esc_id: String) -> String:
	## Id del gobierno de las épocas cuyo escenario (Epoca.a_escenario) lleva el id `esc_id`; "" si ninguno (un escenario de la comunidad,
	## una copia con otro id o un id inventado). Para lo que solo vale en una época real: logros de los modos y la nota de la ficha.
	var cfg: Dictionary = Epoca.indice().get("escenario", {})
	if esc_id == "" or not esc_id.begins_with(Epoca.PREFIJO):
		return ""
	for e in Epoca.indice().get("epocas", []):
		for x in e.get("gobiernos", []):
			if Epoca._id(Epoca.PREFIJO + String(x["id"]).trim_prefix("gob_"), {}, cfg) == esc_id:
				return String(x["id"])
	return ""


static func de_epoca(esc: Variant) -> bool:
	## true si `esc` es el escenario de un gobierno de las épocas (por su id: gobierno_del_escenario).
	return Escenario.hay(esc) and gobierno_del_escenario(Escenario._s((esc as Dictionary).get("id"))) != ""
