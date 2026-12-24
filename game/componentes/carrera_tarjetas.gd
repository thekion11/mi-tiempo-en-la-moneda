class_name CarreraTarjetas
extends RefCounted
## Tarjetas de la pestaña «Tu vida» del modo «Carrera desde cero» (§R15): indicadores, situación (con región, red y rival), foco del
## semestre, evento, votación en sala, mandato (comisión y moción, o proyecto regional y consejo), campaña y resultado según el
## sistema electoral (umbral, mayoría, segunda vuelta o listas con D'Hondt). Cada función devuelve los hijos de una tarjeta; los
## toques llaman a p.hacer(acción). Solo presentación: las reglas viven en sim/carrera_*.gd.


static func indicadores(p: PantallaCarrera) -> Array:
	var v := p.vida
	var filas: Array = []
	var stats := [["reputacion", "Reputación"], ["red", "Red de contactos"], ["bienestar", "Bienestar"]]
	if String(v.st["partido"]) != "":
		stats.append(["apoyo_partido", "Apoyo de tu partido"])
	if String(v.st["cargo"]) != "":
		stats.append(["gestion", "Gestión en el cargo"])
	for s in stats:
		var h := HBoxContainer.new()
		var et := Tema.etiqueta_corta(Idioma.t(String(s[1])), 13, Tema.TEXTO)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(et)
		h.add_child(Tema.etiqueta_corta("%d" % roundi(float(v.st[s[0]])), 13, Tema.ORO, true))
		filas.append(h)
		filas.append(FilasUI.chip_barra(float(v.st[s[0]]), Tema.color_aprobacion(float(v.st[s[0]]))))
	filas.append(Tema.etiqueta(CarreraTextos.tr_f("Ahorros %s · Deuda %s", [CarreraTextos.plata(float(v.st["ahorros"])), CarreraTextos.plata(float(v.st["deuda"]))]), 13, Tema.CREMA))
	return filas


static func situacion(p: PantallaCarrera) -> Array:
	var v := p.vida
	var l: Array = []
	if v.estudiando():
		var e: Dictionary = v.st["estudio"]
		l.append(CarreraTextos.tr_f("Estudias %s (%s): %d de %d semestres, promedio %s.", [CarreraTextos.nombre_carrera(v, String(e["carrera"])), CarreraTextos.nombre_institucion(v, String(e["institucion"])), int(e["aprobados"]), int(v.carrera(String(e["carrera"]))["semestres"]), Tema.dec(v.promedio(), 1)]))
	for ti in v.st["titulos"]:
		l.append(CarreraTextos.tr_f("Título: %s (promedio %s).", [CarreraTextos.nombre_carrera(v, String(ti["carrera"])), Tema.dec(float(ti["promedio"]), 1)]))
	var w := String(v.st["trabajo"])
	var nivel := CarreraPrivado.nivel_nombre(v)
	if w == "emprender":
		nivel = CarreraHistoria3.empresa(v, int(v.st["empresa"]))
	l.append(Idioma.t("Sin trabajo.") if w == "" else CarreraTextos.tr_f("Trabajas: %s.", [Idioma.t(String(v.trabajo(w)["nombre"])) + ("" if nivel == "" else " (%s)" % nivel.to_lower())]))
	l.append(CarreraTextos.tr_f("Militancia: %s.", [CarreraTextos.partido(p.datos, String(v.st["partido"]), v)]) + ("" if String(v.st["partido_cargo"]) == "" else " " + CarreraTextos.tr_f("Cargo en el partido: %s.", [Idioma.t(String(v.cat["partido_interno"]["cargos"][String(v.st["partido_cargo"])]["nombre"])).to_lower()])))
	var anios := floori(CarreraRed.anios_residencia(v))
	l.append(CarreraTextos.tr_f("Vives en %s (distrito %d) hace %d años.", [CarreraTextos.region(p.datos, v.region()), int(CarreraListas.distrito(v)[0]), anios]))
	var c := String(v.st["cargo"])
	if c != "":
		l.append(CarreraTextos.tr_f("Eres %s hasta los %d años.", [CarreraTextos.nombre_cargo(v, c).to_lower(), v.edad(int(v.st["cargo_hasta"]))]))
	var r: Dictionary = v.st["rival"]
	l.append(CarreraTextos.tr_f("Contactos: %d de %d.", [(v.st["contactos"] as Array).size(), int(v.cat["contactos"]["max"])]) + ("" if r.is_empty() else " " + CarreraTextos.tr_f("Tu rival: %s.", [String(r["nombre"])])))
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tu situación"))]
	for t in l:
		hijos.append(Tema.etiqueta(t, 13, Tema.TEXTO))
	var grilla := GridContainer.new()
	grilla.columns = 3 if Disposicion.activa() else 2
	grilla.add_theme_constant_override("h_separation", 8)
	grilla.add_theme_constant_override("v_separation", 8)
	for a in [["estudios", "Estudios"], ["trabajo", "Empleo"], ["partido", "Partido"], ["red", "Tu red"], ["region", "Región"], ["gobierno", "Gobierno"], ["candidaturas", "Candidaturas"], ["retiro", "Retiro"]]:
		var b := Tema.boton_secundario(Idioma.t(String(a[1])), Tema.ORO if a[0] == "candidaturas" else Tema.CREMA)
		b.name = "Hoja_%s" % a[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = v.terminada()
		b.pressed.connect(p.abrir_hoja.bind(String(a[0])))
		grilla.add_child(b)
	hijos.append(grilla)
	return hijos


static func foco(p: PantallaCarrera) -> Array:
	var fv := p.vida.focos_validos()
	if not fv.has(p.foco_sel):
		p.foco_sel = String(fv.keys()[0])
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tu foco este semestre"))]
	for k in fv:
		var sel := String(k) == p.foco_sel
		var b := CarreraHojas.fila([[Idioma.t(String(fv[k]["nombre"])), 14, Tema.ORO if sel else Tema.TEXTO, true], [Idioma.t(String(fv[k]["texto"])), 11, Tema.TEXTO_SUAVE]], true, func() -> void:
			p.foco_sel = String(k)
			p.redibujar(), 56)
		b.name = "Foco_%s" % k
		if sel:
			Tema.colorear(b, FilasUI.HONDO, Tema.ORO, 14, Tema.ORO, 2)
		hijos.append(b)
	return hijos


static func evento(p: PantallaCarrera) -> Array:
	var v := p.vida
	var id := String(v.st["pendiente"])
	var hijos: Array = [Tema.etiqueta(CarreraTextos.evento_txt(v, id, "titulo"), 17, Tema.ORO, true), Tema.etiqueta(CarreraTextos.evento_txt(v, id, "texto"), 13, Tema.TEXTO)]
	var ops: Array = v.evento(id)["opciones"]
	var nom := CarreraEventos.nombres(v)
	for i in range(ops.size()):
		var lineas: Array = [[CarreraTextos.rellenar(Idioma.t(String(ops[i]["texto"])), nom), 14, Tema.TEXTO, true], [CarreraTextos.efectos(ops[i]["efectos"]), 11, Tema.TEXTO_SUAVE]]
		var extra := _extra_opcion(v, ops[i])
		if extra != "":
			lineas.append([extra, 11, Tema.ORO])
		var b := CarreraHojas.fila(lineas, true, p.hacer.bind(func() -> Dictionary: return v.decidir(id, i)), 76 if extra != "" else 60)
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
	var hijos: Array = [Tema.etiqueta(CarreraTextos.tr_f("En sala: %s", [CarreraTextos.ley_nombre(v, id)]), 17, Tema.ORO, true), Tema.etiqueta(Idioma.t(String(l["texto"])), 13, Tema.TEXTO)]
	var b := CarreraMandato.bancada(v, id)
	var linea := CarreraTextos.tr_f("Apoyo ciudadano: %d %%.", [roundi(float(l["popular"]) * 100.0)])
	if b != "":
		linea += " " + CarreraTextos.tr_f("Tu bancada vota: %s.", [CarreraTextos.voto_txt(b).to_lower()])
	hijos.append(Tema.etiqueta(linea, 12, Tema.CREMA))
	for voto in v.cat["congreso"]["votos_opciones"]:
		var f := CarreraHojas.fila([[CarreraTextos.voto_txt(String(voto)), 14, Tema.TEXTO, true], [CarreraTextos.efectos(CarreraMandato.efectos_voto(v, id, String(voto))), 11, Tema.TEXTO_SUAVE]], true, p.hacer.bind(func() -> Dictionary: return CarreraMandato.votar(v, id, String(voto))), 56)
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
		hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Tu moción: %d de %d. Leyes propias: %d.", [roundi(float(m["mocion"])), roundi(meta), (v.st["leyes"] as Array).size()]), 12, Tema.CREMA))
		hijos.append(FilasUI.chip_barra(float(m["mocion"]) / meta * 100.0, Tema.ORO))
		hijos.append(_boton(p, "comision", "Elegir comisión"))
	elif String(v.st["cargo"]) == "gobernador":
		var pr := String(m["proyecto"])
		hijos.append(FilasUI.titulo(Idioma.t("Tu gobierno regional")))
		if pr != "":
			var tot := float(CarreraMandato.proyecto(v, pr)["avance"])
			hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Proyecto: %s (%d de %d).", [CarreraTextos.proyecto_nombre(v, pr), roundi(float(m["avance"])), roundi(tot)]), 13, Tema.TEXTO))
			hijos.append(FilasUI.chip_barra(float(m["avance"]) / tot * 100.0, Tema.ORO))
		else:
			hijos.append(Tema.etiqueta(Idioma.t("Elige tu proyecto emblemático para la región."), 13, Tema.TEXTO))
		hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Apoyo del consejo regional: %d. Obras inauguradas: %d.", [roundi(float(m["consejo"])), (v.st["obras"] as Array).size()]), 12, Tema.CREMA))
		hijos.append(FilasUI.chip_barra(float(m["consejo"]), Tema.color_aprobacion(float(m["consejo"]))))
		hijos.append(_boton(p, "proyecto", "Proyecto regional"))
	return hijos


static func _boton(p: PantallaCarrera, hoja: String, texto: String) -> Button:
	var b := Tema.boton_secundario(Idioma.t(texto), Tema.ORO)
	b.name = "Hoja_%s" % hoja
	b.pressed.connect(p.abrir_hoja.bind(hoja))
	return b


static func campana(p: PantallaCarrera) -> Array:
	var v := p.vida
	var cand: Dictionary = v.st["candidatura"]
	var cargo := String(cand["cargo"])
	var modo := CarreraPolitica.modo(v, cargo)
	var vuelta2 := int(cand.get("vuelta", 1)) == 2
	var titulo := CarreraTextos.tr_f("Segunda vuelta a %s · semana %d de %d" if vuelta2 else "Campaña a %s · semana %d de %d", [CarreraTextos.nombre_cargo(v, cargo).to_lower(), int(cand["semana"]) + 1, CarreraPolitica.semanas(v)])
	var hijos: Array = [Tema.etiqueta(titulo, 16, Tema.ORO, true)]
	var tuyo := 0.0
	var meta := 0.0
	var proy := ""
	match modo:
		"lista":
			var r := CarreraListas.calcular(v, cargo, false)
			proy = CarreraTextos.tr_f("Tu lista: %s, %d de %d escaños. Hoy quedarías %d.º en tu lista.", [CarreraTextos.votos(float(r["lista"])), int(r["escanos_lista"]), int(r["escanos"]), int(r["puesto"])])
			tuyo = 100.0 if bool(r["gano"]) else 35.0  # la barra dice si hoy entras o no
			meta = 66.7
		"balotaje":
			if vuelta2:
				tuyo = CarreraListas.segunda_vuelta(v, false)
				meta = 50.0
				proy = CarreraTextos.tr_f("Proyección: %s contra %s de tu rival en la primera vuelta.", [CarreraTextos.votos(tuyo), CarreraTextos.votos(float(cand["v1"]["contra"]))])
			else:
				var pv := CarreraListas.primera_vuelta(v, false)
				tuyo = float(pv["tuyo"])
				meta = float(v.cat["balotaje"]["umbral"])
				proy = CarreraTextos.tr_f("Proyección: %s; tu rival, %s. Con 40 %% ganas en primera vuelta; si nadie llega, van los dos primeros.", [CarreraTextos.votos(tuyo), CarreraTextos.votos(float(pv["rival"]))])
		_:
			tuyo = CarreraPolitica.voto(v, cargo, false)
			meta = CarreraPolitica.meta(v, cargo, false)
			proy = CarreraTextos.tr_f("Proyección: %s. Para un escaño necesitas cerca de %s." if modo == "umbral" else "Proyección: %s. Tu rival principal anda en %s.", [CarreraTextos.votos(tuyo), CarreraTextos.votos(meta)])
	hijos.append(Tema.etiqueta(proy, 13, Tema.TEXTO))
	hijos.append(FilasUI.chip_barra(tuyo if modo == "lista" else tuyo / maxf(meta * 1.5, 1.0) * 100.0, Tema.SUBE if tuyo >= meta else Tema.BAJA))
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
		var b := CarreraHojas.fila([[Idioma.t(String(a["nombre"])), 14, Tema.TEXTO, true], [Idioma.t(String(a["texto"])) if ok else CarreraTextos.razon(v, "sin_ahorros"), 11, Tema.TEXTO_SUAVE]], ok, p.hacer.bind(func() -> Dictionary: return CarreraPolitica.campana(v, String(k))), 56)
		b.name = "Accion_%s" % k
		hijos.append(b)
	hijos.append(FilasUI.nota(Idioma.t("Encuestas, votos y rivales ilustrativos.")))
	return hijos


static func resultado(p: PantallaCarrera, res: Dictionary) -> Array:
	var v := p.vida
	var cargo := CarreraTextos.nombre_cargo(v, String(res["cargo"])).to_lower()
	var gano := bool(res["gano"])
	var titulo := CarreraTextos.tr_f("Ganaste: eres %s" if gano else "Perdiste la elección a %s", [cargo])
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
	var color := Tema.SUBE if gano else (Tema.ORO if bool(res.get("pasa", false)) else Tema.BAJA)
	return [Tema.etiqueta(titulo, 17, color, true), Tema.etiqueta(det, 13, Tema.TEXTO)]
