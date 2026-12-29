class_name FichaPartido
extends RefCounted
## §R11: ficha de un partido antes de entrar a él (afiliación «Entrar a un partido»). Qué ofrece (bancada, maquinaria de campaña,
## base regional, cohesión), qué pide (ministerios, temas que quiere y que rechaza, su parte en la semana de la campaña) y quién lo
## dirige. Los nombres son los del catálogo de la partida: los partidos de hoy son ficticios (CLAUDE.md §2) y los de una época o un
## escenario son los que trae ese escenario. Las cifras son de juego e ilustrativas, y así lo dice el rótulo. Solo presentación.

const TEMAS := {"social": "Social", "salud": "Salud", "educacion": "Educación", "seguridad": "Seguridad", "hacienda": "Hacienda",
	"economia": "Economía", "obras": "Obras públicas", "politica": "Política", "medioambiente": "Medio ambiente", "descentralizacion": "Descentralización",
	"energia": "Energía", "transportes": "Transportes", "vivienda": "Vivienda", "comite": "Comité", "estado": "Estado", "oposicion": "Oposición"}


static func _tema(id: String) -> String:
	return Idioma.t(String(TEMAS.get(id, id.capitalize())))


static func _cartera(datos: Dictionary, id: String) -> String:
	for mi in datos.get("ministros", []):
		if String(mi.get("ministerio", "")) == id:
			return Idioma.t(String(mi["cartera"]))
	return id


static func _region(datos: Dictionary, id: String) -> String:
	return Idioma.t(String(Datos.por_id(datos.get("regiones", []), id).get("nombre", id)))


static func heredados(propios: int, leyes: Dictionary) -> int:
	## §R13: senadores que el partido conserva en la mitad del Senado que no se vota en la primera elección (EleccionParlamentaria: escaños
	## propios × fracción heredada × asientos no renovados / total). Antes la ficha decía «partes con 6 escaños propios» sin decir de qué.
	var ce: Dictionary = leyes.get("congreso_electo", {})
	var total := int(leyes["hemiciclo"]["total_senadores"])
	if ce.is_empty() or total <= 0:
		return propios
	var renovados := 0
	for id in ce["renovacion_senado"][EleccionParlamentaria.grupo_senado(1)]:
		renovados += int(ce["senadores_por_region"].get(String(id), 0))
	var no_renovados := total - renovados
	return clampi(roundi(float(propios) * float(ce["senado_heredado_fraccion"]) * float(no_renovados) / float(total)), 0, no_renovados)


static func lineas(p: Dictionary, datos: Dictionary) -> Dictionary:
	## Textos de la ficha: {ofrece: [..], pide: [..], ideologia, lider, rotulo}. Separado de la vista para probarlo sin pantalla.
	var leyes: Dictionary = datos["leyes"]
	var op: Dictionary = leyes["afiliacion"]["opciones"]["existente"]
	var r9: Dictionary = leyes.get("campana_r9", {}).get("afiliacion", {}).get("existente", {})
	var ide: Dictionary = p.get("ideologia", {})
	var eco := float(ide.get("eco", 0.0))
	var inst := float(ide.get("inst", 0.0))
	var ofrece: Array[String] = []
	var propios := GeneradorPartido.escanos_existente(p, op)
	ofrece.append(Idioma.t("Bancada: en tu primera elección conservas %d senadores de la mitad del Senado que no se vota; los diputados y la otra mitad los decide tu votación (hoy el partido tiene %d senadores y %d diputados).") % [heredados(propios, leyes), int(p.get("escanos_senado", 0)), int(p.get("escanos_camara", 0))])
	if r9.has("maquinaria"):
		ofrece.append(Idioma.t("Maquinaria: %s puntos de voto desde el primer día de campaña.") % Tema.dec_signo(float(r9["maquinaria"])))
	if String(p.get("region_fuerte", "")) != "":
		ofrece.append(Idioma.t("Base regional: fuerte en %s.") % _region(datos, String(p["region_fuerte"])))
	ofrece.append(Idioma.t("Cohesión inicial %s y solo confirmas %d posturas.") % [Tema.dec_signo(float(op["cohesion"]), 0), int(op.get("preguntas", 3))])
	var pide: Array[String] = []
	var mins: Array = (p.get("ministerios_pedidos", []) as Array).map(func(x: Variant) -> String: return _cartera(datos, String(x)))
	if not mins.is_empty():
		pide.append(Idioma.t("Ministerios: %s.") % ", ".join(mins))
	var quiere: Array = (p.get("categorias_pedidas", []) as Array).map(func(x: Variant) -> String: return _tema(String(x)))
	var rechaza: Array = (p.get("categorias_rechazadas", []) as Array).map(func(x: Variant) -> String: return _tema(String(x)))
	if not quiere.is_empty():
		pide.append(Idioma.t("Quiere proyectos de: %s.") % ", ".join(quiere))
	if not rechaza.is_empty():
		pide.append(Idioma.t("Se enoja con proyectos de: %s.") % ", ".join(rechaza))
	if r9.has("semana_exige"):
		pide.append(Idioma.t("En la semana %d de la campaña pide su parte: un cupo, su programa o cohesión.") % int(r9["semana_exige"]))
	var lider := String((p.get("lider", {}) as Dictionary).get("nombre", ""))
	var esc := Escenario.hay(FlujoEscenarios.elegido)
	return {"ofrece": ofrece, "pide": pide, "lider": lider,
		"ideologia": Idioma.t("%s · economía %s · instituciones %s") % [Idioma.t(GeneradorPartido.perfil_para(eco, inst, datos.get("ideologia", {}))), Tema.dec_signo(eco), Tema.dec_signo(inst)],
		"rotulo": Idioma.t("Partido del escenario. Cifras de juego, ilustrativas.") if esc else Idioma.t("Partido ficticio. Cifras de juego, ilustrativas.")}


static func crear(p: Dictionary, datos: Dictionary) -> Control:
	## La ficha como tarjeta (sin botones: la pantalla pone «Entrar» y «Volver»).
	var l := lineas(p, datos)
	var col := FilasUI.col(6)
	col.name = "FichaPartido"
	var tit := Tema.etiqueta("%s · %s" % [String(p.get("sigla", "")), Idioma.t(String(p.get("nombre", "")))], 18, Tema.ORO, true)
	tit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tit)
	var sub := Tema.etiqueta(String(l["ideologia"]) + ("\n" + Idioma.t("Lo dirige %s.") % String(l["lider"]) if String(l["lider"]) != "" else ""), 12, Tema.TEXTO_SUAVE)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	for par in [["QUÉ OFRECE", l["ofrece"]], ["QUÉ PIDE", l["pide"]]]:
		col.add_child(Tema.etiqueta_corta(Idioma.t(String(par[0])), 10, Tema.ORO, true))
		for t in par[1]:
			var e := Tema.etiqueta("· " + String(t), 13, Tema.TEXTO)
			e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(e)
	col.add_child(FilasUI.nota(String(l["rotulo"])))
	var tarjeta := FilasUI.tarjeta(col)
	tarjeta.accessibility_name = "%s. %s. %s %s" % [tit.text, sub.text, " ".join(l["ofrece"]), " ".join(l["pide"])]
	return tarjeta
