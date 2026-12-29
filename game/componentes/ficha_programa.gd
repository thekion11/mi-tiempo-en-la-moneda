class_name FichaPrograma
extends Button
## Un programa de investigación en curso, arriba del árbol: medalla con su avance, nombre entero (en las líneas que haga falta, nunca cortado)
## y semanas que faltan. Con poco ancho (tres programas) la medalla pasa arriba del texto. Tocarla abre el detalle.

const MEDALLA := 32.0
const ORILLA := 5.0
const ANCHO_LADO := 128.0  ## desde este ancho la medalla va al lado del nombre

var _marca: MarcaTecnologia
var _nombre: Label
var _semanas: Label


static func crear(mt: MotorTecnologias, id: String) -> FichaPrograma:
	var t := mt.definicion(id)
	var falta := mt.semanas_restantes(id)
	var b := FichaPrograma.new()
	b.name = "EnCurso_" + id
	b.custom_minimum_size = Vector2(Tema.TACTIL, 48.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, Tema.caja(Tema.PANEL.lightened(0.14 if s == "hover" else 0.06), 12))
	b.add_theme_stylebox_override("focus", Tema.foco())
	b._marca = MarcaTecnologia.crear(String(t["rama"]), "activa", 1.0 - float(falta) / maxf(1.0, float(t["semanas"])), MEDALLA)
	b.add_child(b._marca)
	b._nombre = b._etiqueta(Idioma.t(String(t["nombre"])), Tema.TEXTO, true)
	b._semanas = b._etiqueta(Tema.cuantos(falta, "semana", "semanas") + ("" if mt.dias_impulso(id) <= 0.0 else " · " + Idioma.t("+%s días por semana") % Tema.dec(mt.dias_impulso(id), 1)), Tema.TEXTO_SUAVE, false)
	b.accessibility_name = "%s. %s" % [Idioma.t(String(t["nombre"])), NodoTecnologia.dicho(mt, t)]
	b.resized.connect(b._acomodar)
	return b


func _etiqueta(texto: String, color: Color, titulo: bool) -> Label:
	var l := Tema.etiqueta(texto, 11, color, titulo)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_constant_override("line_spacing", 0)
	l.clip_text = true  # el alto ya viene medido (como en NodoTecnologia)
	add_child(l)
	return l


func _acomodar() -> void:
	if size.x < Tema.TACTIL:
		return
	var ancho := _parejo()
	var al_lado := ancho >= ANCHO_LADO  # los de una fila miden lo mismo: todos con la medalla en el mismo sitio y la misma letra
	var libre := ancho - (ORILLA * 3.0 + MEDALLA if al_lado else ORILLA * 2.0)
	var tam := Tema.tam_corta(11)
	while tam > 10 and _larga(tam) > libre:
		tam -= 1
	if al_lado and _larga(tam) > libre:
		al_lado = false
		libre = ancho - ORILLA * 2.0
	_nombre.add_theme_font_size_override("font_size", tam)
	_semanas.add_theme_font_size_override("font_size", maxi(10, tam - 1))
	var alto_n := NodoTecnologia.alto_texto(_nombre, libre)
	var alto_s := NodoTecnologia.alto_texto(_semanas, libre)
	var texto := alto_n + alto_s
	var alto := maxf(48.0, (maxf(texto, MEDALLA) if al_lado else texto + MEDALLA + 2.0) + ORILLA * 2.0)
	custom_minimum_size.y = alto
	alto = maxf(alto, size.y)
	var x := ORILLA * 2.0 + MEDALLA if al_lado else ORILLA
	var y := (alto - texto) * 0.5 if al_lado else ORILLA + MEDALLA + 2.0
	_marca.size = Vector2(MEDALLA, MEDALLA)
	_marca.position = Vector2(ORILLA, (alto - MEDALLA) * 0.5) if al_lado else Vector2((size.x - MEDALLA) * 0.5, ORILLA)
	for l in [_nombre, _semanas]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if al_lado else HORIZONTAL_ALIGNMENT_CENTER
	_nombre.position = Vector2(x, y)
	_nombre.size = Vector2(libre, alto_n)
	_semanas.position = Vector2(x, y + alto_n)
	_semanas.size = Vector2(libre, alto_s)


func _parejo() -> float:
	## Ancho que le toca a cada uno en la fila: al repartir quedan diferencias de 1 px que no deben cambiar la letra de uno solo.
	var fila := get_parent() as HBoxContainer
	if fila == null or fila.get_child_count() == 0:
		return size.x
	var n := float(fila.get_child_count())
	return minf(size.x, floorf((fila.size.x - (n - 1.0) * float(fila.get_theme_constant("separation"))) / n))


func _larga(tam: int) -> float:
	## La palabra más larga de toda la fila.
	var w := _palabra(tam)
	for f in get_parent().get_children() if get_parent() != null else []:
		if f is FichaPrograma:
			w = maxf(w, (f as FichaPrograma)._palabra(tam))
	return w


func _palabra(tam: int) -> float:
	var w := 0.0
	for p in _nombre.text.split(" ", false):
		w = maxf(w, _nombre.get_theme_font("font").get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x)
	return ceilf(w) + 2.0
