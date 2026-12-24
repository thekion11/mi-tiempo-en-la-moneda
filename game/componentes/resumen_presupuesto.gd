class_name ResumenPresupuesto
extends RefCounted
## Resumen del presupuesto en la hoja «Hacienda» (§FB, docs/MEJORAS_PRUEBA_03DIC.md #166, #167, #169 y #173): el gasto total del año en
## millones de dólares rotulado «(ilustrativo)», un gráfico de barras del gasto por partida (cada partida agrupa sus ministerios, como en el
## debate de la Ley de Presupuestos), un texto educativo sobre la regla de balance estructural (Ley 20.128) y el aviso que pide confirmar un
## refuerzo extra si deja la caja fiscal cerca o bajo el umbral crítico. Solo presentación: lee el motor y data/leyes.json; no cambia nada.
## Cifras: ley_presupuestos › gasto_total_pib_pct y debate › partidas, unidad_fiscal, dinamica › fiscal_critico y
## presupuesto_ministerial › margen_aviso_fiscal.

const TITULO_REGLA := "Regla fiscal: el balance estructural"
## Texto educativo (#169). Fuentes: fuentes.json#ley_20128_responsabilidad_fiscal, #hacienda_fees y #ley_21148_cfa.
const TEXTO_REGLA := "Desde 2001 Chile fija su gasto según sus ingresos estructurales: los que tendría el Fisco con la economía en su nivel de tendencia y con el precio del cobre de largo plazo, no los del año. Así, en los años buenos se ahorra y en los malos se puede gastar sin recortes bruscos. La Ley 20.128 de Responsabilidad Fiscal (2006) obliga a cada Presidente a publicar, dentro de 90 días desde que asume, las bases de su política fiscal con su meta de balance estructural, y de ella nacieron el Fondo de Reserva de Pensiones y el FEES, que guarda los excedentes. Desde 2019 el Consejo Fiscal Autónomo (Ley 21.148) vigila que la meta se cumpla. En el juego, la caja fiscal, la meta de la Ley de Presupuestos y el FEES lo representan de forma simplificada."
const FUENTES_REGLA := ["ley_20128_responsabilidad_fiscal", "hacienda_fees", "ley_21148_cfa"]


static func total_musd(leyes: Dictionary) -> float:
	## Gasto total del año en millones de dólares (ilustrativo): el % del PIB de ley_presupuestos traducido con la unidad fiscal.
	var uf: Dictionary = leyes["unidad_fiscal"]
	return float(leyes["ley_presupuestos"]["gasto_total_pib_pct"]) / float(uf["pib_pct_por_punto"]) * float(uf["musd_por_punto"])


static func musd(v: float) -> String:
	## «US$82.500 M» con punto de miles.
	return Idioma.t("US$%s M") % Tema.miles(roundi(v))


static func reparto(motor: MotorTurno) -> Dictionary:
	## {origen, partidas: {id: %}}: el proyecto en debate, la última Ley de Presupuestos votada o, si no hubo, la base de las partidas.
	var c: Dictionary = motor.catalogo_leyes["ley_presupuestos"]["debate"]
	var dlp := motor.mod.debate_lp
	if motor.estado.etapa == "gobierno":
		var actual := dlp.actual()
		if not actual.is_empty() and actual.get("reparto") is Dictionary:
			return {"origen": Idioma.t("Proyecto en debate en el Congreso"), "partidas": actual["reparto"]}
		var anios: Array = (motor.estado.extra.get("lpd", {"anios": {}})["anios"] as Dictionary).keys()
		anios.sort_custom(func(a: Variant, b: Variant) -> bool: return int(str(a)) > int(str(b)))
		for a in anios:
			var r := dlp.registro(int(str(a)))
			if bool(r.get("votada", false)) and r.get("reparto") is Dictionary:
				return {"origen": Idioma.t("Ley de Presupuestos %d") % (int(str(a)) + 1), "partidas": r["reparto"]}
	var base := {}
	for id in c["orden"]:
		base[id] = int(c["partidas"][id]["base"])
	return {"origen": Idioma.t("Reparto base (aún sin una ley tuya)"), "partidas": base}


static func crear(motor: MotorTurno, gastado_extra: float) -> Control:
	## Tarjeta con el total, las barras por partida y la regla fiscal plegable. `gastado_extra`: fiscal usado este año en refuerzos.
	var leyes := motor.catalogo_leyes
	var c: Dictionary = leyes["ley_presupuestos"]["debate"]
	var total := total_musd(leyes)
	var v := FilasUI.col(6)
	v.name = "ResumenPresupuesto"
	v.add_child(Tema.etiqueta("Presupuesto del Estado", 15, Tema.TEXTO, true))
	var tot := Tema.etiqueta(Idioma.t("Gasto total del año: %s") % musd(total), 13, Tema.ORO, false, 700)
	tot.name = "TotalPresupuesto"
	v.add_child(tot)
	var r := reparto(motor)
	var sub := Idioma.t("%s · %s del PIB") % [String(r["origen"]), Tema.pct(float(leyes["ley_presupuestos"]["gasto_total_pib_pct"]))]
	if gastado_extra > 0.0:
		sub += Idioma.t(" · más %s en refuerzos extra este año") % musd(UnidadFiscal.a_musd(leyes, gastado_extra))
	v.add_child(Tema.etiqueta(sub, 11, Tema.TEXTO_SUAVE))
	v.add_child(barras(c, r["partidas"], total))
	var uf: Dictionary = leyes["unidad_fiscal"]
	v.add_child(FilasUI.nota(Idioma.t("Montos ilustrativos: 1 punto de fiscal ≈ %s %% del PIB ≈ US$%s M.") % [Tema.dec(float(uf["pib_pct_por_punto"]), 1), Tema.miles(int(uf["musd_por_punto"]))]))
	v.add_child(_regla())
	return FilasUI.tarjeta(v, Tema.PANEL, Color(0, 0, 0, 0))


static func barras(c: Dictionary, partidas: Dictionary, total: float) -> Control:
	## Gráfico de barras simple: una fila por partida con su nombre, % y monto, y la barra relativa a la partida mayor (#167).
	var g := FilasUI.col(4)
	g.name = "GraficoGasto"
	var mayor := 1
	for id in c["orden"]:
		mayor = maxi(mayor, int(partidas.get(id, 0)))
	for id in c["orden"]:
		var pct := int(partidas.get(id, 0))
		var fila := FilasUI.col(1)
		fila.name = "Barra_" + String(id)
		var h := HBoxContainer.new()
		var nom := Tema.etiqueta_corta(Idioma.t(String(c["partidas"][id]["nombre"])), 11, Tema.TEXTO)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nom.clip_text = true
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nom.custom_minimum_size.x = 1.0
		h.add_child(nom)
		h.add_child(Tema.etiqueta_corta("%d %% · %s" % [pct, musd(total * float(pct) / 100.0)], 11, Tema.TEXTO_SUAVE, false, 600))
		fila.add_child(h)
		var b := FilasUI.chip_barra(float(pct) / float(mayor) * 100.0, Tema.ORO)
		b.custom_minimum_size.y = 10.0
		fila.add_child(b)
		g.add_child(fila)
	return g


static func _regla() -> Control:
	## La regla de balance estructural, plegada bajo un botón para no alargar la hoja (#169).
	var v := FilasUI.col(4)
	v.name = "ReglaFiscal"
	var b := Tema.boton_secundario(TITULO_REGLA + "  ›", Tema.CREMA, Tema.TACTIL)
	b.name = "BotonReglaFiscal"
	var texto := Tema.etiqueta(TEXTO_REGLA, 12, Tema.TEXTO)
	texto.name = "TextoReglaFiscal"
	texto.visible = false
	b.pressed.connect(func() -> void:
		texto.visible = not texto.visible
		if texto.visible:
			Movimiento.aparecer(texto)
		b.text = TITULO_REGLA + (Idioma.t("  (ocultar)") if texto.visible else "  ›"))
	v.add_child(b)
	v.add_child(texto)
	return v


static func requiere_confirmar(leyes: Dictionary, fiscal: float, costo: float) -> bool:
	## #173: true si el refuerzo deja la caja fiscal bajo el umbral crítico más el margen de aviso.
	return fiscal - costo < umbral_aviso(leyes)


static func umbral_aviso(leyes: Dictionary) -> float:
	return float(leyes["dinamica"]["fiscal_critico"]) + float(leyes["presupuesto_ministerial"]["margen_aviso_fiscal"])


static func texto_aviso(leyes: Dictionary, fiscal: float, costo: float) -> String:
	## «La caja fiscal quedaría en 33 (hoy 39)…», con el valor proyectado y el umbral crítico.
	var proy := fiscal - costo
	var critico := float(leyes["dinamica"]["fiscal_critico"])
	var donde := Idioma.t("bajo el umbral crítico de %s") % Tema.dec(critico, 0) if proy < critico else Idioma.t("a %s del umbral crítico de %s") % [Tema.dec(proy - critico, 0), Tema.dec(critico, 0)]
	return Idioma.t("La caja fiscal quedaría en %s (hoy %s), %s: bajo ese nivel la aprobación cae cada semana. ¿Asignar igual?") % [Tema.dec(proy, 0), Tema.dec(fiscal, 0), donde]


static func confirmacion(leyes: Dictionary, fiscal: float, costo: float, al_confirmar: Callable) -> Control:
	## Caja de confirmación con el valor proyectado: «Asignar igual» llama `al_confirmar`; «Cancelar» la quita.
	var v := FilasUI.col(6)
	v.name = "ConfirmarFiscal"
	var t := Tema.etiqueta(texto_aviso(leyes, fiscal, costo), 12, Tema.TINTA, false, 600)
	v.add_child(t)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var si := Tema.boton("Asignar igual", Tema.ROJO, Tema.TEXTO, 13, Tema.TACTIL)
	si.name = "AsignarIgual"
	si.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no := Tema.boton("Cancelar", Tema.PANEL, Tema.TEXTO, 13, Tema.TACTIL)
	no.name = "CancelarAsignar"
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(si)
	h.add_child(no)
	v.add_child(h)
	var caja := FilasUI.tarjeta(v, Tema.CREMA, Tema.ORO)
	si.pressed.connect(func() -> void:
		caja.queue_free()
		al_confirmar.call())
	no.pressed.connect(caja.queue_free)
	return caja
