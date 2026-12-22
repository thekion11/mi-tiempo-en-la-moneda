class_name PantallaEditorEscenario
extends Control
## §FD, Fase 2: editor mínimo de un escenario (maqueta recursos/maquetas/editor_escenarios.html, pantallas 2 a 6).
## Cuatro pestañas: General (título, autor, descripción), Partidos (nombre, sigla, bloque, jefe de bancada, color, ideología,
## región y escaños de cada partido), Gabinete (alias y partido de cada ministro) y Revisar (Escenario.errores, guardar y jugar).
## Se edita una copia del escenario: los cambios de un partido del juego van a partidos.cambiar y solo quedan los que difieren
## del original; los de un partido agregado por el escenario van a su entrada de partidos.agregar. Agregar o quitar partidos
## llega en la Fase 3.

signal salir
signal jugar(escenario: Dictionary)

const PESTANAS := [["general", "General"], ["partidos", "Partidos"], ["gabinete", "Gabinete"], ["revisar", "Revisar"]]
const COLORES := ["#C0392B", "#D35400", "#E67E22", "#B7950B", "#27AE60", "#16A085", "#2E86C1", "#1F618D", "#8E44AD", "#6C3483", "#922B21", "#283747"]

var datos: Dictionary = {}
var escenario: Dictionary = {}
var origen := "nuevo"  # «nuevo» (aún no guardado) o «mios»
var pestana := "general"
var partido_abierto := ""  # id del partido cuyo formulario está abierto en la pestaña Partidos
var ministerio := ""  # ministerio elegido en la pestaña Gabinete
var sucio := false
var _aviso_salir := false
var _cuerpo: VBoxContainer
var _fichas: HBoxContainer
var _aviso: Label


func _ready() -> void:
	escenario = escenario.duplicate(true)
	if not escenario.has("partidos"):
		escenario["partidos"] = {}
	set_meta("atras", volver)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(40.0)))
	mc.add_theme_constant_override("margin_bottom", 20)
	add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	mc.add_child(col)
	col.add_child(Tema.etiqueta("Editar escenario", 20, Tema.TEXTO, true))
	_fichas = HBoxContainer.new()
	_fichas.add_theme_constant_override("separation", 4)
	for p in PESTANAS:
		var b := Tema.boton_secundario(String(p[1]), Tema.CREMA, 44)
		b.name = "Pestana_" + String(p[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(ir.bind(String(p[0])))
		_fichas.add_child(b)
	col.add_child(_fichas)
	_aviso = Tema.etiqueta("", 12, Tema.ORO, false, 600)
	_aviso.visible = false
	col.add_child(_aviso)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cuerpo = VBoxContainer.new()
	_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cuerpo.add_theme_constant_override("separation", 8)
	sc.add_child(_cuerpo)
	col.add_child(sc)
	var vb := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	vb.name = "Volver"
	vb.pressed.connect(volver)
	col.add_child(vb)
	ir(pestana)


func ir(p: String) -> void:
	pestana = p
	for b in _fichas.get_children():
		var activa := String(b.name) == "Pestana_" + p
		Tema.colorear(b as Button, Tema.ORO if activa else Color(Tema.PANEL, 0.78), Tema.TINTA if activa else Tema.CREMA, 14, Color("#2A6290"), 1)
	for h in _cuerpo.get_children():
		_cuerpo.remove_child(h)
		h.queue_free()
	if p == "general":
		_general()
	elif p == "partidos" and partido_abierto == "":
		_partidos()
	elif p == "partidos":
		_formulario_partido(partido_abierto)
	elif p == "gabinete":
		_gabinete()
	else:
		_revisar()


func volver() -> void:
	## Atrás: del formulario de un partido a la lista; con cambios sin guardar, un primer toque avisa y el segundo sale.
	if pestana == "partidos" and partido_abierto != "":
		partido_abierto = ""
		ir("partidos")
		return
	if sucio and not _aviso_salir:
		_aviso_salir = true
		avisar(tr("Tienes cambios sin guardar. Toca «Volver» otra vez para salir sin guardarlos, o guárdalos en «Revisar»."))
		return
	salir.emit()


func avisar(t: String) -> void:
	_aviso.text = t
	_aviso.visible = t != ""


func _cambio() -> void:
	sucio = true
	_aviso_salir = false


# --- General ---

func _general() -> void:
	_campo_texto("Título", "titulo", 60, true)
	_campo_texto("Autor (opcional)", "autor", 40, false)
	_cuerpo.add_child(Tema.etiqueta("Descripción (opcional)", 12, Tema.TEXTO_SUAVE))
	var d := Tema.campo(tr("De qué trata el escenario"), 280, String(escenario.get("descripcion", "")))
	d.name = "Campo_descripcion"
	d.text_changed.connect(func(t: String) -> void: _poner_raiz("descripcion", t, false))
	_cuerpo.add_child(d)
	_cuerpo.add_child(Tema.etiqueta("Los nombres que escribas aparecen tal cual en tu partida. Si compartes el escenario, quien lo importe verá un aviso de que es de la comunidad.", 11, Tema.TEXTO_SUAVE))


func _campo_texto(rotulo: String, clave: String, maximo: int, obligatorio: bool) -> void:
	_cuerpo.add_child(Tema.etiqueta(rotulo, 12, Tema.TEXTO_SUAVE))
	var c := Tema.campo("", maximo, String(escenario.get(clave, "")))
	c.name = "Campo_" + clave
	c.text_changed.connect(func(t: String) -> void: _poner_raiz(clave, t, obligatorio))
	_cuerpo.add_child(c)


func _poner_raiz(clave: String, t: String, obligatorio: bool) -> void:
	if t.strip_edges() == "" and not obligatorio:
		escenario.erase(clave)
	else:
		escenario[clave] = t
	_cambio()


# --- Partidos ---

func catalogo() -> Array:
	## Los partidos como quedan con el escenario (o los del juego si el escenario aún tiene un error de seguridad).
	return Escenario.aplicar(datos, escenario).get("coalicion", []) as Array


func partido(id: String) -> Dictionary:
	for p in catalogo():
		if String(p["id"]) == id:
			return p
	return {}


func _partidos() -> void:
	var sen := 0
	var cam := 0
	for p in catalogo():
		sen += int(p.get("escanos_senado", 0))
		cam += int(p.get("escanos_camara", 0))
	var hc: Dictionary = datos["leyes"]["hemiciclo"]
	_cuerpo.add_child(Tema.etiqueta(tr("Senado: %d de %d escaños · Cámara: %d de %d") % [sen, int(hc["total_senadores"]), cam, int(hc["total_diputados"])], 12, Tema.CREMA, false, 600))
	_cuerpo.add_child(Tema.etiqueta("Toca un partido para cambiarlo. Agregar y quitar partidos llega en la próxima versión.", 11, Tema.TEXTO_SUAVE))
	for p in catalogo():
		var b := Tema.boton("%s · %s\n%s" % [String(p["sigla"]), Idioma.t(String(p["nombre"])), tr("%d senadores · %d diputados") % [int(p.get("escanos_senado", 0)), int(p.get("escanos_camara", 0))]], Tema.PANEL, Tema.TEXTO, 13, 60)
		b.name = "Partido_" + String(p["id"])
		Tema.estilo_tarjeta(b)
		if p.has("color"):
			b.add_theme_stylebox_override("normal", Tema.caja(Color("#123A58"), 16, Color(String(p["color"])), 3))
		b.pressed.connect(func() -> void:
			partido_abierto = String(p["id"])
			ir("partidos"))
		_cuerpo.add_child(b)


func _formulario_partido(id: String) -> void:
	var p := partido(id)
	if p.is_empty():
		partido_abierto = ""
		_partidos()
		return
	_cuerpo.add_child(Tema.etiqueta("%s · %s" % [String(p["sigla"]), Idioma.t(String(p["nombre"]))], 16, Tema.ORO, true))
	for f in [["Nombre", "nombre", 40], ["Sigla (2 a 5 letras)", "sigla", 5], ["Bloque", "alias_bloque", 60], ["Jefe de bancada", "lider_nombre", 60]]:
		_cuerpo.add_child(Tema.etiqueta(String(f[0]), 12, Tema.TEXTO_SUAVE))
		var actual := str(valor(id, String(f[1])))
		var c := Tema.campo("", int(f[2]), actual)
		c.name = "Campo_" + String(f[1])
		var campo := String(f[1])
		c.text_changed.connect(func(t: String) -> void: poner_partido(id, campo, t.to_upper() if campo == "sigla" else t))
		_cuerpo.add_child(c)
	_cuerpo.add_child(Tema.etiqueta("Color", 12, Tema.TEXTO_SUAVE))
	var grilla := GridContainer.new()
	grilla.columns = 6
	grilla.add_theme_constant_override("h_separation", 6)
	grilla.add_theme_constant_override("v_separation", 6)
	for hexa in COLORES:
		var elegido := str(valor(id, "color")).to_upper() == String(hexa)
		var cb := Button.new()
		cb.name = "Color_" + String(hexa).trim_prefix("#")
		cb.custom_minimum_size = Vector2(44, 44)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.tooltip_text = String(hexa)
		cb.accessibility_name = tr("Color %s") % String(hexa)
		cb.add_theme_stylebox_override("normal", Tema.caja(Color(String(hexa)), 10, Tema.ORO if elegido else Color("#0B2236"), 3 if elegido else 1))
		cb.add_theme_stylebox_override("hover", Tema.caja(Color(String(hexa)).lightened(0.1), 10, Tema.CREMA, 2))
		cb.pressed.connect(func() -> void:
			poner_partido(id, "color", String(hexa))
			ir("partidos"))
		grilla.add_child(cb)
	_cuerpo.add_child(grilla)
	var ide: Dictionary = valor(id, "ideologia")
	_deslizador(id, "eco", "Economía: izquierda ↔ derecha", float(ide.get("eco", 0.0)))
	_deslizador(id, "inst", "Instituciones: cambio ↔ orden", float(ide.get("inst", 0.0)))
	_cuerpo.add_child(Tema.etiqueta("Región bastión", 12, Tema.TEXTO_SUAVE))
	var reg := OptionButton.new()
	reg.name = "Region"
	reg.custom_minimum_size = Vector2(0, 48)
	for r in datos["regiones"]:
		reg.add_item(NombreRegion.largo(String(r["nombre"])))
		reg.set_item_metadata(reg.item_count - 1, String(r["id"]))
		if String(r["id"]) == String(p.get("region_fuerte", "")):
			reg.select(reg.item_count - 1)
	reg.item_selected.connect(func(i: int) -> void: poner_partido(id, "region_fuerte", String(reg.get_item_metadata(i))))
	_cuerpo.add_child(reg)
	var hc: Dictionary = datos["leyes"]["hemiciclo"]
	_contador(id, "escanos_senado", "Senadores", int(valor(id, "escanos_senado")), int(hc["total_senadores"]))
	_contador(id, "escanos_camara", "Diputados", int(valor(id, "escanos_camara")), int(hc["total_diputados"]))
	var listo := Tema.boton(tr("Listo"), Tema.ORO, Tema.TINTA, 14, 48)
	listo.name = "ListoPartido"
	listo.pressed.connect(volver)
	_cuerpo.add_child(listo)


func _deslizador(id: String, eje: String, rotulo: String, valor: float) -> void:
	_cuerpo.add_child(Tema.etiqueta(rotulo, 12, Tema.TEXTO_SUAVE))
	var s := HSlider.new()
	s.name = "Ideologia_" + eje
	s.min_value = -1.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = valor
	s.custom_minimum_size = Vector2(0, 44)
	s.value_changed.connect(func(v: float) -> void:
		var ide: Dictionary = (valor(id, "ideologia") as Dictionary).duplicate()
		ide[eje] = snappedf(v, 0.05)
		poner_partido(id, "ideologia", ide))
	_cuerpo.add_child(s)


func _contador(id: String, campo: String, rotulo: String, valor: int, tope: int) -> void:
	var fila := HBoxContainer.new()
	fila.name = "Contador_" + campo
	fila.add_theme_constant_override("separation", 8)
	var et := Tema.etiqueta("%s: %d" % [tr(rotulo), valor], 14, Tema.TEXTO, false, 600)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	et.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(et)
	for paso in [-1, 1]:
		var b := Tema.boton_secundario("−" if paso < 0 else "+", Tema.CREMA, 44)
		b.name = "Menos" if paso < 0 else "Mas"
		b.custom_minimum_size = Vector2(52, 44)
		b.accessibility_name = tr("Quitar uno") if paso < 0 else tr("Sumar uno")
		b.pressed.connect(func() -> void:
			var nuevo := clampi(int(valor(id, campo)) + int(paso), 0, tope)
			poner_partido(id, campo, nuevo)
			et.text = "%s: %d" % [tr(rotulo), nuevo])
		fila.add_child(b)
	_cuerpo.add_child(fila)


func poner_partido(id: String, campo: String, valor: Variant) -> void:
	## Guarda un cambio de un partido en el escenario: en su entrada de «agregar» si el escenario lo agregó; si no, en «cambiar»,
	## donde un valor igual al del juego se quita (el archivo solo lleva lo que cambia).
	var ps: Dictionary = escenario["partidos"]
	for a in ps.get("agregar", []):
		if String(a.get("id", "")) == id:
			a[campo] = valor
			_cambio()
			return
	var cambiar: Dictionary = ps.get("cambiar", {})
	var c: Dictionary = cambiar.get(id, {})
	if valor == _original(id, campo):
		c.erase(campo)
	else:
		c[campo] = valor
	if c.is_empty():
		cambiar.erase(id)
	else:
		cambiar[id] = c
	if cambiar.is_empty():
		ps.erase("cambiar")
	else:
		ps["cambiar"] = cambiar
	_cambio()


func valor(id: String, campo: String) -> Variant:
	## Valor actual de un campo del partido según el escenario que se edita (aunque el escenario tenga algo por corregir).
	var ps: Dictionary = escenario["partidos"]
	for a in ps.get("agregar", []):
		if String(a.get("id", "")) == id:
			if a.has(campo):
				return a[campo]
			return {"escanos_senado": 0, "escanos_camara": 0}.get(campo, _original(String(a.get("basado_en", "")), campo))
	var c: Dictionary = (ps.get("cambiar", {}) as Dictionary).get(id, {})
	return c[campo] if c.has(campo) else _original(id, campo)


func _original(id: String, campo: String) -> Variant:
	for p in datos.get("coalicion", []):
		if String(p["id"]) == id:
			if campo == "lider_nombre":
				return String((p.get("lider", {}) as Dictionary).get("nombre", ""))
			if campo == "ideologia":
				var ide: Dictionary = p.get("ideologia", {})
				return {"eco": float(ide.get("eco", 0.0)), "inst": float(ide.get("inst", 0.0))}
			return p.get(campo)
	return null


# --- Gabinete ---

func _gabinete() -> void:
	var mins: Array = datos.get("ministros", []) as Array
	var cambios: Dictionary = escenario.get("ministros", {})
	var carteras: Array[String] = []
	for m in mins:
		if not carteras.has(String(m["ministerio"])):
			carteras.append(String(m["ministerio"]))
	if ministerio == "" and not carteras.is_empty():
		ministerio = carteras[0]
	_cuerpo.add_child(Tema.etiqueta("Ministerio", 12, Tema.TEXTO_SUAVE))
	var op := OptionButton.new()
	op.name = "Ministerio"
	op.custom_minimum_size = Vector2(0, 48)
	for k in carteras:
		var nombre := k
		for m in mins:
			if String(m["ministerio"]) == k:
				nombre = Idioma.t(String(m["cartera"]))
				break
		op.add_item(nombre)
		op.set_item_metadata(op.item_count - 1, k)
		if k == ministerio:
			op.select(op.item_count - 1)
	op.item_selected.connect(func(i: int) -> void:
		ministerio = String(op.get_item_metadata(i))
		ir("gabinete"))
	_cuerpo.add_child(op)
	var partidos := catalogo()
	for m in mins:
		if String(m["ministerio"]) != ministerio:
			continue
		var mid := String(m["id"])
		var caja := PanelContainer.new()
		caja.name = "Ministro_" + mid
		caja.add_theme_stylebox_override("panel", Tema.caja(Color("#123A58"), 12, Color("#2E6490"), 1))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		caja.add_child(v)
		v.add_child(Tema.etiqueta(Idioma.t(String(m.get("rasgo", ""))), 11, Tema.TEXTO_SUAVE))
		var c: Dictionary = cambios.get(mid, {})
		var al := Tema.campo(tr("Alias"), 60, String(c.get("alias", m.get("alias", ""))))
		al.name = "Alias"
		al.text_changed.connect(func(t: String) -> void: poner_ministro(mid, "alias", t))
		v.add_child(al)
		var pp := OptionButton.new()
		pp.name = "PartidoMinistro"
		pp.custom_minimum_size = Vector2(0, 48)
		pp.add_item(tr("Independiente"))
		pp.set_item_metadata(0, Escenario.SIN_MILITANCIA)
		for p in partidos:
			pp.add_item("%s · %s" % [String(p["sigla"]), Idioma.t(String(p["nombre"]))])
			pp.set_item_metadata(pp.item_count - 1, String(p["id"]))
			if String(p["id"]) == String(c.get("partido", m.get("partido", ""))):
				pp.select(pp.item_count - 1)
		pp.item_selected.connect(func(i: int) -> void: poner_ministro(mid, "partido", String(pp.get_item_metadata(i))))
		v.add_child(pp)
		_cuerpo.add_child(caja)


func poner_ministro(mid: String, campo: String, valor: String) -> void:
	var mins: Dictionary = escenario.get("ministros", {})
	var c: Dictionary = mins.get(mid, {})
	var orig: Variant = null
	for m in datos.get("ministros", []):
		if String(m["id"]) == mid:
			orig = m.get(campo)
	if valor == str(orig) or (campo == "alias" and valor.strip_edges() == ""):
		c.erase(campo)
	else:
		c[campo] = valor
	if c.is_empty():
		mins.erase(mid)
	else:
		mins[mid] = c
	if mins.is_empty():
		escenario.erase("ministros")
	else:
		escenario["ministros"] = mins
	_cambio()


# --- Revisar ---

func errores() -> Array[String]:
	return Escenario.errores(escenario, datos)


func _revisar() -> void:
	var errs := errores()
	if errs.is_empty():
		_cuerpo.add_child(Tema.etiqueta("Todo en orden: el escenario se puede jugar y compartir.", 14, Tema.SUBE, false, 600))
	else:
		_cuerpo.add_child(Tema.etiqueta(tr("Hay %d cosas por corregir antes de jugar:") % errs.size(), 14, Tema.BAJA, false, 600))
		for e in errs.slice(0, 12):
			_cuerpo.add_child(Tema.etiqueta("• " + Idioma.t(e), 12, Tema.TEXTO))
	var g := Tema.boton(tr("Guardar"), Tema.PANEL, Tema.CREMA, 15, 50)
	g.name = "Guardar"
	g.pressed.connect(guardar)
	_cuerpo.add_child(g)
	var j := Tema.boton(tr("Guardar y jugar"), Tema.ORO, Tema.TINTA, 15, 50)
	j.name = "GuardarJugar"
	j.disabled = not errs.is_empty()
	j.pressed.connect(func() -> void:
		if guardar():
			jugar.emit(escenario.duplicate(true)))
	_cuerpo.add_child(j)


func guardar() -> bool:
	## Guarda en «Míos» aunque falte corregir algo (queda como borrador); jugar exige que no haya errores.
	if not Escenario.forma_valida(escenario) or not AlmacenEscenarios.guardar(escenario, "mios"):
		avisar(tr("No se pudo guardar el escenario en este equipo."))
		return false
	origen = "mios"
	sucio = false
	_aviso_salir = false
	avisar(tr("Guardado en «Míos»."))
	return true
