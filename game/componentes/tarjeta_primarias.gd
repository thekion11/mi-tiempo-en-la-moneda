class_name TarjetaPrimarias
extends RefCounted
## §R13: las primarias internas de tu partido al final de la oposición (PrimariasPartido). Dice quién te disputa la candidatura, cómo vas
## (cómodo, peleado o en riesgo) y qué te suma o te resta, en palabras. Solo presentación.

const NIVELES := {"comodo": "Vas con ventaja: la militancia te prefiere.", "peleado": "La interna va reñida: cualquier tropiezo te puede costar la candidatura.", "riesgo": "Vas en riesgo de perder la candidatura."}
const PARTES := {
	"cohesion": ["Tu partido está unido", "Tu partido está dividido"],
	"aprobacion": ["Tu aprobación te ayuda", "Tu aprobación te pesa"],
	"derrota": ["", "La derrota anterior te pesa"],
	"oposicion": ["Lo que hiciste en la oposición", "Tus acciones que salieron mal en la oposición"],
	"alianza": ["Tu alianza agrada a las bases", "Tu alianza molesta a las bases"],
	"retador": ["El retador es débil", "El retador es fuerte"],
}


static func lineas(motor: MotorTurno) -> Array[String]:
	## Las causas del apoyo interno que pesan (medio punto o más), en palabras con su signo: «Tu partido está unido (+2)».
	var res: Array[String] = []
	for p in PrimariasPartido.apoyo(motor)["partes"]:
		var pts := float(p["puntos"])
		if absf(pts) < 0.5:
			continue
		var t := String(PARTES.get(String(p["clave"]), ["", ""])[0 if pts > 0.0 else 1])
		if t != "":
			res.append("%s (%s)" % [Idioma.t(t), Tema.dec_signo(pts)])
	return res


static func crear(motor: MotorTurno) -> Control:
	## Tarjeta de las primarias (null si no hay primarias en esta oposición).
	if not PrimariasPartido.aplica(motor):
		return null
	var a := PrimariasPartido.apoyo(motor)
	var ret: Dictionary = a["retador"]
	var c := FilasUI.col(4)
	c.name = "TarjetaPrimarias"
	var faltan := maxi(0, PreviaCiclos.semanas_oposicion(motor) - motor.estado.turno_actual + 1)
	c.add_child(Tema.etiqueta_corta(Idioma.t("PRIMARIAS DE TU PARTIDO · EN %s") % Tema.cuantos(faltan, "semana", "semanas").to_upper(), 10, Tema.ORO, true))
	if not ret.is_empty():
		var t := Tema.etiqueta(Idioma.t("Te disputa la candidatura %s: %s") % [String(ret["nombre"]), Idioma.t(String(ret["perfil"]))], 12, Tema.TEXTO)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(t)
	var nivel := String(a["nivel"])
	c.add_child(Tema.etiqueta(Idioma.t(String(NIVELES[nivel])), 13, Tema.bien() if nivel == "comodo" else (Tema.ORO if nivel == "peleado" else FilasUI.ROJO_TEXTO), true))
	var ls := lineas(motor)
	if not ls.is_empty():
		var l := Tema.etiqueta(" · ".join(ls), 11, Tema.TEXTO_SUAVE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(l)
	c.add_child(FilasUI.nota(Idioma.t("Si pierdes las primarias, otro será el candidato y tu carrera sigue en la oposición.")))
	return FilasUI.tarjeta(c)
