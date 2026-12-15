class_name VozRegionUI
extends RefCounted
## Sección «Regiones» de la ficha de una región (voces regionales, 14-dic-2026): el gobernador regional y los alcaldes de sus comunas
## principales con su cara de pixel art y su ánimo, la relación con el gobierno, la obra que piden, si su relación acelera o frena las
## obras de la región y sus declaraciones recientes. Lee MotorTurno.mod.voz.vista; solo presentación. Todos son personajes ficticios.

const ESCALA := 2  # px por pixel de la cara (encuadre «medio»: 52 × 56 px)
const ANIMOS := {"contento": "Contento con el gobierno", "molesto": "Molesto con el gobierno", "preocupado": "Preocupado por su región",
	"neutral": "Atento, sin compromisos"}


static func crear(motor: MotorTurno, region: String) -> Control:
	## Columna con las autoridades de la región; un nodo vacío si la región no tiene voces (datos o módulo apagados).
	var col := FilasUI.col(6)
	col.name = "VozRegion"
	var v := motor.mod.voz.vista(region)
	if v.is_empty():
		return col
	col.add_child(Tema.etiqueta("REGIONES · GOBERNACIÓN Y ALCALDÍAS", 10, Tema.ORO, true))
	col.add_child(_fila(v["gobernador"], true))
	for a in v["alcaldes"]:
		col.add_child(_fila(a, false))
	var coop := float(v["cooperacion"])
	if absf(coop) >= 0.01:
		var txt := Idioma.t("La gobernación %s tus obras aquí: %s %d %% de avance por semana") % ["acelera" if coop > 0.0 else "frena", "+" if coop > 0.0 else "−", absi(roundi(coop * 100.0))]
		col.add_child(Tema.etiqueta(txt, 11, Tema.bien() if coop > 0.0 else Tema.mal()))
	var decl: Array = v["declaraciones"]
	if not decl.is_empty():
		col.add_child(Tema.etiqueta("Declaraciones recientes", 12, Tema.TEXTO, true))
		for d in decl.slice(0, 3):
			if String(d["texto"]) == "":
				continue
			var hace := maxi(0, int(v["semana"]) - int(d["semana"]))
			var cuando := Idioma.t("esta semana") if hace == 0 else Idioma.t("hace %s") % Tema.cuantos(hace, "semana", "semanas")
			var l := Tema.etiqueta("«%s» — %s, %s" % [String(d["texto"]), String(d["quien"]), cuando], 11,
				Tema.bien() if String(d["situacion"]) == "apoyo" else (Tema.mal() if String(d["situacion"]) in ["critica", "amenaza"] else Tema.TEXTO_SUAVE))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
	col.add_child(FilasUI.nota("Gobernadores, alcaldes y obras pedidas: personajes y cifras ficticios"))
	return col


static func _fila(a: Dictionary, es_gobernador: bool) -> Control:
	var h := HBoxContainer.new()
	h.name = "Autoridad_" + String(a["id"])
	h.add_theme_constant_override("separation", 10)
	var cara := PersonajePixel.new()
	cara.id = String(a["id"])
	cara.nombre = String(a["nombre"])
	cara.rol = "congreso" if not es_gobernador else "ministro"
	cara.pistas = {"alias": String(a["nombre"]), "retrato": a.get("retrato", {})}
	cara.encuadre = "medio"
	cara.escala = ESCALA
	cara.animado = false
	cara.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cara.emocion(String(a["animo"]))
	h.add_child(cara)
	var t := FilasUI.col(1)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(Idioma.t(String(a["nombre"])), 12, Tema.TEXTO, true))
	var cargo := String(a["rol"])
	if String(a.get("sigla", "")) != "":
		cargo += " · " + String(a["sigla"])
	var lc := Tema.etiqueta(cargo, 11, Tema.TEXTO_SUAVE)
	lc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_child(lc)
	var rel := roundi(float(a["relacion"]))
	var animo := String(a["animo"])
	var col_animo := Tema.bien() if animo == "contento" else (Tema.mal() if animo in ["molesto", "preocupado"] else Tema.TEXTO_SUAVE)
	t.add_child(Tema.etiqueta(Idioma.t("%s · relación %d de 100") % [Idioma.t(String(ANIMOS.get(animo, animo))), rel], 11, col_animo))
	if String(a.get("temperamento", "")) != "":
		t.add_child(Tema.etiqueta(Idioma.t("Temperamento: ") + String(a["temperamento"]).to_lower(), 11, Tema.TEXTO_SUAVE))
	if String(a.get("pide", "")) != "":
		var lp := Tema.etiqueta(Idioma.t("Pide: ") + String(a["pide"]), 11, Tema.ORO)
		lp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_child(lp)
	h.add_child(t)
	return h
