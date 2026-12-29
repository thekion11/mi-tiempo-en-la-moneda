class_name PanelQuina
extends RefCounted
## La quina de la Corte Suprema en la pestaña de instituciones (§IN; dueño, 23-dic-2026: «la desiganacion del poder judicial es
## interesante y suma dinanismo»): la vacante con su motivo, cupo, quórum y plazo; las cinco personas con cara, frase, mérito,
## independencia y cercanía, el sello «Por antigüedad» y sus votos esperados; las gestiones antes de votar; y la votación del Senado
## voto a voto, con los ausentes aparte y «Faltó un voto» cuando faltó uno. Solo presentación: todo lo decide Nombramientos.

const CUADROS_FILA := 10
const LADO := 14.0
const PASO_S := 0.035  # segundos entre un voto y el siguiente al contarlos
const PERFILES := {"independiente": "Independiente del gobierno", "cercano": "Cercano a tu gobierno", "neutro": "Ni cercano ni del todo independiente"}

static var _contados: Dictionary = {}  # votaciones ya contadas voto a voto (la animación se ve una vez)


static func crear(motor: MotorTurno, al_cambiar: Callable, rearmar: Callable, a: ArmadoPorPartes = null) -> Control:
	## Una tarjeta por vacante de quina abierta (vacío si no hay ninguna). Con `a`, cada candidatura es una pieza del armado por
	## partes del Congreso (FPS 29-dic-2026).
	var col := FilasUI.col(8)
	col.name = "PanelQuina"
	var nom := motor.mod.nom
	var sem := motor.eventos.semana_abs()
	for cid in nom.cfg().get("cargos", {}):  # lo aprobado esta semana: la votación voto a voto y quién asume
		var d: Dictionary = nom.leer().get("vac", {}).get(cid, {})
		var u: Dictionary = d.get("ultimo", {})
		if bool(u.get("aprobada", false)) and int(u["sem"]) == sem and int(u["total"]) > 0:
			col.add_child(_aprobado(motor, String(cid), d, u))
	for v in nom.vacantes():
		col.add_child(_vacante(motor, v, al_cambiar, rearmar, a))
	return col


static func _aprobado(motor: MotorTurno, cid: String, d: Dictionary, u: Dictionary) -> Control:
	var c := FilasUI.col(6)
	c.name = "AprobadoQuina"
	c.add_child(Tema.etiqueta(Idioma.t("El Senado aprobó a %s") % String(u["nombre"]), 14, Tema.bien(), true))
	var x := motor.mod.nom.candidato(String(u["cand"]))
	if not x.is_empty():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(_cara(x))
		var t := FilasUI.col(2)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_linea(t, Idioma.t(String(Jefaturas.cargo(motor, cid)["cargo"])), 12, Tema.TEXTO)
		_linea(t, "«%s»" % Idioma.t(String(x["frase"])), 11, Tema.TEXTO_SUAVE)
		h.add_child(t)
		c.add_child(h)
	c.add_child(tablero(int(u["si"]), int(u["min"]), int(u["total"]), int(u.get("ausentes", 0)), "%s:%d:%d" % [cid, int(d["ini"]), int(u["sem"])]))
	_linea(c, Idioma.t("%d a favor de %d necesarios · %d en contra · %d ausentes.") % [int(u["si"]), int(u["min"]), int(u["total"]) - int(u["si"]) - int(u.get("ausentes", 0)), int(u.get("ausentes", 0))], 11, Tema.TEXTO_SUAVE)
	return FilasUI.tarjeta(c, FilasUI.HONDO, Tema.bien())


static func _vacante(motor: MotorTurno, v: Dictionary, al_cambiar: Callable, rearmar: Callable, a: ArmadoPorPartes = null) -> Control:
	var nom := motor.mod.nom
	var c := nom.cfg()
	var cargo := Jefaturas.cargo(motor, String(v["cargo"]))
	var cuerpo := FilasUI.col(6)
	cuerpo.name = "Quina_" + String(v["cargo"])
	cuerpo.add_child(Tema.etiqueta_corta(Idioma.t("QUINA DE LA CORTE SUPREMA"), 10, Tema.ORO, true))
	var t := Tema.etiqueta(Idioma.t("Vacante: %s") % Idioma.t(String(cargo["cargo"])), 15, Tema.TEXTO, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cuerpo.add_child(t)
	var hoy := motor.legal.senado_hoy(motor.estado, cargo["quorum"])
	var lineas := [Idioma.t("Quien ocupaba el cargo %s.") % Idioma.t(String(c["textos"]["motivos"][v["motivo"]])), Idioma.t(String(c["textos"]["cupos"][v["cupo"]])),
		Idioma.t("El Senado aprueba por dos tercios de sus miembros en ejercicio: %d de %d votos (%s).") % [int(hoy["minimo"]), int(hoy["total"]), String(cargo["cita"])]]
	if int(v["atraso"]) >= 1:
		lineas.append(Idioma.t("Venció el plazo: la Corte reclama y cada semana cuesta aprobación (semana %d de %d).") % [int(v["atraso"]), int(c["atraso"]["tope_semanas"])])
	else:
		lineas.append(Idioma.t("Plazo para proponer: %s.") % Tema.cuantos(int(v["quedan"]), "semana", "semanas"))
	if nom.reforma():
		lineas.append(Idioma.t("Con el nuevo sistema de nombramientos la lista viene ordenada y, si vence el plazo, asume la primera persona."))
	for l in lineas:
		var e := Tema.etiqueta(l, 11, Tema.ORO if l == lineas[lineas.size() - 1] and int(v["atraso"]) >= 1 else Tema.TEXTO_SUAVE)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cuerpo.add_child(e)
	var d := nom.datos_vac(v)
	var u: Dictionary = d.get("ultimo", {})
	if not u.is_empty() and not bool(u.get("aprobada", false)):
		cuerpo.add_child(_resultado(motor, v, u, al_cambiar, rearmar))
	var prop := String(d.get("prop", ""))
	var q := nom.quina(v)
	if prop != "":
		for x in q:
			if String(x["id"]) == prop:
				cuerpo.add_child(_propuesto(motor, v, x, al_cambiar, rearmar))
	else:
		var sem := motor.eventos.semana_abs()
		if int(d.get("espera", -1)) > sem:
			cuerpo.add_child(Tema.etiqueta(Idioma.t("La Corte completa la quina: podrás proponer en %s.") % Tema.cuantos(int(d["espera"]) - sem, "semana", "semanas"), 12, Tema.ORO))
		for x in q:
			ArmadoPorPartes.en(a, cuerpo, func() -> Node: return _candidato(motor, v, x, al_cambiar, rearmar))
	ArmadoPorPartes.en(a, cuerpo, func() -> Node: return FilasUI.nota(Idioma.t("Regla real: art. 78 y art. 85 de la Constitución. Personas ficticias; votos, gestiones y efectos ilustrativos del juego.")))
	return FilasUI.tarjeta(cuerpo)


static func _cara(x: Dictionary, escala: int = 2) -> Control:
	var cara := PersonajePixel.new()
	cara.id = String(x["id"])
	cara.nombre = String(x["nombre"])
	cara.rol = "ministro"
	cara.pistas = {"alias": String(x["nombre"]), "retrato": x.get("retrato", {})}
	cara.encuadre = "medio"
	cara.escala = escala
	cara.animado = false
	cara.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return cara


static func _ficha(motor: MotorTurno, v: Dictionary, x: Dictionary) -> HBoxContainer:
	## Cara, nombre, cargo, sellos, frase, sus cifras, su perfil, la sombra si la revisaste y los votos que esperas hoy.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_cara(x))
	var t := FilasUI.col(2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(String(x["nombre"]), 13, Tema.TEXTO, true))
	var sellos: Array = [Idioma.t(String(x["cargo"]))]
	if bool(x.get("antiguedad_sello", false)):
		sellos.append(Idioma.t("Por antigüedad"))
	if String(x.get("bancada", "")) != "":
		sellos.append(Idioma.t("La pide %s") % String(motor.coalicion.partidos.get(String(x["bancada"]), {}).get("sigla", x["bancada"])))
	_linea(t, " · ".join(sellos), 11, Tema.ORO if sellos.size() > 1 else Tema.TEXTO_SUAVE)
	_linea(t, "«%s»" % Idioma.t(String(x["frase"])), 11, Tema.TEXTO)
	_linea(t, Idioma.t("Mérito %d · independencia %d · cercanía %d") % [int(x["merito"]), int(x["independencia"]), int(x["cercania"])], 11, Tema.TEXTO_SUAVE)
	var pf := String(x.get("perfil", "neutro"))
	_linea(t, Idioma.t(String(PERFILES.get(pf, pf))), 11, Tema.bien() if pf == "independiente" else (Tema.ORO if pf == "cercano" else Tema.TEXTO_SUAVE))
	if bool(x.get("visto", false)):
		_linea(t, Idioma.t("Antecedentes: %s") % Idioma.t(String(x["sombra"])), 11, Tema.TEXTO_SUAVE)
	var vv := NombramientosSenado.votos(motor, motor.mod.nom, v, x)
	_linea(t, Idioma.t("Votos esperados hoy: %d de %d necesarios · lo aprueba %s") % [int(vv["total"]), int(vv["minimo"]), Tema.pct_frac(float(vv["prob"]))], 12,
		Tema.bien() if int(vv["total"]) >= int(vv["minimo"]) else Tema.mal())
	h.add_child(t)
	return h


static func _linea(col: VBoxContainer, texto: String, tam: int, color: Color) -> void:
	var l := Tema.etiqueta(texto, tam, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)


static func _boton(texto: String, meta: String, ver: Dictionary, accion: Callable) -> Button:
	var b := Tema.boton(texto, Tema.PANEL, Tema.TEXTO, 12, 48)  # sobre las tarjetas hundidas de cada persona
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.set_meta("quina", meta)
	b.disabled = not bool(ver["ok"])
	b.tooltip_text = "" if bool(ver["ok"]) else Razones.texto(ver)
	b.pressed.connect(accion)
	return b


static func _hacer(r: Dictionary, al_cambiar: Callable, rearmar: Callable, texto_ok: String) -> void:
	Feedback.sonar("decision")
	if al_cambiar.is_valid():
		al_cambiar.call(texto_ok if bool(r.get("ok", false)) else Razones.texto(r))
	rearmar.call()


static func _candidato(motor: MotorTurno, v: Dictionary, x: Dictionary, al_cambiar: Callable, rearmar: Callable) -> Control:
	var nom := motor.mod.nom
	var cid := String(v["cargo"])
	var id := String(x["id"])
	var col := FilasUI.col(6)
	col.add_child(_ficha(motor, v, x))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var costo := int(nom.cfg()["costo_proponer"])
	var b := _boton(Idioma.t("Proponer al Senado (%s)") % Tema.cuantos(costo, "movimiento", "movimientos"), "proponer:%s:%s" % [cid, id],
		NombramientosSenado.verificar(motor, nom, "quina_elegir", cid, id, ""), func() -> void:
			_hacer(nom.proponer(cid, id), al_cambiar, rearmar, Idioma.t("Propusiste a %s al Senado.") % String(x["nombre"])))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(b)
	if not bool(x.get("visto", false)):
		var g := NombramientosSenado.gestion_def(motor, "audiencia_previa")
		var b2 := _boton(Idioma.t("%s (%s)") % [Idioma.t(String(g["titulo"])), Tema.cuantos(int(g["movimientos"]), "movimiento", "movimientos")], "audiencia:%s:%s" % [cid, id],
			NombramientosSenado.verificar(motor, nom, "quina_gestion", cid, id, "audiencia_previa||"), func() -> void:
				var r := nom.gestion(cid, id, "audiencia_previa")
				_hacer(r, al_cambiar, rearmar, Idioma.t("Antecedentes: %s") % Idioma.t(String(r.get("sombra", "")))))
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(b2)
	col.add_child(fila)
	return FilasUI.tarjeta(col, FilasUI.HONDO)


static func _propuesto(motor: MotorTurno, v: Dictionary, x: Dictionary, al_cambiar: Callable, rearmar: Callable) -> Control:
	## La persona propuesta, las gestiones que quedan y los botones de votar y retirar.
	var nom := motor.mod.nom
	var c := nom.cfg()
	var cid := String(v["cargo"])
	var id := String(x["id"])
	var col := FilasUI.col(6)
	col.add_child(Tema.etiqueta_corta(Idioma.t("TU CANDIDATURA"), 10, Tema.ORO, true))
	col.add_child(_ficha(motor, v, x))
	var hechas: Array = x.get("gestiones", [])
	var max_g := int(c["max_gestiones"])
	_linea(col, Idioma.t("Gestiones antes de votar: %d de %d.") % [hechas.size(), max_g], 11, Tema.TEXTO_SUAVE)
	for g in c["gestiones"]:
		var gid := String(g["id"])
		if hechas.has(gid):
			_linea(col, Idioma.t("Hecho: %s") % Idioma.t(String(g["titulo"])), 11, Tema.bien())
			continue
		if gid == "negociar_bancada":
			_bancadas(motor, col, v, x, g, al_cambiar, rearmar)
			continue
		var b := _boton(Idioma.t("%s (%s)\n%s") % [Idioma.t(String(g["titulo"])), Tema.cuantos(int(g["movimientos"]), "movimiento", "movimientos"), Idioma.t(String(g["detalle"]))],
			"gestion:%s:%s" % [cid, gid], NombramientosSenado.verificar(motor, nom, "quina_gestion", cid, id, "%s||" % gid), func() -> void:
				var r := nom.gestion(cid, id, gid)
				var tx := Idioma.t("Ganaste %s.") % Tema.cuantos(int(r.get("votos", 0)), "voto", "votos")
				if bool(r.get("filtrada", false)):
					tx = Idioma.t("La reunión se filtró: la prensa habla de tráfico de influencias.")
				_hacer(r, al_cambiar, rearmar, tx))
		col.add_child(b)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var bv := _boton(Idioma.t("Votar en el Senado"), "votar:" + cid, NombramientosSenado.verificar(motor, nom, "quina_votar", cid, "", ""), func() -> void:
		var r := nom.votar(cid)
		var tx := Idioma.t("El Senado aprobó a %s: %d votos de %d.") % [String(x["nombre"]), int(r.get("voto", {}).get("senado", 0)), int(r.get("voto", {}).get("min_senado", 0))] if bool(r.get("aprobada", false)) \
				else Idioma.t("El Senado rechazó a %s: %d votos de %d.") % [String(x["nombre"]), int(r.get("voto", {}).get("senado", 0)), int(r.get("voto", {}).get("min_senado", 0))]
		_hacer(r, al_cambiar, rearmar, tx))
	Tema.colorear(bv, Tema.ORO, Tema.TINTA)
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(bv)
	var br := _boton(Idioma.t("Retirar el nombre (%s de capital)") % Tema.dec(-float(c["retirar"]["efectos"][0]["delta"])), "retirar:" + cid,
		NombramientosSenado.verificar(motor, nom, "quina_retirar", cid, "", ""), func() -> void:
			_hacer(nom.retirar(cid), al_cambiar, rearmar, Idioma.t("Retiraste el nombre. La Corte propone a otra persona.")))
	br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(br)
	col.add_child(fila)
	return FilasUI.tarjeta(col, FilasUI.HONDO, Tema.ORO)


static func _bancadas(motor: MotorTurno, col: VBoxContainer, v: Dictionary, x: Dictionary, g: Dictionary, al_cambiar: Callable, rearmar: Callable) -> void:
	## «Conversar con una bancada»: las que más se inclinan por esta persona, con un botón por oferta.
	var nom := motor.mod.nom
	var cid := String(v["cargo"])
	var id := String(x["id"])
	var bs := NombramientosSenado.bancadas(motor, x)
	if bs.is_empty():
		return
	_linea(col, Idioma.t("%s (%s): %s") % [Idioma.t(String(g["titulo"])), Tema.cuantos(int(g["movimientos"]), "movimiento", "movimientos"), Idioma.t(String(g["detalle"]))], 11, Tema.TEXTO)
	for bk in bs:
		var bid := String(bk["id"])
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		for o in g["ofertas"]:
			var oid := String(o["id"])
			var gan := NombramientosSenado.ganancia_bancada(motor, x, bid, oid)
			var ver := NombramientosSenado.verificar(motor, nom, "quina_gestion", cid, id, "negociar_bancada|%s|%s" % [bid, oid])
			var b := _boton(Idioma.t("%s: %s\n+%s") % [String(bk["sigla"]), Idioma.t(String(o["titulo"])), Tema.cuantos(gan, "voto", "votos")], "bancada:%s:%s" % [bid, oid], ver, func() -> void:
				var r := nom.gestion(cid, id, "negociar_bancada", bid, oid)
				_hacer(r, al_cambiar, rearmar, Idioma.t("%s te dará %s.") % [String(bk["sigla"]), Tema.cuantos(int(r.get("votos", 0)), "voto", "votos")]))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fila.add_child(b)
		col.add_child(fila)


static func _resultado(motor: MotorTurno, v: Dictionary, u: Dictionary, al_cambiar: Callable, rearmar: Callable) -> Control:
	## La última votación (rechazada) voto a voto y, si faltó uno, «Faltó un voto» con tus tres respuestas.
	var nom := motor.mod.nom
	var col := FilasUI.col(6)
	col.name = "VotoQuina"
	var falto := bool(u.get("falto_uno", false))
	col.add_child(Tema.etiqueta(Idioma.t("Faltó un voto") if falto else Idioma.t("El Senado rechazó a %s") % String(u["nombre"]), 14, Tema.mal(), true))
	col.add_child(tablero(int(u["si"]), int(u["min"]), int(u["total"]), int(u.get("ausentes", 0)), "%s:%d" % [String(v["clave"]), int(u["sem"])]))
	_linea(col, Idioma.t("%d a favor de %d necesarios · %d en contra · %d ausentes.") % [int(u["si"]), int(u["min"]), int(u["total"]) - int(u["si"]) - int(u.get("ausentes", 0)), int(u.get("ausentes", 0))], 11, Tema.TEXTO_SUAVE)
	if falto:
		var vals := {"candidato": String(u["nombre"]), "si": str(int(u["si"])), "min": str(int(u["min"]))}
		_linea(col, Idioma.t(nom.texto("falto_un_voto_texto", vals)), 12, Tema.TEXTO)
		if not bool(u.get("reac", false)):
			var ops: Array = nom.cfg()["reaccion_un_voto"]
			for i in ops.size():
				var k := i
				col.add_child(_boton(Idioma.t(String(ops[i]["texto"])), "reaccion:%d" % i, NombramientosSenado.verificar(motor, nom, "quina_reaccion", String(v["cargo"]), "", str(i)), func() -> void:
					_hacer(nom.reaccionar(String(v["cargo"]), k), al_cambiar, rearmar, PanelRedes.texto_efectos(nom.cfg()["reaccion_un_voto"][k]["efectos"]))))
	return FilasUI.tarjeta(col, FilasUI.HONDO, Tema.mal())


static func tablero(si: int, minimo: int, total: int, ausentes: int, clave: String) -> Control:
	## Los votos del Senado como cuadros: a favor (verde), el que marca el mínimo (con borde de oro), en contra (rojo) y ausentes (gris).
	## La primera vez que se ve una votación, los votos a favor se encienden uno a uno.
	var g := GridContainer.new()
	g.name = "TableroVotos"
	g.columns = CUADROS_FILA
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	var cuadros: Array[Panel] = []
	for i in total:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(LADO, LADO)
		var color := Tema.bien() if i < si else (Tema.TEXTO_SUAVE if i >= total - ausentes else Tema.mal())
		var borde := Tema.ORO if i == minimo - 1 else Color(0, 0, 0, 0)
		p.add_theme_stylebox_override("panel", Tema.caja(color, 3, borde, 2 if i == minimo - 1 else 0))
		g.add_child(p)
		cuadros.append(p)
	if not _contados.has(clave) and not Ajustes.reducir:
		_contados[clave] = true
		for i in mini(si, cuadros.size()):
			cuadros[i].modulate.a = 0.15
		g.ready.connect(func() -> void:
			var tw := g.create_tween()
			for i in mini(si, cuadros.size()):
				tw.tween_property(cuadros[i], "modulate:a", 1.0, PASO_S))
	return g
