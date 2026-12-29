class_name EscenarioModos
extends RefCounted
## Modos de juego de un escenario (§FD, épocas; docs/ESCENARIOS.md «Modos» y docs/EPOCAS.md; dueño, 22-dic-2026: «14 si pero uno decide,
## asi puedes ganarle al presidente real de la epoca y cambiar la historia o poder usar personajes reales muertos y poder vivir su historia y
## quizas cambiarla»). Tres campos opcionales de la raíz, autocontenidos (viajan en partido.escenario: el replay, la instantánea y la
## pantalla final no leen data/epocas):
## - `jugador`: {partido, nombre?}. Juegas en ese partido del escenario (la afiliación «entrar a un partido» con él; la interfaz lo fija) y,
##   con `nombre`, la interfaz te muestra con ese nombre (Animo.nombre_jugador, tu ficha). Sin `nombre`, juegas con el tuyo.
## - `rival`: {nombre, partido?, estilo?, cargo?}. El rival de la campaña (el de los debates, leyes.json › cadena_debates.debate.rival_campana)
##   pasa a llamarse así, con el nombre de su partido como cargo; se aplica sobre la COPIA de las leyes (Escenario.aplicar). Solo en la
##   primera campaña (estado.ciclo 1): en las de la carrera que siguen vuelve el rival del juego (rival_campana.original). La elección
##   sigue siendo tu voto contra el umbral (el juego no modela un voto por candidato). `estilo` es texto: cómo gobernó o hizo campaña.
##   `cargo` (opcional) reemplaza el nombre del partido como cargo: cómo se presentó (1958: «Independiente, apoyado por...»).
## - `historia_siguiente`: texto de lo que vino después en la historia real; la pantalla final lo compara con tu resultado.
## - `jugador.cargo` y `jugador.resena` (opcionales, figuras de las épocas: EpocaFiguras): quién era la persona que encarnas al empezar
##   («Senador socialista») y una o dos frases sobre ella; la ficha, la afiliación y la pantalla final los muestran. Largos en reglas.json.
## Nombres: el jugador escribe los que quiera en su escenario (decisión del dueño: «solo los que escribe el jugador»): aquí no se puede saber
## si un nombre importado es de una persona viva; los escenarios de época solo traen nombres de personas fallecidas hace 5 años o más.
## Seguridad: tipos, claves conocidas y partidos que existen en el escenario. Política (reglas.json): largos y textos limpios. Sin azar.

const JUGADOR := "jugador"
const RIVAL := "rival"
const HISTORIA := "historia_siguiente"
const CLAVES_JUGADOR := ["partido", "nombre", "cargo", "resena"]
const CLAVES_RIVAL := ["nombre", "partido", "estilo", "cargo"]


static func jugador(esc: Variant) -> Dictionary:
	## El campo `jugador` del escenario ({} si no lo trae).
	return (esc as Dictionary).get(JUGADOR, {}) if Escenario.hay(esc) and (esc as Dictionary).get(JUGADOR) is Dictionary else {}


static func rival(esc: Variant) -> Dictionary:
	## El campo `rival` del escenario ({} si no lo trae).
	return (esc as Dictionary).get(RIVAL, {}) if Escenario.hay(esc) and (esc as Dictionary).get(RIVAL) is Dictionary else {}


static func nombre_en(esc: Variant) -> String:
	## `jugador.nombre` del escenario ("" si no trae uno o está en blanco, Escenario.en_blanco: se usa el tuyo).
	var n := Escenario._s(jugador(esc).get("nombre"))
	return "" if Escenario.en_blanco(n) else n


static func nombre_jugador(partido: Dictionary) -> String:
	## Nombre con que juegas por el escenario del partido ("" si no trae uno: se usa el tuyo).
	return nombre_en(partido.get("escenario"))


static func cargo_en(esc: Variant) -> String:
	## `jugador.cargo` ("" si no lo trae: el gobernante o un escenario sin figura).
	return Escenario._s(jugador(esc).get("cargo"))


static func resena_en(esc: Variant) -> String:
	## `jugador.resena` ("" si no la trae).
	return Escenario._s(jugador(esc).get("resena"))


static func historia(esc: Variant) -> String:
	## Lo que vino después en la historia real ("" si el escenario no lo trae).
	return Escenario._s((esc as Dictionary).get(HISTORIA)) if Escenario.hay(esc) else ""


static func forma_valida(e: Dictionary) -> bool:
	## Tipos de los campos (la usa Escenario.forma_valida, que no tiene los catálogos).
	return (not e.has(JUGADOR) or e[JUGADOR] is Dictionary) and (not e.has(RIVAL) or e[RIVAL] is Dictionary) and (not e.has(HISTORIA) or e[HISTORIA] is String)


static func errores(e: Dictionary, final: Array, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores de los tres campos con el catálogo final del escenario (ver la cabecera).
	var ids := {}
	for p in final:
		ids[String(p["id"])] = true
	for par in [[JUGADOR, CLAVES_JUGADOR, true], [RIVAL, CLAVES_RIVAL, false]]:
		var campo := String(par[0])
		if not e.has(campo):
			continue
		var c: Variant = e[campo]
		if not (c is Dictionary):
			out.append("«%s» debe ser un objeto." % campo)
			continue
		for k in (c as Dictionary).keys():
			if not (String(k) in par[1]):
				out.append("«%s»: campo desconocido «%s»." % [campo, String(k)])
		var pid: Variant = (c as Dictionary).get("partido")
		if (bool(par[2]) or (c as Dictionary).has("partido")) and not (pid is String and ids.has(String(pid))):
			out.append("«%s.partido» debe ser un partido del escenario." % campo)
		var m := Escenario._texto_ok((c as Dictionary).get("nombre"), int(r.get("max_alias", 0)), campo == RIVAL or (c as Dictionary).get("nombre") != null, r, politica)  # si está, no en blanco (null = no está)
		if m != "":
			out.append("«%s.nombre» %s." % [campo, m])
		if campo == JUGADOR:
			for par2 in [["cargo", "max_cargo_jugador"], ["resena", "max_resena_jugador"]]:
				m = Escenario._texto_ok((c as Dictionary).get(par2[0]), int(r.get(par2[1], 0)), (c as Dictionary).get(par2[0]) != null, r, politica)
				if m != "":
					out.append("«jugador.%s» %s." % [String(par2[0]), m])
		if campo == RIVAL:
			m = Escenario._texto_ok((c as Dictionary).get("estilo"), int(r.get("max_texto_evento", 0)), false, r, politica)
			if m != "":
				out.append("«rival.estilo» %s." % m)
			m = Escenario._texto_ok((c as Dictionary).get("cargo"), int(r.get("max_cargo_jugador", 0)), (c as Dictionary).get("cargo") != null, r, politica)
			if m != "":
				out.append("«rival.cargo» %s." % m)
	if e.has(HISTORIA):
		var m := Escenario._texto_ok(e[HISTORIA], int(r.get("max_historia_siguiente", 0)), true, r, politica)
		if m != "":
			out.append("«historia_siguiente» %s." % m)


static func leyes(leyes_d: Dictionary, e: Dictionary, final: Array) -> Dictionary:
	## Leyes con el rival del escenario como rival de la campaña (copia de las secciones que cambian; supone el escenario validado).
	var rv := rival(e)
	var cd: Variant = leyes_d.get("cadena_debates")
	if rv.is_empty() or not (cd is Dictionary) or not ((cd as Dictionary).get("debate") is Dictionary):
		return leyes_d
	var l := leyes_d.duplicate()
	var c: Dictionary = (cd as Dictionary).duplicate()
	var deb: Dictionary = (c["debate"] as Dictionary).duplicate()
	var rc: Dictionary = (deb.get("rival_campana", {}) as Dictionary).duplicate()
	rc["original"] = {"nombre": rc.get("nombre", ""), "cargo": rc.get("cargo", "")}  # el de las campañas siguientes (DebateTelevisado._rival_de)
	rc["nombre"] = String(rv["nombre"])
	for p in final:
		if String(p["id"]) == Escenario._s(rv.get("partido")):
			rc["cargo"] = String(p.get("nombre", rc.get("cargo", "")))
	if Escenario._s(rv.get("cargo")) != "":  # cómo se presentó, si no como militante de su partido (1958: Alessandri, independiente)
		rc["cargo"] = Escenario._s(rv["cargo"])
	deb["rival_campana"] = rc
	c["debate"] = deb
	l["cadena_debates"] = c
	return l
