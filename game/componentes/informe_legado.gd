class_name InformeLegado
extends RefCounted
## Informe del legado (dueño, 24-dic-2026: «a detalle los indices, como si fuera un informe, a detalle tu legado, la vision y herencia
## cultural, social, economica»). Hoja a pantalla completa que se abre desde «El Chile que dejaste» y al terminar la cinemática:
## - La visión del gobierno: promesas cumplidas, leyes aprobadas, reformas vigentes y el sello que dejas.
## - Una sección por herencia (tu gobierno, económica, social, cultural y educativa, institucional; legado_informe.areas): cada índice
##   con su valor al asumir y al entregar, una línea con cómo evolucionó y lo que más lo movió (las cartas y eventos del periodo con
##   efecto declarado sobre él), y las leyes de esa área.
## Solo muestra lo que la partida tiene (BitacoraLegado.informe dentro del acta): un índice sin datos no aparece. Los índices sociales
## que agregue el editor entran solos si están en leyes.json › economia › indicadores o en estado.extra.indices_sociales.

const FONDO := Color("#0A1C2C")
const MAX_LEYES := 5
const NBSP := "\u00a0"


static func crear(motor: MotorTurno, acta: Dictionary, al_cerrar: Callable) -> Control:
	var capa := Control.new()
	capa.name = "InformeLegado"
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = FONDO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(fondo)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 820.0)
	col.offset_right = -Disposicion.lado(16.0, 820.0)
	col.offset_top = Tema.margen_superior() + 16.0
	col.offset_bottom = -24.0
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var cuerpo := FilasUI.col(14)
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cuerpo)
	_llenar(cuerpo, motor, acta)
	var b := Tema.boton_secundario(Idioma.t("Volver al balance"), Tema.CREMA, 52.0)
	b.name = "CerrarInforme"
	b.pressed.connect(func() -> void:
		capa.queue_free()
		if al_cerrar.is_valid():
			al_cerrar.call())
	col.add_child(b)
	Movimiento.escalonar(cuerpo, 0.05, 0.05)
	return capa


static func _llenar(cuerpo: VBoxContainer, motor: MotorTurno, acta: Dictionary) -> void:
	var inf: Dictionary = acta.get("informe", {})
	var tramo := String(acta.get("tramo", ""))
	cuerpo.add_child(Tema.etiqueta(Idioma.t("INFORME DEL LEGADO · PERIODO %d") % int(acta.get("ciclo", 1)), 11, Tema.ORO, true))
	cuerpo.add_child(Tema.etiqueta(Idioma.t(TarjetaLegado.nombre_tramo(tramo, motor)), 28, TarjetaLegado.COLOR_TRAMO.get(tramo, Tema.TEXTO), true))
	cuerpo.add_child(_vision(motor, acta, inf.get("vision", {})))
	var cfg: Dictionary = motor.catalogo_leyes["legado_informe"]
	var indices: Array = inf.get("indices", [])
	var areas_leyes: Dictionary = inf.get("areas", {})
	for a in cfg["areas"]:
		var id := String(a["id"])
		var filas := indices.filter(func(f: Dictionary) -> bool: return String(f["area"]) == id)
		var leyes: Array = areas_leyes.get(id, [])
		if filas.is_empty() and leyes.is_empty():
			continue
		cuerpo.add_child(_seccion(motor, a, filas, leyes))
	if indices.is_empty():
		cuerpo.add_child(FilasUI.nota(Idioma.t("Esta partida no guardó la evolución de los índices (se jugó antes de este informe).")))


static func _vision(motor: MotorTurno, acta: Dictionary, v: Dictionary) -> Control:
	var c := FilasUI.col(6)
	c.add_child(FilasUI.titulo("La visión de tu gobierno"))
	if String(v.get("partido", "")) != "":
		c.add_child(Tema.etiqueta(Idioma.t("Gobierno de %s.") % String(v["partido"]), 13, Tema.TEXTO))
	if int(v.get("promesas", 0)) > 0:
		c.add_child(Tema.etiqueta(Idioma.t("Cumpliste %d de %d promesas de campaña.") % [int(v["cumplidas"]), int(v["promesas"])], 13, Tema.TEXTO))
		var barra := FilasUI.chip_barra(float(v["cumplidas"]) / float(v["promesas"]) * 100.0, Tema.ORO)
		c.add_child(barra)
	var sede := motor.mod.sede.linea_legado(int(acta.get("ciclo", motor.estado.ciclo)))  # ser sede: «Ganaste la sede de los …»
	if sede != "":
		var p := sede.split("|")
		var ls := Tema.etiqueta(Idioma.t(p[0]) % Idioma.t(p[1]), 12, Tema.TEXTO)
		ls.name = "LegadoSede"
		c.add_child(ls)
	for linea in TarjetaLegado.lineas_acta(acta, motor):  # con el motor: la hoja de ruta (§HR) dice el nombre del camino
		c.add_child(Tema.etiqueta(linea, 12, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(c, Tema.PANEL, Color(Tema.ORO, 0.4))


static func _seccion(motor: MotorTurno, area: Dictionary, filas: Array, leyes: Array) -> Control:
	var c := FilasUI.col(8)
	c.add_child(FilasUI.titulo(Idioma.t(String(area["nombre"]))))
	c.add_child(Tema.etiqueta(Idioma.t(String(area["texto"])), 11, Tema.TEXTO_SUAVE))
	var mejoraron := 0
	for f in filas:
		mejoraron += 1 if _sentido(f) > 0 else 0
	if not filas.is_empty():
		c.add_child(Tema.etiqueta(Idioma.t("%d de %d índices mejoraron") % [mejoraron, filas.size()], 12, Tema.ORO, true))
	var grilla := GridContainer.new()  # en horizontal, dos índices por fila
	grilla.columns = 1
	grilla.resized.connect(func() -> void:
		var n := 2 if grilla.size.x > 700.0 else 1
		if grilla.columns != n:
			grilla.columns = n)
	grilla.add_theme_constant_override("h_separation", 24)
	grilla.add_theme_constant_override("v_separation", 10)
	for f in filas:
		var fila := _fila(motor, f)
		fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grilla.add_child(fila)
	c.add_child(grilla)
	if not leyes.is_empty():
		c.add_child(Tema.etiqueta(Idioma.t("Leyes de esta herencia: %d") % leyes.size(), 12, Tema.CREMA, true))
		for id in leyes.slice(0, MAX_LEYES):
			c.add_child(Tema.etiqueta("· " + Idioma.t(String(motor._cartas_por_id.get(id, {}).get("titulo", id))), 11, Tema.TEXTO))
		if leyes.size() > MAX_LEYES:
			c.add_child(Tema.etiqueta(Idioma.t("y %d más") % (leyes.size() - MAX_LEYES), 11, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(c, Tema.PANEL)


static func _sentido(f: Dictionary) -> int:
	## +1 si el índice mejoró, -1 si empeoró, 0 si no cambió o no tiene un sentido bueno.
	var d := float(f["fin"]) - float(f["inicio"])
	if f.get("bueno_si_sube") == null or absf(d) < 0.05:
		return 0
	return 1 if (d > 0.0) == bool(f["bueno_si_sube"]) else -1


static func valor(x: float, unidad: String) -> String:
	## Cifra con su unidad, en el formato del juego (miles con punto, un decimal).
	var u := Idioma.t(unidad).replace(" ", NBSP)  # la cifra y su unidad no se separan al cortar la línea
	if absf(x) >= 1000.0:
		return "%s%s%s" % [Tema.miles(roundi(x)), NBSP, u]
	return "%s%s%s" % [Tema.dec(x), NBSP, u]


static func _fila(motor: MotorTurno, f: Dictionary) -> Control:
	var v := FilasUI.col(2)
	var s := _sentido(f)
	var color := Tema.SUBE if s > 0 else (Tema.BAJA_TEXTO if s < 0 else Tema.TEXTO_SUAVE)
	v.add_child(Tema.etiqueta(Idioma.t(String(f["nombre"])), 13, Tema.TEXTO, true))
	var flecha := "↑" if float(f["fin"]) > float(f["inicio"]) else ("↓" if float(f["fin"]) < float(f["inicio"]) else "=")
	# Cada mitad no se corta por dentro: si no cabe, la línea se parte en el «·» y la flecha queda junto a su cifra.
	var desde := (Idioma.t("Al asumir %s") % valor(float(f["inicio"]), String(f["unidad"]))).replace(" ", NBSP)
	var hasta := (Idioma.t("al entregar %s") % (valor(float(f["fin"]), String(f["unidad"])) + " " + flecha)).replace(" ", NBSP)
	var cifras := Tema.etiqueta("%s · %s" % [desde, hasta], 12, color, true)
	cifras.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(cifras)
	v.add_child(GraficoSerie.crear(f["serie"], color))
	var bajo := float(f["fin"]) < float(f["inicio"])
	for lado: String in (["bajan", "suben"] if bajo else ["suben", "bajan"]):  # primero lo que explica hacia dónde se movió
		var lista: Array = f.get(lado, [])
		var partes: PackedStringArray = []
		for m in lista:
			partes.append(_origen(motor, m))
		var texto := ", ".join(partes)
		var principal: bool = (lado == "bajan") == bajo
		if partes.is_empty():
			if not principal or is_equal_approx(float(f["fin"]), float(f["inicio"])):
				continue
		var frase := (Idioma.t("Lo bajó: %s") if lado == "bajan" else Idioma.t("Lo subió: %s")) % texto
		if partes.is_empty():
			frase = Idioma.t("Ninguna carta ni evento lo movió directo: cambió con la marcha del país.")
		var l := Tema.etiqueta(frase, 11, Tema.TEXTO_SUAVE if principal else Color(Tema.TEXTO_SUAVE, 0.75))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	v.accessibility_name = "%s: %s" % [Idioma.t(String(f["nombre"])), Idioma.t("mejoró") if s > 0 else (Idioma.t("empeoró") if s < 0 else Idioma.t("sin cambio claro"))]
	return v


static func _origen(motor: MotorTurno, m: Dictionary) -> String:
	## «Bono de invierno (×4)» o «Huelga en la minería (evento)».
	var o := String(m["origen"])
	if o.begins_with("carta:"):
		var id := o.substr(6)
		var t := Idioma.t(String(motor._cartas_por_id.get(id, {}).get("titulo", id)))
		return "%s (×%d)" % [t, int(m.get("veces", 1))]
	var eid := o.substr(7)
	var tit := eid
	for ev in motor.catalogo_eventos:
		if String(ev["id"]) == eid:
			tit = String(ev.get("titulo", eid))
			break
	return "%s (%s)" % [Idioma.t(tit), Idioma.t("evento")]
