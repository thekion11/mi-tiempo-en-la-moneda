class_name AnalisisLineaUI
extends RefCounted
## El análisis de una línea antes de aprobarla, en cartas (MazoAnalisis): lo que dice el equipo, cifras, costo contra una obra real, gente por
## comuna, combinaciones, estaciones, vecinos y de dónde sale cada cifra. Recibe LineasLibres.estudiar.

const TINTA_TONO := {"bien": Tema.SUBE, "ojo": Tema.ORO, "mal": Tema.BAJA_TEXTO}
const MAX_COMUNAS := 5


static func tono(nota: float) -> String:
	return "bien" if nota >= 5.0 else ("ojo" if nota >= 4.0 else "mal")


static func cartas(motor: MotorTurno, a: Dictionary, color: Color) -> Array:
	## Las cartas del análisis `a`, en orden de importancia: las de CartaLinea más `largo` (título en grande) y `cuerpo` (Callable que lo arma).
	var l := motor.mod.lineas
	var r := l.mapa().referencia(String(a["modo"]))
	var vivos := color.lightened(0.35) if color.get_luminance() < 0.16 else color  # una línea oscura no se ve sobre la carta
	var lista := [
		["equipo", Idioma.t("El equipo"), Idioma.t("Lo que dice el equipo"), "con_mover", Idioma.t("nota %s") % Tema.dec(float(a["nota"]), 1), _recomendacion.bind(a)],
		["cifras", Idioma.t("Las cifras"), Idioma.t("Lo que cuesta y lo que da"), "pago_caja", Idioma.t("US$ %s M") % Tema.miles(roundi(float(a["costo"]))), _cifras.bind(motor, a)],
		["costo", Idioma.t("El costo"), Idioma.t("Costo por kilómetro, contra una obra real") if bool(r.get("construida", true)) else Idioma.t("Costo por kilómetro, contra un proyecto real"), "pago_concesion", Idioma.t("US$ %s M/km") % Tema.dec(float(a["costo"]) / maxf(0.1, float(a["km"])), 0), _costo.bind(l, a, vivos)],
		["gente", Idioma.t("La gente"), Idioma.t("Gente a distancia de caminar"), "alcalde_si", TextosLinea.miles_de(float(a["hab"])), _gente.bind(a, vivos)],
		["combina", Idioma.t("Combina"), Idioma.t("Combinaciones y líneas cercanas"), "combina_directa", Tema.cuantos((a["lineas"] as Array).size(), "línea", "líneas"), _conexiones.bind(a)],
		["estaciones", Idioma.t("Estaciones"), Idioma.t("Estaciones"), "andenes_largos", Idioma.t("%s km") % Tema.dec(float(a["km"]), 1), _estaciones.bind(l, a)],
		["vecinos", Idioma.t("Vecinos"), Idioma.t("Vecinos y terreno"), "casas_justo", Tema.cuantos(int(a["expropiaciones"]), "casa", "casas"), _conflicto.bind(a)],
		["fuentes", Idioma.t("Fuentes"), Idioma.t("De dónde salen las cifras"), "casas_ley", "", _origen.bind(l, a)],
	]
	return lista.map(func(x: Array) -> Dictionary: return {"id": x[0], "titulo": x[1], "largo": x[2], "dibujo": CartasDeLinea.ARTE % x[3], "color": color, "fichas": [] if x[4] == "" else [[x[4], 0]], "cuerpo": x[5]})


static func _columna() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	return v


static func _fila(nombre: String, valor: String, t: String = "") -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var a := Tema.etiqueta(nombre, 13, Tema.TEXTO_SUAVE)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.size_flags_stretch_ratio = 1.2
	h.add_child(a)
	var b := Tema.etiqueta(valor, 13, TINTA_TONO.get(t, Tema.TEXTO), false, 700)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(b)
	return h


static func _barra(nombre: String, valor: String, fraccion: float, color: Color) -> Control:
	## Nombre y valor sobre una barra: sirve para comparar de un vistazo.
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(_fila(nombre, valor))
	var b := FilasUI.chip_barra(clampf(fraccion, 0.0, 1.0) * 100.0, color)
	b.custom_minimum_size = Vector2(0, 10)
	b.add_theme_stylebox_override("background", FilasUI.carril(Color("#0A2339")))
	v.add_child(b)
	return v


static func _recomendacion(a: Dictionary) -> VBoxContainer:
	## Lo que conviene mirar de la línea, de lo más importante a lo menos.
	var v := _columna()
	var obs: Array = a["obs"]
	for i in range(mini(4, obs.size())):
		var t := Tema.etiqueta(TextosLinea.observacion(obs[i], a), 16 if i == 0 else 13, Tema.TEXTO, false, 700 if i == 0 else 500)
		if i == 0:
			v.add_child(t)
			continue
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Tema.caja(Tema.PANEL, 12))
		pc.add_child(t)
		v.add_child(pc)
	return v


static func _cifras(motor: MotorTurno, a: Dictionary) -> VBoxContainer:
	var l := motor.mod.lineas
	var o := TextosLinea.obra(motor, a)
	var v := _columna()
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for x in [[Idioma.t("CUESTA"), Idioma.t("US$ %s M") % Tema.miles(roundi(float(a["costo"]))), Idioma.t("baja %s la caja") % Tema.dec(float(a["fiscal"]), 1)],
			[Idioma.t("DEMORA"), TextosLinea.plazo(float(o["anios"])), Idioma.t("%s km") % Tema.dec(float(a["km"]), 1)],
			[Idioma.t("CAPITAL"), Tema.dec_signo(-float(a["capital"]), 0), Idioma.t("lo que pones para sacarla")],
			[Idioma.t("AL ABRIR"), Idioma.t("%s aprob.") % Tema.dec_signo(float(a["sube_pais"]), 1), Idioma.t("%s en Santiago") % Tema.dec_signo(float(a["sube_region"]), 1)]]:
		g.add_child(CartaProyecto.ficha_cifra(x[0], x[1], x[2]))
	v.add_child(g)
	v.add_child(Tema.etiqueta(TextosLinea.cuando(motor, a), 13, Tema.TEXTO if bool(o["en_mandato"]) else TINTA_TONO["ojo"], false, 600))
	var sube := Idioma.t("La aprobación es la del país; en la Región Metropolitana sube %s.") % Tema.dec(float(a["sube_region"]), 1)
	if String(o["tramo_fecha"]) != "":
		sube += " " + Idioma.t("El %d %% llega con el primer tramo.") % roundi(float(motor.obras.leyes["obras"]["tramos"]["fraccion"]) * 100.0)
	v.add_child(Tema.etiqueta(sube, 13, Tema.TEXTO_SUAVE))
	if int(a["obras_extra"]) > 0:
		var ob: Dictionary = l.cfg()["obras"]
		v.add_child(Tema.etiqueta(Idioma.t("Con %d obras de líneas a la vez, esta cuesta %d %% más y tarda %d %% más.") % [l.en_obras() + 1, roundi(float(ob["costo_extra"]) * int(a["obras_extra"]) * 100.0), roundi(float(ob["plazo_extra"]) * int(a["obras_extra"]) * 100.0)], 13, TINTA_TONO["ojo"], false, 600))
	if float(a["cansancio"]) < 0.999:
		v.add_child(Tema.etiqueta(Idioma.t("Cada línea nueva del periodo entusiasma menos: esta rinde el %d %% de la primera.") % roundi(float(a["cansancio"]) * 100.0), 13, Tema.TEXTO_SUAVE))
	return v


static func _costo(l: LineasLibres, a: Dictionary, color: Color) -> VBoxContainer:
	var r := l.mapa().referencia(String(a["modo"]))
	var hecha := bool(r.get("construida", true))
	var v := _columna()
	var mio := float(a["costo"]) / maxf(0.1, float(a["km"]))
	var real := float(r["musd"]) / float(r["km"])
	var tope := maxf(mio, real)
	v.add_child(_barra(Idioma.t("Tu línea"), Idioma.t("US$ %s M por km") % Tema.dec(mio, 0 if mio >= 20.0 else 1), mio / tope, color))
	v.add_child(_barra(Idioma.t(String(r["nombre"])), Idioma.t("US$ %s M por km") % Tema.dec(real, 0 if real >= 20.0 else 1), real / tope, Color("#8B94A0")))
	if not hecha:
		v.add_child(Tema.etiqueta("Ese tranvía se presupuestó, pero no se ha construido: el costo real puede ser otro.", 12, Tema.TEXTO_SUAVE))
	if a["modo"] == "viaducto":
		v.add_child(Tema.etiqueta("La comparación es con Metro bajo tierra. Que el viaducto cueste cerca de 0,6 de eso es un supuesto del juego.", 12, Tema.TEXTO_SUAVE))
	return v


static func _gente(a: Dictionary, color: Color) -> VBoxContainer:
	var v := _columna()
	v.add_child(_fila(Idioma.t("Viven cerca de sus estaciones"), TextosLinea.personas(float(a["hab"]))))
	var parte := float(a["hab_nuevos"]) / maxf(1.0, float(a["hab"]))
	v.add_child(_fila(Idioma.t("Sin estación cerca, ni hoy ni en obras"), Idioma.t("%s (%d %%)") % [TextosLinea.miles_de(float(a["hab_nuevos"])), roundi(parte * 100.0)], "bien" if parte >= 0.5 else ("ojo" if parte >= 0.2 else "mal")))
	v.add_child(_fila(Idioma.t("Viajes al día que movería"), Tema.miles(roundi(float(a["viajes"]) / 1000.0) * 1000)))
	var comunas: Array = a["comunas"]
	if not comunas.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Por comuna"), 13, Tema.TEXTO, false, 700))
	var tope := float(comunas[0]["hab"]) if not comunas.is_empty() else 1.0
	for c in comunas.slice(0, MAX_COMUNAS):
		v.add_child(_barra(String(c["n"]), TextosLinea.miles_de(float(c["hab"])) if float(c["hab"]) >= 1500.0 or float(c["hab"]) < 1000.0 else Idioma.t("%s mil") % "1", float(c["hab"]) / tope, color))
	if comunas.size() > MAX_COMUNAS:
		v.add_child(Tema.etiqueta(Idioma.t("y %s más.") % Tema.cuantos(comunas.size() - MAX_COMUNAS, "comuna", "comunas"), 12, Tema.TEXTO_SUAVE))
	return v


static func _conexiones(a: Dictionary) -> VBoxContainer:
	var v := _columna()
	var lista: Array = a["combinaciones"]
	if lista.is_empty():
		v.add_child(Tema.etiqueta("Ninguna estación queda a menos de 300 m de otra línea.", 13, TINTA_TONO["ojo"], false, 600))
	for c in lista:
		var una := VBoxContainer.new()
		una.add_theme_constant_override("separation", 3)
		una.add_child(Tema.etiqueta("%d · %s" % [TextosLinea.estacion(int(c["i"]), a), String(c["n"])], 13, Tema.TEXTO, false, 600))
		var h := HFlowContainer.new()  # el nombre arriba y sus líneas abajo: en la misma fila, tres fichas lo partían letra por letra
		h.add_theme_constant_override("h_separation", 6)
		h.add_theme_constant_override("v_separation", 3)
		for id in c["l"]:
			h.add_child(ficha(String(id)))
			if TextosLinea.apertura(String(id)) != "":
				h.add_child(Tema.etiqueta_corta(TextosLinea.apertura(String(id)), 12, Tema.TEXTO_SUAVE))
		h.add_child(Tema.etiqueta_corta(Idioma.t("a %d m") % roundi(float(c["m"])) if float(c["m"]) >= 10.0 else Idioma.t("misma estación"), 12, Tema.TEXTO_SUAVE))
		una.add_child(h)
		v.add_child(una)
	var sup := float(a["superpuesta"])
	var texto := Idioma.t("%d %%") % roundi(sup * 100.0)
	if sup > 0.05 and String(a["superpuesta_con"]) != "":
		texto = Idioma.t("%d %%, junto a %s") % [roundi(sup * 100.0), TextosLinea.junto_a(a)]
	v.add_child(_fila(Idioma.t("Recorrido repetido con otras líneas"), texto, "bien" if sup < 0.2 else ("ojo" if sup < 0.35 else "mal")))
	return v


static func ficha(id: String) -> Control:
	## Ficha redondeada con el nombre corto de una línea y su color del mapa.
	var c := UrbanoBase.color_linea(id)
	var p := PanelContainer.new()
	var sb := Tema.caja(c, 9)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(Tema.etiqueta_corta(id, 12, UrbanoBase.tinta_sobre(id), true))
	return p


static func _estaciones(l: LineasLibres, a: Dictionary) -> VBoxContainer:
	var v := _columna()
	var kms: PackedFloat32Array = a["km_tramos"]
	var ideal: Array = l.cfg()["modos"][a["modo"]]["ideal_m"]
	var menor := INF
	var mayor := 0.0
	for k in kms:
		menor = minf(menor, k * 1000.0)
		mayor = maxf(mayor, k * 1000.0)
	v.add_child(_fila(Idioma.t("Cantidad"), str(int(a["n"]) - (0 if String(a["linea"]) == "" else 1))))
	v.add_child(_fila(Idioma.t("Distancia promedio"), Idioma.t("%s m") % Tema.miles(roundi(float(a["km"]) * 100.0 / maxf(1.0, kms.size())) * 10)))
	var bien := menor >= float(ideal[0]) and mayor <= float(l.cfg()["modos"][a["modo"]]["max_km_estacion"])
	v.add_child(_fila(Idioma.t("La más corta y la más larga"), Idioma.t("%s m y %s m") % [Tema.miles(roundi(menor / 10.0) * 10), Tema.miles(roundi(mayor / 10.0) * 10)], "bien" if bien else "ojo"))
	if int(a["rectos"]) > 0:
		v.add_child(_fila(Idioma.t("Tramos que cortan derecho, sin calle"), Idioma.t("%d de %d") % [int(a["rectos"]), kms.size()], "" if a["modo"] == "metro" else "ojo"))
	v.add_child(Tema.etiqueta(Idioma.t("Para este tipo conviene entre %s y %s m.") % [Tema.miles(int(ideal[0])), Tema.miles(int(ideal[1]))], 12, Tema.TEXTO_SUAVE))
	return v


static func _conflicto(a: Dictionary) -> VBoxContainer:
	var v := _columna()
	var re := String(a["rechazo"])
	v.add_child(_fila(Idioma.t("Expropiaciones"), Tema.miles(int(a["expropiaciones"]))))
	v.add_child(_fila(Idioma.t("Rechazo de los vecinos"), TextosLinea.rechazo(re), {"Bajo": "bien", "Medio": "ojo", "Alto": "mal"}[re]))
	v.add_child(_fila(Idioma.t("Cruces del Mapocho"), str(int(a["rios"]))))
	v.add_child(_fila(Idioma.t("Riesgo de ejecución"), Tema.dec_signo(float(a["riesgo"]), 1)))
	return v


static func _origen(l: LineasLibres, a: Dictionary) -> VBoxContainer:
	## De dónde sale cada cifra: lo real con su fuente y lo que es supuesto del juego.
	var v := _columna()
	var r := l.mapa().referencia(String(a["modo"]))
	var ref := Idioma.t("%s: US$ %s M en %s km") % [Idioma.t(String(r["nombre"])), Tema.dec(float(r["musd"]), 1) if float(r["musd"]) < 20.0 else Tema.miles(roundi(float(r["musd"]))), Tema.dec(float(r["km"]), 0 if is_equal_approx(fmod(float(r["km"]), 1.0), 0.0) else 1)]
	if a["modo"] == "viaducto":
		v.add_child(Tema.etiqueta(Idioma.t("Con fuente: el costo del Metro bajo tierra (%s), la gente por comuna (Censo 2024) y los límites de comunas (Biblioteca del Congreso). El mapa y las calles son de OpenStreetMap.") % ref, 12, Tema.TEXTO))
		v.add_child(Tema.etiqueta("El costo del viaducto es un supuesto del juego.", 12, Tema.TEXTO, false, 700))
	else:
		v.add_child(Tema.etiqueta(Idioma.t("Con fuente: el costo total por km (%s), la gente por comuna (Censo 2024) y los límites de comunas (Biblioteca del Congreso). El mapa y las calles son de OpenStreetMap.") % ref, 12, Tema.TEXTO))
	v.add_child(Tema.etiqueta("Supuestos del juego: cuánto de ese costo es por estación, combinación o cruce del río, y los recargos por obras a la vez; cómo se reparte la gente dentro de cada comuna, cuánto camina y cuánto viaja (ajustado a los 640 millones de viajes del Metro en 2024); las expropiaciones, el plazo y los efectos en tu gobierno.", 12, Tema.TEXTO_SUAVE))
	return v
