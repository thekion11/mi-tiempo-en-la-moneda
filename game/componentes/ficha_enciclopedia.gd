class_name FichaEnciclopedia
extends RefCounted
## Contenido de una página de la enciclopedia (PantallaEnciclopedia): arma lo que dice el dato, con su fuente y fecha de corte, el rótulo
## «ilustrativo» donde las cifras son del juego y los enlaces a páginas relacionadas. No agrega hechos: lo que el dato no trae, no se muestra.

const PASO_DESCUBRIR := "Se descubre al verla en tu mano, al jugarla o al presentarla como ley. Las partidas con trucos no suman."
const REGIMENES := {"colonia": "Colonia", "junta / directorio / restauracion_colonial": "Juntas, directorio y restauración colonial", "republica_en_formacion": "República en formación",
	"republica_presidencial": "República presidencial", "republica_parlamentaria": "República parlamentaria", "regimen_militar": "Régimen militar", "transicion": "Transición"}
const MAX_FUENTES := 6


static func crear(p: Dictionary, cat: EnciclopediaCatalogo, abrir: Callable, ver_cartas: Callable) -> VBoxContainer:
	## `abrir`: (página) al tocar una relacionada; `ver_cartas`: (id de conjunto) desde la página de una época.
	var col := FilasUI.col(10)
	col.name = "FichaEnciclopedia"
	var tapada := EnciclopediaCatalogo.oculta(p)
	col.add_child(_cabecera(p, tapada))
	if tapada:
		_carta_tapada(col, p, cat)
		return col
	match String(p["grupo"]):
		"carta": _carta(col, p, cat)
		"epoca": _epoca(col, p, cat, ver_cartas)
		"gobierno": _gobierno(col, p)
		"figura": _figura(col, p)
		"organismo": _organismo(col, p)
		"concepto": _concepto(col, p, cat)
		_:
			if String(p["cat"]) == "paises":
				_pais(col, p, cat)
			else:
				_institucion(col, p)
	var rel := cat.relacionadas(p, 12)
	if not rel.is_empty():
		col.add_child(FilasUI.titulo("Relacionadas"))
		for r: Dictionary in rel:
			var b := FilasUI.fila_boton([[r["titulo"], 13, Tema.TEXTO, true], [r["sub"], 11, Tema.TEXTO_SUAVE]], FilasUI.HONDO, 52.0)
			b.name = "Rel_" + String(r["id"]).validate_node_name()
			b.accessibility_name = "%s. %s" % [r["titulo"], r["sub"]]
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			b.pressed.connect(func() -> void: abrir.call(r))
			col.add_child(b)
	return col


static func _cabecera(p: Dictionary, tapada: bool) -> Control:
	var v := FilasUI.col(2)
	v.add_child(Tema.etiqueta("Carta por descubrir" if tapada else String(p["titulo"]), 19, Tema.TEXTO, true))
	if String(p["cat"]) != "conceptos":
		v.add_child(Tema.etiqueta(String(p["sub"]), 12, Tema.ORO, false, 600))
	return v


static func _parrafo(col: VBoxContainer, texto: String, tam: int = 13, color: Color = Tema.TEXTO) -> void:
	if texto != "":
		col.add_child(Tema.etiqueta(texto, tam, color))


static func _bloque(col: VBoxContainer, titulo: String, lineas: Array) -> void:
	## Tarjeta con un título y sus líneas; sin líneas no se muestra.
	var v := FilasUI.col(4)
	v.add_child(Tema.etiqueta(titulo, 13, Tema.ORO, true))
	var n := 0
	for l in lineas:
		if String(l) != "":
			v.add_child(Tema.etiqueta(String(l), 13, Tema.TEXTO))
			n += 1
	if n > 0:
		col.add_child(FilasUI.tarjeta(v))
	else:
		v.free()


static func _s(v: Variant) -> String:
	## Texto de un dato en el idioma elegido ("" si no viene).
	return "" if v == null or str(v) == "" else Idioma.t(str(v))


static func _fecha(iso: String) -> String:
	return Hitos.fecha_corta(iso) if iso.length() == 10 and iso.count("-") == 2 else iso


static func texto_fuente(id: String) -> String:
	## «Fuente: institución, título · corte: 1 dic 2026» de data/fuentes.json; "" si el id no existe.
	for f: Dictionary in Glosario.fuentes():
		if String(f.get("id", "")) == id:
			return linea_fuente(f, String(f.get("fecha_corte", ""))) + (Idioma.t(" · ilustrativa") if bool(f.get("es_ilustrativa", false)) else "")
	return ""


static func linea_fuente(f: Dictionary, corte: String) -> String:
	var t := Idioma.t("Fuente: %s") % _s(f.get("institucion"))
	if _s(f.get("titulo")) != "":
		t += ", " + _s(f["titulo"])
	return t + ((Idioma.t(" · corte: %s") % _fecha(corte)) if corte != "" and corte != "null" else "")


# --- Cartas ---

static func _carta_tapada(col: VBoxContainer, p: Dictionary, cat: EnciclopediaCatalogo) -> void:
	var fondo := FilasUI.vacio("Todavía no has visto esta carta.", "card")
	fondo.custom_minimum_size.y = 150.0
	col.add_child(fondo)
	var c := cat.conjunto(String(p["conj"]))
	var pistas: Array = [Idioma.t("Época: %s") % Idioma.t(String(c.get("titulo", ""))), Idioma.t("Tema: %s") % EnciclopediaCatalogo.nombre_tema(String(p["tema"]))]
	pistas.append(_circula(p, c))
	_bloque(col, "Pistas", pistas)
	_parrafo(col, PASO_DESCUBRIR, 12, Tema.TEXTO_SUAVE)


static func _circula(p: Dictionary, conj: Dictionary) -> String:
	var an: Variant = (conj.get("anios", {}) as Dictionary).get(String(p["cid"]))
	if an is Array:
		return Idioma.t("Circula en partidas históricas entre %d y %d.") % [an[0], an[1]]
	var et := FichaCarta.etapa(p["dato"])
	return et.left(1).to_upper() + et.substr(1) + ("." if et != "" else "")


static func _carta(col: VBoxContainer, p: Dictionary, cat: EnciclopediaCatalogo) -> void:
	var c: Dictionary = p["dato"]
	var arte := ArtePropio.textura(ArtePropio.carta(c))
	if arte != null:
		var t := TextureRect.new()
		t.texture = arte
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.custom_minimum_size.y = 130.0
		t.clip_contents = true
		col.add_child(t)
	else:
		col.add_child(Tema.imagen(String(p["tema"]), 110.0))
	_parrafo(col, SaboresReales.de(c) if String(c.get("sabor", "")) == "" else _s(c.get("sabor")))  # las de proyectos reales, el texto de su familia
	var efectos: Array = []
	for ef: Dictionary in c.get("efectos", []):
		efectos.append("%s  %s" % [Idioma.t(String(FichaAmpliada.NOMBRES.get(ef["ind"], ef["ind"]))), _delta(float(ef["delta"]))])
	efectos.append_array(FichaAmpliada._lineas_extra(c))
	_bloque(col, "Efectos (cifras ilustrativas)", efectos)
	var ex := FichaCarta.exigencia(c)
	_bloque(col, "Cuándo y cómo", [Tema.cuantos(int(c.get("costo_pa", 1)), "movimiento", "movimientos"), ex.left(1).to_upper() + ex.substr(1), _circula(p, cat.conjunto(String(p["conj"])))])
	var real := FichaCarta.dato_real(c)
	_parrafo(col, real, 12, Tema.TEXTO_SUAVE)
	var ref := _s(c.get("dato_fuente")) if _s(c.get("dato_fuente")) != "" else _s(c.get("fuente"))
	if ref.contains("#"):
		_parrafo(col, texto_fuente(ref.get_slice("#", 1)), 11, Tema.TEXTO_SUAVE)
	var dia := EnciclopediaColeccion.fecha(String(p["cid"]))
	if dia != "":
		_parrafo(col, Idioma.t("La descubriste el %s.") % _fecha(dia), 11, Tema.TEXTO_SUAVE)


static func _delta(d: float) -> String:
	return Tema.dec_signo(d) if absf(d - roundf(d)) > 0.001 else FichaAmpliada._cifra(d)


# --- Épocas, gobiernos y figuras ---

static func _epoca(col: VBoxContainer, p: Dictionary, cat: EnciclopediaCatalogo, ver_cartas: Callable) -> void:
	var id := String(p["dato"]["id"])
	var av := cat.avance(id)
	if av.y == 0:
		var v := FilasUI.vacio("Cartas propias de esta época: próximamente.", "card")
		v.name = "Proximamente"
		col.add_child(v)
	else:
		var b := FilasUI.fila_boton([["Ver sus cartas", 14, Tema.TEXTO, true], [texto_avance(av), 12, Tema.ORO if av.x == av.y else Tema.TEXTO_SUAVE]], Tema.PANEL, 56.0)
		b.name = "VerCartas"
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.accessibility_name = "%s. %s" % [Idioma.t("Ver sus cartas"), texto_avance(av)]
		b.pressed.connect(func() -> void: ver_cartas.call(id))
		col.add_child(b)
	var e := Epoca.cargar(id)
	if e.is_empty():
		return
	_parrafo(col, _s(e.get("resumen")))
	var r: Dictionary = e.get("regimen", {})
	var tipo := _s(r.get("tipo"))
	_bloque(col, "Cómo se gobernaba", [Idioma.t(String(REGIMENES.get(tipo, tipo.replace("_", " ").capitalize()))), _s(r.get("constitucion")), _s(r.get("legislativo"))])
	var x: Dictionary = e.get("contexto_economico", {})
	var ec: Array = []
	if not (x.get("exportaciones_principales", []) as Array).is_empty():
		ec.append(Idioma.t("Exportaciones: %s") % ", ".join(x["exportaciones_principales"]))
	if _s(x.get("moneda")) != "":
		ec.append(Idioma.t("Moneda: %s") % _s(x["moneda"]))
	if _s(x.get("inflacion")) != "":
		ec.append(Idioma.t("Inflación: %s") % _s(x["inflacion"]))
	for k in x.get("crisis", []):
		ec.append("· " + _s(k))
	_bloque(col, "Economía y crisis", ec)
	_fuentes_de(col, e, [])


static func texto_avance(av: Vector2i) -> String:
	var t := Idioma.t("%s de %s descubiertas") % [Tema.miles(av.x), Tema.miles(av.y)]
	return t + (Idioma.t(" · conjunto completo") if av.y > 0 and av.x == av.y else "")


static func _fuentes_de(col: VBoxContainer, e: Dictionary, ids: Array) -> void:
	## Fuentes del paquete de la época (las de `ids`, o las primeras si está vacío), con el día en que se consultaron.
	var v := FilasUI.col(3)
	var n := 0
	var hay := 0
	for f: Dictionary in e.get("fuentes", []):
		if not ids.is_empty() and not ids.has(f.get("id")):
			continue
		hay += 1
		if n < MAX_FUENTES:
			v.add_child(Tema.etiqueta(linea_fuente(f, "") + ((Idioma.t(" · consultada: %s") % _fecha(_s(f.get("consultado")))) if _s(f.get("consultado")) != "" else ""), 11, Tema.TEXTO_SUAVE))
			n += 1
	if hay > n:
		v.add_child(Tema.etiqueta(Idioma.t("Y %d fuentes más.") % (hay - n), 11, Tema.TEXTO_SUAVE))
	col.add_child(v)


static func _gobierno(col: VBoxContainer, p: Dictionary) -> void:
	var e := Epoca.cargar(String(p["epoca"]))
	var g := Epoca.gobierno(e, String(p["dato"]["id"]))
	if g.is_empty():
		return
	_parrafo(col, _s((g.get("gobernante", {}) as Dictionary).get("cargo")), 13, Tema.TEXTO_SUAVE)
	var hechos: Array = []
	for h in (g.get("economia", {}) as Dictionary).get("hechos", []):
		hechos.append("· " + _s(h))
	_bloque(col, "Economía", hechos)
	for ev: Dictionary in g.get("eventos", []):
		_bloque(col, "%s · %s" % [FechaHistorica.de_evento(ev), _s(ev.get("titulo"))], [_s(ev.get("lo_que_paso")) if _s(ev.get("lo_que_paso")) != "" else _s(ev.get("descripcion"))])
	_fuentes_de(col, e, g.get("fuentes", []))


static func _figura(col: VBoxContainer, p: Dictionary) -> void:
	var f: Dictionary = p["dato"]
	_parrafo(col, _s(f.get("resena")))
	var cargos: Array = []
	for j: Dictionary in f.get("jugable", []):
		cargos.append("· %s (%s)" % [j["cargo"], j["gobernante"]] if String(j["cargo"]) != "" else "· " + String(j["gobernante"]))
	_bloque(col, "En su época", cargos)
	if String(f.get("fuente", "")) != "":
		_parrafo(col, Idioma.t("Fuente: %s") % String(f["fuente"]), 11, Tema.TEXTO_SUAVE)


# --- Instituciones, países, organismos y conceptos ---

static func _institucion(col: VBoxContainer, p: Dictionary) -> void:
	var i: Dictionary = p["dato"]
	_parrafo(col, Idioma.t("A cargo: %s") % _s(i.get("cabeza")))
	_bloque(col, "Cómo se nombra", [_s(i.get("como_se_nombra"))])
	_bloque(col, "Funciones", (i.get("funciones", []) as Array).map(func(x: Variant) -> String: return "· " + _s(x)))
	var norma: Array = []
	if _s(i.get("capitulo")) != "":
		norma.append(Idioma.t("Constitución: %s") % _s(i["capitulo"]))
	var arts: Array = i.get("articulos", []) if i.get("articulos") is Array else []
	if not arts.is_empty():
		norma.append(Idioma.t("Artículos: %s") % ", ".join(arts.map(func(a: Variant) -> String: return str(int(a)) if a is float or a is int else _s(a))))
	if _s(i.get("ley")) != "":
		norma.append(_s(i["ley"]))
	_bloque(col, "Norma", norma)
	_parrafo(col, texto_fuente(String(i.get("fuente", ""))), 11, Tema.TEXTO_SUAVE)


static func _pais(col: VBoxContainer, p: Dictionary, cat: EnciclopediaCatalogo) -> void:
	var d: Dictionary = p["dato"]
	_bloque(col, "Datos", [_s(d.get("nombre_oficial")), Idioma.t("Continente: %s") % Idioma.t(_s(d.get("continente"))),
		Idioma.t("Grupo de la ONU: %s") % Idioma.t(String(PanelDiplomacia.GRUPOS.get(_s(d.get("grupo_onu")), _s(d.get("grupo_onu"))))), Idioma.t("Código ISO: %s") % _s(d.get("iso"))])
	for id in cat.mundo().get("fuentes", []):
		_parrafo(col, texto_fuente(String(id)), 11, Tema.TEXTO_SUAVE)


static func _organismo(col: VBoxContainer, p: Dictionary) -> void:
	_parrafo(col, _s(p["dato"].get("que_hace")))
	_parrafo(col, texto_fuente(_s(p["dato"].get("fuente"))), 11, Tema.TEXTO_SUAVE)


static func _concepto(col: VBoxContainer, p: Dictionary, cat: EnciclopediaCatalogo) -> void:
	var t: Array = p["dato"]
	_parrafo(col, Glosario.texto(t, cat.leyes))
	_parrafo(col, texto_fuente(String(t[2])) if String(t[2]) != "" else Idioma.t("Término del juego"), 11, Tema.TEXTO_SUAVE)
