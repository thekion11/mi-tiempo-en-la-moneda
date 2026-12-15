class_name PantallaDesafio
extends Control
## «Desafío de la semana» (idea 8 del dueño, 15-dic-2026), capa sobre el menú: las condiciones de la semana (iguales para
## todos: semilla, partido, dificultad, región y un modificador), el botón para jugarlo y tu ranking local de intentos.
## No hay servidor: el ranking vive solo en este dispositivo y se compara pegando el código del resultado en itch.io.

signal jugar(partido: Dictionary, semilla: int)

var datos: Dictionary = {}
var hay_guardado: bool = false
var semana: Dictionary = {}  # DesafioSemanal.semana_iso; vacío = la de hoy (las pruebas fijan otra)


func _ready() -> void:
	set_meta("atras", queue_free)  # botón Atrás de Android y Esc
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO  # el mismo fondo que la galería, los informes y las capas de gestión
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	Tapa.cubrir(self, false)
	if semana.is_empty():
		semana = DesafioSemanal.semana_de_hoy()
	var cond := DesafioSemanal.condiciones(String(semana["clave"]), datos["leyes"], datos["regiones"], datos["ideologia"])
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, roundi(Disposicion.lado(20.0, 760.0)))
	mc.add_theme_constant_override("margin_top", roundi(maxf(40.0, Tema.margen_superior() + 8.0)))
	mc.add_theme_constant_override("margin_bottom", 24)
	add_child(mc)
	var col := FilasUI.col(10)
	mc.add_child(col)
	col.add_child(Tema.etiqueta(Idioma.t("DESAFÍO DE LA SEMANA"), 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Semana %d de %d") % [int(semana["semana"]), int(semana["anio"])], FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Mismas condiciones para todos, %s. Cambia cada lunes a medianoche (hora UTC).") % rango(semana), 12, Tema.TEXTO_SUAVE))
	var lista := FilasUI.col(10)
	col.add_child(FilasUI.scroll(lista))
	var mod: Dictionary = cond["modificador"]
	var mv := FilasUI.col(4)
	mv.add_child(Tema.etiqueta(Idioma.t("Modificador: ") + Idioma.t(String(mod["nombre"])), 16, Tema.ORO, true))
	mv.add_child(Tema.etiqueta(Idioma.t(String(mod["descripcion"])), 13, Tema.TEXTO))
	lista.add_child(FilasUI.tarjeta(mv, Tema.PANEL, Tema.ORO))
	lista.add_child(_condiciones(cond))
	lista.add_child(Tema.etiqueta(Idioma.t("Puntaje: el del legado de tu mandato (aprobación, promesas cumplidas, obras, caja y capital). Una derrota en la elección vale 0."), 12, Tema.TEXTO_SUAVE))
	if hay_guardado:
		lista.add_child(Tema.etiqueta(Idioma.t("Jugar el desafío reemplaza la partida guardada en esta ranura."), 12, Tema.CREMA))
	var b := Barras.boton_jugar()
	b.text = Idioma.t("Jugar el desafío")
	b.name = "JugarDesafio"
	b.pressed.connect(func() -> void: jugar.emit(DesafioSemanal.partido(cond, datos), int(cond["semilla"])))
	lista.add_child(b)
	lista.add_child(_ranking(String(semana["clave"])))
	lista.add_child(FilasUI.nota(Idioma.t("El ranking es local: se guarda solo en este dispositivo y no se envía a ninguna parte. Para comparar, al terminar copia el texto de tu resultado y pégalo en los comentarios del juego en itch.io.")))
	var cerrar := Tema.boton_secundario(Idioma.t("Cerrar"), Tema.CREMA, 48.0)  # un solo botón rojo por pantalla: el de jugar
	if Disposicion.activa():
		cerrar.custom_minimum_size.x = 360.0
		cerrar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cerrar.pressed.connect(queue_free)
	col.add_child(cerrar)
	Movimiento.escalonar(lista, 0.0, 0.04)


func _condiciones(cond: Dictionary) -> Control:
	var leyes: Dictionary = datos["leyes"]
	var region := String(cond["region"])
	for r in datos["regiones"]:
		if String(r["id"]) == region:
			region = String(r["nombre"])
	var filas := [[Idioma.t("Partido"), "%s (%s)" % [cond["nombre"], cond["sigla"]]], [Idioma.t("Bastión"), region],
		[Idioma.t("Dificultad"), String(leyes["dificultad"]["niveles"][cond["dificultad"]]["nombre"])],
		[Idioma.t("Habilidad"), String(leyes["habilidades"]["opciones"][cond["habilidad"]].get("nombre", cond["habilidad"]))],
		[Idioma.t("Duración"), String(leyes["partida_corta"]["nombre_corta"]) if String(cond["duracion"]) == "corta" else String(leyes["partida_corta"]["nombre_completa"])]]
	var v := FilasUI.col(6)
	v.add_child(Tema.etiqueta(Idioma.t("CONDICIONES"), 10, Tema.ORO, true))
	for f in filas:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var k := Tema.etiqueta(String(f[0]), 12, Tema.TEXTO_SUAVE)
		k.custom_minimum_size.x = 88.0
		k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		h.add_child(k)
		var val := Tema.etiqueta(String(f[1]), 13, Tema.TEXTO, false, 600)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(val)
		v.add_child(h)
	return FilasUI.tarjeta(v)


func _ranking(clave: String) -> Control:
	## Tus intentos de esta semana (los 10 mejores) y tu mejor resultado de las semanas anteriores.
	var v := FilasUI.col(6)
	v.add_child(FilasUI.titulo(Idioma.t("Tu ranking de esta semana")))
	var intentos := RankingDesafio.de_semana(clave)
	if intentos.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Todavía no juegas el desafío de esta semana."), 12, Tema.TEXTO_SUAVE))
	for i in range(intentos.size()):
		var x: Dictionary = intentos[i]
		v.add_child(Tema.etiqueta(Idioma.t("%d. %s puntos · %s · %s %% · %s") % [i + 1, Tema.miles(int(x["puntaje"])),
			String(RankingDesafio.RESULTADOS.get(String(x["resultado"]), x["resultado"])), Tema.dec(float(x["aprobacion"])), String(x["fecha"])], 13, Tema.TEXTO if i > 0 else Tema.ORO))
	var antes := RankingDesafio.mejores_semanas(clave)
	if not antes.is_empty():
		v.add_child(FilasUI.titulo(Idioma.t("Tus semanas anteriores")))
		for x in antes:
			var mod := DesafioSemanal.modificador(datos["leyes"], String(x["modificador"]))
			v.add_child(Tema.etiqueta(Idioma.t("%s · %s: %s puntos") % [String(x["semana"]), String(mod.get("nombre", x["modificador"])), Tema.miles(int(x["puntaje"]))], 12, Tema.TEXTO))
	return v


static func rango(info: Dictionary) -> String:
	## La semana en palabras en el idioma activo: como DesafioSemanal.texto_rango (sim/, en español), con las plantillas y los meses por
	## Idioma.t («del 14 al 20 de diciembre de 2026» / «14–20 December 2026»).
	var a := String(info["lunes"]).split("-")
	var b := String(info["domingo"]).split("-")
	var ma := Idioma.t(String(DesafioSemanal.MESES[int(a[1]) - 1]))
	var mb := Idioma.t(String(DesafioSemanal.MESES[int(b[1]) - 1]))
	if a[0] != b[0]:
		return Idioma.t("del %d de %s de %s al %d de %s de %s") % [int(a[2]), ma, a[0], int(b[2]), mb, b[0]]
	if a[1] != b[1]:
		return Idioma.t("del %d de %s al %d de %s de %s") % [int(a[2]), ma, int(b[2]), mb, b[0]]
	return Idioma.t("del %d al %d de %s de %s") % [int(a[2]), int(b[2]), mb, b[0]]
