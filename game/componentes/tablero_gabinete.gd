class_name TableroGabinete
extends RefCounted
## Piezas del gabinete como tablero (opción A elegida por el usuario el 27-nov-2026: «la elección del personal del
## gabinete no es tan entretenida además de qué es solo un formulario»): el puesto de cada ministerio y la carta de cada
## candidato. La carta se nombra tocándola dos veces o arrastrándola a su puesto. Solo datos existentes (ministros.json
## y las salidas del motor: afinidad, efecto semanal).

const CORTOS := {"min_interior": "Interior", "min_exteriores": "Exteriores", "min_defensa": "Defensa", "min_hacienda": "Hacienda",
	"min_segegob": "Segegob", "min_economia": "Economía", "min_social": "Social", "min_educacion": "Educación", "min_justicia": "Justicia",
	"min_trabajo": "Trabajo", "min_obras": "Obras", "min_salud": "Salud", "min_vivienda": "Vivienda", "min_agricultura": "Agricultura",
	"min_mineria": "Minería", "min_transportes": "Transportes", "min_bienes": "Bienes", "min_energia": "Energía", "min_ambiente": "Ambiente",
	"min_segpres": "Segpres", "min_deporte": "Deporte", "min_mujer": "Mujer", "min_cultura": "Culturas", "min_ciencia": "Ciencia",
	"min_seguridad": "Seguridad"}
const ESTILOS := {"tecnico": "Técnico", "politico": "Político", "comunicador": "Comunicador", "negociador": "Negociador"}
const AREAS := {"economia": "Economía", "educacion": "Educación", "energia": "Energía", "hacienda": "Hacienda", "medioambiente": "Ambiente",
	"obras": "Obras", "politica": "Política", "salud": "Salud", "seguridad": "Seguridad", "social": "Social", "transportes": "Transportes", "vivienda": "Vivienda"}
const EFECTO_ESTILO := {"tecnico": "baja el riesgo de ejecución", "politico": "suma capital", "comunicador": "suma aprobación", "negociador": "suma cohesión"}
const NOMBRES_IND := {"aprobacion": "Aprob.", "capital": "Capital", "cohesion": "Cohes.", "fiscal": "Fiscal", "riesgo_ejecucion": "Riesgo"}


const CORTOS_EN := {"min_exteriores": "Foreign", "min_obras": "Works", "min_bienes": "Assets", "min_ambiente": "Environ."}  # i18n: no


static func corto(slot: String, cartera: String, de_epoca: String = "") -> String:
	## Nombre corto del cargo. `de_epoca`: el de la cáscara de época del escenario («Guerra y Marina», EscenarioCascara), que manda si viene.
	if de_epoca != "":
		return Idioma.t(de_epoca)
	if Idioma.ingles() and CORTOS_EN.has(slot):
		return String(CORTOS_EN[slot])  # en inglés el nombre largo no cabe en la ficha
	return Idioma.t(String(CORTOS.get(slot, cartera.replace("Ministerio de ", "").replace("Ministerio del ", ""))))


static func texto_efecto(ef: Dictionary, sufijo: String = "/sem") -> String:
	## {capital: 0.03, cohesion: -0.01} -> «Capital +0,03/sem · Cohesión −0,01/sem» (vacío si no cambia nada).
	var partes: Array[String] = []
	for k in ef.keys():
		var d := float(ef[k])
		if absf(d) >= 0.005:
			partes.append("%s %s%s%s" % [Idioma.t(String(NOMBRES_IND.get(k, k))), "+" if d >= 0.0 else "−", Tema.dec(absf(d), 2), Idioma.t(sufijo)])
	return " · ".join(partes)


static func vitrina(ficha: Dictionary, cfg: Dictionary, siglas: Dictionary = {}) -> Dictionary:
	## Fortalezas y riesgos de un candidato en palabras, para elegir de un vistazo (r7, 15-dic-2026): salen de sus cifras con los umbrales
	## de leyes.json › gabinete › vitrina. {fuertes: [..], riesgos: [..], partido: «Independiente» o la sigla de su partido}. Solo presentación.
	var f: Array[String] = []
	var r: Array[String] = []
	var bono := float(ficha.get("bono_ejecucion", 0.0))
	var pol := float(ficha.get("riesgo_escandalo", 0.0))
	var afin := float(ficha.get("afinidad", 0.5))
	if bono >= float(cfg.get("ejecucion_alta", 0.18)):
		f.append(Idioma.t("ejecuta rápido"))
	elif bono <= float(cfg.get("ejecucion_baja", 0.08)):
		r.append(Idioma.t("ejecución lenta"))
	if int(ficha.get("reduccion_costo_pa", 0)) > 0:
		f.append(Idioma.t("ahorra movimientos"))
	if pol <= float(cfg.get("polemica_baja", 0.04)):
		f.append(Idioma.t("poca polémica"))
	elif pol >= float(cfg.get("polemica_alta", 0.1)):
		r.append(Idioma.t("polémico"))
	if afin >= float(cfg.get("afinidad_alta", 0.7)):
		f.append(Idioma.t("piensa como tu partido"))
	elif afin <= float(cfg.get("afinidad_baja", 0.35)):
		r.append(Idioma.t("lejos de tu línea"))
	f.append(String(EFECTO_ESTILO.get(String(ficha.get("estilo", "")), "")))
	var pid := String(ficha.get("partido", "independiente"))
	var sigla := Idioma.t("Independiente") if pid in ["", "independiente"] else String(siglas.get(pid, pid))
	r.append(Idioma.t("sin partido que lo respalde") if pid in ["", "independiente"] else Idioma.t("responde a su partido"))
	return {"fuertes": f.filter(func(x: String) -> bool: return x != ""), "riesgos": r, "partido": sigla}


const FILTROS := [["todos", "Todos"], ["afines", "Afines"], ["eficaces", "Eficaces"], ["ahorran", "Ahorran"], ["sin_polemica", "Sin polémica"], ["independientes", "Independientes"]]


static func pasa_filtro(filtro: String, ficha: Dictionary, cfg: Dictionary) -> bool:
	## ¿Muestra la ficha del puesto a este candidato con el filtro elegido? (escala a muchos candidatos por cargo).
	match filtro:
		"afines":
			return float(ficha.get("afinidad", 0.0)) >= float(cfg.get("afinidad_alta", 0.7))
		"eficaces":
			return float(ficha.get("bono_ejecucion", 0.0)) >= float(cfg.get("ejecucion_alta", 0.18))
		"ahorran":
			return int(ficha.get("reduccion_costo_pa", 0)) > 0
		"sin_polemica":
			return float(ficha.get("riesgo_escandalo", 1.0)) <= float(cfg.get("polemica_baja", 0.04))
		"independientes":
			return String(ficha.get("partido", "independiente")) in ["", "independiente"]
	return true


static func texto_previa(ministro: Dictionary, efecto: String) -> String:
	## Pie de la ficha del candidato elegido: rasgo, su frase y su biografía (ficticias, ministros.json) y qué cambia si lo nombras (V1).
	var partes: Array[String] = ["«%s»." % Idioma.t(String(ministro.get("rasgo", "")))]
	for k in ["frase", "bio"]:
		if String(ministro.get(k, "")) != "":
			partes.append(Idioma.t(String(ministro[k])))
	partes.append(RotuloOrigen.de_personaje(bool(ministro.get("guino", false))) + ".")  # §R10: sátira (alias con guiño, §BN) o ficción pura
	return Idioma.t("%s\nSi lo nombras: %s. Tócalo otra vez para nombrarlo.") % [" ".join(partes), efecto if efecto != "" else Idioma.t("el efecto semanal no cambia")]


static func volar(raiz: Control, origen: Rect2, puesto: Control, alias: String) -> void:
	## Al nombrar: una ficha dorada con el alias sale de la carta del candidato y vuela a su puesto, que late al recibirla.
	if origen.size == Vector2.ZERO or not puesto.is_inside_tree():
		Movimiento.latido(puesto)
		return
	var f := Tema.etiqueta_corta(alias, 11, Tema.TINTA, true)
	f.add_theme_stylebox_override("normal", Tema.caja(Tema.ORO, 8))
	f.top_level = true
	f.z_index = 6
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.clip_text = true
	f.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	raiz.add_child(f)
	f.size = Vector2(minf(origen.size.x, 220.0), 26.0)
	f.global_position = origen.get_center() - f.size * 0.5
	f.pivot_offset = f.size * 0.5
	var destino := puesto.get_global_rect().get_center() - f.size * 0.5
	var tw := f.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(f, "global_position", destino, 0.42)
	tw.parallel().tween_property(f, "scale", Vector2.ONE * 0.45, 0.42)
	tw.tween_callback(func() -> void:
		f.queue_free()
		if is_instance_valid(puesto):
			Movimiento.latido(puesto))


const ALTO_PUESTO := 84.0  # R2-interfaz: antes 72; el nombre del ministro cabe en dos líneas


class Puesto extends Button:
	## Puesto de un ministerio en el tablero: dorado si lo elegiste, azul con filo gris si lo llenó el relleno automático, vacío si no.
	## Acepta que le suelten la carta de uno de sus candidatos.
	var slot := ""
	var al_soltar: Callable  # func(id_ministro)
	var estado := ""  # "elegido" | "auto" | "vacio": lo último que pintó pintar() (la baldosa muestra el nombre, no el estado)
	var _nombre: Label
	var _estado: Label
	var _cara: PersonajePixel

	func _init(p_slot: String, titulo: String) -> void:
		slot = p_slot
		custom_minimum_size = Vector2(Tema.TACTIL, ALTO_PUESTO)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_stylebox_override("focus", Tema.foco())  # ronda 6: foco de teclado visible en escritorio
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cara = PersonajePixel.new()  # la cabeza de quien ocupa el puesto (24 × 24 px), con su ánimo en la partida
		_cara.encuadre = "cara"
		_cara.escala = 1
		_cara.animado = false
		_cara.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_cara.visible = false
		v.add_child(_cara)
		_nombre = Tema.etiqueta_corta(titulo, 10, Tema.TEXTO, false, 700)
		_estado = Tema.etiqueta_corta("", 10, Tema.TEXTO_SUAVE)
		for l: Label in [_nombre, _estado]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(l)
		_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # R2-interfaz: el nombre del ministro en dos líneas, sin cortarse a la mitad
		_estado.max_lines_visible = 2
		_estado.clip_text = false
		add_child(v)
		resized.connect(func() -> void:  # en pantallas anchas la cara crece a 48 px
			var e := 2 if size.x >= 110.0 else 1
			if _cara.escala != e:
				_cara.escala = e
				custom_minimum_size.y = ALTO_PUESTO + 24.0 * (e - 1))

	func pintar(p_estado: String, activo: bool, id_ministro: String = "", alias: String = "") -> void:
		## p_estado: "elegido" | "auto" | "vacio"; `id_ministro`: quien ocupa el puesto (su cara arriba del nombre); `alias`: su nombre corto,
		## que reemplaza al «elegido» de antes en la baldosa (revisión 22-dic, F20: todas decían lo mismo).
		estado = p_estado
		_cara.visible = id_ministro != ""
		if id_ministro != "" and _cara.id != id_ministro:
			_cara.id = id_ministro
			_cara.emocion_de_estado()
		var fondo := Tema.ORO if p_estado == "elegido" else Color(Tema.PANEL, 0.6)
		var borde := Tema.ORO if activo else (Color("#8FA6BA") if p_estado == "auto" else Color("#2A6290"))
		var caja := Tema.caja(fondo, 10, borde, 3 if activo else 1)
		for e in ["normal", "hover", "pressed", "disabled"]:
			add_theme_stylebox_override(e, caja)
		_nombre.add_theme_color_override("font_color", Tema.TINTA if p_estado == "elegido" else Tema.TEXTO)
		_estado.add_theme_color_override("font_color", Tema.TINTA if p_estado == "elegido" else Tema.TEXTO_SUAVE)
		_estado.text = {"elegido": alias, "auto": Idioma.t("automático"), "vacio": Idioma.t("vacío")}[p_estado]
		if p_estado == "auto" and alias != "":
			_estado.text = alias  # R2-interfaz: también el relleno automático muestra quién es (el borde gris dice que fue automático)
		accessibility_name = "%s: %s" % [_nombre.text, _estado.text]
		tooltip_text = accessibility_name
		var sigla := GlosarioContextual.terminos_en(_nombre.text)  # R2-interfaz: Segegob, Segpres, Bienes Nacionales… con su nombre completo
		if not sigla.is_empty():
			tooltip_text += "\n" + GlosarioContextual.definicion(int(sigla[0][2]))
			accessibility_description = GlosarioContextual.definicion(int(sigla[0][2]))

	func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
		return data is Dictionary and String(data.get("slot", "")) == slot and al_soltar.is_valid()

	func _drop_data(_pos: Vector2, data: Variant) -> void:
		al_soltar.call(String(data["id"]))


class Retrato extends Control:
	## Retrato del candidato: su cara de pixel art (PersonajePixel con su id: la misma que en los diálogos y avisos, caricatura,
	## nunca una foto), con la expresión que dice la partida (Animo). Si existe game/arte/retratos/<id> (§DX), se usa esa imagen.
	var propio: Texture2D = null  # §DX: retrato propio en game/arte/retratos/<id>, si existe
	var cara: PersonajePixel = null

	func _init(id: String, p_estilo: String, alias: String, rasgos: Dictionary = {}) -> void:
		## `rasgos` (ministros.json › retrato, opcional): pistas de la caricatura (canas, pelo, piel, lentes, barba, edad).
		propio = ArtePropio.textura(ArtePropio.retrato(id))
		custom_minimum_size = Vector2(60, 64)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		if propio == null:
			cara = PersonajePixel.new()
			cara.name = "Cara"
			cara.id = id
			cara.pistas = {"alias": alias, "estilo": p_estilo, "retrato": rasgos}
			cara.encuadre = "medio"
			cara.animado = false
			cara.emocion_de_estado()
			add_child(cara)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_READY:
			_ubicar()

	func _ubicar() -> void:
		if cara == null or size.x <= 0.0:
			return
		var rc: Rect2i = PersonajePixel.ENCUADRES["medio"]
		cara.escala = maxi(1, floori(minf((size.x - 2.0) / rc.size.x, (size.y - 2.0) / rc.size.y)))
		cara.size = cara.custom_minimum_size
		cara.position = Vector2(roundf((size.x - cara.size.x) * 0.5), size.y - 1.0 - cara.size.y)

	func _draw() -> void:
		draw_style_box(Tema.caja(Color("#0E2A42"), 8, Color("#2A6290"), 1), Rect2(Vector2.ZERO, size))
		if propio != null:  # cuadrado centrado dentro del marco
			var lado := minf(size.x, size.y) - 4.0
			draw_texture_rect(propio, Rect2((size.x - lado) * 0.5, (size.y - lado) * 0.5, lado, lado), false)


class Candidato extends Button:
	## Fila de un candidato (como una ficha de contratación): retrato, nombre y estilo, y sus atributos con ícono y cifra a
	## la derecha (ahorro de movimientos, ejecución, escándalo y afinidad). Se toca dos veces o se arrastra a su puesto.
	var id := ""
	var slot := ""
	var alias := ""

	static func _atributo(icono: String, nombre: String, valor: String, color: Color) -> HBoxContainer:
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 4)
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Icono.crear(icono, Tema.TEXTO_SUAVE, 12.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		f.add_child(ic)
		var n := Tema.etiqueta_corta(nombre, 10, Tema.TEXTO_SUAVE)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		f.add_child(n)
		f.add_child(Tema.etiqueta_corta(valor, 11, color, false, 700))
		for h in f.get_children():
			(h as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		return f

	func _init(ficha: Dictionary, nombrado: bool, previsto: bool, rasgos: Dictionary = {}, vit: Dictionary = {}) -> void:
		## `vit`: TableroGabinete.vitrina (partido, fortalezas y riesgos en palabras); sin ella la carta muestra solo las cifras.
		id = String(ficha["id"])
		slot = String(ficha["ministerio"])
		alias = String(ficha["alias"])
		custom_minimum_size = Vector2(Tema.TACTIL, 78 if vit.is_empty() else 116)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var caja := Tema.caja(Color("#123552") if not previsto else Tema.PANEL, 10, Tema.ORO if (previsto or nombrado) else Color("#2A6290"), 2 if previsto else 1)
		for e in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(e, caja)
		var fila := HBoxContainer.new()
		fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fila.offset_left = 7.0
		fila.offset_right = -8.0
		fila.offset_top = 7.0
		fila.offset_bottom = -7.0
		fila.add_theme_constant_override("separation", 9)
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila.add_child(Retrato.new(id, String(ficha["estilo"]), alias, rasgos))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var arriba := HBoxContainer.new()
		arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nombre := Tema.etiqueta_corta(alias, 12, Tema.TEXTO, true)
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nombre.clip_text = true
		nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arriba.add_child(nombre)
		var etiqueta_estilo := Idioma.t(String(ESTILOS.get(ficha["estilo"], ficha["estilo"]))) + (" · " + String(vit["partido"]) if vit.has("partido") else "") + (Idioma.t(" · en el cargo") if nombrado else "")
		var est := Tema.etiqueta_corta(etiqueta_estilo, 10, Tema.ORO, false, 600)
		est.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arriba.add_child(est)
		v.add_child(arriba)
		var grilla := GridContainer.new()
		grilla.columns = 2
		grilla.add_theme_constant_override("h_separation", 12)
		grilla.add_theme_constant_override("v_separation", 1)
		grilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grilla.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ahorro := int(ficha["reduccion_costo_pa"])
		var afin := float(ficha["afinidad"])
		grilla.add_child(_atributo("building", Idioma.t("Ejecución"), "+" + Tema.pct_frac(float(ficha["bono_ejecucion"])), Tema.bien()))
		grilla.add_child(_atributo("down", Idioma.t("Polémica"), Tema.pct_frac(float(ficha["riesgo_escandalo"])), FilasUI.ROJO_TEXTO))
		grilla.add_child(_atributo("bolt", Idioma.t("Ahorro ") + Idioma.t(String(AREAS.get(ficha["categoria_afin"], ficha["categoria_afin"]))) if ahorro > 0 else Idioma.t("Ahorro"), ("−%d" % ahorro) if ahorro > 0 else "—", Tema.bien() if ahorro > 0 else Tema.TEXTO_SUAVE))
		grilla.add_child(_atributo("people", Idioma.t("Afinidad"), Tema.pct_frac(afin), Tema.color_aprobacion(30.0 + afin * 30.0)))
		v.add_child(grilla)
		if not vit.is_empty():
			for par in [[Idioma.t("Fuerte: "), vit["fuertes"], Tema.bien()], [Idioma.t("Ojo: "), vit["riesgos"], FilasUI.ROJO_TEXTO]]:
				var l := Tema.etiqueta_corta(String(par[0]) + ", ".join(par[1] as Array), 10, par[2] as Color)
				l.clip_text = true
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				v.add_child(l)
		fila.add_child(v)
		add_child(fila)
		tooltip_text = Idioma.t(String(ficha["rasgo"]))

	func _get_drag_data(_pos: Vector2) -> Variant:
		if get_viewport().gui_is_dragging():
			var pc := PanelContainer.new()
			pc.add_theme_stylebox_override("panel", Tema.caja(Tema.ORO, 10))
			pc.add_child(Tema.etiqueta_corta(alias, 12, Tema.TINTA, true))
			set_drag_preview(pc)
		return {"id": id, "slot": slot}
