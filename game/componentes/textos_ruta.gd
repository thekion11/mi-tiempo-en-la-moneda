class_name TextosRuta
extends RefCounted
## Textos de la hoja de ruta (§HR) para la interfaz: estado de cada paso con palabra e ícono, lo que cambia cada regla en palabras, lo
## que falta para empezar y cuándo un paso parte adelantado. Solo lee el motor (motor.mod.ruta) y data/leyes.json; nunca escribe.

const PALABRA := {"hecho": "Hecho", "perdido": "Sin efecto", "en_curso": "En curso", "sin_capital": "Falta capital", "detenido": "Detenido",
	"disponible": "Disponible", "bloqueado": "Bloqueado", "cerrado": "Cerrado"}
const PIDE := {
	"empresas": ["Crear al menos %d empresa del Estado en este gobierno (llevas %d).", "Crear al menos %d empresas del Estado en este gobierno (llevas %d)."],
	"fiscal": ["Caja fiscal de al menos %d (hoy %d).", "Caja fiscal de al menos %d (hoy %d)."],
	"obras": ["Al menos %d obra terminada en este gobierno (llevas %d).", "Al menos %d obras terminadas en este gobierno (llevas %d)."],
	"leyes": ["Al menos %d ley aprobada en este gobierno (llevas %d).", "Al menos %d leyes aprobadas en este gobierno (llevas %d)."],
	"cohesion": ["Cohesión de al menos %d (hoy %d).", "Cohesión de al menos %d (hoy %d)."],
	"crecimiento": ["Crecimiento sobre lo normal (%s puntos; hoy %s).", "Crecimiento sobre lo normal (%s puntos; hoy %s)."],
}
const ADELANTA := {
	"empresas": "Parte por la mitad si ya creaste %s empresas del Estado.", "fiscal": "Parte por la mitad si la caja fiscal está en %s o más.",
	"obras": "Parte por la mitad si ya terminaste %s obras en este gobierno.", "leyes": "Parte por la mitad si ya aprobaste %s leyes en este gobierno.",
	"crecimiento": "Parte por la mitad si la economía crece %s puntos sobre lo normal.", "cohesion": "Parte por la mitad con una cohesión de %s o más.",
}


static func citar(s: String) -> String:
	## Comillas del idioma: «…» en español, “…” en inglés.
	return ("“%s”" if Idioma.ingles() else "«%s»") % s


static func palabra(estado: String) -> String:
	return Idioma.t(String(PALABRA.get(estado, estado)))


static func color(estado: String) -> Color:
	## Color del filo del nodo; el estado también va en palabra y en ícono (nunca solo en color).
	match estado:
		"hecho":
			return Tema.bien()
		"en_curso":
			return Tema.ORO
		"sin_capital", "detenido":
			return Color("#F0A857")
		"disponible":
			return Tema.CELESTE
		"perdido":
			return Tema.TEXTO_SUAVE
	return Color("#4A6A86")


static func nombre_camino(motor: MotorTurno, id: String) -> String:
	return Idioma.t(String(motor.catalogo_leyes["hoja_de_ruta"]["caminos"].get(id, {}).get("nombre", id)))


static func nombre_paso(motor: MotorTurno, id: String) -> String:
	return Idioma.t(String(motor.mod.ruta.paso(id).get("nombre", id)))


static func _indicador(motor: MotorTurno, id: String) -> String:
	for ind in motor.catalogo_leyes["economia"]["indicadores"]:
		if String(ind["id"]) == id:
			return Idioma.t(String(ind["nombre"]))
	return id


static func reglas(motor: MotorTurno, r: Dictionary) -> PackedStringArray:
	## Cada regla del paso en una frase corta, con su cifra (ilustrativa).
	var res := PackedStringArray()
	for k in r:
		var v: Variant = r[k]
		match String(k):
			"economia_semanal":
				for ind in v:
					res.append((Idioma.t("%s: sube un poco cada semana") if float(v[ind]) > 0.0 else Idioma.t("%s: baja un poco cada semana")) % _indicador(motor, String(ind)))
			"fiscal_semanal":
				res.append(Idioma.t("Caja fiscal %s por semana") % Tema.dec_signo(float(v), 2))
			"aprobacion_semanal":
				res.append(Idioma.t("Aprobación %s por semana") % Tema.dec_signo(float(v), 2))
			"aprobacion_regiones":
				res.append(Idioma.t("Aprobación en las regiones %s por semana") % Tema.dec_signo(float(v), 3))
			"aprobacion_regiones_bajas":
				res.append(Idioma.t("Aprobación en las %d regiones con menos apoyo %s por semana") % [int(motor.catalogo_leyes["reglas_vigentes"]["n_regiones_bajas"]), Tema.dec_signo(float(v), 2)])
			"riesgo_regen":
				res.append(Idioma.t("Riesgo de ejecución %s por semana") % Tema.dec_signo(-float(v), 2))
			"velocidad_obras":
				res.append(Idioma.t("Obras %d %% más rápidas") % roundi(float(v) * 100.0))
			"velocidad_obras_regionales":
				res.append(Idioma.t("Obras de regiones %d %% más rápidas") % roundi(float(v) * 100.0))
			"apoyo_congreso":
				res.append(Idioma.t("Apoyo en el Congreso %s %%") % Tema.dec_signo(float(v) * 100.0, 0))
			"fallo_delegacion":
				res.append((Idioma.t("Los ministros fallan %d %% más al delegar") if float(v) > 0.0 else Idioma.t("Los ministros fallan %d %% menos al delegar")) % absi(roundi(float(v) * 100.0)))
			"tc_recurso":
				res.append(Idioma.t("La oposición recurre al Tribunal Constitucional %d %% menos") % absi(roundi(float(v) * 100.0)))
			"tc_exito":
				res.append(Idioma.t("El Tribunal Constitucional te da la razón %d %% más") % roundi(float(v) * 100.0))
			"riesgo_cartas":
				res.append(Idioma.t("Las cartas con riesgo salen mal %d %% menos") % absi(roundi(float(v) * 100.0)))
			"desgaste_aprobacion":
				res.append(Idioma.t("Más desgaste: aprobación %s por semana") % Tema.dec_signo(-float(v) * float(motor.catalogo_leyes["dinamica"]["desgaste_aprobacion_semanal"]), 3))
			"insistencia_veto":
				res.append(Idioma.t("El Congreso insiste %d %% menos ante tus vetos") % absi(roundi(float(v) * 100.0)))
	return res


static func efectos(e: Array) -> PackedStringArray:
	## Efectos que se aplican una vez al terminar el paso.
	var nombres := {"aprobacion": "Aprobación", "capital": "Capital político", "cohesion": "Cohesión", "fiscal": "Caja fiscal", "riesgo_ejecucion": "Riesgo de ejecución"}
	var res := PackedStringArray()
	for ef in e:
		res.append("%s %s" % [Idioma.t(String(nombres.get(String(ef["ind"]), ef["ind"]))), Tema.dec_signo(float(ef["delta"]), 1)])
	return res


static func falta(motor: MotorTurno, f: Dictionary) -> String:
	## Lo que falta para empezar, en una frase.
	match String(f["tipo"]):
		"semana":
			return Idioma.t("Se abre en la semana %d de tu gobierno.") % int(f["valor"])
		"paso":
			var nombres := PackedStringArray()
			for id in f["ids"]:
				nombres.append(citar(nombre_paso(motor, String(id))))
			return Idioma.t("Antes termina %s.") % Idioma.t(" o ").join(nombres)
		"pide":
			var c := String(f["campo"])
			var par: Array = PIDE.get(c, ["%d (%d)", "%d (%d)"])
			if c == "crecimiento":
				return Idioma.t(String(par[0])) % [Tema.dec_signo(float(f["valor"]), 1), Tema.dec_signo(float(f["actual"]), 1)]
			return Idioma.t(String(par[0] if int(f["valor"]) == 1 else par[1])) % [int(f["valor"]), roundi(float(f["actual"]))]
	return ""


static func condiciones(motor: MotorTurno, pide: Dictionary) -> PackedStringArray:
	## Las condiciones del último paso con lo que llevas hoy (lee Desenlaces.resumen una vez, al abrir la ficha).
	var res := PackedStringArray()
	var r := Desenlaces.resumen(motor)
	for k in pide:
		var c := String(k).trim_suffix("_min")
		var actual := float(r.get(c, 0.0))
		var t := falta(motor, {"tipo": "pide", "campo": c, "valor": float(pide[k]), "actual": actual})
		res.append(t + (" " + Idioma.t("Cumplido.") if actual >= float(pide[k]) else ""))
	return res


static func adelantado(motor: MotorTurno, id: String) -> String:
	## «Parte por la mitad si…» (o "" si el paso no tiene esa ventaja).
	var a: Dictionary = motor.mod.ruta.paso(id).get("adelantado", {})
	for k in a:
		var c := String(k).trim_suffix("_min")
		return Idioma.t(String(ADELANTA.get(c, "%s"))) % Tema.num(float(a[k]))
	return ""


static func afinidad(motor: MotorTurno, camino: String) -> String:
	var af: Dictionary = motor.catalogo_leyes["hoja_de_ruta"]["afinidad"]
	match motor.mod.ruta.afinidad(camino):
		"cerca":
			return Idioma.t("Cercano a tu partido: cada paso toma %d %% menos semanas.") % roundi((1.0 - float(af["factor_semanas_cerca"])) * 100.0)
		"lejos":
			return Idioma.t("Lejano a tu partido: cada paso terminado cuesta %s de cohesión.") % Tema.num(absf(float(af["cohesion_por_paso_lejos"])))
	return ""
