class_name SeccionOposicion
extends RefCounted
## La oposición hoy, en la pestaña Congreso cuando gobiernas (OposicionGobierno; dueño, 23-dic-2026: «Las cinco, en orden»; docs/DECISIONES.md
## §C5-2): su fuerza y qué la mueve, lo que tiene en marcha contra ti (o contigo) y sus últimas jugadas con el resultado. Solo presentación.

const ULTIMAS := 3
const _COMO := {"bien": "te salió bien", "mal": "la ganó la oposición", "omitida": "quedó sin respuesta"}


static func crear(motor: MotorTurno) -> Control:
	## Tarjeta con el resumen; null si no aplica (fuera del gobierno, sin Congreso o antes de la primera semana).
	var v := motor.mod.opos_gob.vista()
	if v.is_empty():
		return null
	var col := FilasUI.col(6)
	col.name = "SeccionOposicion"
	col.add_child(Tema.etiqueta(Idioma.t("LA OPOSICIÓN HOY"), 10, Tema.ORO, true))
	var x := float(v["fuerza"])
	var color := Tema.mal() if x >= 55.0 else (Tema.ORO if x >= 35.0 else Tema.bien())
	col.add_child(Tema.etiqueta(Idioma.t("%s · fuerza %d de 100") % [Idioma.t(String(v["nivel"])), roundi(x)], 15, Tema.TEXTO, true))
	var barra := FilasUI.chip_barra(x, color)
	barra.name = "FuerzaOposicion"
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(barra)
	col.add_child(Tema.etiqueta(Idioma.t("Se debilita si subes en aprobación, la tratas mejor o sumas escaños en la Cámara."), 12, Tema.TEXTO_SUAVE))
	for g in v["pendientes"]:
		col.add_child(Tema.etiqueta(_pendiente(motor, g), 13, Tema.CREMA, false, 600))
	if bool(v["cerca"]) and (v["pendientes"] as Array).is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("Prepara algo para las próximas semanas."), 13, Tema.CREMA, false, 600))
	var h: Array = v["historial"]
	if not h.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("Sus últimas jugadas"), 12, Tema.TEXTO, true))
	for i in range(h.size() - 1, maxi(-1, h.size() - 1 - ULTIMAS), -1):
		col.add_child(Tema.etiqueta(_hecha(motor, h[i]), 12, Tema.mal() if String(h[i]["como"]) != "bien" else Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(col, Tema.PANEL)


static func _pendiente(motor: MotorTurno, g: Dictionary) -> String:
	var og := motor.mod.opos_gob
	var n := int(g["semanas"])
	match String(g["tipo"]):
		"informe":
			return Idioma.t("Comisión investigadora sobre %s: informe en %d sem.") % [Idioma.t(og.cartera(String(g["slot"]))), n]
		"compromiso":
			return Idioma.t("Prometiste una medida de %s: quedan %d sem.") % [Idioma.t(String(og.cfg()["areas"].get(String(g["area"]), ""))), n]
	return Idioma.t("El Congreso vota la acusación contra %s esta semana.") % Idioma.t(og.cartera(String(g["slot"])))


static func _hecha(motor: MotorTurno, h: Dictionary) -> String:
	## «Interpelación · Salud: te salió bien».
	var og := motor.mod.opos_gob
	var de := ""
	if String(h["slot"]) != "":
		de = Idioma.t(og.cartera(String(h["slot"])))
	elif String(h["area"]) != "":
		de = Idioma.t(String(og.cfg()["areas"].get(String(h["area"]), "")))
	elif String(h["carta"]) != "":
		de = "«%s»" % Idioma.t(String((motor._cartas_por_id.get(String(h["carta"]), {}) as Dictionary).get("titulo", "")))
	var nombre := Idioma.t(String(og.cfg()["acciones"][String(h["a"])]["nombre"]))
	return "%s%s: %s" % [nombre, (" · " + de) if de != "" else "", Idioma.t(_COMO[String(h["como"])])]
