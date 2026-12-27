class_name AnalisisLineaUI
extends RefCounted
## El análisis de una línea antes de aprobarla, en tarjetas para leer en el teléfono: nota y recomendación, cifras, costo contra una obra
## real, gente por comuna, combinaciones, estaciones, conflicto con vecinos y de dónde sale cada cifra. Recibe LineasLibres.estudiar.

const VERDE := Color("#1F7A5C")
const AMBAR := Color("#8A5A12")
const FONDO_TONO := {"bien": Color("#DDF1E6"), "ojo": Color("#FBEFD2"), "mal": Color("#F7D9D5")}
const TINTA_TONO := {"bien": Color("#1F7A5C"), "ojo": Color("#8A5A12"), "mal": Color("#9C2F24")}
const MAX_COMUNAS := 5


static func tono(nota: float) -> String:
	return "bien" if nota >= 5.0 else ("ojo" if nota >= 4.0 else "mal")


static func medalla(nota: float, lado: float = 46.0) -> Control:
	## Nota de 1 a 7 en un círculo; el color repite lo que dice la cifra.
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(lado, lado)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := Tema.caja(TINTA_TONO[tono(nota)], roundi(lado * 0.5))
	for m in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + m, 0.0)
	p.add_theme_stylebox_override("panel", sb)
	var l := Tema.etiqueta_corta(Tema.dec(nota, 1), roundi(lado * 0.4), Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func _tarjeta(titulo: String) -> VBoxContainer:
	## Tarjeta blanca con título; devuelve la columna de adentro (su padre es la tarjeta).
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(Tema.etiqueta(titulo, 14, Tema.TINTA, true))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Color.WHITE, 14, Tema.BORDE_CLARO, 1))
	p.add_child(v)
	return v


static func _fila(nombre: String, valor: String, t: String = "") -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var a := Tema.etiqueta(nombre, 12, Tema.GRIS_CLARO)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.size_flags_stretch_ratio = 1.2
	h.add_child(a)
	var b := Tema.etiqueta(valor, 12, TINTA_TONO.get(t, Tema.TINTA), false, 700)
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
	b.custom_minimum_size = Vector2(0, 8)
	b.add_theme_stylebox_override("background", Tema.caja(Color("#E7E1D3"), 4))
	b.add_theme_stylebox_override("fill", Tema.caja(color, 4))
	v.add_child(b)
	return v


static func _cifra(titulo: String, valor: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(Tema.etiqueta_corta(titulo, 11, Tema.GRIS_CLARO))
	v.add_child(Tema.etiqueta_corta(valor, 17, Tema.TINTA, true))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func crear(motor: MotorTurno, a: Dictionary, color: Color) -> VBoxContainer:
	## Todas las tarjetas del análisis `a`, en orden de importancia.
	var l := motor.mod.lineas
	var col := VBoxContainer.new()
	col.name = "AnalisisLinea"
	col.add_theme_constant_override("separation", 10)
	col.add_child(_recomendacion(a))
	col.add_child(_cifras(motor, a).get_parent())
	col.add_child(_costo(l, a, color).get_parent())
	col.add_child(_gente(a, color).get_parent())
	col.add_child(_conexiones(a).get_parent())
	col.add_child(_estaciones(l, a).get_parent())
	col.add_child(_conflicto(l, a).get_parent())
	col.add_child(_origen(l, a).get_parent())
	return col


static func _recomendacion(a: Dictionary) -> Control:
	var t := tono(float(a["nota"]))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(FONDO_TONO[t], 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(medalla(float(a["nota"]), 54.0))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var obs: Array = a["obs"]
	for i in range(mini(4, obs.size())):
		v.add_child(Tema.etiqueta(TextosLinea.observacion(obs[i], a), 14 if i == 0 else 12, Tema.TINTA, false, 700 if i == 0 else 400))
	h.add_child(v)
	p.add_child(h)
	return p


static func _cifras(motor: MotorTurno, a: Dictionary) -> VBoxContainer:
	var l := motor.mod.lineas
	var o := TextosLinea.obra(motor, a)
	var v := _tarjeta(Idioma.t("Lo que cuesta y lo que da"))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	g.add_child(_cifra("Costo", Idioma.t("US$ %s M") % Tema.miles(roundi(float(a["costo"])))))
	g.add_child(_cifra("Plazo", TextosLinea.plazo(float(o["anios"]))))
	g.add_child(_cifra("Largo", Idioma.t("%s km") % Tema.dec(float(a["km"]), 1)))
	g.add_child(_cifra("Caja fiscal", Tema.dec_signo(-float(a["fiscal"]), 1)))
	g.add_child(_cifra("Capital", Tema.dec_signo(-float(a["capital"]), 0)))
	g.add_child(_cifra("Al abrir", Idioma.t("%s aprob.") % Tema.dec_signo(float(a["sube_pais"]), 1)))
	v.add_child(g)
	v.add_child(Tema.etiqueta(TextosLinea.cuando(motor, a), 12, Tema.TINTA if bool(o["en_mandato"]) else TINTA_TONO["ojo"], false, 600))
	var sube := Idioma.t("La aprobación es la del país; en la Región Metropolitana sube %s.") % Tema.dec(float(a["sube_region"]), 1)
	if String(o["tramo_fecha"]) != "":
		sube += " " + Idioma.t("El %d %% llega con el primer tramo.") % roundi(float(motor.obras.leyes["obras"]["tramos"]["fraccion"]) * 100.0)
	v.add_child(Tema.etiqueta(sube, 12, Tema.GRIS_CLARO))
	if int(a["obras_extra"]) > 0:
		var ob: Dictionary = l.cfg()["obras"]
		v.add_child(Tema.etiqueta(Idioma.t("Con %d obras de líneas a la vez, esta cuesta %d %% más y tarda %d %% más.") % [l.en_obras() + 1, roundi(float(ob["costo_extra"]) * int(a["obras_extra"]) * 100.0), roundi(float(ob["plazo_extra"]) * int(a["obras_extra"]) * 100.0)], 12, TINTA_TONO["ojo"], false, 600))
	if float(a["cansancio"]) < 0.999:
		v.add_child(Tema.etiqueta(Idioma.t("Cada línea nueva del periodo entusiasma menos: esta rinde el %d %% de la primera.") % roundi(float(a["cansancio"]) * 100.0), 12, Tema.GRIS_CLARO))
	return v


static func _costo(l: LineasLibres, a: Dictionary, color: Color) -> VBoxContainer:
	var r := l.mapa().referencia(String(a["modo"]))
	var hecha := bool(r.get("construida", true))
	var v := _tarjeta(Idioma.t("Costo por kilómetro, contra una obra real") if hecha else Idioma.t("Costo por kilómetro, contra un proyecto real"))
	var mio := float(a["costo"]) / maxf(0.1, float(a["km"]))
	var real := float(r["musd"]) / float(r["km"])
	var tope := maxf(mio, real)
	v.add_child(_barra(Idioma.t("Tu línea"), Idioma.t("US$ %s M por km") % Tema.dec(mio, 0 if mio >= 20.0 else 1), mio / tope, color))
	v.add_child(_barra(Idioma.t(String(r["nombre"])), Idioma.t("US$ %s M por km") % Tema.dec(real, 0 if real >= 20.0 else 1), real / tope, Color("#8B94A0")))
	if not hecha:
		v.add_child(Tema.etiqueta("Ese tranvía se presupuestó, pero no se ha construido: el costo real puede ser otro.", 11, Tema.GRIS_CLARO))
	if a["modo"] == "viaducto":
		v.add_child(Tema.etiqueta("La comparación es con Metro bajo tierra. Que el viaducto cueste cerca de 0,6 de eso es un supuesto del juego.", 11, Tema.GRIS_CLARO))
	return v


static func _gente(a: Dictionary, color: Color) -> VBoxContainer:
	var v := _tarjeta(Idioma.t("Gente a distancia de caminar"))
	v.add_child(_fila(Idioma.t("Viven cerca de sus estaciones"), TextosLinea.personas(float(a["hab"]))))
	var parte := float(a["hab_nuevos"]) / maxf(1.0, float(a["hab"]))
	v.add_child(_fila(Idioma.t("Sin estación cerca, ni hoy ni en obras"), Idioma.t("%s (%d %%)") % [TextosLinea.miles_de(float(a["hab_nuevos"])), roundi(parte * 100.0)], "bien" if parte >= 0.5 else ("ojo" if parte >= 0.2 else "mal")))
	v.add_child(_fila(Idioma.t("Viajes al día que movería"), Tema.miles(roundi(float(a["viajes"]) / 1000.0) * 1000)))
	var comunas: Array = a["comunas"]
	if not comunas.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Por comuna"), 12, Tema.TINTA, false, 700))
	var tope := float(comunas[0]["hab"]) if not comunas.is_empty() else 1.0
	for c in comunas.slice(0, MAX_COMUNAS):
		v.add_child(_barra(String(c["n"]), TextosLinea.miles_de(float(c["hab"])), float(c["hab"]) / tope, color))
	if comunas.size() > MAX_COMUNAS:
		v.add_child(Tema.etiqueta(Idioma.t("y %s más.") % Tema.cuantos(comunas.size() - MAX_COMUNAS, "comuna", "comunas"), 11, Tema.GRIS_CLARO))
	return v


static func _conexiones(a: Dictionary) -> VBoxContainer:
	var v := _tarjeta(Idioma.t("Combinaciones y líneas cercanas"))
	var lista: Array = a["combinaciones"]
	if lista.is_empty():
		v.add_child(Tema.etiqueta("Ninguna estación queda a menos de 300 m de otra línea.", 12, TINTA_TONO["ojo"], false, 600))
	for c in lista:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var n := Tema.etiqueta("%d · %s" % [TextosLinea.estacion(int(c["i"]), a), String(c["n"])], 12, Tema.TINTA, false, 600)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(Tema.etiqueta_corta(Idioma.t("a %d m") % roundi(float(c["m"])) if float(c["m"]) >= 10.0 else Idioma.t("misma estación"), 11, Tema.GRIS_CLARO))
		for id in c["l"]:
			h.add_child(ficha(String(id)))
			if TextosLinea.apertura(String(id)) != "":
				h.add_child(Tema.etiqueta_corta(TextosLinea.apertura(String(id)), 11, Tema.GRIS_CLARO))
		v.add_child(h)
	var sup := float(a["superpuesta"])
	var texto := Idioma.t("%d %%") % roundi(sup * 100.0)
	if sup > 0.05 and String(a["superpuesta_con"]) != "":
		texto = Idioma.t("%d %%, junto a %s") % [roundi(sup * 100.0), TextosLinea.nombre_de(String(a["superpuesta_con"]))]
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
	p.add_child(Tema.etiqueta_corta(id, 11, UrbanoBase.tinta_sobre(id), true))
	return p


static func _estaciones(l: LineasLibres, a: Dictionary) -> VBoxContainer:
	var v := _tarjeta(Idioma.t("Estaciones"))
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
	v.add_child(Tema.etiqueta(Idioma.t("Para este tipo conviene entre %s y %s m.") % [Tema.miles(int(ideal[0])), Tema.miles(int(ideal[1]))], 11, Tema.GRIS_CLARO))
	return v


static func _conflicto(_l: LineasLibres, a: Dictionary) -> VBoxContainer:
	var v := _tarjeta(Idioma.t("Vecinos y terreno"))
	var re := String(a["rechazo"])
	v.add_child(_fila(Idioma.t("Expropiaciones"), Tema.miles(int(a["expropiaciones"]))))
	v.add_child(_fila(Idioma.t("Rechazo de los vecinos"), TextosLinea.rechazo(re), {"Bajo": "bien", "Medio": "ojo", "Alto": "mal"}[re]))
	v.add_child(_fila(Idioma.t("Cruces del Mapocho"), str(int(a["rios"]))))
	v.add_child(_fila(Idioma.t("Riesgo de ejecución"), Tema.dec_signo(float(a["riesgo"]), 1)))
	return v


static func _origen(l: LineasLibres, a: Dictionary) -> VBoxContainer:
	## De dónde sale cada cifra: lo real con su fuente y lo que es supuesto del juego.
	var v := _tarjeta(Idioma.t("De dónde salen las cifras"))
	var r := l.mapa().referencia(String(a["modo"]))
	var ref := Idioma.t("%s: US$ %s M en %s km") % [Idioma.t(String(r["nombre"])), Tema.dec(float(r["musd"]), 1) if float(r["musd"]) < 20.0 else Tema.miles(roundi(float(r["musd"]))), Tema.dec(float(r["km"]), 0 if is_equal_approx(fmod(float(r["km"]), 1.0), 0.0) else 1)]
	if a["modo"] == "viaducto":
		v.add_child(Tema.etiqueta(Idioma.t("Con fuente: el costo del Metro bajo tierra (%s), la gente por comuna (Censo 2024) y los límites de comunas (Biblioteca del Congreso). El mapa y las calles son de OpenStreetMap.") % ref, 11, Tema.TINTA))
		v.add_child(Tema.etiqueta("El costo del viaducto es un supuesto del juego.", 11, Tema.TINTA, false, 700))
	else:
		v.add_child(Tema.etiqueta(Idioma.t("Con fuente: el costo total por km (%s), la gente por comuna (Censo 2024) y los límites de comunas (Biblioteca del Congreso). El mapa y las calles son de OpenStreetMap.") % ref, 11, Tema.TINTA))
	v.add_child(Tema.etiqueta("Supuestos del juego: cuánto de ese costo es por estación, combinación o cruce del río, y los recargos por obras a la vez; cómo se reparte la gente dentro de cada comuna, cuánto camina y cuánto viaja (ajustado a los 640 millones de viajes del Metro en 2024); las expropiaciones, el plazo y los efectos en tu gobierno.", 11, Tema.GRIS_CLARO))
	return v
