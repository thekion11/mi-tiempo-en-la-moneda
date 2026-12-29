class_name SeccionPlebiscito
extends RefCounted
## Plebiscito en la pestaña Congreso (sim/plebiscito.gd; dueño, 15-dic-2026, idea 7). Sin campaña: las medidas que puedes llevar a votación
## popular, con su fecha (Art. 129 CPR: 120 días después del decreto, en domingo), cuántas semanas dura la campaña y su costo. En campaña:
## la vocera cuenta cómo va el Sí, un gráfico con cada encuesta publicada y la línea del 50 %, las semanas que faltan y las acciones de
## campaña de la semana (una por semana) con su costo. Al final, el historial de plebiscitos. Solo presentación.

const ALTO_GRAFICO := 120.0
const MAX_CANDIDATOS := 4


static func crear(motor: MotorTurno, cambio: Callable) -> Control:
	## Tarjeta del plebiscito (null si no aplica: fuera del gobierno o sin la sección en los datos).
	var pl := motor.mod.plebiscito
	if pl.cfg().is_empty() or motor.estado.etapa != "gobierno":
		return null
	var col := FilasUI.col(8)
	col.name = "SeccionPlebiscito"
	col.add_child(Tema.etiqueta(Idioma.t("PLEBISCITO"), 10, Tema.ORO, true))
	if pl.en_campana():
		_campana(motor, col, cambio)
	else:
		_convocar(motor, col, cambio)
	for h in pl.historial():
		col.add_child(Tema.etiqueta(Idioma.t("%s · Sí %s %% · %s") % [Idioma.t(String(motor._cartas_por_id[h["carta"]]["titulo"])), Tema.dec(float(h["si"])), Idioma.t("ganado") if bool(h["gana"]) else Idioma.t("perdido")], 11, Tema.bien() if bool(h["gana"]) else Tema.mal(), false, 600))
	col.add_child(Plegable.con_fuente("Art. 128 y 129 CPR: el Presidente convoca a plebiscito cuando las Cámaras insisten por dos tercios en una reforma que el Presidente observó; aquí se simplifica a una reforma tuya en trámite o rechazada. Campaña y encuestas ilustrativas.", 10))
	col.add_child(FilasUI.nota(Idioma.t("La consulta ciudadana sobre una ley es ficticia: el Art. 15 CPR solo permite las votaciones que la Constitución prevé.")))
	return FilasUI.tarjeta(col, Tema.PANEL)


static func _convocar(motor: MotorTurno, col: VBoxContainer, cambio: Callable) -> void:
	var pl := motor.mod.plebiscito
	col.add_child(Tema.etiqueta(Idioma.t("Lleva una reforma o una ley a votación popular. Si gana el Sí, rige y tu capital crece; si gana el No, pierdes mucho capital."), 12, Tema.TEXTO_SUAVE))
	var cand := pl.candidatos()
	if cand.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("Ninguna medida califica hoy: presenta una reforma constitucional o una ley importante en la agenda legislativa."), 12, Tema.TEXTO_SUAVE))
	for c in cand.slice(0, MAX_CANDIDATOS):
		var v := FilasUI.col(3)
		var t: Dictionary = pl.cfg()["tipos"][c["tipo"]]
		v.add_child(Tema.etiqueta(String(c["titulo"]), 12, Tema.TEXTO, true))
		var ver := pl.verificar(String(c["tipo"]), String(c["carta_id"]))
		var cuando := (Idioma.t("votación el %s · %s de campaña") % [_fecha(String(ver["fecha"])), Tema.cuantos(int(ver["semanas"]) - 1, "semana", "semanas")]) if bool(ver["ok"]) else Razones.texto(ver)
		v.add_child(Tema.etiqueta("%s%s · %s" % [Idioma.t(String(t["titulo"])), Idioma.t(" (rechazada en el Congreso)") if String(c["origen"]) == "rechazada" else "", cuando], 11, Tema.TEXTO_SUAVE))
		var b := Tema.boton(Idioma.t("Convocar · %s de capital") % Tema.dec(float(c["costo"]), 0), Tema.ROJO, Tema.TEXTO, 13, 44)
		b.name = "Convocar"
		b.disabled = not bool(c["ok"])
		var tipo := String(c["tipo"])
		var cid := String(c["carta_id"])
		b.pressed.connect(func() -> void:
			var r := pl.convocar(tipo, cid)
			cambio.call((Idioma.t("Plebiscito convocado: se vota el %s. Haz campaña cada semana.") % _fecha(String(r["fecha"]))) if bool(r["ok"]) else Razones.texto(r)))
		v.add_child(b)
		col.add_child(FilasUI.tarjeta(v, Tema.OCEANO.lightened(0.06)))


static func _campana(motor: MotorTurno, col: VBoxContainer, cambio: Callable) -> void:
	var pl := motor.mod.plebiscito
	var p := pl.actual()
	var faltan := maxi(0, int(p["voto"]) - motor.eventos.semana_abs())
	var pm := pl.promedio()
	col.add_child(Tema.etiqueta(String(motor._cartas_por_id[p["carta"]]["titulo"]), 14, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("%s · votación el %s · %s") % [Idioma.t(String(pl.cfg()["tipos"][p["tipo"]]["titulo"])), _fecha(String(p["fecha"])), Idioma.t("esta semana") if faltan == 0 else (Idioma.t("faltan %s") % Tema.cuantos(faltan, "semana", "semanas"))], 11, Tema.TEXTO_SUAVE))
	var texto := Idioma.t("Aún no hay encuestas: la primera sale esta semana.") if pm < 0.0 else \
		(Idioma.t("El Sí va en %s %% en las encuestas. %s") % [Tema.dec(pm, 0), Idioma.t("Vamos bien, pero no hay que confiarse.") if pm >= 52.0 else (Idioma.t("Está muy parejo: cada semana de campaña cuenta.") if pm >= 47.0 else Idioma.t("Vamos perdiendo: hay que dar vuelta la campaña."))])
	col.add_child(CabeceraPersonaje.crear({"nombre": Elenco.de("vocera")["nombre"], "grupo": "prensa", "rol": Elenco.cargo("vocera")}, texto, "contento" if pm >= 52.0 else "preocupado"))
	col.add_child(grafico(pl.encuestas()))
	var usada := (p["acc"] as Dictionary).has(str(motor.eventos.semana_abs()))
	col.add_child(Tema.etiqueta(Idioma.t("Ya hiciste la acción de campaña de esta semana.") if usada else Idioma.t("Acción de campaña de esta semana (una por semana):"), 12, Tema.ORO if not usada else Tema.TEXTO_SUAVE, false, 600))
	for a in pl.cfg()["acciones"]:
		var id := String(a["id"])
		var ok := bool(pl.verificar_accion(id)["ok"])
		var costo: Array[String] = []
		for k in ["capital", "fiscal", "cohesion"]:
			if float(a[k]) < 0.0:
				costo.append(Idioma.t("%s de %s") % [Tema.dec(-float(a[k])), Idioma.t({"capital": "capital", "fiscal": "caja", "cohesion": "cohesión"}[k])])
		var det := Idioma.t("+%s al Sí%s%s") % [Tema.dec(float(a["campana"])), Idioma.t(" con riesgo") if a.has("riesgo") else "", (Idioma.t(" · cuesta ") + ", ".join(costo)) if not costo.is_empty() else Idioma.t(" · sin costo")]
		var b := FilasUI.fila_boton([[String(a["titulo"]), 13, Tema.TINTA if ok else Tema.TEXTO_SUAVE, true], [det, 11, Tema.GRIS_CLARO if ok else Tema.TEXTO_SUAVE]], Tema.CREMA if ok else Tema.OCEANO.lightened(0.1), 60.0)
		b.name = "Campana_" + id
		b.tooltip_text = String(a["detalle"])
		b.disabled = not ok
		b.pressed.connect(func() -> void:
			var r := pl.campana(id)
			cambio.call((Idioma.t("Campaña: el Sí %s %s puntos.") % [Idioma.t("sube") if float(r["delta"]) >= 0.0 else Idioma.t("baja"), Tema.dec(absf(float(r["delta"])))]) if bool(r["ok"]) else Razones.texto(r)))
		col.add_child(b)


static func grafico(enc: Array) -> Control:
	## Encuestas del Sí: un punto por encuesta publicada, la línea del promedio móvil y la del 50 %.
	var c := Control.new()
	c.name = "GraficoPlebiscito"
	c.custom_minimum_size = Vector2(0, ALTO_GRAFICO)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var w := c.size.x
		var h := c.size.y
		c.draw_rect(Rect2(0, 0, w, h), Tema.OCEANO.lightened(0.04))
		var y := func(v: float) -> float: return h - 8.0 - (clampf(v, 30.0, 70.0) - 30.0) / 40.0 * (h - 16.0)
		c.draw_dashed_line(Vector2(0, y.call(50.0)), Vector2(w, y.call(50.0)), Tema.TEXTO_SUAVE, 1.0, 6.0)
		if enc.is_empty():
			return
		var s0 := int(enc[0]["sem"])
		var s1 := maxi(s0 + 1, int(enc[enc.size() - 1]["sem"]))
		var x := func(s: int) -> float: return 10.0 + float(s - s0) / float(s1 - s0) * (w - 20.0)
		var prom: PackedVector2Array = []
		var ult := {}
		for e in enc:
			c.draw_circle(Vector2(x.call(int(e["sem"])), y.call(float(e["si"]))), 2.5, Color(Tema.CREMA, 0.7))
			ult[String(e["enc"])] = float(e["si"])
			var s := 0.0
			for k in ult:
				s += float(ult[k])
			prom.append(Vector2(x.call(int(e["sem"])), y.call(s / float(ult.size()))))
		if prom.size() >= 2:
			c.draw_polyline(prom, Tema.ORO, 2.5, true))
	var v := FilasUI.col(2)
	v.add_child(c)
	var ley := HFlowContainer.new()
	ley.add_theme_constant_override("h_separation", 8)
	for par in [[Tema.ORO, Idioma.t("promedio")], [Tema.CREMA, Idioma.t("cada encuesta")], [Tema.TEXTO_SUAVE, "50 %"]]:
		ley.add_child(Icono.crear("dot", par[0], 12.0))
		ley.add_child(Tema.etiqueta_corta(par[1], 10, Tema.TEXTO_SUAVE))
	v.add_child(ley)
	return v


static func _fecha(iso: String) -> String:
	## «13 de junio de 2027» desde una fecha ISO.
	var p := iso.split("-")
	if p.size() != 3:
		return iso
	const MESES := ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
	return Idioma.t("%d de %s de %s") % [int(p[2]), Idioma.t(MESES[clampi(int(p[1]) - 1, 0, 11)]), p[0]]
