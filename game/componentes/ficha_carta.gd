class_name FichaCarta
extends RefCounted
## PR-09: datos legibles de una carta (impacto, exigencia legal) para la cabecera del panel de detalle. Solo lectura.


static func impacto(carta: Dictionary, leyes: Dictionary) -> String:
	var pts := 0.0
	for ef in carta["efectos"]:
		if String(ef["ind"]) in ["aprobacion", "capital", "cohesion", "fiscal"]:
			pts += absf(float(ef["delta"]))
	var cfg: Dictionary = leyes["impacto_carta"]
	if pts <= float(cfg["pequeno"]):
		return Idioma.t("pequeño")
	return Idioma.t("mediano") if pts <= float(cfg["mediano"]) else Idioma.t("grande")


static func exigencia(carta: Dictionary) -> String:
	var req: Dictionary = carta.get("requisitos", {})
	if req.get("quorum", null) != null or req.get("ley", null) != null:
		return Idioma.t("pasa por el Congreso")
	return ""


static func alcance(carta: Dictionary) -> String:
	## Ítem 151: el efecto de aprobación de la carta es nacional o regional (§CA); vacío si la carta no lo declara.
	for ef in carta.get("efectos", []):
		if String(ef.get("ind", "")) == "aprobacion" and ef.has("alcance"):
			var a := String(ef["alcance"])  # R1: frase entera (antes «approval nacional» en inglés)
			return Idioma.t("aprobación nacional") if a == "nacional" else (Idioma.t("aprobación regional") if a == "regional" else Idioma.t("aprobación %s") % Idioma.t(a))
	return ""


static func etiquetas(carta: Dictionary) -> String:
	## Línea extra de la ficha ampliada: alcance de la aprobación y si es un proyecto real.
	var partes: Array[String] = []
	var al := alcance(carta)
	if al != "":
		partes.append(al)
	if String(carta.get("id", "")).begins_with("real_"):  # ítem 157: carta de data/cartas_reales.json (proyecto con fuente)
		partes.append(Idioma.t("proyecto real"))
	var et := etapa(carta)
	if et != "":
		partes.append(et)
	return " · ".join(partes)


static func etapa(carta: Dictionary) -> String:
	## Mejora #152: en qué etapa circula la carta, con la misma regla que MotorGabinete.bloqueo (solo lectura de los datos):
	## las de categoría «oposicion» solo en la oposición; las demás en la etapa previa, la campaña (que cuenta como año 1) y el
	## gobierno, salvo que su `disponibilidad` pida un año de mandato desde o hasta. Vacío si la carta no tiene categoría.
	if carta.has("etapa_texto"):  # algo que no es una carta del mazo (una facultad presidencial) lo dice por sí mismo
		return String(carta["etapa_texto"])
	var cat := String(carta.get("categoria", ""))
	if cat == "":
		return ""
	if cat == "oposicion":
		return Idioma.t("se juega en la oposición")
	var d: Variant = carta.get("disponibilidad", null)
	var desde: Variant = d.get("anio_desde", null) if d is Dictionary else null
	var hasta: Variant = d.get("anio_hasta", null) if d is Dictionary else null
	if desde != null and int(desde) > 1:
		if hasta != null and int(hasta) >= int(desde):
			return Idioma.t("se juega en el gobierno, año %d%s") % [int(desde), "" if int(hasta) == int(desde) else Idioma.t(" a %d") % int(hasta)]
		return Idioma.t("se juega en el gobierno, desde el año %d") % int(desde)
	if hasta != null:
		return Idioma.t("se juega en campaña y en el gobierno hasta el año %d") % maxi(1, int(hasta))
	return Idioma.t("se juega en campaña y en el gobierno")


static func iniciativa_exclusiva(carta: Dictionary, leyes: Dictionary) -> bool:
	## §FB #111: un proyecto de ley que implica gasto público (costo fiscal > 0, MotorLegal.costo_fiscal) es de iniciativa exclusiva del
	## Presidente (Art. 65 CPR: administración financiera o presupuestaria del Estado). El decreto supremo no es ley: no cuenta.
	var ley: Variant = carta.get("requisitos", {}).get("ley", null)
	if ley == null or MotorLegal.costo_fiscal(carta.get("efectos", [])) <= 0.0:
		return false
	for t in leyes.get("tipos_ley", []):
		if String(t["id"]) == String(ley):
			return bool(t.get("requiere_votacion", true))
	return false


static func linea(carta: Dictionary, leyes: Dictionary) -> String:
	var ex := exigencia(carta)
	var extra := ""
	if carta.has("riesgo"):
		extra += Idioma.t(" · con riesgo")
	if carta.has("diferido"):
		extra += Idioma.t(" · efecto a futuro")
	if carta.has("castigo"):
		extra += Idioma.t(" · alguien se molesta")
	return Idioma.t("impacto %s") % impacto(carta, leyes) + ((" · " + ex) if ex != "" else "") + extra


static func caber(msg: String) -> String:
	## El panel del corrector mide 66 px (cabecera + 3 líneas de 10 pt): si el mensaje no cabe se corta en una palabra y termina en "…".
	var f := Tema.fuente_texto(400)
	var palabras := msg.split(" ")
	while palabras.size() > 1 and f.get_multiline_string_size(Idioma.t("Corrector: ") + " ".join(palabras), HORIZONTAL_ALIGNMENT_LEFT, 304, 10).y > f.get_height(10) * 3.05:
		palabras.remove_at(palabras.size() - 1)
		palabras[palabras.size() - 1] = palabras[palabras.size() - 1].rstrip(".,;:") + "…"
	return " ".join(palabras)


static func cifras_ilustrativas(carta: Dictionary) -> bool:
	## #196: las cifras de la carta son del juego (bandera arriba o en `meta`, como en las cartas reales de data/cartas_reales.json).
	return bool(carta.get("cifras_ilustrativas", false)) or bool((carta.get("meta", {}) as Dictionary).get("cifras_ilustrativas", false))


const ESTADOS_OBRA := {"ejecucion": "en ejecución", "terminado": "terminada", "diseno": "en diseño", "licitacion": "en licitación",
	"perfil": "en etapa de perfil", "prefactibilidad": "en prefactibilidad", "idea": "en etapa de idea"}
static var _fuentes: Dictionary = {}  # data/fuentes.json por id, leído una vez


static func _institucion(ref: String) -> String:
	if _fuentes.is_empty():
		var lista: Variant = Datos.leer_json("res://data/fuentes.json")
		for f in (lista if lista is Array else []):
			_fuentes[String(f["id"])] = f
	return String((_fuentes.get(ref.get_slice("#", 1), {}) as Dictionary).get("institucion", ""))


static func dato_real(carta: Dictionary, anio := 0) -> String:
	## #148: línea educativa «Dato real» con su fuente (data/fuentes.json). Las cartas diseñadas la traen escrita (`dato_real` y
	## `dato_fuente`); las de proyectos reales la arman con su propia ficha (`meta`: boletín, estado y fecha de corte, o la obra
	## con su mandante). Vacío si la carta no tiene un dato real verificado, o si el dato es posterior (`dato_desde`) al `anio` en que
	## empieza el gobierno que se juega (una época: en 1990 no se cita una ley de 2023); con 0 no se mira (la enciclopedia).
	if anio > 0 and int(carta.get("dato_desde", 0)) > anio:
		return ""
	if String(carta.get("dato_real", "")) != "":
		var inst := _institucion(String(carta.get("dato_fuente", "")))
		if inst == "" and String(carta.get("id", "")).begins_with(EscenarioCartasPropias.PREFIJO):
			inst = TextosEpoca.fuente(_s(carta.get("fuente")))  # carta propia de un escenario: su fuente es un texto, no un id de data/fuentes.json
		return Idioma.t("Dato real: %s%s") % [Idioma.t(String(carta["dato_real"])), (Idioma.t(" Fuente: %s.") % inst) if inst != "" else ""]
	var m: Dictionary = carta.get("meta", {})
	if not String(carta.get("id", "")).begins_with("real_") or m.is_empty():
		return ""
	var inst2 := _institucion(_s(carta.get("fuente")))
	var fte := (Idioma.t(" Fuente: %s.") % inst2) if inst2 != "" else ""
	if _s(m.get("boletin")) != "" and _s(m.get("fecha_ingreso")) != "":
		var corte := (Idioma.t(" al %s") % Hitos.fecha_corta(_s(m.get("fecha_corte")))) if _s(m.get("fecha_corte")) != "" else ""
		var estado := _s(m.get("estado_real")).to_lower()
		return Idioma.t("Dato real: boletín %s, ingresado el %s; %s%s.%s") % [_s(m["boletin"]), Hitos.fecha_corta(_s(m["fecha_ingreso"])),
			estado if estado != "" else Idioma.t("en tramitación"), corte, fte]
	if _s(m.get("resultado")) != "":
		return Idioma.t("Dato real: %s.") % _s(m["resultado"]).trim_suffix(".")
	if _s(m.get("tipo")) == "proyecto_publico" and _s(m.get("estado_real")) != "":
		var mandante := _s(m.get("mandante")).get_slice(";", 0).get_slice(" (", 0)
		return Idioma.t("Dato real: obra %s%s.%s") % [Idioma.t(String(ESTADOS_OBRA.get(_s(m["estado_real"]), _s(m["estado_real"])))),
			(Idioma.t(" a cargo de ") + mandante) if mandante != "" else "", fte]
	return ""


static func _s(v: Variant) -> String:
	return "" if v == null else str(v)
