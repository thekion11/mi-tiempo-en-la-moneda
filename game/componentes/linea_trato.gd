class_name LineaTrato
extends RefCounted
## Quién ejecuta un movimiento interno y cómo queda contigo (registro de pendientes n.º 39): su cara, su nombre y cuánto cambia su lealtad y
## la satisfacción de su partido. Solo presentación: las cifras son las de TratoMinistros.


static func crear(motor: MotorTurno, acciones: Array, cual: Variant = null) -> Control:
	## `acciones`: una («meta») o varias sobre el mismo ministro («subir», «bajar»). null si nadie lo ejecuta.
	var p := TratoMinistros.prever(motor, String(acciones[0]), cual)
	if p.is_empty():
		return null
	var h := HBoxContainer.new()
	h.name = "Trato_%s" % String(p["ministro"])
	h.add_theme_constant_override("separation", 8)
	var cara := FichaPersonaje.cara(String(p["ministro"]), nombre(motor, p), "ministro", 1, "cara")
	cara.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cara)
	var v := FilasUI.col(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(Tema.etiqueta(Idioma.t("%s · lealtad %s") % [nombre(motor, p), hoy(motor, p)], 12, Tema.TEXTO, false, 600))
	for a in acciones:
		var q := TratoMinistros.prever(motor, String(a), cual)
		var t := cambio(motor, q)
		if acciones.size() > 1:
			t = Idioma.t("Si sube: %s" if String(a) == "subir" else "Si baja: %s") % t
		v.add_child(Tema.etiqueta(t, 11, Tema.TEXTO_SUAVE if is_zero_approx(float(q["lealtad"])) else (Tema.bien() if float(q["lealtad"]) > 0.0 else Tema.mal())))
	h.add_child(v)
	return h


static func hoy(motor: MotorTurno, p: Dictionary) -> String:
	## «neutra» o «+5 de 30»: la escala va de −tope a +tope y 0 no es malo.
	return Idioma.t("neutra") if roundi(float(p["hoy"])) == 0 else Idioma.t("%s de %d") % [Tema.dec_signo(float(p["hoy"]), 0), roundi(motor.mod.consultas.tope())]


static func nombre(motor: MotorTurno, p: Dictionary) -> String:
	return Idioma.t(String(motor.catalogo_ministros[p["ministro"]].get("alias", p["ministro"])))


static func cambio(motor: MotorTurno, p: Dictionary) -> String:
	## «Lealtad +2,0 · MLR +1,0»; o que ya no puede cambiar más.
	var n: Array[String] = []
	if not is_zero_approx(float(p["lealtad"])):
		n.append(Idioma.t("Lealtad %s") % Tema.dec_signo(float(p["lealtad"]), 1))
	if not is_zero_approx(float(p["partido"])):
		n.append("%s %s" % [Idioma.t(String(motor.coalicion.partidos.get(p["aliado"], {}).get("sigla", p["aliado"]))), Tema.dec_signo(float(p["partido"]), 1)])
	return " · ".join(n) if not n.is_empty() else Idioma.t("Su lealtad ya no cambia más")


static func aviso(motor: MotorTurno, hecho: String, r: Dictionary) -> String:
	## El aviso tras el movimiento: qué se hizo y cómo lo tomó quien lo ejecutó.
	var p: Dictionary = r.get("trato", {})
	if p.is_empty() or (is_zero_approx(float(p["lealtad"])) and is_zero_approx(float(p["partido"]))):
		return hecho
	return hecho + " " + Idioma.t("%s lo agradece (%s)." if float(p["lealtad"]) + float(p["partido"]) > 0.0 else "%s no quedó conforme (%s).") % [nombre(motor, p), cambio(motor, p)]
