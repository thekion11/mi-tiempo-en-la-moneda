class_name CarreraTarjetas
extends RefCounted
## Tarjetas de la pestaña «Tu vida» del modo «Carrera desde cero» (§R15): indicadores, situación (con región, red y rival), foco del
## semestre, evento, votación en sala, mandato (comisión y moción, o proyecto regional y consejo), campaña y resultado según el
## sistema electoral (umbral, mayoría, segunda vuelta o listas con D'Hondt). Cada función devuelve los hijos de una tarjeta; los
## toques llaman a p.hacer(acción). Solo presentación: las reglas viven en sim/carrera_*.gd.

const MAX_NOVEDADES := 4
const ICONO_HECHO := {"inicio": "hogar", "contacto": "red", "contacto_pierde": "red", "rival": "personas", "mudanza": "region", "cambio_distrito": "region",
	"voto": "ley", "comision": "personas", "proyecto": "obra", "candidatura": "candidaturas", "primaria_gana": "candidaturas", "primaria_pierde": "candidaturas",
	"segunda_vuelta": "candidaturas", "duelo_gana": "candidaturas", "duelo_pierde": "candidaturas", "fin_cargo": "puerta", "renuncia": "puerta",
	"renuncia_cargo": "puerta", "salida_gobierno": "puerta", "rechaza_nombramiento": "telefono", "interpelacion": "voz", "abandono": "estudios",
	"evento": "pregunta", "polemica": "voz", "concurso": "gestion", "concurso_pierde": "gestion", "concurso_nomina": "gestion", "adp_renueva": "gestion",
	"ascenso": "sube", "empresa_crece": "sube", "empresa_falla": "baja", "empresa_vende": "dinero", "empresa_cierra": "puerta", "interna_pierde": "partido",
	"fin_cargo_partido": "partido", "fundando": "partido", "puerta": "puerta", "retiro_voluntario": "retiro"}


static func titular(icono: String, rotulo: String, texto: String, color: Color = Tema.ORO, retrato: Control = null, lleno: bool = true) -> Control:
	## Encabezado de una tarjeta que pide algo o anuncia algo: medallón (o cara), rótulo pequeño y titular.
	var h := HBoxContainer.new()
	h.name = "Titular"
	h.add_theme_constant_override("separation", 12)
	if retrato != null:
		h.add_child(retrato)
	else:
		h.add_child(CarreraIcono.medallon(icono, color, 42.0, lleno))
	var c := FilasUI.col(0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	if rotulo != "":
		var r := Tema.etiqueta(rotulo, 11, Tema.CREMA, false, 600)
		if retrato == null:
			c.add_child(r)
		else:  # con una cara a la izquierda, el ícono acompaña al rótulo
			var f := HBoxContainer.new()
			f.add_theme_constant_override("separation", 6)
			f.add_child(CarreraIcono.medallon(icono, color, 26.0, lleno))
			r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			f.add_child(r)
			c.add_child(f)
	var tit := Tema.etiqueta(texto, 18, color, true)
	tit.add_theme_constant_override("line_spacing", -3)
	c.add_child(tit)
	h.add_child(c)
	return h


static func linea(icono: String, texto: String, tam: int = 13, color: Color = Tema.TEXTO) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ic := CarreraIcono.crear(icono, Tema.CREMA, 16.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var l := Tema.etiqueta(texto, tam, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


static func situacion(p: PantallaCarrera) -> Array:
	var v := p.vida
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tu situación"))]
	if v.estudiando():
		var e: Dictionary = v.st["estudio"]
		hijos.append(linea("estudios", CarreraTextos.tr_f("Estudias %s (%s): %d de %d semestres, promedio %s.", [CarreraTextos.nombre_carrera(v, String(e["carrera"])), CarreraTextos.nombre_institucion(v, String(e["institucion"])), int(e["aprobados"]), int(v.carrera(String(e["carrera"]))["semestres"]), Tema.dec(v.promedio(), 1)])))
		hijos.append(FilasUI.chip_barra(float(e["aprobados"]) / float(v.carrera(String(e["carrera"]))["semestres"]) * 100.0, Tema.ORO))
	for ti in v.st["titulos"]:
		hijos.append(linea("estudios", CarreraTextos.tr_f("Título: %s (promedio %s).", [CarreraTextos.nombre_carrera(v, String(ti["carrera"])), Tema.dec(float(ti["promedio"]), 1)])))
	var w := String(v.st["trabajo"])
	var nivel := CarreraPrivado.nivel_nombre(v)
	if w == "emprender":
		nivel = CarreraHistoria3.empresa(v, int(v.st["empresa"]))
	hijos.append(linea("trabajo", Idioma.t("Sin trabajo.") if w == "" else CarreraTextos.tr_f("Trabajas: %s.", [Idioma.t(String(v.trabajo(w)["nombre"])) + ("" if nivel == "" else " (%s)" % nivel.to_lower())])))
	hijos.append(linea("partido", CarreraTextos.tr_f("Militancia: %s.", [CarreraTextos.partido(p.datos, String(v.st["partido"]), v)]) + ("" if String(v.st["partido_cargo"]) == "" else " " + CarreraTextos.tr_f("Cargo en el partido: %s.", [Idioma.t(String(v.cat["partido_interno"]["cargos"][String(v.st["partido_cargo"])]["nombre"])).to_lower()]))))
	var anios := floori(CarreraRed.anios_residencia(v))
	hijos.append(linea("region", CarreraTextos.tr_f("Vives en %s (distrito %d) hace %d años.", [CarreraTextos.region(p.datos, v.region()), int(CarreraListas.distrito(v)[0]), anios])))
	var c := String(v.st["cargo"])
	if c != "":
		hijos.append(linea("gobierno", CarreraTextos.tr_f("Ejerces la %s hasta los %d años.", [CarreraTextos.cargo_frase(v, c), v.edad(int(v.st["cargo_hasta"]))])))
	var r: Dictionary = v.st["rival"]
	hijos.append(linea("red", CarreraTextos.tr_f("Contactos: %d de %d.", [(v.st["contactos"] as Array).size(), int(v.cat["contactos"]["max"])]) + ("" if r.is_empty() else " " + CarreraTextos.tr_f("Tu rival: %s.", [String(r["nombre"])]))))
	var grilla := GridContainer.new()
	grilla.columns = 1 if Ajustes.escala_texto() > 1.2 and not Disposicion.activa() else (4 if Disposicion.activa() else 2)
	grilla.add_theme_constant_override("h_separation", 8)
	grilla.add_theme_constant_override("v_separation", 8)
	for a in accesos(v, p.datos):
		var b := CarreraFila.acceso(String(a[0]), Idioma.t(String(a[1])), String(a[2]), bool(a[3]) and not v.terminada())
		b.name = "Hoja_%s" % a[0]
		b.disabled = v.terminada()
		b.al_tocar(p.abrir_hoja.bind(String(a[0])))
		grilla.add_child(b)
	hijos.append(grilla)
	return hijos


static func accesos(v: CarreraVida, datos: Dictionary) -> Array:
	## [hoja, nombre, cómo estás en eso, ¿hay algo que hacer hoy?] de cada acceso.
	var est := Idioma.t("Sin matrícula")
	if v.estudiando():
		est = CarreraTextos.tr_f("Semestre %d de %d", [int(v.st["estudio"]["aprobados"]) + 1, int(v.carrera(String(v.st["estudio"]["carrera"]))["semestres"])])
	elif not (v.st["titulos"] as Array).is_empty():
		est = CarreraTextos.nombre_carrera(v, String(v.st["titulos"][-1]["carrera"]))
	var w := String(v.st["trabajo"])
	var pid := String(v.st["partido"])
	var elegible := false
	var proxima := 999999
	for cargo in v.cat["orden_cargos"]:
		var c: Dictionary = v.cat["cargos"][cargo]
		if not bool(c["jugable"]) or c.has("nombramiento"):
			continue
		proxima = mini(proxima, CarreraPolitica.proxima_inscripcion(v, String(c["eleccion"])))
		for via in (["partido", "independiente", "propio"] if cargo == "presidente" else [""]):
			elegible = elegible or bool(CarreraPolitica.requisitos(v, String(cargo), String(via))["ok"])
	var cand := Idioma.t("Puedes inscribirte hoy") if elegible else CarreraTextos.tr_f("Inscripción a los %d", [v.edad(proxima)])
	var af := {"mismo": "Es de tu bloque", "otro": "Es de otro bloque", "independiente": "Miras desde fuera"}
	return [["estudios", "Estudios", est, not v.estudiando() and (v.st["titulos"] as Array).is_empty()],
		["trabajo", "Empleo", Idioma.t("Sin trabajo") if w == "" else Idioma.t(String(v.trabajo(w)["nombre"])), w == "" and String(v.st["cargo"]) == ""],
		["partido", "Partido", CarreraTextos.partido(datos, pid, v).get_slice(" · ", 0), false],
		["red", "Tu red", CarreraTextos.tr_f("%d de %d contactos", [(v.st["contactos"] as Array).size(), int(v.cat["contactos"]["max"])]), false],
		["region", "Región", CarreraTextos.tr_f("Distrito %d", [int(CarreraListas.distrito(v)[0])]), false],
		["gobierno", "Gobierno", Idioma.t(String(af[CarreraGobierno.afinidad(v)])), false],
		["candidaturas", "Candidaturas", cand, elegible],
		["retiro", "Retiro", Idioma.t("Cuando quieras"), false]]


static func novedades(p: PantallaCarrera) -> Array:
	## Lo que pasó desde que cerraste el último semestre, contado en la historia ([] si no hay nada). Los hitos van en oro.
	var v := p.vida
	var h := p.semestre.hechos(v)
	if h.is_empty():
		return []
	var hijos: Array = [FilasUI.titulo(Idioma.t("Lo último en tu vida"))]
	for i in range(mini(h.size(), MAX_NOVEDADES)):
		var hito := CarreraLinea.es_hito(h[i])
		var fila := HBoxContainer.new()
		fila.name = "Novedad_%d" % i
		fila.set_meta("hito", hito)
		fila.add_theme_constant_override("separation", 10)
		fila.add_child(CarreraIcono.medallon(icono_hecho(h[i]), Tema.ORO if hito else Tema.CREMA, 28.0, hito))
		var l := Tema.etiqueta(sin_edad(CarreraTextos.linea_historia(v, p.datos, h[i])), 13, Tema.ORO if hito else Tema.TEXTO)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(l)
		hijos.append(fila)
	if h.size() > MAX_NOVEDADES:
		hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Y %d más en «Tu historia».", [h.size() - MAX_NOVEDADES]), 11, Tema.TEXTO_SUAVE))
	return hijos


static func sin_edad(l: String) -> String:
	## Quita el «24 años · » de una línea de la historia (en la tarjeta del semestre la edad ya está en la cabecera).
	var i := l.find(" · ")
	return l.substr(i + 3) if i >= 0 else l


static func icono_hecho(h: Dictionary) -> String:
	var k := String(h["k"])
	if CarreraLinea.HITOS.has(k):
		return String(CarreraLinea.HITOS[k][0])
	return String(ICONO_HECHO.get(k, "calendario"))


static func foco(p: PantallaCarrera) -> Array:
	var fv := p.vida.focos_validos()
	if not fv.has(p.foco_sel):
		p.foco_sel = String(fv.keys()[0])
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tu foco este semestre"))]
	for k in fv:
		var sel := String(k) == p.foco_sel
		var b := CarreraFila.con_lineas([[Idioma.t(String(fv[k]["nombre"])), 14, Tema.ORO if sel else Tema.TEXTO, true], [Idioma.t(String(fv[k]["texto"])), 11, Tema.CREMA if sel else Tema.TEXTO_SUAVE]], true, func() -> void:
			p.elegir_foco(String(k)), 56.0, String(CarreraIcono.DE.get(String(k), "reputacion")), {}, sel)
		b.name = "Foco_%s" % k
		hijos.append(b)
	return hijos


static func evento(p: PantallaCarrera) -> Array:
	var v := p.vida
	var id := String(v.st["pendiente"])
	var hijos: Array = [titular("pregunta", Idioma.t("Tienes que decidir"), CarreraTextos.evento_txt(v, id, "titulo")), Tema.etiqueta(CarreraTextos.evento_txt(v, id, "texto"), 13, Tema.TEXTO)]
	var ops: Array = v.evento(id)["opciones"]
	var nom := CarreraTextos.con_familia(v, CarreraEventos.nombres(v))
	for i in range(ops.size()):
		var lineas: Array = [[CarreraTextos.rellenar(Idioma.t(String(ops[i]["texto"])), nom), 14, Tema.TEXTO, true]]
		var extra := _extra_opcion(v, ops[i])
		if extra != "":
			lineas.append([extra.substr(0, 1).to_upper() + extra.substr(1), 11, Tema.ORO])
		var b := CarreraFila.con_lineas(lineas, true, p.hacer.bind(func() -> Dictionary: return v.decidir(id, i)), 60.0, "", ops[i]["efectos"])
		b.name = "Opcion_%d" % i
		hijos.append(b)
	return hijos


static func _extra_opcion(v: CarreraVida, o: Dictionary) -> String:
	## Lo que la opción deja además de los números: contactos que llegan o se van, o una marca que puede costar votos.
	var extra: PackedStringArray = []
	if o.has("contacto"):
		extra.append(CarreraTextos.tr_f("nuevo contacto: %s", [CarreraTextos.tipo_contacto(v, String(o["contacto"])).to_lower()]))
	if o.has("quita_contacto"):
		extra.append(CarreraTextos.tr_f("pierdes a tu contacto: %s", [CarreraTextos.tipo_contacto(v, String(o["quita_contacto"])).to_lower()]))
	if o.has("flag") and (v.cat["lastres"] as Dictionary).has(String(o["flag"])):
		extra.append(Idioma.t("te puede pasar la cuenta en las urnas"))
	return " · ".join(extra)


static func votacion(p: PantallaCarrera) -> Array:
	var v := p.vida
	var id := String(v.st["votacion"])
	var l := CarreraMandato.ley(v, id)
	var hijos: Array = [titular("gobierno", Idioma.t("Votación en sala"), CarreraTextos.ley_nombre(v, id)), Tema.etiqueta(Idioma.t(String(l["texto"])), 13, Tema.TEXTO)]
	var b := CarreraMandato.bancada(v, id)
	hijos.append(CarreraVotos.fila(v, "ley_" + id, null, Idioma.t("Apoyo ciudadano"), float(l["popular"]) * 100.0, 100.0, 50.0, Tema.color_aprobacion(float(l["popular"]) * 100.0)))
	for voto in v.cat["congreso"]["votos_opciones"]:
		var lineas: Array = [[CarreraTextos.voto_txt(String(voto)), 15, Tema.TEXTO, true]]
		if b != "" and String(voto) == b:
			lineas.append([Idioma.t("Así vota tu bancada"), 11, Tema.ORO])
		var f := CarreraFila.con_lineas(lineas, true, p.hacer.bind(func() -> Dictionary: return CarreraMandato.votar(v, id, String(voto))), 60.0, String(CarreraIcono.DE[String(voto)]), CarreraMandato.efectos_voto(v, id, String(voto)))
		f.name = "Voto_%s" % voto
		hijos.append(f)
	hijos.append(FilasUI.nota(Idioma.t("Votaciones genéricas e ilustrativas: no son proyectos reales.")))
	return hijos


static func mandato(p: PantallaCarrera) -> Array:
	var v := p.vida
	var m: Dictionary = v.st["mandato"]
	var hijos: Array = []
	if CarreraMandato.en_congreso(v):
		var com := String(m["comision"])
		hijos.append(FilasUI.titulo(Idioma.t("Tu trabajo en el Congreso")))
		hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Comisión: %s.", [CarreraTextos.comision(v, com)]) if com != "" else Idioma.t("Aún no integras una comisión: elígela para que tu moción avance más rápido."), 13, Tema.TEXTO))
		var meta := float(v.cat["congreso"]["mocion"]["meta"])
		hijos.append_array(progreso(v, "mocion", CarreraTextos.tr_f("Tu moción: %d de %d. Leyes propias: %d.", [roundi(float(m["mocion"])), roundi(meta), (v.st["leyes"] as Array).size()]), float(m["mocion"]), meta, Tema.ORO))
		hijos.append(_boton(p, "comision", "Elegir comisión"))
	elif String(v.st["cargo"]) == "gobernador":
		var pr := String(m["proyecto"])
		hijos.append(FilasUI.titulo(Idioma.t("Tu gobierno regional")))
		if pr != "":
			var tot := float(CarreraMandato.proyecto(v, pr)["avance"])
			hijos.append_array(progreso(v, "proyecto_" + pr, CarreraTextos.tr_f("Proyecto: %s (%d de %d).", [CarreraTextos.proyecto_nombre(v, pr), roundi(float(m["avance"])), roundi(tot)]), float(m["avance"]), tot, Tema.ORO))
		else:
			hijos.append(Tema.etiqueta(Idioma.t("Elige tu proyecto emblemático para la región."), 13, Tema.TEXTO))
		hijos.append_array(progreso(v, "consejo", CarreraTextos.tr_f("Apoyo del consejo regional: %d. Obras inauguradas: %d.", [roundi(float(m["consejo"])), (v.st["obras"] as Array).size()]), float(m["consejo"]), 100.0, Tema.color_aprobacion(float(m["consejo"]))))
		hijos.append(_boton(p, "proyecto", "Proyecto regional"))
	return hijos


static func _boton(p: PantallaCarrera, hoja: String, texto: String) -> Button:
	var b := CarreraFila.con_lineas([[Idioma.t(texto), 14, Tema.ORO, true]], true, p.abrir_hoja.bind(hoja), 48.0, "personas" if hoja == "comision" else "obra")
	b.name = "Hoja_%s" % hoja
	return b


static func progreso(v: CarreraVida, clave: String, texto: String, valor: float, tope: float, color: Color) -> Array:
	## Línea y barra de avance que se llena desde lo último que se vio.
	var b := FilasUI.chip_barra(valor / maxf(tope, 0.001) * 100.0, color)
	var x := b.value
	var visto := CifraViva.recordar(v, "avance_" + clave, x)
	if Movimiento.activo() and absf(x - visto) > 0.5:
		b.value = visto
		CarreraAnimar.al_ver(b, func() -> void: Movimiento.barra(b, x, visto))
	return [Tema.etiqueta(texto, 12, Tema.CREMA), b]


static func campana(p: PantallaCarrera) -> Array:
	var v := p.vida
	var cand: Dictionary = v.st["candidatura"]
	var cargo := String(cand["cargo"])
	var modo := CarreraPolitica.modo(v, cargo)
	var vuelta2 := int(cand.get("vuelta", 1)) == 2
	var sem := int(cand["semana"])
	var tot := CarreraPolitica.semanas(v)
	var hijos: Array = [titular("candidaturas", CarreraTextos.tr_f("Semana %d de %d", [sem + 1, tot]), CarreraTextos.tr_f("Segunda vuelta por la %s" if vuelta2 else "Campaña por la %s", [CarreraTextos.cargo_frase(v, cargo)])), CarreraVotos.semanas(sem, tot)]
	var id := "campana_%s_%d_%d" % [cargo, int(v.st["t"]), 2 if vuelta2 else 1]
	var caras := CarreraVotos.rostros(v)
	var tu := Idioma.t("Tú")
	var rival := String((v.st["rival"] as Dictionary).get("nombre", "")) if modo != "umbral" else ""
	if rival == "":
		rival = Idioma.t("Tu rival")
	var proy := ""
	match modo:
		"lista":
			var r := CarreraListas.calcular(v, cargo, false)
			proy = CarreraTextos.tr_f("Tu lista: %s, %d de %d escaños. Hoy quedarías %d.º en tu lista.", [CarreraTextos.votos(float(r["lista"])), int(r["escanos_lista"]), int(r["escanos"]), int(r["puesto"])])
			hijos.append(CarreraVotos.fila(v, id, caras[0], Idioma.t("Tu lista"), float(r["lista"]), 60.0, -1.0, Tema.bien() if bool(r["gano"]) else Tema.mal()))
			var s := CarreraVotos.sillas(int(r["escanos_lista"]), int(r["escanos"]), int(r["puesto"]))
			CarreraVotos.desde_visto(v, id + "_s", float(r["escanos_lista"]), s)
			hijos.append(s)
			caras[1].free()
		"balotaje":
			var tuyo := 0.0
			var otro := 0.0
			var meta := 50.0
			if vuelta2:
				tuyo = CarreraListas.segunda_vuelta(v, false)
				otro = 100.0 - tuyo
				proy = CarreraTextos.tr_f("Proyección: %s contra %s de tu rival en la primera vuelta.", [CarreraTextos.votos(tuyo), CarreraTextos.votos(float(cand["v1"]["contra"]))])
			else:
				var pv := CarreraListas.primera_vuelta(v, false)
				tuyo = float(pv["tuyo"])
				otro = float(pv["rival"])
				meta = float(v.cat["balotaje"]["umbral"])
				proy = CarreraTextos.tr_f("Proyección: %s; tu rival, %s. Con 40 %% ganas en primera vuelta; si nadie llega, van los dos primeros.", [CarreraTextos.votos(tuyo), CarreraTextos.votos(otro)])
			hijos.append(CarreraVotos.fila(v, id, caras[0], tu, tuyo, 75.0, meta, Tema.bien() if tuyo >= meta else Tema.ORO))
			hijos.append(CarreraVotos.fila(v, id + "_r", caras[1], rival, otro, 75.0, meta, Tema.TEXTO_SUAVE))
		_:
			var x := CarreraPolitica.voto(v, cargo, false)
			var m := CarreraPolitica.meta(v, cargo, false)
			proy = CarreraTextos.tr_f("Proyección: %s. Para un escaño necesitas cerca de %s." if modo == "umbral" else "Proyección: %s. Tu rival principal anda en %s.", [CarreraTextos.votos(x), CarreraTextos.votos(m)])
			var fin := maxf(maxf(x, m) * 1.4, 1.0)
			hijos.append(CarreraVotos.fila(v, id, caras[0], tu, x, fin, m if modo == "umbral" else -1.0, Tema.bien() if x >= m else Tema.mal()))
			if modo == "umbral":
				caras[1].free()
			else:
				hijos.append(CarreraVotos.fila(v, id + "_r", caras[1], rival, m, fin, -1.0, Tema.TEXTO_SUAVE))
	hijos.append(Tema.etiqueta(proy, 12, Tema.TEXTO))
	var det := CarreraRed.detalle(v, cargo)
	if not det.is_empty():
		var nombres: PackedStringArray = []
		for d in det.slice(0, 3):
			nombres.append(String(d["nombre"]))
		hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Tu red suma %s: %s.", [Tema.dec(CarreraRed.bono(v, cargo), 1), ", ".join(nombres)]), 12, Tema.CREMA))
	var acciones: Dictionary = v.cat["campana"]["acciones"]
	for k in acciones:
		var a: Dictionary = acciones[k]
		var ok := float(v.st["ahorros"]) >= float(a.get("costo", 0.0))
		var b := CarreraFila.con_lineas([[Idioma.t(String(a["nombre"])), 14, Tema.TEXTO, true], [Idioma.t(String(a["texto"])) if ok else CarreraTextos.razon(v, "sin_ahorros"), 11, Tema.TEXTO_SUAVE]], ok, p.hacer.bind(func() -> Dictionary: return CarreraPolitica.campana(v, String(k))), 56.0, "telefono" if k == "redes" else String(CarreraIcono.DE.get(String(k), "voz")))
		b.name = "Accion_%s" % k
		hijos.append(b)
	hijos.append(FilasUI.nota(Idioma.t("Encuestas, votos y rivales ilustrativos.")))
	return hijos


static func resultado(p: PantallaCarrera, res: Dictionary) -> Array:
	var v := p.vida
	var cargo := CarreraTextos.cargo_frase(v, String(res["cargo"]))
	var gano := bool(res["gano"])
	var titulo := CarreraTextos.tr_f(("Ganaste una %s" if CarreraPolitica.modo(v, String(res["cargo"])) == "lista" else "Ganaste la %s") if gano else "Perdiste la elección por la %s", [cargo])
	var det := ""
	match String(res.get("modo", "")):
		"lista":
			det = CarreraTextos.tr_f("Tu lista sacó %s y %d de %d escaños; quedaste %d.º en tu lista.", [CarreraTextos.votos(float(res["lista"])), int(res["escanos_lista"]), int(res["escanos"]), int(res["puesto"])])
		"balotaje":
			det = CarreraTextos.tr_f("Primera vuelta: tú %s, tu rival %s.", [CarreraTextos.votos(float(res["tuyo"])), CarreraTextos.votos(float(res["rival"]))])
			if res.has("segunda"):
				det += " " + CarreraTextos.tr_f("Segunda vuelta: %s.", [CarreraTextos.votos(float(res["segunda"]))])
			elif bool(res.get("pasa", false)):
				titulo = CarreraTextos.tr_f("Pasas a segunda vuelta a %s", [cargo])
		_:
			var umbral := String(res.get("modo", "")) == "umbral"
			det = CarreraTextos.tr_f("Sacaste %s; el escaño pedía %s." if umbral else "Sacaste %s; tu rival, %s.", [CarreraTextos.votos(float(res["tuyo"])), CarreraTextos.votos(float(res["meta"]))])
	var pasa := bool(res.get("pasa", false))
	var color := Tema.bien() if gano else (Tema.ORO if pasa else Tema.BAJA_TEXTO)
	var hijos: Array = [titular("candidaturas" if pasa and not gano else ("reputacion" if gano else "no"), Idioma.t("Resultado de la elección"), titulo, color)]
	var id := "resultado_%s_%d_%d" % [String(res["cargo"]), int(res["t"]), 2 if res.has("segunda") else 1]
	match String(res.get("modo", "")):
		"lista":
			hijos.append(CarreraVotos.fila(v, id, null, Idioma.t("Tu lista"), float(res["lista"]), 60.0, -1.0, color))
			var s := CarreraVotos.sillas(int(res["escanos_lista"]), int(res["escanos"]), int(res["puesto"]))
			CarreraVotos.desde_visto(v, id + "_s", float(res["escanos_lista"]), s)
			hijos.append(s)
		"balotaje":
			var fin := res.has("segunda")
			var tuyo := float(res["segunda"]) if fin else float(res["tuyo"])
			var otro := 100.0 - tuyo if fin else float(res["rival"])
			var meta := 50.0 if fin else float(v.cat["balotaje"]["umbral"])
			hijos.append(CarreraVotos.fila(v, id, null, Idioma.t("Tú"), tuyo, 75.0, meta, color))
			hijos.append(CarreraVotos.fila(v, id + "_r", null, Idioma.t("Tu rival"), otro, 75.0, meta, Tema.TEXTO_SUAVE))
		_:
			var tope := maxf(maxf(float(res["tuyo"]), float(res["meta"])) * 1.3, 1.0)
			var umbral := String(res.get("modo", "")) == "umbral"
			hijos.append(CarreraVotos.fila(v, id, null, Idioma.t("Tú"), float(res["tuyo"]), tope, float(res["meta"]) if umbral else -1.0, color))
			if not umbral:
				hijos.append(CarreraVotos.fila(v, id + "_r", null, Idioma.t("Tu rival"), float(res["meta"]), tope, -1.0, Tema.TEXTO_SUAVE))
	hijos.append(Tema.etiqueta(det, 13, Tema.TEXTO))
	return hijos
