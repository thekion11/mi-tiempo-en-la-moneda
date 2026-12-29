class_name FichaEmpresa
extends RefCounted
## Ficha de una empresa del Estado (r12, dueño 16-dic-2026: «las empresas del estado son practicamente puros numeros, sin
## profundidad y sin estetica»; docs/DECISIONES.md §R12-EMP). De arriba abajo: emblema y nombre, qué hace en palabras simples
## con un dato real, sus cifras (resultado, retiro al Fisco, personal), dónde opera, el conflicto abierto si lo hay (huelga o
## escándalo, con tres respuestas), la gerencia con rostro y los candidatos por perfil, las decisiones agrupadas con sus
## consecuencias a la vista (caja, resultado, aprobación, empleo regional), su historia reciente y la propiedad (por ley).
## Cada botón llama a MotorEmpresas.actuar y rehace la ficha con el resultado. Gerencias: personajes ficticios.

const PERFILES: Array[String] = ["tecnico", "carrera", "operador"]


static func crear(motor: MotorTurno, e: Dictionary, aviso: String = "") -> Control:
	## Ficha completa (Volver o Atrás la cierran); con control total, también la gestión. `aviso`: resultado de la última acción.
	var velo := ColorRect.new()
	velo.name = "FichaEmpresa"
	velo.color = Tema.OCEANO
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	velo.set_meta("atras", velo.queue_free)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 760.0)
	col.offset_right = -Disposicion.lado(16.0, 760.0)
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0
	col.add_theme_constant_override("separation", 8)
	velo.add_child(col)
	var cab := HBoxContainer.new()
	var t := Tema.etiqueta_corta("FICHA DE EMPRESA", 10, Tema.TEXTO_SUAVE, false, 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	var volver := Tema.boton_secundario("Volver", Tema.CREMA, 44)
	volver.name = "BotonVolverFicha"
	volver.pressed.connect(velo.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cuerpo := VBoxContainer.new()
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 10)
	sc.add_child(cuerpo)
	col.add_child(sc)
	cuerpo.add_child(_cabecera(motor, e))
	if aviso != "":
		var av := Tema.etiqueta(aviso, 12, Tema.TINTA, false, 600)
		av.name = "AvisoEmpresa"
		var caja := PanelContainer.new()
		caja.add_theme_stylebox_override("panel", Tema.caja(Tema.ORO, 10))
		caja.add_child(av)
		cuerpo.add_child(caja)
	cuerpo.add_child(_cifras(motor, e))
	var gestion: bool = String(e["control"]) == "total" and not motor.catalogo_leyes.get("empresas_estado", {}).get("acciones", {}).is_empty()
	if gestion and not motor.mod.empresas.epi.de(String(e["id"])).is_empty():
		cuerpo.add_child(_episodio(motor, e, velo))
	cuerpo.add_child(_gerencia(motor, e, velo, gestion))
	if gestion:
		_decisiones(motor, e, cuerpo, velo)
	cuerpo.add_child(_historia(motor, e))
	if gestion:
		_propiedad(motor, e, cuerpo, velo)
	if bool(e.get("creada", false)):
		cuerpo.add_child(FilasUI.nota("Empresa creada en la partida."))
	cuerpo.add_child(FilasUI.nota(Idioma.t("Cifras ilustrativas (1 punto fiscal ≈ US$%s M). Gerencias y candidatos: personajes ficticios.") % Tema.miles(roundi(UnidadFiscal.a_musd(motor.catalogo_leyes, 1.0)))))
	return velo


static func _seccion(texto: String) -> Label:
	return Tema.etiqueta(texto.to_upper(), 10, Tema.ORO, false, 700)


static func _tarjeta(hijo: Control, borde: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.PANEL, 14, borde, 2 if borde.a > 0.0 else 0))
	p.add_child(hijo)
	return p


static func _cabecera(motor: MotorTurno, e: Dictionary) -> Control:
	var p := PerfilEmpresa.de(e)
	var v := FilasUI.col(6)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	fila.add_child(PerfilEmpresa.emblema(e, 64.0))
	var nombres := FilasUI.col(0)
	nombres.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var corto := Tema.etiqueta(PerfilEmpresa.corto(e), 22, Tema.TEXTO, true)
	corto.name = "NombreCorto"
	nombres.add_child(corto)
	nombres.add_child(Tema.etiqueta(Idioma.t(String(e["nombre"])), 11, Tema.TEXTO_SUAVE))
	var sec := Idioma.t(String(PantallaEmpresas.SECTORES.get(String(e["sector"]), String(e["sector"]))))
	var ctl := Idioma.t("Control total") if String(e["control"]) == "total" else Idioma.t("Participación %d %%") % int(e["participacion_estado"])
	nombres.add_child(Tema.etiqueta("%s · %s" % [sec, ctl], 11, EmblemaEmpresa.color_de(String(p["color"])).lightened(0.3), false, 600))
	fila.add_child(nombres)
	v.add_child(fila)
	var que := Tema.etiqueta(Idioma.t(String(p["que_hace"])), 13, Tema.TEXTO)
	que.name = "QueHace"
	v.add_child(que)
	var extra: Array[String] = []
	if String(p.get("dato", "")) != "":
		extra.append(Idioma.t(String(p["dato"])))
	if String(p.get("creada", "")) != "":
		extra.append(Idioma.t("Creada en %s.") % String(p["creada"]))
	if not extra.is_empty():
		v.add_child(Tema.etiqueta(" ".join(extra), 11, Tema.TEXTO_SUAVE))
	v.add_child(Tema.etiqueta(Idioma.t("Opera en: %s. Ministerio: %s.") % [PerfilEmpresa.regiones(motor, e),
			Idioma.t(String(motor.catalogo_ministros.get(String(e.get("ministerio_relacionado", "")), {}).get("cartera", "sin ministerio relacionado")))], 11, Tema.TEXTO_SUAVE))
	return _tarjeta(v, EmblemaEmpresa.color_de(String(p["color"])))


static func _dato(titulo: String, valor: String, color: Color) -> Control:
	var v := FilasUI.col(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta_corta(titulo.to_upper(), 10, Tema.TEXTO_SUAVE, false, 700))
	v.add_child(Tema.etiqueta(valor, 15, color, true))
	return v


static func _cifras(motor: MotorTurno, e: Dictionary) -> Control:
	## Tres cifras grandes (resultado del año, retiro al Fisco, personal) y el precio ligado y el modelo debajo.
	var me: MotorEmpresas = motor.mod.empresas
	var r: float = me.resultado_anual(e)
	var s := me.estado_de(String(e["id"]))
	var v := FilasUI.col(6)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var musd := roundi(UnidadFiscal.a_musd(motor.catalogo_leyes, r))
	var res := _dato(Idioma.t("Utilidad") if r >= 0.0 else Idioma.t("Déficit"), "%sUS$%s M" % ["−" if r < 0.0 else "", Tema.miles(absi(musd))], Tema.bien() if r >= 0.0 else Tema.mal())
	fila.add_child(res)
	CifraViva.rehecha(res.get_child(1) as Label, motor, "empresa." + String(e["id"]), float(musd), func(x: float) -> String: return "%sUS$%s M" % ["−" if x < 0.0 else "", Tema.miles(absi(roundi(x)))])  # tras una decisión cuenta desde lo que se veía antes
	if String(e["control"]) == "total":
		fila.add_child(_dato(Idioma.t("Al Fisco"), Tema.pct_frac(float(s["retiro"])), Tema.ORO))
	fila.add_child(_dato(Idioma.t("Personal"), "%s" % Tema.miles(roundi(float(e.get("dotacion", 0)) * float(s["dot"]))), Tema.TEXTO))
	v.add_child(fila)
	var base := float(e["resultado_anual_ilustrativo"])
	var lineas: Array[String] = [Idioma.t("Resultado base %s; hoy %s.") % [PantallaEmpresas.usd(motor, base), PantallaEmpresas.usd(motor, r)], texto_precio(motor, e)]
	if String(e["control"]) == "total":
		lineas.append(Idioma.t("Modelo de gestión: %s.") % nombre_modelo(motor, String(e["id"])))
	v.add_child(Tema.etiqueta(" ".join(lineas), 11, Tema.TEXTO_SUAVE))
	return _tarjeta(v)


static func texto_precio(motor: MotorTurno, e: Dictionary) -> String:
	## Precio ligado y su efecto de hoy sobre el resultado («ligada al precio de el cobre: hoy +12 % sobre su resultado base»).
	var liga: Variant = e.get("ligada_a", null)
	if liga == null:
		return Idioma.t("No está ligada a un precio internacional.")
	var f: float = motor.mod.empresas.factor(e)
	var nombre := Idioma.t(String(PantallaEmpresas.PRECIOS.get(String(liga), String(liga))))
	if is_equal_approx(f, 1.0):
		return Idioma.t("Ligada al precio de %s: hoy sin efecto sobre su resultado base.") % nombre
	return Idioma.t("Ligada al precio de %s: hoy %s %d %% sobre su resultado base.") % [nombre, "+" if f > 1.0 else "−", roundi(absf(f - 1.0) * 100.0)]


static func nombre_modelo(motor: MotorTurno, id: String) -> String:
	var mo: String = motor.mod.empresas.prop.modelo_de(id)
	if mo == "":
		return Idioma.t("El de partida (se puede cambiar por ley)")
	return Idioma.t(String(motor.mod.empresas.prop.cfg()["modelos"][mo]["nombre"]))


static func chips(pares: Array) -> HFlowContainer:
	## Consecuencias como fichas de color: [[texto, bueno]] (verde si conviene, rojo si cuesta).
	var f := HFlowContainer.new()
	f.name = "Consecuencias"
	f.add_theme_constant_override("h_separation", 4)
	f.add_theme_constant_override("v_separation", 4)
	for p in pares:
		var c := PanelContainer.new()
		var col := Tema.bien() if bool(p[1]) else Tema.mal()
		c.add_theme_stylebox_override("panel", Tema.caja(Tema.OCEANO, 8, col.darkened(0.2), 1))
		c.add_child(Tema.etiqueta_corta(String(p[0]), 10, col, false, 600))
		f.add_child(c)
	return f


static func _boton(motor: MotorTurno, e: Dictionary, velo: Control, accion: String, b: String, texto: String, primario := false) -> Button:
	## Botón que ejecuta la acción y rehace la ficha con el resultado o la razón del rechazo.
	var bt := Tema.boton(texto, Tema.ORO if primario else Tema.OCEANO, Tema.TINTA if primario else Tema.TEXTO, 12, 44)
	bt.name = "Accion_%s_%s" % [accion, b]
	bt.pressed.connect(func() -> void:
		var r: Dictionary = motor.mod.empresas.actuar(accion, String(e["id"]), b)
		var txt := Idioma.t(String(r["texto"])) if bool(r["ok"]) else Idioma.t(String(Razones.TEXTOS.get(String(r["razon"]), String(r["razon"]))))
		var padre := velo.get_parent()
		if padre != null:
			padre.remove_child(velo)  # fuera ya: la ficha nueva conserva el nombre «FichaEmpresa»
			padre.add_child(crear(motor, motor.mod.empresas.buscar(String(e["id"])) if not motor.mod.empresas.buscar(String(e["id"])).is_empty() else e, txt))
		velo.queue_free())
	return bt


static func _episodio(motor: MotorTurno, e: Dictionary, velo: Control) -> Control:
	## Conflicto abierto (huelga o escándalo): qué pasó, plazo y tres respuestas con sus consecuencias.
	var me: MotorEmpresas = motor.mod.empresas
	var id := String(e["id"])
	var ep := me.epi.de(id)
	var tipo: Dictionary = me.epi.cfg()["tipos"][String(ep["t"])]
	var v := FilasUI.col(6)
	v.name = "EpisodioEmpresa"
	v.add_child(_seccion(Idioma.t("Conflicto abierto")))
	v.add_child(Tema.etiqueta(Idioma.t(String(tipo["titulo"])), 16, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(Idioma.t(String(tipo["texto"])), 12, Tema.TEXTO))
	v.add_child(Tema.etiqueta(Idioma.t("Plazo: semana %d. Si no respondes: %s") % [me.epi.vence(id), Idioma.t(String(tipo["ignorar"]["texto"]))], 11, Tema.TEXTO_SUAVE))
	for k in tipo["orden"]:
		var op: Dictionary = tipo["opciones"][k]
		v.add_child(_boton(motor, e, velo, "episodio", String(k), Idioma.t(String(op["nombre"]))))
		v.add_child(chips(_efectos_opcion(motor, e, op)))
	return _tarjeta(v, Tema.mal())


static func _efectos_opcion(motor: MotorTurno, e: Dictionary, op: Dictionary) -> Array:
	var res: Array = []
	if float(op.get("costo_fiscal", 0.0)) > 0.0:
		res.append([Idioma.t("Caja %s") % PantallaEmpresas.usd(motor, -float(op["costo_fiscal"])).get_slice(" · ", 1), false])
	for par in [["aprobacion", Idioma.t("Aprobación")], ["capital", Idioma.t("Capital")]]:
		var x := float(op.get(String(par[0]), 0.0))
		if not is_zero_approx(x):
			res.append(["%s %s%s" % [par[1], "+" if x > 0.0 else "−", Tema.dec(absf(x), 1)], x > 0.0])
	var rg := float(op.get("regional", 0.0))
	if not is_zero_approx(rg) and not (e.get("regiones", []) as Array).is_empty():
		res.append([Idioma.t("Regiones donde opera %s") % ("+" if rg > 0.0 else "−"), rg > 0.0])
	if float(op.get("dot", 0.0)) > 0.0:
		res.append([Idioma.t("Reintegra personal"), true])
	if op.has("gerente"):
		res.append([Idioma.t("Cambia la gerencia"), true])
	return res


static func _gerencia(motor: MotorTurno, e: Dictionary, velo: Control, gestion: bool) -> Control:
	## Gerencia actual con rostro, perfil y currículum; con gestión, los candidatos por perfil con lo que cambia al nombrarlos.
	var id := String(e["id"])
	var actual := String(motor.mod.empresas.estado_de(id)["gerente"])
	var v := FilasUI.col(8)
	v.name = "Gerencia"
	v.add_child(_seccion(Idioma.t("Gerencia general")))
	v.add_child(_persona(motor, id, actual, 3, false))
	if gestion:
		v.add_child(Tema.etiqueta(Idioma.t("Candidatos: elige por currículum. Cada perfil cambia lo que rinde la empresa y tu relación con los trabajadores."), 11, Tema.TEXTO_SUAVE))
		for k in PERFILES:
			if k == actual or not (motor.catalogo_leyes["empresas_estado"]["acciones"]["nombrar"].get(k) is Dictionary):
				continue
			var cand := FilasUI.col(4)
			cand.add_child(_persona(motor, id, k, 2, true))
			cand.add_child(chips(PerfilEmpresa.efecto_gerente(motor, k)))
			cand.add_child(_boton(motor, e, velo, "nombrar", k, Idioma.t("Nombrar")))
			v.add_child(_tarjeta(cand, Tema.OCEANO.lightened(0.15)))
	return _tarjeta(v)


static func _persona(_motor: MotorTurno, id: String, clave: String, escala: int, candidato: bool) -> Control:
	var g := PerfilEmpresa.gerente(id, clave)
	var pf := PerfilEmpresa.perfil(clave)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(PerfilEmpresa.retrato(id, clave, escala, "cara" if candidato else "medio"))
	var v := FilasUI.col(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta(String(g["nombre"]), 14 if not candidato else 13, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(Idioma.t(String(pf["titulo"])), 11, Tema.ORO, false, 600))
	v.add_child(Tema.etiqueta(Idioma.t(String(pf["cv"])), 11, Tema.TEXTO_SUAVE))
	h.add_child(v)
	return h


static func _plan(motor: MotorTurno, e: Dictionary, velo: Control, accion: String, b: String, titulo: String, detalle: String, efectos: Array) -> Control:
	var v := FilasUI.col(4)
	var h := HBoxContainer.new()
	var t := Tema.etiqueta(titulo, 13, Tema.TEXTO, false, 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(_boton(motor, e, velo, accion, b, Idioma.t("Hacer"), true))
	v.add_child(h)
	v.add_child(Tema.etiqueta(detalle, 11, Tema.TEXTO_SUAVE))
	v.add_child(chips(efectos))
	return _tarjeta(v)


static func _decisiones(motor: MotorTurno, e: Dictionary, cuerpo: VBoxContainer, velo: Control) -> void:
	## Decisiones agrupadas (una por empresa por semana), cada una con sus consecuencias a la vista.
	var me: MotorEmpresas = motor.mod.empresas
	var id := String(e["id"])
	var s := me.estado_de(id)
	var a: Dictionary = motor.catalogo_leyes["empresas_estado"]["acciones"]
	var reg := not (e.get("regiones", []) as Array).is_empty()
	var caja := func(acc: String) -> Array: return [Idioma.t("Caja %s") % PantallaEmpresas.usd(motor, -me.costo(acc, id)).get_slice(" · ", 1), false]
	var rinde := func(acc: String) -> Array:  # en plata y en cuánto se paga: «+40 %» de una empresa chica es casi nada
		var r := me.rinde(acc, id)
		if float(r["anios"]) > float(a["anios_max"]):
			return [Idioma.t("Casi no rinde: no se paga en %d años") % int(a["anios_max"]), false]
		return [Idioma.t("%s al año · se paga en %s") % [PantallaEmpresas.usd(motor, float(r["anual"])).get_slice(" · ", 1), Tema.cuantos(maxi(1, ceili(float(r["anios"]))), "año", "años")], float(r["anios"]) <= float(a["anios_bueno"])]
	var pct := func(x: float) -> String: return "%s%d %%" % ["+" if x >= 0.0 else "−", roundi(absf(x) * 100.0)]
	cuerpo.add_child(_seccion(Idioma.t("Plan de inversión · una decisión por semana")))
	if int(s["ult"]) == motor.estado.turno_actual:
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Ya decidiste sobre esta empresa esta semana: lo próximo, la semana que viene."), 11, Tema.TEXTO_SUAVE))
	cuerpo.add_child(_plan(motor, e, velo, "potenciar", "", Idioma.t("Aporte de capital"), Idioma.t("El Fisco le pone plata para que produzca más."),
			[caja.call("potenciar"), rinde.call("potenciar")]))
	var exp: Array = [caja.call("expandir"), rinde.call("expandir"), [Idioma.t("Aprobación +%s") % Tema.dec(float(a["expandir"]["aprobacion"]), 1), true]]
	if reg:
		exp.append([Idioma.t("Empleo en sus regiones +"), true])
	cuerpo.add_child(_plan(motor, e, velo, "expandir", "", Idioma.t("Expansión"), Idioma.t("Nuevas faenas, sucursales o servicios. Cada una cuesta más que la anterior (van %d).") % int(s["exp"]), exp))
	var mod_txt := Idioma.t("Obra de modernización: rinde cuando termina, en %d semanas.") % int(a["modernizar"]["semanas"])
	if int(s["mod_lista"]) >= 0:
		mod_txt = Idioma.t("Modernización en marcha: lista en la semana %d.") % int(s["mod_lista"])
	cuerpo.add_child(_plan(motor, e, velo, "modernizar", "", Idioma.t("Modernización"), mod_txt,
			[caja.call("modernizar"), rinde.call("modernizar")]))
	cuerpo.add_child(_seccion(Idioma.t("Utilidades: ¿cuánto se lleva el Fisco?")))
	var ret := FilasUI.col(4)
	ret.add_child(Tema.etiqueta(Idioma.t("Retirar más da caja hoy y le quita inversión a la empresa (rinde menos cada periodo); dejar más la capitaliza."), 11, Tema.TEXTO_SUAVE))
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 6)
	for x in a["retiros"]:
		var b := _boton(motor, e, velo, "retiro", str(int(x)), "%d %%" % int(x), int(x) == roundi(float(s["retiro"]) * 100.0))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fr.add_child(b)
	ret.add_child(fr)
	cuerpo.add_child(_tarjeta(ret))
	cuerpo.add_child(_seccion(Idioma.t("Tarifa y personal")))
	var tar := float(a["tarifa"]["resultado"])
	var ap := Tema.dec(float(a["tarifa"]["aprobacion"]), 2)
	var dot: Dictionary = a["dotacion"]
	var ger := String(s["gerente"])
	var fac := float(a["nombrar"][ger].get("huelga_factor", 1.0)) if ger != "" else 1.0
	var filas := [
		["tarifa", "subir", Idioma.t("Subir la tarifa"), [[Idioma.t("Resultado %s") % pct.call(tar), true], [Idioma.t("Aprobación −%s") % ap, false]]],
		["tarifa", "bajar", Idioma.t("Bajar la tarifa"), [[Idioma.t("Resultado %s") % pct.call(-tar), false], [Idioma.t("Aprobación +%s") % ap, true]]],
		["dotacion", "mas", Idioma.t("Contratar"), [[Idioma.t("Resultado %s") % pct.call(-float(dot["resultado_por_paso"])), false], [Idioma.t("Aprobación +%s") % Tema.dec(float(dot["aprobacion_mas"]), 1), true]] + ([[Idioma.t("Empleo en sus regiones +"), true]] if reg else [])],
		["dotacion", "menos", Idioma.t("Recortar personal"), [[Idioma.t("Resultado %s") % pct.call(float(dot["resultado_por_paso"])), true], [Idioma.t("Riesgo de huelga %d %%") % roundi(float(dot["prob_huelga"]) * fac * 100.0), false]] + ([[Idioma.t("Empleo en sus regiones −"), false]] if reg else [])],
	]
	var tp := FilasUI.col(8)
	tp.add_child(Tema.etiqueta(Idioma.t("Tarifa hoy: %+d pasos. Personal: %d %% de la dotación de partida.") % [int(s["tarifa"]), roundi(float(s["dot"]) * 100.0)], 11, Tema.TEXTO_SUAVE))
	for f in filas:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var izq := FilasUI.col(2)
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		izq.add_child(Tema.etiqueta(String(f[2]), 12, Tema.TEXTO, false, 600))
		izq.add_child(chips(f[3]))
		h.add_child(izq)
		var b2 := _boton(motor, e, velo, String(f[0]), String(f[1]), Idioma.t("Hacer"))
		b2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b2)
		tp.add_child(h)
	cuerpo.add_child(_tarjeta(tp))


static func _historia(motor: MotorTurno, e: Dictionary) -> Control:
	var v := FilasUI.col(4)
	v.name = "HistoriaEmpresa"
	v.add_child(_seccion(Idioma.t("Historia reciente en tu gobierno")))
	var h := PerfilEmpresa.historia(motor, String(e["id"]))
	if h.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Sin hechos todavía: tus decisiones y sus conflictos quedarán aquí."), 11, Tema.TEXTO_SUAVE))
	for linea in h:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		var punto := ColorRect.new()
		punto.color = Tema.ORO
		punto.custom_minimum_size = Vector2(6, 6)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		var l := Tema.etiqueta(linea, 12, Tema.TEXTO)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(l)
		v.add_child(fila)
	return _tarjeta(v)


static func _propiedad(motor: MotorTurno, e: Dictionary, cuerpo: VBoxContainer, velo: Control) -> void:
	## Modelo de gestión, venta y cierre (por ley, cuestan capital político).
	var me: MotorEmpresas = motor.mod.empresas
	var pr: Dictionary = me.prop.cfg()
	if pr.is_empty():
		return
	cuerpo.add_child(_seccion(Idioma.t("Modelo y propiedad (por ley)")))
	var v := FilasUI.col(6)
	v.add_child(Tema.etiqueta(Idioma.t("Cada ley de empresas cuesta %s de capital político. Privatizar hoy daría %s una vez y se pierde su flujo para siempre; cerrar cuesta %s en indemnizaciones.") % [
			Tema.dec(float(pr["costo_capital_ley"]), 1), PantallaEmpresas.usd(motor, me.prop.venta(e, "total")), PantallaEmpresas.usd(motor, -me.prop.indemnizacion(e))], 11, Tema.TEXTO_SUAVE))
	for g in [pr["orden_modelos"].map(func(k: Variant) -> Array: return ["modelo", String(k), Idioma.t(String(pr["modelos"][k]["nombre"]))]),
			[["privatizar", "parcial", Idioma.t("Vender ") + Tema.pct_frac(float(pr["privatizar"]["parcial"]))], ["privatizar", "total", Idioma.t("Privatizar")], ["cerrar", "", Idioma.t("Cerrar")]]]:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		for op in g:
			var b := _boton(motor, e, velo, String(op[0]), String(op[1]), String(op[2]))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fila.add_child(b)
		v.add_child(fila)
	cuerpo.add_child(_tarjeta(v))
