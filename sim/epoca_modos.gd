class_name EpocaModos
extends RefCounted
## Modos de época (docs/EPOCAS.md «Modos», §FD; dueño, 22-dic-2026: «14 si pero uno decide, asi puedes ganarle al presidente real de la
## epoca y cambiar la historia o poder usar personajes reales muertos y poder vivir su historia y quizas cambiarla»). Para un gobierno de
## data/epocas/ arma lo que ofrece la hoja «Jugar» (HojaInicio) y el texto de lo que vino después; los campos que escribe en la copia del
## escenario los valida y aplica EscenarioModos (viajan en partido.escenario: el replay no lee data/epocas).
## - «Jugar como»: empieza en el gobierno con `jugador` = {partido: el bando del gobernante (gobernante.bando, que resuelve
##   tools/importar_epocas.py), nombre: el gobernante si su nombre es utilizable (gobernante.real)}; si no es utilizable, sin nombre: juegas
##   con el tuyo y la interfaz dice «el gobernante de la época». Sin bando conocido (un gobierno) no se ofrece.
## - «Enfrentar al presidente real»: solo los gobiernos que traen `eleccion` (la fecha de la elección real: los 9 de la transición). Empieza
##   en la campaña con `rival` = {nombre: el presidente real si es utilizable, si no indice.json › escenario.modos.rival_generico; partido:
##   su bando; estilo: rival_historico.presidente_real.estilo}.
## - `historia_siguiente` (Epoca.a_escenario, en todos los gobiernos): el primer gobierno que empieza cuando este termina (con la
##   tolerancia de escenario.modos.tolerancia_dias para las fechas parciales), su forma de llegar y, si cambia, la época.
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
	## utilizable), partido, partido_nombre} o {}, enfrentar: {nombre, real, partido, partido_nombre, estilo} o {}}.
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
	out[ENFRENTAR] = {"nombre": Epoca._texto(String(prd.get("nombre", "")) if real_pr else String(_cfg().get("rival_generico", "")), int(r.get("max_alias", 0)), r),
		"real": real_pr, "partido": pid, "partido_nombre": pn, "estilo": Epoca._texto(sin_notas(String(prd.get("estilo", ""))), int(r.get("max_texto_evento", 0)), r)}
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
		c[EscenarioModos.RIVAL] = rv
	return c


static func historia_siguiente(datos: Dictionary, epoca: Dictionary, g: Dictionary) -> String:
	## Lo que vino después en la historia real, como texto para el escenario ("" sin un gobierno siguiente ni «en curso»).
	var cfg := _cfg()
	var ce: Dictionary = (Epoca.indice().get("escenario", {}) as Dictionary).get("eventos", {})
	var r := Escenario.reglas(datos)
	if bool(g.get("en_curso", false)):
		return Epoca._texto(String(cfg.get("historia_en_curso", "")), int(r.get("max_historia_siguiente", 0)), r)
	var desde := EpocaEventos._dias(String(g["desde"]), ce)
	var hasta := EpocaEventos._dias(String(g["hasta"]), ce) - int(cfg.get("tolerancia_dias", 0))
	var sig := {}
	var ep_sig := {}
	var dia_sig := 0
	for e in Epoca.indice().get("epocas", []):
		for x in e.get("gobiernos", []):
			var d := EpocaEventos._dias(String(x["desde"]), ce)
			if d > desde and d >= hasta and (sig.is_empty() or d < dia_sig):
				sig = x
				ep_sig = e
				dia_sig = d
	if sig.is_empty():
		return ""
	var gs := Epoca.gobierno(Epoca.cargar(String(ep_sig["id"])), String(sig["id"]))
	var como: Dictionary = cfg.get("como_llego", {})
	var t := String(cfg.get("historia", "")).format({"gobernante": String(sig["gobernante"]), "anio": String(sig["desde"]).left(4),
		"como": String(como.get(String(gs.get("como_llego", "")), cfg.get("como_llego_otro", "")))})
	if String(ep_sig["id"]) != String(epoca.get("id", "")):
		t += String(cfg.get("historia_otra_epoca", "")).format({"epoca": String(ep_sig.get("titulo", ""))})
	return Epoca._texto(t, int(r.get("max_historia_siguiente", 0)), r)
