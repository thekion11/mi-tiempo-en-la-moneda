class_name EscenarioLegitimidad
extends RefCounted
## Legitimidad en vez de aprobación (R1-dictadura, 22-dic-2026; dueño: «medir la dictadura por legitimidad, sin convertir a las víctimas en
## puntos»; docs/ESCENARIOS.md y docs/EPOCAS.md › Legitimidad). Campo opcional de la raíz de un escenario, autocontenido (viaja en
## partido.escenario: el replay y la instantánea aplican lo mismo sin leer data/epocas/):
##   "legitimidad": {"rotulo": "legitimidad", "deriva_semanal": 0.45, "texto_deriva": "…", "fuente_deriva": "…", "epilogo": "…",
##                   "presiones": [{"id": "onu", "desde": 3, "hasta": 208, "semanal": 0.2, "texto": "…", "fuente": "…"}]}
## - El indicador sigue siendo «aprobacion» del motor (las reglas de crisis, piso y caída no cambian); la interfaz lo rotula «Legitimidad»
##   (game/componentes/rotulo_indicador.gd), en la cabecera, la semana, el final y la ficha.
## - Presión real: cada semana de gobierno del primer periodo (estado.ciclo 1, que es la época) la legitimidad baja `deriva_semanal` (el
##   aislamiento de un régimen sin elecciones) más el `semanal` de cada presión activa: `desde` y `hasta` son semanas del mandato (1 = la
##   primera), que Epoca.a_escenario saca de las fechas reales con la misma compresión que los hechos. Cada una sale en los motivos de la
##   semana con su texto. Son hechos políticos documentados con fecha y fuente (condena internacional, embargo, la Iglesia y la Vicaría,
##   crisis económicas, protestas): la represión nunca se cuenta en puntos y los hechos de derechos humanos siguen como avisos de memoria.
## - Sin celebración: con este campo no se dan los logros de escenario que celebran (data/escenarios/logros.json › «celebra»), y la
##   pantalla final muestra `epilogo` (lo que vino después, en tono de memoria) en vez del epílogo del juego.
## Seguridad (sin reglas.json): tipos, claves conocidas, rótulo conocido, cifras entre 0 y el rango de los indicadores (leyes.json ›
## limites_indicadores) y semanas enteras desde 1 y no más que los días del mandato. Política (reglas.json): cuántas presiones, largos de los
## textos y tope por semana (max_semanal_legitimidad). tools/validar_escenarios_legitimidad.py aplica las mismas reglas. Sin azar.

const CAMPO := "legitimidad"
const CLAVES := ["rotulo", "deriva_semanal", "texto_deriva", "fuente_deriva", "epilogo", "presiones"]
const CLAVES_PRESION := ["id", "desde", "hasta", "semanal", "texto", "fuente"]
const ROTULOS := ["legitimidad"]

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


static func de(esc: Variant) -> Dictionary:
	## El campo `legitimidad` del escenario ({} si no lo trae o no es un objeto).
	return (esc as Dictionary)[CAMPO] if Escenario.hay(esc) and (esc as Dictionary).get(CAMPO) is Dictionary else {}


static func hay(esc: Variant) -> bool:
	## true si el escenario se mide por legitimidad (rótulo, presiones y sin celebración).
	return not de(esc).is_empty()


static func epilogo(esc: Variant) -> String:
	## Lo que vino después, en tono de memoria, para la pantalla final ("" si no lo trae).
	return Escenario._s(de(esc).get("epilogo"))


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Dictionary


static func _cifra(v: Variant, tope: float) -> bool:
	return ((v is int) or ((v is float) and is_finite(float(v)))) and float(v) >= 0.0 and float(v) <= tope


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores del campo `legitimidad` (ver la cabecera: seguridad siempre; política con `politica`).
	if not e.has(CAMPO):
		return
	var c: Variant = e[CAMPO]
	if not (c is Dictionary):
		out.append("«%s» debe ser un objeto." % CAMPO)
		return
	for k in (c as Dictionary).keys():
		if not (String(k) in CLAVES):
			out.append("«legitimidad»: campo desconocido «%s»." % String(k))
	if not (Escenario._s(c.get("rotulo")) in ROTULOS):
		out.append("«legitimidad.rotulo» debe ser uno de: %s." % ", ".join(ROTULOS))
	var lim: Dictionary = datos["leyes"]["limites_indicadores"]
	var rango := float(lim["max"]) - float(lim["min"])
	var tope := minf(rango, float(r.get("max_semanal_legitimidad", rango))) if politica else rango
	if c.has("deriva_semanal") and not _cifra(c["deriva_semanal"], tope):
		out.append("«legitimidad.deriva_semanal» va de 0 a %s." % String.num(tope))
	for par in [["texto_deriva", "max_texto_presion"], ["fuente_deriva", "max_fuente_evento"], ["epilogo", "max_epilogo_legitimidad"]]:
		var m := Escenario._texto_ok(c.get(par[0]), int(r.get(par[1], 0)), false, r, politica)
		if m != "":
			out.append("«legitimidad.%s» %s." % [String(par[0]), m])
	var ps: Variant = c.get("presiones", [])
	if not (ps is Array):
		out.append("«legitimidad.presiones» debe ser una lista.")
		return
	if politica and (ps as Array).size() > int(r.get("max_presiones_legitimidad", 0)):
		out.append("«legitimidad.presiones» admite hasta %d." % int(r.get("max_presiones_legitimidad", 0)))
	var dias := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	for i in range((ps as Array).size()):
		_errores_presion(ps[i], i, dias, tope, r, out, politica)


static func _errores_presion(p: Variant, i: int, dias: int, tope: float, r: Dictionary, out: Array[String], politica: bool) -> void:
	var quien := "«legitimidad.presiones» n.º %d" % (i + 1)
	if not (p is Dictionary):
		out.append("%s debe ser un objeto." % quien)
		return
	for k in (p as Dictionary).keys():
		if not (String(k) in CLAVES_PRESION):
			out.append("%s: campo desconocido «%s»." % [quien, String(k)])
	if not (p.get("id") is String) or Escenario.en_blanco(Escenario._s(p.get("id"))):
		out.append("%s: falta el id." % quien)
	var d: Variant = p.get("desde")
	var h: Variant = p.get("hasta")
	if not Escenario._entero(d) or not Escenario._entero(h) or int(d) < 1 or int(d) > int(h) or int(h) > dias:
		out.append("%s: «desde» y «hasta» son semanas del mandato, de 1 a %d, y «desde» no pasa de «hasta»." % [quien, dias])
	if not _cifra(p.get("semanal"), tope):
		out.append("%s: «semanal» va de 0 a %s." % [quien, String.num(tope)])
	for par in [["texto", "max_texto_presion", true], ["fuente", "max_fuente_evento", false]]:
		var m := Escenario._texto_ok(p.get(par[0]), int(r.get(par[1], 0)), par[2], r, politica)
		if m != "":
			out.append("%s: «%s» %s." % [quien, String(par[0]), m])


static func activas(esc: Variant, semana: int) -> Array:
	## [[puntos, texto], …] que restan esta semana del mandato: la deriva y cada presión con desde ≤ semana ≤ hasta (supone el campo validado).
	var c := de(esc)
	var out: Array = []
	if c.is_empty() or semana < 1:
		return out
	if float(c.get("deriva_semanal", 0.0)) > 0.0:
		out.append([float(c["deriva_semanal"]), Escenario._s(c.get("texto_deriva"))])
	for p in c.get("presiones", []):
		if p is Dictionary and semana >= int(p.get("desde", 0)) and semana <= int(p.get("hasta", -1)) and float(p.get("semanal", 0.0)) > 0.0:
			out.append([float(p["semanal"]), Escenario._s(p.get("texto"))])
	return out


func amanecer() -> void:
	## Presión de la semana (solo gobierno y solo el primer periodo, el de la época): cada una resta sus puntos con su texto como motivo.
	var m: MotorTurno = _ref.get_ref()
	var e := m.estado
	if e.etapa != "gobierno" or e.ciclo != 1:
		return
	for a in activas(e.partido.get("escenario"), LunaDeMiel.semana(e)):
		m.fx.sumar_ind("aprobacion", -float(a[0]), String(a[1]))
