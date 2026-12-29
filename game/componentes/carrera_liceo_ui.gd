class_name CarreraLiceoUI
extends RefCounted
## Tarjetas de la «Carrera desde el liceo» (§R24) en la pantalla del modo carrera: inicio (desde el liceo o desde los 18 y tipo de
## liceo), cabecera, libreta de notas, escenas (infancia y situación del semestre), pregunta en clase con su explicación, puntajes,
## focos, graduación y anuario; el centro de estudiantes y la PAES están en CarreraLiceoPaesUI. Textos de data/carrera_liceo.json ›
## textos (traducidos por la capa de datos). Solo presentación: las reglas viven en sim/carrera_liceo*.gd.

static var _cat: Dictionary = {}  # data/carrera_liceo.json para los textos que se piden sin una vida a mano (epílogo, inicio)


static func cat(v: CarreraVida = null) -> Dictionary:
	if v != null and not v.cat_liceo.is_empty():
		return v.cat_liceo
	if _cat.is_empty():
		_cat = Datos.leer_json("res://data/carrera_liceo.json")
	return _cat


static func tx(clave: String, v: CarreraVida = null) -> String:
	## Texto de data/carrera_liceo.json › textos, traducido.
	return Idioma.t(String(cat(v)["textos"].get(clave, clave)))


static func opcion(lineas: Array, activa: bool, al_tocar: Callable, color: Color = Tema.TEXTO) -> Button:
	## Botón de opción con ajuste de línea (preguntas y escenas con textos largos, también en inglés y con «Texto grande»).
	var b := Tema.boton("\n".join(lineas), FilasUI.HONDO if activa else Tema.OCEANO.lightened(0.06), color, 14, 56)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", Tema.fuente_texto(600))
	b.add_theme_font_size_override("font_size", roundi(14.0 * Ajustes.escala_texto()))
	b.custom_minimum_size.x = 0.0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not activa
	if activa:
		b.pressed.connect(al_tocar)
	return b


static func efectos(v: CarreraVida, ef: Dictionary) -> String:
	## Qué puntajes cambian con una opción: solo sus nombres (la decisión se siente propia); con «Mostrar todo», también cuánto.
	var partes: PackedStringArray = []
	var nombres := {"nota": "Nota del semestre", "bienestar": "Bienestar", "ahorros": "Ahorros"}
	for k in CarreraLiceo.CUALIDADES + ["nota", "bienestar", "ahorros"]:
		if not ef.has(k) or is_zero_approx(float(ef[k])):
			continue
		var n := tx("cualidad." + k, v) if CarreraLiceo.CUALIDADES.has(k) else Idioma.t(String(nombres[k]))
		if Ajustes.leer("mostrar_todo"):
			n += " " + (Tema.dec_signo(float(ef[k]), 1) if k != "ahorros" else CarreraTextos.plata(float(ef[k])))
		partes.append(n)
	return " · ".join(partes)


# --- inicio ----------------------------------------------------------------------------------------------------------------

static func inicio(p: PantallaCarrera) -> Array[Control]:
	## Antes del nombre: desde el liceo (a los 14) o desde los 18; con el liceo, su tipo.
	var out: Array[Control] = [Tema.etiqueta(tx("inicio.titulo"), 15, Tema.TEXTO, true)]
	for d in ["liceo", "adulto"]:
		var b := _eleccion([tx("inicio.%s.nombre" % d), tx("inicio.%s.texto" % d)], p.desde == d, func() -> void:
			p.desde = d
			p.redibujar())
		b.name = "Desde_" + d
		out.append(b)
	if p.desde == "liceo":
		out.append(Tema.etiqueta(Idioma.t("Tu liceo"), 12, Tema.TEXTO_SUAVE))
		for t in cat()["tipos"]:
			var b := _eleccion([tx("tipo.%s.nombre" % t), tx("tipo.%s.texto" % t)], p.tipo_liceo == String(t), func() -> void:
				p.tipo_liceo = String(t)
				p.redibujar())
			b.name = "Tipo_" + String(t)
			out.append(b)
	return out


static func _eleccion(lineas: Array, sel: bool, al_tocar: Callable) -> Button:
	var b := opcion(lineas, true, al_tocar, Tema.ORO if sel else Tema.TEXTO)
	if sel:
		Tema.colorear(b, FilasUI.HONDO, Tema.ORO, 14, Tema.ORO, 2)
	return b


# --- cabecera, libreta y puntajes -------------------------------------------------------------------------------------------

static func cabecera(v: CarreraVida) -> String:
	## «Tercero medio · 16 años · primer semestre» (en la infancia, la edad de la escena; en la graduación, «La graduación»).
	var L: Dictionary = v.st["liceo"]
	if String(L["fase"]) == "infancia":
		return CarreraTextos.tr_f("%d años", [CarreraLiceo.edad(v)])
	if String(L["fase"]) in ["graduacion", "fin"]:
		return tx("grad.titulo", v)
	var sem := Idioma.t("primer semestre") if int(L["sem"]) % int(v.cat["semestres_por_anio"]) == 0 else Idioma.t("segundo semestre")
	return tx("cabecera", v).replace("{curso}", tx("curso.%d" % CarreraLiceo.curso(v), v)).replace("{edad}", str(CarreraLiceo.edad(v))).replace("{semestre}", sem)


static func libreta(v: CarreraVida) -> Array:
	## La libreta de notas: los ocho casilleros que se van llenando y el promedio.
	var L: Dictionary = v.st["liceo"]
	var notas: Array = L["notas"]
	var hijos: Array = [FilasUI.titulo(tx("libreta.titulo", v))]
	var grilla := GridContainer.new()
	grilla.name = "Libreta"
	grilla.columns = 4
	grilla.add_theme_constant_override("h_separation", 6)
	grilla.add_theme_constant_override("v_separation", 6)
	for i in int(v.cat_liceo["semestres"]):
		var c := FilasUI.col(0)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(Tema.etiqueta_corta("%dº · %d" % [i / 2 + 1, i % 2 + 1], 10, Tema.TEXTO_SUAVE))
		var hay := i < notas.size()
		var nota := float(notas[i]) if hay else 0.0
		var col := Tema.TEXTO_SUAVE if not hay else (Tema.BAJA_TEXTO if nota < float(v.cat_liceo["notas"]["aprobar"]) else Tema.TEXTO)
		c.add_child(Tema.etiqueta_corta(Tema.dec(nota, 1) if hay else "·", 17, Tema.ORO if i == int(L["sem"]) else col, true))
		var m := MarginContainer.new()
		for lado in ["left", "right", "top", "bottom"]:
			m.add_theme_constant_override("margin_" + lado, 6 if lado in ["top", "bottom"] else 8)
		m.add_child(c)
		var caja := FilasUI.tarjeta(m, Tema.OCEANO.lightened(0.04), Tema.ORO if i == int(L["sem"]) else Color(0, 0, 0, 0))
		caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grilla.add_child(caja)
	hijos.append(grilla)
	if not notas.is_empty():
		hijos.append(Tema.etiqueta("%s: %s" % [tx("libreta.promedio", v), Tema.dec(CarreraLiceo.promedio(v), 1)], 13, Tema.CREMA, true))
	var spa := int(v.cat["semestres_por_anio"])
	var anio := notas.slice(notas.size() - notas.size() % spa)
	if notas.size() % spa != 0 and CarreraLiceo._promedio(anio) < float(v.cat_liceo["notas"]["aprobar"]):
		hijos.append(Tema.etiqueta(tx("libreta.riesgo", v), 12, Tema.BAJA_TEXTO))
	return hijos


static func puntajes(v: CarreraVida) -> Array:
	## Tus cuatro puntajes y el bienestar, con lo que significan.
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tus puntajes"))]
	for k in CarreraLiceo.CUALIDADES + ["bienestar"]:
		var x := CarreraLiceo.cualidad(v, k) if k != "bienestar" else float(v.st["bienestar"])
		var h := HBoxContainer.new()
		var et := Tema.etiqueta_corta(tx("cualidad." + k, v) if k != "bienestar" else Idioma.t("Bienestar"), 13, Tema.TEXTO, true)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(et)
		h.add_child(Tema.etiqueta_corta("%d" % roundi(x), 13, Tema.ORO, true))
		hijos.append(h)
		hijos.append(FilasUI.chip_barra(x, Tema.color_aprobacion(x)))
		if k != "bienestar":
			hijos.append(Tema.etiqueta(tx("cualidad.%s.texto" % k, v), 11, Tema.TEXTO_SUAVE))
	return hijos


# --- escenas, pregunta y focos ---------------------------------------------------------------------------------------------

static func escena(p: PantallaCarrera) -> Array:
	## Escena de la infancia o situación del semestre: tres opciones; cada una dice qué puntajes mueve.
	var v := p.vida
	var e := CarreraLiceo.escena(v)
	var hijos: Array = [Tema.etiqueta(Idioma.t(String(e["titulo"])), 17, Tema.ORO, true), Tema.etiqueta(Idioma.t(String(e["texto"])), 13, Tema.TEXTO)]
	var ops: Array = e["opciones"]
	for i in ops.size():
		var b := opcion([Idioma.t(String(ops[i]["texto"])), efectos(v, ops[i]["efectos"])], true, p.hacer.bind(func() -> Dictionary: return CarreraLiceo.decidir(v, String(e["id"]), i)))
		b.name = "Opcion_%d" % i
		hijos.append(b)
	return hijos


static func pregunta(p: PantallaCarrera, id: String, titulo: String) -> Array:
	## Una pregunta (en clase o de la PAES): texto, cuatro opciones y «Que responda otra persona»; sin reloj.
	var v := p.vida
	var q := CarreraLiceoPaes.pregunta(v, id)
	var hijos: Array = [Tema.etiqueta(titulo, 12, Tema.ORO, true)]
	if q.has("lectura"):
		var lec: Dictionary = v.cat_liceo["lecturas"][String(q["lectura"])]
		hijos.append(Tema.etiqueta(Idioma.t(String(lec["titulo"])), 14, Tema.CREMA, true))
		hijos.append(Tema.etiqueta(Idioma.t(String(lec["texto"])), 12, Tema.CREMA))
	hijos.append(Tema.etiqueta(Idioma.t(String(q["pregunta"])), 15, Tema.TEXTO, true))
	var ops: Array = q["opciones"]
	for i in ops.size():
		var b := opcion(["%s) %s" % [char(65 + i), Idioma.t(String(ops[i]))]], true, p.hacer.bind(func() -> Dictionary: return CarreraLiceoPaes.responder(v, id, i)))
		b.name = "Respuesta_%d" % i
		hijos.append(b)
	var paes := (v.st["liceo"]["paes"].get("preguntas", []) as Array).has(id)
	var saltar := Tema.boton_secundario(tx("paes.saltar" if paes else "clase.saltar", v))
	saltar.name = "Saltar"
	saltar.pressed.connect(p.hacer.bind(func() -> Dictionary: return CarreraLiceoPaesUI.saltar(v, id, paes)))
	hijos.append(saltar)
	if paes:
		hijos.append(Tema.etiqueta(tx("paes.saltar.texto", v), 11, Tema.TEXTO_SUAVE))
	return hijos


static func explicacion(v: CarreraVida, datos: Dictionary) -> Array:
	## Lo que pasó con la última respuesta: la correcta marcada con color e ícono, la explicación y su fuente.
	var u: Dictionary = v.st["liceo"]["ultima"]
	var q := CarreraLiceoPaes.pregunta(v, String(u["id"]))
	var bien := int(u["idx"]) == int(q["correcta"])
	var correcta := Idioma.t(String(q["opciones"][int(q["correcta"])]))
	var h := HBoxContainer.new()
	h.name = "Explicacion"
	h.add_theme_constant_override("separation", 8)
	h.add_child(Icono.crear("star", Tema.SUBE, 20.0, true) if bien else Icono.crear("down", Tema.BAJA, 20.0, true))
	var txt := tx("clase.bien", v) if bien else (tx("clase.mal", v).replace("{correcta}", correcta) if int(u["idx"]) >= 0 else CarreraTextos.tr_f("La respuesta es: %s.", [correcta]))
	var et := Tema.etiqueta(txt, 13, Tema.SUBE if bien else Tema.BAJA_TEXTO, true)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(et)
	var out: Array = [h, Tema.etiqueta(Idioma.t(String(q["explica"])), 12, Tema.CREMA)]
	if q.has("fuente"):
		out.append(fuentes(datos, [q["fuente"]]))
	return out


static func fuentes(datos: Dictionary, refs: Array) -> Label:
	## Nota al pie con la institución de cada fuente citada («fuentes.json#id»).
	var de := refs.map(func(r: Variant) -> String: return String(Datos.por_id(datos["fuentes"], String(r).get_slice("#", 1)).get("institucion", "")))
	var l := FilasUI.nota(CarreraTextos.tr_f("Fuente: %s", ["; ".join(de)]))
	l.name = "Fuente"
	return l


static func focos(p: PantallaCarrera) -> Array:
	## El foco del semestre en el liceo.
	var fv := CarreraLiceo.focos(p.vida)
	if not fv.has(p.foco_liceo):
		p.foco_liceo = String(fv.keys()[0])
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tu foco este semestre"))]
	for k in fv:
		var sel := String(k) == p.foco_liceo
		var b := _eleccion([Idioma.t(String(fv[k]["nombre"])), Idioma.t(String(fv[k]["texto"]))], sel, func() -> void:
			p.foco_liceo = String(k)
			p.redibujar())
		b.name = "Foco_" + String(k)
		hijos.append(b)
	return hijos


# --- graduación, anuario y pie -----------------------------------------------------------------------------------------------

static func graduacion(p: PantallaCarrera) -> Array:
	var v := p.vida
	var hijos: Array = [Tema.etiqueta(tx("grad.titulo", v), 17, Tema.ORO, true), Tema.etiqueta(tx("grad.texto", v), 13, Tema.TEXTO)]
	for i in CarreraLiceo.GRADUACION.size():
		var b := opcion([tx("grad.op." + CarreraLiceo.GRADUACION[i], v)], true, p.hacer.bind(func() -> Dictionary:
			var r := CarreraLiceo.graduar(v, i)
			p.anuario = bool(r.get("ok", false))
			return r))
		b.name = "Graduacion_%d" % i
		hijos.append(b)
	return hijos


static func anuario(p: PantallaCarrera) -> Array:
	## Tu página del anuario: nombre, apodo por tu puntaje más alto, tres recuerdos y lo que te llevas a los 18.
	var v := p.vida
	var mejor := "estudio"
	for k in CarreraLiceo.CUALIDADES:
		if CarreraLiceo.cualidad(v, k) > CarreraLiceo.cualidad(v, mejor):
			mejor = k
	var nombre := String(v.inicio["nombre"]) if String(v.inicio["nombre"]) != "" else Idioma.t("Tu carrera")
	var hijos: Array = [Tema.etiqueta(tx("anuario.titulo", v), 12, Tema.ORO, true), Tema.etiqueta(nombre, 20, Tema.TEXTO, true), Tema.etiqueta(tx("anuario." + mejor, v), 15, Tema.ORO, true)]
	hijos.append(Tema.etiqueta(tx("anuario.recuerdan", v), 12, Tema.TEXTO_SUAVE))
	for h in recuerdos(v):
		hijos.append(Tema.etiqueta("· " + linea(v, h), 12, Tema.CREMA))
	hijos.append(Tema.etiqueta(tx("anuario.lleva", v), 12, Tema.TEXTO_SUAVE))
	var c := CarreraLiceo.conversiones(v)
	var l := CarreraTextos.efectos({"reputacion": c["reputacion"], "red": c["red"], "ahorros": c["ahorros"]})
	hijos.append(Tema.etiqueta(l if l != "" else Idioma.t("Sin cambios en tu reputación ni en tu red."), 13, Tema.TEXTO))
	hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Notas en la educación superior %s · te cansas %d %% menos en política.", [Tema.dec_signo(float(c["nota_estudios"]), 2), roundi(float(c["aguante"]) * 100.0)]), 12, Tema.CREMA))
	hijos.append(Tema.etiqueta(tx("mayor_edad", v), 13, Tema.ORO))
	return hijos


static func recuerdos(v: CarreraVida) -> Array:
	## Tres recuerdos del anuario: los últimos hechos con marca y, si faltan, los primeros del liceo.
	var del_liceo: Array = (v.st["historia"] as Array).filter(func(h: Dictionary) -> bool: return h.has("e"))
	var out: Array = del_liceo.filter(func(h: Dictionary) -> bool: return bool(h.get("m", false))).slice(-3)
	for h in del_liceo:
		if out.size() >= 3:
			break
		if not out.has(h):
			out.append(h)
	return out


static func pie(p: PantallaCarrera) -> void:
	## El botón de abajo en el liceo: cerrar el semestre, o qué falta antes.
	var b := p.pie_boton()
	b.disabled = true
	if p.anuario:
		b.text = tx("anuario.boton", p.vida)
		b.disabled = false
		return
	match CarreraLiceo.pendiente(p.vida):
		"infancia", "evento", "ceal", "graduacion", "tipo":
			b.text = Idioma.t("Decide primero qué hacer")
		"pregunta", "paes":
			b.text = Idioma.t("Responde la pregunta o déjala pasar")
		_:
			b.text = Idioma.t("Siguiente semestre")
			b.disabled = false


static func linea(v: CarreraVida, h: Dictionary) -> String:
	## Un hecho del liceo redactado (sin la edad).
	var k := String(h["k"])
	var a := String(h["a"])
	var b := String(h["b"])
	var c: Dictionary = cat(v)
	match k:
		"liceo_inf", "liceo_ev":
			var e := Datos.por_id(c["infancia"] if k == "liceo_inf" else c["eventos"], a)
			return Idioma.t(String(e["opciones"][int(b)]["cronica"])) if not e.is_empty() else a
		"liceo_ceal":
			return tx("ceal.cronica_" + a, v).replace("{rival}", CarreraRed.nombre_persona(v, "rival"))
		"liceo_paes", "paes_otra_vez":
			return tx("paes.cronica", v).replace("{puntaje}", a)
		"liceo_grad":
			return tx("grad.op.%s.c" % a, v)
		"liceo_refuerzo":
			return Idioma.t("Pasaste el verano en reforzamiento.")
	return a


static func reencuentro(v: CarreraVida, rival: String) -> String:
	## Si el rival de adulto es quien enfrentaste en el centro de estudiantes: «Se conocen desde el patio del liceo».
	if not CarreraLiceo.desde_liceo(v) or not (v.st["flags"] as Array).any(func(f: String) -> bool: return f.begins_with("liceo_ceal")):
		return ""
	return tx("ceal.reencuentro", v).replace("{rival}", rival)


static func tarjetas(p: PantallaCarrera) -> Array:
	## §R24: las tarjetas del liceo en orden, cada una [hijos, borde]; un texto suelto es la nota al pie.
	var vida := p.vida
	var oro := Tema.ORO
	var nada := Color(0, 0, 0, 0)
	if p.anuario:
		return [[anuario(p), oro]]
	var L: Dictionary = vida.st["liceo"]
	match String(L["fase"]):
		"infancia":
			return [[escena(p), oro]]
		"graduacion":
			return [[graduacion(p), oro], [libreta(vida), nada]]
	var out: Array = [[libreta(vida), nada]]
	if String(L["evento"]) != "":
		out.append([escena(p), oro])
	if String(L["pregunta"]) != "":
		out.append([pregunta(p, String(L["pregunta"]), tx("clase.titulo", vida)), oro])
	elif int(L["ultima"].get("sem", -1)) == int(L["sem"]) and not (L["paes"].get("preguntas", []) as Array).has(String(L["ultima"]["id"])):
		out.append([[FilasUI.titulo(tx("clase.titulo", vida))] + explicacion(vida, p.datos), nada])
	if int(L["sem"]) == int(vida.cat_liceo["ceal"]["semestre"]):
		out.append([CarreraLiceoPaesUI.ceal(p), oro])
	if int(L["sem"]) == int(vida.cat_liceo["paes"]["semestre"]):
		out.append([CarreraLiceoPaesUI.paes(p), oro])
	out.append([puntajes(vida), nada])
	out.append([focos(p), nada])
	out.append(tx("nota", vida))
	return out


static func identidad(p: PantallaCarrera) -> Array[Control]:
	## §R24: la cabecera del liceo: tu cara a la edad de ahora, tu nombre y «curso · edad · semestre» (sin la línea de vida de los 18 a los 40).
	var v := p.vida
	var nombre := String(v.inicio["nombre"])
	var fila := HBoxContainer.new()
	fila.name = "Identidad"
	fila.add_theme_constant_override("separation", 12)
	fila.add_child(CarreraCabecera.marco(CarreraCabecera.rostro("jugador|" + nombre, CarreraLiceo.edad(v), 2 if Tema.pantalla_baja() else 3, "medio", "contento"), false))
	var col := FilasUI.col(1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(Tema.etiqueta(nombre if nombre != "" else Idioma.t("Tu carrera"), 22, Tema.TEXTO, true))
	var sem := Tema.etiqueta_corta(cabecera(v), 13, Tema.ORO, false, 600)
	sem.name = "Semestre"
	col.add_child(sem)
	fila.add_child(col)
	return [fila]
