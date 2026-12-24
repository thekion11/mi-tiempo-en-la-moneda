class_name MediosAccionUI
extends RefCounted
## Medios interactivos en la pestaña Prensa (24-dic-2026; docs/DECISIONES.md › «Medios interactivos»): franja de relación con cada medio,
## la filtración de la semana con sus tres respuestas, la nota de cada titular que se abre para leerla y actuar (derecho a réplica y
## avisaje estatal, con su probabilidad, costo y riesgo a la vista), el resultado de lo último que hiciste y el historial. Solo
## presentación: todo lo decide MediosAccion (sim/medios_accion.gd). Botones con presión, entradas escalonadas y un latido en lo
## pendiente; con «Reducir movimiento» quedan los fundidos.

const RUTA := "res://data/medios_accion.json"

static var _datos: Dictionary = {}
static var abierta := ""  # medio cuya nota está abierta (se conserva al rehacer la pestaña)
static var ultimo: Dictionary = {}  # resultado de la última acción {texto, bueno, delta}: se muestra una vez arriba


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json(RUTA)
		_datos = d if d is Dictionary else {}
	return _datos


static func tx(seccion: String, clave: String, medio: String = "", motor: MotorTurno = null) -> String:
	## Texto de data/medios_accion.json traducido, con {medio} y {periodista} ya puestos.
	var s := Idioma.t(String(datos().get(seccion, {}).get(clave, "")))
	if medio != "":
		s = s.replace("{medio}", TextosPrensa.nombre_medio(medio))
		if motor != null:
			s = s.replace("{periodista}", _nombre_periodista(motor, medio))
	return s


static func _nombre_periodista(motor: MotorTurno, medio: String) -> String:
	var per := motor.mod.medios.periodista(medio)
	var n := String(motor.mod.profundidad.ficha(per).get("nombre", "")) if per != "" else ""
	return n if n != "" else Idioma.t("su periodista")


static func _estilo(motor: MotorTurno, medio: String) -> String:
	return String(motor.mod.prensa.medio(medio).get("estilo", "sobrio"))


static func color_trato(t: String) -> Color:
	return Tema.bien() if t == "aliado" else (Tema.mal() if t == "hostil" else Tema.ORO)


static func razon(r: Dictionary) -> String:
	var s := String(datos().get("razones", {}).get(String(r.get("razon", "")), ""))
	return Idioma.t(s) if s != "" else Idioma.t("No se puede ahora.")


# ---------------------------------------------------------------- franja de relaciones
static func franja(motor: MotorTurno) -> Control:
	## «Tu relación con los medios»: un sello por medio con su barra de relación (0 a 100) y cómo te trata hoy.
	var v := FilasUI.col(6)
	v.name = "RelacionMedios"
	v.add_child(FilasUI.titulo(Idioma.t("Tu relación con los medios")))
	var rej := GridContainer.new()
	rej.columns = 3 if not Disposicion.activa() else 6
	rej.add_theme_constant_override("h_separation", 8)
	rej.add_theme_constant_override("v_separation", 8)
	rej.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for md in motor.mod.prensa.cfg().get("medios", []):
		var id := String(md["id"])
		var celda := FilasUI.col(3)
		celda.name = "Relacion_" + id
		celda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cab := HBoxContainer.new()
		cab.add_theme_constant_override("separation", 6)
		cab.add_child(PortadaMedio.monograma(id, String(md.get("estilo", "sobrio")), 30.0))
		var rel := motor.mod.medios.relacion(id)
		var num := Tema.etiqueta_corta(str(roundi(rel)), 15, Tema.TEXTO, true)
		num.name = "Cifra"
		num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cab.add_child(num)
		celda.add_child(cab)
		var trato := motor.mod.medios.trato(id)
		var barra := FilasUI.chip_barra(rel, color_trato(trato))
		barra.name = "Barra"
		celda.add_child(barra)
		Movimiento.barra(barra, rel, 0.0)
		var et := Tema.etiqueta_corta(tx("tratos", trato), 10, color_trato(trato) if trato != "neutral" else Tema.TEXTO_SUAVE, false, 600)
		et.clip_text = true
		et.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		celda.add_child(et)
		var tarjeta := FilasUI.tarjeta(celda, FilasUI.HONDO, Color(color_trato(trato), 0.35))
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tarjeta.tooltip_text = TextosPrensa.nombre_medio(id)
		rej.add_child(tarjeta)
	v.add_child(rej)
	Movimiento.escalonar(rej, 0.05)
	return v


# ---------------------------------------------------------------- filtración
static func filtracion(motor: MotorTurno, refrescar: Callable) -> Control:
	## Tarjeta de la filtración abierta ({} si no hay: devuelve null).
	var f := motor.mod.medios.filtracion()
	if f.is_empty():
		return null
	var medio := String(f["medio"])
	var est := _estilo(motor, medio)
	var v := FilasUI.col(8)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	cab.add_child(PortadaMedio.monograma(medio, est, 44.0))
	var tc := FilasUI.col(0)
	tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tc.add_child(Tema.etiqueta_corta(Idioma.t("FILTRACIÓN"), 11, Tema.ROJO.lightened(0.35), true))
	tc.add_child(Tema.etiqueta(Idioma.t("%s prepara una nota") % TextosPrensa.nombre_medio(medio), 12, Tema.TEXTO_SUAVE))
	cab.add_child(tc)
	v.add_child(cab)
	var tema := String(f["t"])
	var tit := Tema.etiqueta(Idioma.t(String(datos()["temas"][tema]["titulo"])), 18, Tema.TEXTO, true)
	tit.name = "TituloFiltracion"
	v.add_child(tit)
	v.add_child(Tema.etiqueta(Idioma.t(String(datos()["temas"][tema]["nota"])), 13, Tema.CREMA))
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	var sol := String(f["sol"])
	chips.add_child(PortadaMedio.chip(tx("solidez", sol), Tema.mal() if sol == "alta" else (Tema.ORO if sol == "media" else Tema.bien()), false))
	chips.add_child(PortadaMedio.chip(Idioma.t("Plazo: %s") % Tema.cuantos(int(f["resta"]), Idioma.t("semana"), Idioma.t("semanas")) if int(f["resta"]) > 0 else Idioma.t("Vence esta semana"), Tema.TEXTO_SUAVE, false))
	v.add_child(chips)
	if String(f["r"]) == "ignorar":
		v.add_child(Tema.etiqueta(tx("resultados", "ignorar"), 12, Tema.TEXTO_SUAVE))
	else:
		var ops := FilasUI.col(6)
		ops.name = "RespuestasFiltracion"
		for op in MediosAccion.RESPUESTAS:
			var vi := motor.mod.medios.filtracion_vista(op)
			var b := boton_texto(Idioma.t(String(datos()["respuestas"][op]["titulo"])), Idioma.t(String(datos()["respuestas"][op]["detalle"])),
				Tema.ROJO.darkened(0.35) if op == "desmentir" else (Tema.PANEL if op == "explicar" else FilasUI.HONDO))
			b.name = "Filtracion_" + op
			b.disabled = not bool(vi["ok"])
			if b.disabled:
				(b.get_parent() as Control).modulate.a = 0.55
			b.pressed.connect(func() -> void: _hacer(motor, func() -> Dictionary: return motor.mod.medios.responder(op), medio, refrescar))
			ops.add_child(b.get_parent())
		v.add_child(ops)
		Movimiento.escalonar(ops, 0.15)
	var tarjeta := FilasUI.tarjeta(v, Tema.OCEANO, Color(Tema.ROJO, 0.8))
	tarjeta.name = "Filtracion"
	if String(f["r"]) == "" and Movimiento.intenso():  # lo pendiente late una vez al aparecer (con «Reducir movimiento», solo el fundido)
		tarjeta.ready.connect(func() -> void: Movimiento.latido(tarjeta, 1.03), CONNECT_ONE_SHOT)
	return tarjeta


static func boton_texto(titulo: String, detalle: String, fondo: Color) -> Button:
	## Respuesta con el detalle completo en varias líneas (en 390 px no cabe en una): una tarjeta que crece con el texto (nunca menos de
	## 64 px) y, encima, un botón plano del mismo tamaño que recibe el toque. Devuelve el botón; la tarjeta es su padre. Al tocarla se hunde
	## y rebota como los demás botones (solo con animaciones).
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 64)
	var sb := Tema.caja(fondo, 14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	var v := FilasUI.col(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(Tema.etiqueta(titulo, 15, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(detalle, 11, Tema.TEXTO_SUAVE))
	card.add_child(v)
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(Tema.TACTIL, 64)
	var vacia := StyleBoxEmpty.new()
	for e in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(e, vacia)
	b.add_theme_stylebox_override("focus", Tema.caja(Color(0, 0, 0, 0), 14, Tema.ORO, 2))
	b.set_meta("sin_presion", true)  # la que se hunde es la tarjeta
	b.mouse_entered.connect(func() -> void: card.self_modulate = Color(1.08, 1.08, 1.08))
	b.mouse_exited.connect(func() -> void: card.self_modulate = Color.WHITE)
	b.button_down.connect(func() -> void: _hundir(card, 0.97, Movimiento.RAPIDO))
	b.button_up.connect(func() -> void: _hundir(card, 1.0, 0.24))
	card.add_child(b)
	return b


static func _hundir(c: Control, e: float, dur: float) -> void:
	if not Movimiento.activo() or not c.is_inside_tree():
		return
	c.pivot_offset = c.size * 0.5
	c.create_tween().tween_property(c, "scale", Vector2.ONE * e, dur).set_trans(Tween.TRANS_BACK if e >= 1.0 else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- nota de cada titular
static func nota(motor: MotorTurno, t: Dictionary, refrescar: Callable) -> Control:
	## Botón «Leer la nota» y, si está abierta, la nota con la relación con su periodista y las acciones (réplica y avisaje).
	var medio := String(t["medio"])
	var v := FilasUI.col(6)
	v.name = "Nota_" + medio
	var abierta_aqui := abierta == medio
	var tono := String(t["tono"])
	var rep: Dictionary = motor.mod.medios.replicas()
	var etiqueta := Idioma.t("Cerrar la nota") if abierta_aqui else (Idioma.t("Leer la nota y responder") if tono == "hostil" and not rep.has(medio) else Idioma.t("Leer la nota"))
	var b := Tema.boton_secundario(etiqueta, Tema.CREMA, 44.0)
	b.name = "AbrirNota_" + medio
	b.pressed.connect(func() -> void:
		abierta = "" if abierta == medio else medio
		refrescar.call(""))
	Movimiento.presion(b)
	v.add_child(b)
	if not abierta_aqui:
		return v
	var cuerpo := FilasUI.col(8)
	cuerpo.name = "Cuerpo"
	var leads: Array = datos().get("notas", {}).get(tono, [])
	if not leads.is_empty():
		var lead := Idioma.t(String(leads[int(t["h"]) % leads.size()])).replace("{medio}", TextosPrensa.nombre_medio(medio)).replace("{periodista}", _nombre_periodista(motor, medio))
		cuerpo.add_child(Tema.etiqueta(lead, 13, Tema.CREMA))
	var rel := motor.mod.medios.relacion(medio)
	var trato := motor.mod.medios.trato(medio)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var quien := Tema.etiqueta(Idioma.t("Relación con %s: %d/100 · %s") % [_nombre_periodista(motor, medio), roundi(rel), tx("tratos", trato)], 12, Tema.TEXTO_SUAVE)
	quien.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(quien)
	cuerpo.add_child(fila)
	var barra := FilasUI.chip_barra(rel, color_trato(trato))
	cuerpo.add_child(barra)
	Movimiento.barra(barra, rel, 0.0)
	if rep.has(medio):
		cuerpo.add_child(PortadaMedio.chip(Idioma.t("Réplica publicada") if int(rep[medio]) > 0 else Idioma.t("Réplica recortada"), Tema.bien() if int(rep[medio]) > 0 else Tema.mal(), false))
	var acciones := FilasUI.col(6)
	acciones.name = "Acciones"
	var vr := motor.mod.medios.replica_vista(medio)
	if tono == "hostil" and not rep.has(medio):
		var br := FilasUI.fila_boton([[Idioma.t("Pedir derecho a réplica"), 15, Tema.TINTA, true],
			[Idioma.t("%s de que la publiquen bien · %s") % [Tema.pct_frac(float(vr.get("prob", 0.0))), Tema.cuantos(int(vr.get("costo", 1)), Idioma.t("movimiento"), Idioma.t("movimientos"))] if bool(vr["ok"]) else razon(vr), 11, Tema.TINTA]], Tema.ORO, 60.0)
		br.name = "Replica_" + medio
		br.disabled = not bool(vr["ok"])
		br.pressed.connect(func() -> void: _hacer(motor, func() -> Dictionary: return motor.mod.medios.replicar(medio), medio, refrescar))
		Movimiento.presion(br)
		acciones.add_child(br)
	var va := motor.mod.medios.avisaje_vista(medio)
	var detalle := razon(va)
	if bool(va["ok"]):
		detalle = Idioma.t("Caja %s · relación +%s · cuota %s") % [Tema.dec_signo(-float(va["fiscal"])), Tema.dec(float(va["relacion"]), 0), Tema.pct_frac(float(va["cuota"]))]
		if bool(va["escrutinio"]):
			detalle += " · " + Idioma.t("habrá escrutinio")
	var ba := FilasUI.fila_boton([[Idioma.t("Poner avisaje estatal"), 15, Tema.TEXTO, true], [detalle, 11, FilasUI.ROJO_TEXTO if bool(va.get("escrutinio", false)) else Tema.TEXTO_SUAVE]], Tema.PANEL, 60.0)
	ba.name = "Avisaje_" + medio
	ba.disabled = not bool(va["ok"])
	ba.pressed.connect(func() -> void: _hacer(motor, func() -> Dictionary: return motor.mod.medios.avisar(medio), medio, refrescar))
	Movimiento.presion(ba)
	acciones.add_child(ba)
	cuerpo.add_child(acciones)
	v.add_child(FilasUI.tarjeta(cuerpo, FilasUI.HONDO, Color(Tema.ORO, 0.4)))
	Movimiento.aparecer(cuerpo)
	Movimiento.escalonar(acciones, 0.12)
	return v


# ---------------------------------------------------------------- resultado e historial
static func _hacer(motor: MotorTurno, accion: Callable, medio: String, refrescar: Callable) -> void:
	var ap := motor.estado.ind("aprobacion")
	var r: Dictionary = accion.call()
	if not bool(r.get("ok", false)):
		ultimo = {"texto": razon(r), "bueno": false, "delta": 0.0}
	else:
		var k := ""
		var bueno := true
		if r.has("exito"):
			k = "replica_bien" if bool(r["exito"]) else "replica_mal"
			bueno = bool(r["exito"])
		elif r.has("escrutinio"):
			k = "escrutinio" if bool(r["escrutinio"]) else "avisaje"
			bueno = not bool(r["escrutinio"])
		elif String(r.get("op", "")) == "explicar":
			k = "explicar_cierta" if bool(r["cierta"]) else "explicar_falsa"
			bueno = not bool(r["cierta"])
		else:
			k = String(r.get("op", "ignorar"))
		ultimo = {"texto": tx("resultados", k, medio, motor), "bueno": bueno, "delta": motor.estado.ind("aprobacion") - ap}
	refrescar.call(String(ultimo["texto"]))


static func resultado() -> Control:
	## Lo que acaba de pasar, con un destello del color del resultado (una sola vez).
	if ultimo.is_empty():
		return null
	var v := FilasUI.col(2)
	var bueno := bool(ultimo["bueno"])
	v.add_child(Tema.etiqueta(String(ultimo["texto"]), 13, Tema.TEXTO, false, 600))
	if absf(float(ultimo["delta"])) >= 0.01:
		v.add_child(Tema.etiqueta_corta(Idioma.t("Aprobación %s") % Tema.dec_signo(float(ultimo["delta"]), 2), 12, Tema.bien() if float(ultimo["delta"]) > 0.0 else FilasUI.ROJO_TEXTO, false, 600))
	var t := FilasUI.tarjeta(v, Color(Tema.bien() if bueno else Tema.mal(), 0.18), Color(Tema.bien() if bueno else Tema.mal(), 0.8))
	t.name = "ResultadoMedios"
	ultimo = {}
	Movimiento.aparecer(t)
	if Movimiento.intenso():
		t.ready.connect(func() -> void: Movimiento.destello(t, Tema.bien() if bueno else Tema.mal()), CONNECT_ONE_SHOT)
	return t


static func historial(motor: MotorTurno) -> Control:
	## Lo último que pasó con los medios (de lo más reciente a lo más antiguo).
	var h := motor.mod.medios.historial()
	if h.is_empty():
		return null
	var v := FilasUI.col(4)
	v.name = "HistorialMedios"
	v.add_child(FilasUI.titulo(Idioma.t("Lo último con los medios")))
	for i in range(h.size() - 1, maxi(-1, h.size() - 6), -1):
		var x: Dictionary = h[i]
		var r := int(x["r"])
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		var punto := ColorRect.new()
		punto.color = Tema.bien() if r > 0 else (Tema.mal() if r < 0 else Tema.TEXTO_SUAVE)
		punto.custom_minimum_size = Vector2(8, 8)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		var et := Tema.etiqueta(tx("historial", String(x["k"]), String(x["medio"])), 12, Tema.TEXTO)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(et)
		fila.add_child(Tema.etiqueta_corta(Idioma.t("Semana %d") % (int(x["s"]) - (motor.eventos.semana_abs() - motor.estado.turno_actual)), 11, Tema.TEXTO_SUAVE))
		v.add_child(fila)
	return FilasUI.tarjeta(v, Color(Tema.PANEL, 0.55))
