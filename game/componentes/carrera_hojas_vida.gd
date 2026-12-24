class_name CarreraHojasVida
extends RefCounted
## Hojas de la fase 3 del modo «Carrera desde cero» (§R15c): el gobierno de turno (quién gobierna, qué tanto le sirves y los
## concursos de la Alta Dirección Pública), tu partido por dentro (elección interna y partido propio), tu empresa, el retiro y la
## elección de distrito al mudarte. Cada función devuelve las filas de la hoja; los toques llaman a `hacer(acción)`. Solo presentación.


static func gobierno(v: CarreraVida, datos: Dictionary, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	var pres := CarreraGobierno.presidente(v)
	var col := FilasUI.col(4)
	col.add_child(FilasUI.titulo(CarreraTextos.tr_f("Gobierna %s", [String(pres["nombre"])])))
	col.add_child(Tema.etiqueta(CarreraTextos.tr_f("%s · %s. Aprobación del gobierno: %d %%.", [CarreraTextos.partido(datos, String(pres["partido"])), Idioma.t(String(pres["bloque"])), roundi(CarreraGobierno.aprobacion(v))]), 12, Tema.CREMA))
	var af := {"mismo": "Militas en el bloque de gobierno: te pueden llamar a una subsecretaría o a un ministerio.", "otro": "Militas en un bloque de oposición: es muy difícil que te llamen.", "independiente": "Como independiente pueden llamarte si tu perfil es muy bueno."}
	col.add_child(Tema.etiqueta(Idioma.t(String(af[CarreraGobierno.afinidad(v)])), 12, Tema.TEXTO))
	var k := CarreraGobierno.ciclo(v)
	var prox := CarreraGobierno.inicio(v, k) + int(v.cat["gobierno"]["ajuste_semestres"])
	if prox <= int(v.st["t"]):
		prox = CarreraGobierno.inicio(v, k + 1)
	var puntos := CarreraGobierno.puntaje(v)
	col.add_child(Tema.etiqueta(CarreraTextos.tr_f("Tu perfil para el gobierno: %d (subsecretaría desde %d, ministerio desde %d). Próximo ajuste de gabinete: a los %d años.", [roundi(puntos), roundi(float(v.cat["gobierno"]["oferta"]["subsecretario"]["umbral"])), roundi(float(v.cat["gobierno"]["oferta"]["ministro"]["umbral"])), v.edad(prox)]), 12, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.chip_barra(clampf(puntos, 0.0, 100.0), Tema.ORO))
	out.append(FilasUI.tarjeta(CarreraHojas._margen(col)))
	var adp := FilasUI.col(6)
	adp.add_child(FilasUI.titulo(Idioma.t("Alta Dirección Pública")))
	adp.add_child(Tema.etiqueta(Idioma.t("Concursos por mérito para dirigir un servicio público: cuentan tus títulos, tu experiencia profesional y tu gestión, no tu militancia. Se resuelven al cerrar el semestre."), 12, Tema.TEXTO_SUAVE))
	var c: Dictionary = v.st["concurso"]
	if not c.is_empty():
		adp.add_child(Tema.etiqueta(CarreraTextos.tr_f("Postulaste a %s: se resuelve al cerrar el semestre.", [CarreraHistoria3.servicio(v, String(c["servicio"]))]), 13, Tema.ORO))
	adp.add_child(Tema.etiqueta(CarreraTextos.tr_f("Tu experiencia profesional: %d semestres (piden %d). Tu puntaje de mérito hoy: %d (la nómina pide %d).", [int(v.st["exp"]), int(v.cat["adp"]["experiencia_min"]), roundi(CarreraAdp.merito(v, false)), roundi(float(v.cat["adp"]["nomina"]))]), 12, Tema.CREMA))
	for s in CarreraAdp.abiertos(v):
		var r := CarreraAdp.requisitos(v, String(s))
		var ok := bool(r["ok"])
		var sv := CarreraAdp.servicio(v, String(s))
		var l2 := Idioma.t("Postular") if ok else CarreraTextos.razon(v, String(r["razon"]))
		if String(sv["regula"]) != "":
			l2 += " · " + CarreraTextos.tr_f("fiscaliza: %s", [CarreraHistoria3.sector(v, String(sv["regula"])).to_lower()])
		var postular := hacer.bind(func() -> Dictionary: return CarreraAdp.postular(v, String(s)))
		var b := CarreraHojas.fila([[Idioma.t(String(sv["nombre"])), 14, Tema.ORO if ok else Tema.TEXTO, true], [l2, 11, Tema.TEXTO_SUAVE]], ok, postular, 56.0, "gestion")
		b.name = "Concurso_%s" % s
		adp.add_child(b)
	out.append(FilasUI.tarjeta(CarreraHojas._margen(adp)))
	out.append(FilasUI.nota(Idioma.t("Presidentes, gobiernos y puntajes ficticios o ilustrativos. Cargos, servicios y leyes, reales.")))
	return out


static func partido(v: CarreraVida, hacer: Callable, abrir: Callable) -> Array[Control]:
	## Tu partido por dentro (cargo partidario y elección interna, si militas) y tu propio partido.
	var out: Array[Control] = []
	if String(v.st["partido"]) != "" and String(v.st["partido"]) != "propio":
		out.append(_interna(v, hacer))
	var pp: Dictionary = v.st["partido_propio"]
	var colp := FilasUI.col(6)
	colp.add_child(FilasUI.titulo(Idioma.t("Tu propio partido")))
	if pp.is_empty():
		colp.add_child(Tema.etiqueta(Idioma.t(String(v.cat["partido_propio"]["requisitos"])), 11, Tema.TEXTO_SUAVE))
		var rf := CarreraPartido.requisitos_fundar(v)
		var f := CarreraHojas.fila([[Idioma.t("Fundar un partido"), 14, Tema.ORO if rf == "" else Tema.TEXTO, true], [CarreraTextos.tr_f("Cuesta %s; desde los %d años", [CarreraTextos.plata(float(v.cat["partido_propio"]["costo"])), int(v.cat["partido_propio"]["edad_min"])]) if rf == "" else CarreraTextos.razon(v, rf), 11, Tema.TEXTO_SUAVE]], rf == "", abrir.bind("fundar"), 60)
		f.name = "Fundar"
		colp.add_child(f)
	elif CarreraPartido.inscrito(v):
		colp.add_child(Tema.etiqueta(CarreraTextos.tr_f("%s (%s), inscrito en el Servel. Lo presides.", [String(pp["nombre"]), String(pp["sigla"])]), 13, Tema.TEXTO))
	else:
		var meta := float(v.cat["partido_propio"]["meta_firmas"])
		colp.add_child(Tema.etiqueta(CarreraTextos.tr_f("%s (%s): firmas %d de %d. Elige «Juntar firmas» como foco para avanzar más rápido.", [String(pp["nombre"]), String(pp["sigla"]), roundi(float(pp["firmas"])), roundi(meta)]), 13, Tema.TEXTO))
		colp.add_child(FilasUI.chip_barra(float(pp["firmas"]) / meta * 100.0, Tema.ORO))
	out.append(FilasUI.tarjeta(CarreraHojas._margen(colp)))
	return out


static func _interna(v: CarreraVida, hacer: Callable) -> Control:
	var col := FilasUI.col(6)
	col.add_child(FilasUI.titulo(Idioma.t("Dentro de tu partido")))
	var pc := String(v.st["partido_cargo"])
	var k: Dictionary = v.cat["partido_interno"]
	col.add_child(Tema.etiqueta(CarreraTextos.tr_f("Tu cargo: %s.", [Idioma.t(String(k["cargos"][pc]["nombre"])).to_lower()]) if pc != "" else Idioma.t("Eres militante de base."), 13, Tema.TEXTO))
	col.add_child(Tema.etiqueta(Idioma.t("La elección interna es cada dos años, en el segundo semestre. La vicepresidencia baja el apoyo que necesitas para que te nominen; la presidencia, mucho más, y suma votos a tu lista."), 11, Tema.TEXTO_SUAVE))
	for cargo in k["cargos"]:
		var r := CarreraPartido.requisitos(v, String(cargo))
		var ok := bool(r["ok"])
		var b := CarreraHojas.fila([[CarreraTextos.tr_f("Competir por la %s", [Idioma.t(String(k["cargos"][cargo]["nombre"])).to_lower()]), 14, Tema.ORO if ok else Tema.TEXTO, true], [Idioma.t("Votan los militantes") if ok else CarreraTextos.razon(v, String(r["razon"])), 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return CarreraPartido.competir(v, String(cargo))), 60.0, "partido")
		b.name = "Interna_%s" % cargo
		col.add_child(b)
	return FilasUI.tarjeta(CarreraHojas._margen(col))


static func fundar(v: CarreraVida, hacer: Callable) -> Array[Control]:
	## Formulario del partido propio: nombre, sigla y orientación.
	var out: Array[Control] = []
	var k: Dictionary = v.cat["partido_propio"]
	out.append(Tema.etiqueta(Idioma.t(String(k["requisitos"])), 12, Tema.TEXTO_SUAVE))
	var nombre := Tema.campo(Idioma.t("Nombre del partido"), int(k["largo_nombre"]))
	nombre.name = "NombrePartido"
	var sigla := Tema.campo(Idioma.t("Sigla"), int(k["largo_sigla"]))
	sigla.name = "SiglaPartido"
	out.append_array([Tema.etiqueta(Idioma.t("Nombre"), 12, Tema.TEXTO_SUAVE), nombre, Tema.etiqueta(Idioma.t("Sigla"), 12, Tema.TEXTO_SUAVE), sigla])
	out.append(Tema.etiqueta(Idioma.t("Orientación (decide cómo vota tu bancada)"), 12, Tema.TEXTO_SUAVE))
	for o in k["orientaciones"]:
		var b := CarreraHojas.fila([[Idioma.t(String(k["orientaciones"][o]["nombre"])), 14, Tema.TEXTO, true]], true, hacer.bind(func() -> Dictionary: return CarreraPartido.fundar(v, nombre.text, sigla.text, String(o))), 52.0, "partido")
		b.name = "Orientacion_%s" % o
		out.append(b)
	out.append(FilasUI.nota(Idioma.t("Nombre y sigla son tuyos: evita los de partidos reales.")))
	return out


static func empresa(v: CarreraVida, hacer: Callable) -> Array[Control]:
	## Tu empresa (si emprendes): nivel, crecer invirtiendo o vender.
	var out: Array[Control] = []
	if String(v.st["trabajo"]) != "emprender":
		return out
	var niveles: Array = v.cat["empresa"]["niveles"]
	var n := int(v.st["empresa"])
	var col := FilasUI.col(6)
	col.add_child(FilasUI.titulo(CarreraTextos.tr_f("Tu empresa: %s", [CarreraHistoria3.empresa(v, n).to_lower()])))
	if n + 1 < niveles.size():
		var costo := float(niveles[n]["crecer"])
		var ok := float(v.st["ahorros"]) >= costo
		var b := CarreraHojas.fila([[Idioma.t("Invertir para crecer"), 14, Tema.ORO if ok else Tema.TEXTO, true], [CarreraTextos.tr_f("Cuesta %s de tus ahorros; puede salir mal.", [CarreraTextos.plata(costo)]) if ok else CarreraTextos.razon(v, "sin_ahorros"), 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return CarreraPrivado.empresa(v, "crecer")), 60.0, "sube")
		b.name = "Empresa_crecer"
		col.add_child(b)
	if n >= 1:
		var vb := CarreraHojas.fila([[Idioma.t("Vender tu empresa"), 14, Tema.TEXTO, true], [CarreraTextos.tr_f("Recibes %s y dejas de emprender.", [CarreraTextos.plata(float(niveles[n]["valor"]))]), 11, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return CarreraPrivado.empresa(v, "vender")), 60.0, "dinero")
		vb.name = "Empresa_vender"
		col.add_child(vb)
	out.append(FilasUI.tarjeta(CarreraHojas._margen(col)))
	return out


static func retiro(v: CarreraVida, datos: Dictionary, hacer: Callable) -> Array[Control]:
	## Retirarte de la vida pública: cómo terminaría tu historia hoy y el botón para hacerlo.
	var out: Array[Control] = []
	out.append(Tema.etiqueta(Idioma.t("Puedes retirarte cuando quieras. Tu vida termina con su epílogo y los logros que alcanzaste quedan en tu colección. No hay vuelta atrás."), 12, Tema.TEXTO_SUAVE))
	var col := FilasUI.col(6)
	for h in CarreraTarjetasVida.epilogo(CarreraEpilogo.resumen(v), datos["carrera_vida"], []):
		col.add_child(h)
	out.append(FilasUI.tarjeta(CarreraHojas._margen(col)))
	var r := v.bloqueo() == "" and (v.st["candidatura"] as Dictionary).is_empty()
	var b := CarreraHojas.fila([[Idioma.t("Retirarme de la vida pública"), 14, Tema.ORO if r else Tema.TEXTO, true], [Idioma.t("Termina tu carrera") if r else CarreraTextos.razon(v, "en_campana_o_pendiente"), 11, Tema.TEXTO_SUAVE]], r, hacer.bind(func() -> Dictionary: return CarreraEpilogo.retirarse(v)), 60.0, "retiro")
	b.name = "Retirarme"
	out.append(b)
	return out


static func distritos(v: CarreraVida, datos: Dictionary, region: String, hacer: Callable) -> Array[Control]:
	## Elegir distrito al mudarte (o cambiarte de distrito en tu misma región).
	var out: Array[Control] = []
	var misma := region == v.region()
	out.append(Tema.etiqueta(CarreraTextos.tr_f("Distritos de %s. Dentro de tu región, cambiarte de distrito no reinicia tu residencia." if misma else "Distritos de %s: elige dónde vivir. Tu residencia parte de cero.", [CarreraTextos.region(datos, region)]), 12, Tema.TEXTO_SUAVE))
	var actual := int(CarreraListas.distrito(v)[0]) if misma else -1
	for d in CarreraListas.distritos(v, region):
		var num := int(d[0])
		var b := CarreraHojas.fila([[CarreraTextos.tr_f("Distrito %d", [num]), 14, Tema.ORO if num == actual else Tema.TEXTO, true], [CarreraTextos.tr_f("%d diputados", [int(d[1])]) if num != actual else Idioma.t("Vives aquí"), 11, Tema.TEXTO_SUAVE]], num != actual, hacer.bind(func() -> Dictionary: return CarreraRed.mudarse(v, region, num)), 56.0, "region", {}, num == actual)
		b.name = "Distrito_%d" % num
		out.append(b)
	return out
