class_name PantallaEmpresas
extends RefCounted
## «Empresas del Estado» (V3-05, docs/DISENO_SISTEMAS_V3.md §D; P07-11 de docs/PEDIDOS_07DIC.md): pantalla propia de solo lectura.
## Resumen del conjunto arriba, filtro (todas, control total, control parcial) y una fila por empresa con sector, % estatal,
## resultado del año en puntos fiscales y en US$ M (cifra ilustrativa, data/leyes.json › unidad_fiscal) y semáforo.
## «Ficha» abre el detalle: ministerio, dotación, precio ligado (cobre, petróleo) con su efecto de hoy y fuente.
## Todo sale de motor.mod.empresas (sim/motor_empresas.gd). En las de control total, la ficha trae la gestión (V3-06..V3-08, P07-11):
## Potenciar, Expandir y Modernizar, retiro de utilidades, tarifa, dotación y gerente; cada botón llama a MotorEmpresas.actuar.
## V3-09 y P07-09: «Crear empresa» (sector y modelo de gestión, por ley) y, en la ficha, cambiar el modelo, privatizar o cerrar.

const FILTROS := [["todas", "Todas"], ["total", "Total"], ["parcial", "Parcial"], ["creadas", "Creadas"]]
const SECTORES := {"agricultura": "Agricultura", "comercio": "Comercio", "defensa": "Defensa", "energia": "Energía", "finanzas": "Finanzas",
		"medios": "Medios", "mineria": "Minería", "puertos": "Puertos", "sanitario": "Sanitario", "servicios": "Servicios", "transporte": "Transporte"}
const PRECIOS := {"cobre": "el cobre", "petroleo": "el petróleo", "litio": "el litio"}


static func abrir(desde: Node, motor: MotorTurno) -> Control:
	## Abre la pantalla encima de la pantalla del día (o de la raíz si no hay una) y la devuelve.
	var p: Node = desde
	while p != null and not (p is PantallaDia):
		p = p.get_parent()
	var vista := crear(motor)
	if p != null:
		(p as PantallaDia)._capa.add_child(vista)
	else:
		desde.get_tree().root.add_child(vista)
	PrimeraVez.panel(vista, "empresas")  # #81: ayuda de primera vez
	return vista


static func usd(motor: MotorTurno, puntos: float) -> String:
	## «+1,2 pts · US$396 M» (millones ilustrativos según data/leyes.json › unidad_fiscal).
	var musd := roundi(absf(UnidadFiscal.a_musd(motor.catalogo_leyes, puntos)))
	var s := "−" if puntos < 0.0 else "+"
	return Idioma.t("%s%s pts · %sUS$%s M") % [s, Tema.dec(absf(puntos), 2), "−" if puntos < 0.0 else "", Tema.miles(musd)]


static func filtrar(motor: MotorTurno, filtro: String) -> Array:
	var res: Array = []
	for e in motor.mod.empresas.empresas():
		if filtro == "todas" or String(e["control"]) == filtro or (filtro == "creadas" and bool(e.get("creada", false))):
			res.append(e)
	return res


static func crear(motor: MotorTurno) -> Control:
	var capa := ColorRect.new()
	capa.name = "PantallaEmpresas"
	capa.color = Tema.OCEANO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	Tapa.cubrir(capa)  # botón Atrás de Android: cierra la pantalla
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 760.0)
	col.offset_right = -Disposicion.lado(16.0, 760.0)
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0
	col.add_theme_constant_override("separation", 8)
	capa.add_child(col)
	var cab := HBoxContainer.new()
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta("GOBIERNO › HACIENDA", 10, Tema.TEXTO_SUAVE, false, 700))
	tit.add_child(Tema.etiqueta_corta("Empresas del Estado", FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	cab.add_child(tit)
	var volver := Tema.boton_secundario("Volver", Tema.CREMA, 44)
	volver.name = "BotonVolverEmpresas"
	volver.pressed.connect(capa.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var r: Dictionary = motor.mod.empresas.resumen()
	var res := Tema.etiqueta(Idioma.t("%s · %d con utilidad y %d con déficit este año. Resultado del conjunto: %s (base %s).") % [
			Tema.cuantos(int(r["n"]), "empresa", "empresas"), int(r["utilidad"]), int(r["deficit"]), usd(motor, float(r["total_hoy"])), usd(motor, float(r["total_base"]))], 11, Tema.TEXTO_SUAVE)
	res.name = "ResumenEmpresas"
	col.add_child(res)
	col.add_child(FilasUI.nota("Cifras ilustrativas"))  # #196: rótulo legal como nota al pie, fuera de la frase
	var nueva := Tema.boton("Crear empresa", Tema.ORO, Tema.TINTA, 13, 44)
	nueva.name = "BotonCrearEmpresa"
	nueva.pressed.connect(func() -> void: capa.add_child(panel_crear(motor)))
	col.add_child(nueva)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	col.add_child(chips)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lista := VBoxContainer.new()
	lista.name = "ListaEmpresas"
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 8)
	scroll.add_child(lista)
	col.add_child(scroll)
	var estado := {"filtro": "todas"}
	var refs := {}
	refs["pintar"] = func() -> void:
		for h in chips.get_children() + lista.get_children():
			h.get_parent().remove_child(h)  # fuera ya: los nombres nuevos no chocan con los que se liberan
			h.queue_free()
		for f in FILTROS:
			var activo := String(f[0]) == String(estado["filtro"])
			var b := Tema.boton(String(f[1]), Tema.ORO if activo else Tema.PANEL, Tema.TINTA if activo else Tema.TEXTO, 12, 44)
			b.name = "Filtro_" + String(f[0])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				estado["filtro"] = String(f[0])
				refs["pintar"].call())
			chips.add_child(b)
		var filas := filtrar(motor, String(estado["filtro"]))
		for e in filas:
			lista.add_child(_fila(motor, e, capa))
		if filas.is_empty():  # sin filas: que se diga por qué en vez de dejar la lista en blanco
			var vacio := FilasUI.vacio(Idioma.t("Aún no creas empresas: usa «Crear empresa».") if String(estado["filtro"]) == "creadas" else Idioma.t("No hay empresas en este grupo."), "building")
			vacio.name = "ListaEmpresasVacia"
			lista.add_child(vacio)
	refs["pintar"].call()
	return capa


static func _fila(motor: MotorTurno, e: Dictionary, capa: Control) -> Control:
	var tarjeta := PanelContainer.new()
	tarjeta.name = "Empresa_" + String(e["id"])
	tarjeta.add_theme_stylebox_override("panel", Tema.caja(Tema.PANEL, 14))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	tarjeta.add_child(fila)
	var r: float = motor.mod.empresas.resultado_anual(e)
	var sem := ColorRect.new()  # semáforo: verde con utilidad, rojo con déficit
	sem.name = "Semaforo"
	sem.color = Tema.bien() if r >= 0.0 else Tema.mal()
	sem.custom_minimum_size = Vector2(8, 0)
	fila.add_child(sem)
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", 2)
	txt.add_child(Tema.etiqueta(Idioma.t(String(e["nombre"])), 13, Tema.TEXTO, false, 600))
	txt.add_child(Tema.etiqueta("%s · %s %d %%" % [Idioma.t(String(SECTORES.get(String(e["sector"]), String(e["sector"])))), Idioma.t("Control total") if String(e["control"]) == "total" else Idioma.t("Participación"), int(e["participacion_estado"])], 11, Tema.TEXTO_SUAVE))
	txt.add_child(Tema.etiqueta((Idioma.t("Utilidad ") if r >= 0.0 else Idioma.t("Déficit ")) + usd(motor, r), 11, Tema.bien() if r >= 0.0 else Tema.mal(), false, 600))
	fila.add_child(txt)
	var ver := Tema.boton_secundario("Ficha", Tema.CREMA, 44)
	ver.name = "Ficha_" + String(e["id"])
	ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ver.pressed.connect(func() -> void: capa.add_child(ficha(motor, e)))
	fila.add_child(ver)
	return tarjeta


static func texto_precio(motor: MotorTurno, e: Dictionary) -> String:
	## Precio ligado y su efecto de hoy sobre el resultado («ligada a el cobre: hoy +12 % sobre su resultado base»).
	var liga: Variant = e.get("ligada_a", null)
	if liga == null:
		return Idioma.t("No está ligada a un precio internacional.")
	var f: float = motor.mod.empresas.factor(e)
	var nombre := Idioma.t(String(PRECIOS.get(String(liga), String(liga))))
	if is_equal_approx(f, 1.0):
		return Idioma.t("Ligada al precio de %s: hoy sin efecto sobre su resultado base.") % nombre
	return Idioma.t("Ligada al precio de %s: hoy %s %d %% sobre su resultado base.") % [nombre, "+" if f > 1.0 else "−", roundi(absf(f - 1.0) * 100.0)]


static func ficha(motor: MotorTurno, e: Dictionary, aviso: String = "") -> Control:
	## Ficha de una empresa (Volver o Atrás la cierran); con control total, también su gestión. `aviso`: resultado de la última acción.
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
	cuerpo.add_theme_constant_override("separation", 8)
	sc.add_child(cuerpo)
	col.add_child(sc)
	cuerpo.add_child(Tema.etiqueta(Idioma.t(String(e["nombre"])), 20, Tema.TEXTO, true))
	var r: float = motor.mod.empresas.resultado_anual(e)
	var mid := String(e.get("ministerio_relacionado", ""))
	var mins: Dictionary = motor.catalogo_ministros.get(mid, {})
	var filas := [
		[Idioma.t("Resultado del año"), (Idioma.t("Utilidad ") if r >= 0.0 else Idioma.t("Déficit ")) + usd(motor, r)],
		[Idioma.t("Resultado base"), usd(motor, float(e["resultado_anual_ilustrativo"]))],
		[Idioma.t("Sector"), Idioma.t(String(SECTORES.get(String(e["sector"]), String(e["sector"]))))],
		[Idioma.t("Control del Estado"), Idioma.t("%s, %d %% del capital") % [Idioma.t("Total") if String(e["control"]) == "total" else Idioma.t("Parcial"), int(e["participacion_estado"])]],
		[Idioma.t("Ministerio"), String(mins.get("cartera", "Sin ministerio relacionado"))],
		[Idioma.t("Dotación"), Idioma.t("%s personas (aprox.)") % Tema.miles(int(e.get("dotacion", 0)))],
		[Idioma.t("Precio"), texto_precio(motor, e)],
		[Idioma.t("Fuente"), String(e.get("fuente", "s/d"))],
		[Idioma.t("Modelo de gestión"), _nombre_modelo(motor, String(e["id"]))],
	]
	for f in filas:
		var caja := VBoxContainer.new()
		caja.add_theme_constant_override("separation", 0)
		caja.add_child(Tema.etiqueta(String(f[0]).to_upper(), 10, Tema.ORO, false, 700))
		var valor := Tema.etiqueta(String(f[1]), 13, Tema.TEXTO)
		caja.add_child(valor)
		cuerpo.add_child(caja)
		if is_same(f, filas[0]):  # tras una decisión la ficha se rehace: el resultado cuenta desde el que se veía antes
			CifraViva.rehecha(valor, motor, "empresa." + String(e["id"]), r, func(x: float) -> String: return (Idioma.t("Utilidad ") if x >= 0.0 else Idioma.t("Déficit ")) + usd(motor, x))
	if String(e["control"]) == "total" and not motor.catalogo_leyes.get("empresas_estado", {}).get("acciones", {}).is_empty():
		_gestion(motor, e, cuerpo, velo, aviso)
	if bool(e.get("creada", false)):
		cuerpo.add_child(FilasUI.nota("Empresa creada en la partida."))
	cuerpo.add_child(FilasUI.nota(Idioma.t("Cifras ilustrativas (1 punto fiscal ≈ US$%s M).") % Tema.miles(roundi(UnidadFiscal.a_musd(motor.catalogo_leyes, 1.0)))))
	return velo


static func _gestion(motor: MotorTurno, e: Dictionary, cuerpo: VBoxContainer, velo: Control, aviso: String) -> void:
	## Botones de gestión (una decisión por empresa por semana). Al actuar se rehace la ficha con el resultado o la razón del rechazo.
	var me: MotorEmpresas = motor.mod.empresas
	var id := String(e["id"])
	var s := me.estado_de(id)
	var a: Dictionary = motor.catalogo_leyes["empresas_estado"]["acciones"]
	cuerpo.add_child(Tema.etiqueta("GESTIÓN", 10, Tema.ORO, false, 700))
	var est := Idioma.t("Retiro %d %% · tarifa %+d · dotación %d %% · gerente %s · expansiones %d") % [roundi(float(s["retiro"]) * 100.0), int(s["tarifa"]),
			roundi(float(s["dot"]) * 100.0), {"": Idioma.t("de partida"), "tecnico": Idioma.t("técnico"), "operador": Idioma.t("operador político")}.get(String(s["gerente"]), ""), int(s["exp"])]
	if int(s["mod_lista"]) >= 0:
		est += Idioma.t(" · modernización lista en la semana %d") % int(s["mod_lista"])
	cuerpo.add_child(Tema.etiqueta(est, 11, Tema.TEXTO_SUAVE))
	if aviso != "":
		var av := Tema.etiqueta(aviso, 12, Tema.TEXTO, false, 600)
		av.name = "AvisoEmpresa"
		cuerpo.add_child(av)
	var grupos := [
		["", [["potenciar", "", Idioma.t("Potenciar")], ["expandir", "", Idioma.t("Expandir")], ["modernizar", "", Idioma.t("Modernizar")]]],
		[Idioma.t("Retiro de utilidades al Fisco"), a["retiros"].map(func(r: Variant) -> Array: return ["retiro", str(int(r)), "%d %%" % int(r)])],
		[Idioma.t("Tarifa del servicio"), [["tarifa", "bajar", Idioma.t("Bajar")], ["tarifa", "subir", Idioma.t("Subir")]]],
		[Idioma.t("Dotación"), [["dotacion", "menos", Idioma.t("Recortar")], ["dotacion", "mas", Idioma.t("Contratar")]]],
		[Idioma.t("Gerente general"), [["nombrar", "tecnico", Idioma.t("Técnico")], ["nombrar", "operador", Idioma.t("Operador")]]],
	]
	var pr: Dictionary = me.prop.cfg()
	if not pr.is_empty():
		grupos.append([Idioma.t("Modelo de gestión (por ley)"), pr["orden_modelos"].map(func(k: Variant) -> Array: return ["modelo", String(k), Idioma.t(String(pr["modelos"][k]["nombre"]))])])
		grupos.append([Idioma.t("Propiedad (por ley)"), [["privatizar", "parcial", Idioma.t("Vender ") + Tema.pct_frac(float(pr["privatizar"]["parcial"]))], ["privatizar", "total", Idioma.t("Privatizar")], ["cerrar", "", Idioma.t("Cerrar")]]])
	for g in grupos:
		if String(g[0]) != "":
			cuerpo.add_child(Tema.etiqueta(String(g[0]), 11, Tema.TEXTO_SUAVE))
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		for op in g[1]:
			var b := Tema.boton(String(op[2]), Tema.PANEL, Tema.TEXTO, 12, 44)
			b.name = "Accion_%s_%s" % [String(op[0]), String(op[1])]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				var r: Dictionary = me.actuar(String(op[0]), id, String(op[1]))
				var txt := Idioma.t(String(r["texto"])) if bool(r["ok"]) else String(Razones.TEXTOS.get(String(r["razon"]), String(r["razon"])))
				var padre := velo.get_parent()
				if padre != null:
					padre.remove_child(velo)  # fuera ya: la ficha nueva conserva el nombre «FichaEmpresa»
					padre.add_child(ficha(motor, e, txt))
				velo.queue_free())
			fila.add_child(b)
		cuerpo.add_child(fila)
	cuerpo.add_child(Tema.etiqueta(Idioma.t("Potenciar cuesta %s; Expandir %s y da aprobación; Modernizar %s y rinde en %d semanas. Retirar más da caja hoy y quita inversión; recortar personal puede traer huelga; un operador da capital pero rinde menos y arriesga escándalos.") % [
			usd(motor, -float(a["potenciar"]["costo_fiscal"])), usd(motor, -me.costo("expandir", id)), usd(motor, -float(a["modernizar"]["costo_fiscal"])), int(a["modernizar"]["semanas"])], 10, Tema.TEXTO_SUAVE))
	if not pr.is_empty():
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Cada ley de empresas cuesta %s de capital político. Privatizar hoy daría %s una vez y se pierde su flujo para siempre; cerrar cuesta %s en indemnizaciones.") % [
				Tema.dec(float(pr["costo_capital_ley"]), 1), usd(motor, me.prop.venta(e, "total")), usd(motor, -me.prop.indemnizacion(e))], 10, Tema.TEXTO_SUAVE))


static func _nombre_modelo(motor: MotorTurno, id: String) -> String:
	var mo: String = motor.mod.empresas.prop.modelo_de(id)
	if mo == "":
		return Idioma.t("El de partida (se puede cambiar por ley)")
	return String(motor.mod.empresas.prop.cfg()["modelos"][mo]["nombre"])


static func panel_crear(motor: MotorTurno, aviso: String = "") -> Control:
	## «Crear empresa» (V3-09, P07-09): cada sector con un botón por modelo de gestión; crearla es una ley simple.
	var velo := ColorRect.new()
	velo.name = "PanelCrearEmpresa"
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
	var t := Tema.etiqueta_corta("CREAR EMPRESA DEL ESTADO", 10, Tema.TEXTO_SUAVE, false, 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	var volver := Tema.boton_secundario("Volver", Tema.CREMA, 44)
	volver.name = "BotonVolverCrear"
	volver.pressed.connect(velo.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cuerpo := VBoxContainer.new()
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 8)
	sc.add_child(cuerpo)
	col.add_child(sc)
	var me: MotorEmpresas = motor.mod.empresas
	var pr := me.prop.cfg()
	if pr.is_empty():
		return velo
	cuerpo.add_child(Tema.etiqueta(Idioma.t("Crear una empresa es una ley: cuesta %s de capital político y el capital inicial sale de la caja. Elige el modelo al aprobarla (%d de %d creadas).") % [
			Tema.dec(float(pr["costo_capital_ley"]), 1), me.prop.n_creadas(), me.prop.limite_creadas()], 12, Tema.TEXTO))
	if aviso != "":
		var av := Tema.etiqueta(aviso, 12, Tema.TEXTO, false, 600)
		av.name = "AvisoCrear"
		cuerpo.add_child(av)
	for k in pr["orden_modelos"]:
		var mo: Dictionary = pr["modelos"][k]
		cuerpo.add_child(Tema.etiqueta(Idioma.t("%s: %s Capital inicial %s.") % [String(mo["nombre"]), String(mo["texto"]), usd(motor, -me.prop.costo_crear(String(k)))], 11, Tema.TEXTO_SUAVE))
	for s in pr["orden_sectores"]:
		var sec: Dictionary = pr["sectores"][s]
		cuerpo.add_child(Tema.etiqueta(Idioma.t(String(sec["nombre"])).to_upper(), 10, Tema.ORO, false, 700))
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		for k in pr["orden_modelos"]:
			var b := Tema.boton(Idioma.t(String(pr["modelos"][k]["nombre"])), Tema.PANEL, Tema.TEXTO, 12, 44)
			b.name = "Crear_%s_%s" % [String(s), String(k)]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				var r: Dictionary = me.actuar("crear", String(s), String(k))
				var txt := Idioma.t(String(r["texto"])) if bool(r["ok"]) else String(Razones.TEXTOS.get(String(r["razon"]), String(r["razon"])))
				var padre := velo.get_parent()
				if padre != null:
					padre.remove_child(velo)
					padre.add_child(panel_crear(motor, txt))
				velo.queue_free())
			fila.add_child(b)
		cuerpo.add_child(fila)
	cuerpo.add_child(FilasUI.nota("Cifras ilustrativas."))
	return velo
