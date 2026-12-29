class_name CarreraHojasCargo
extends RefCounted
## Hojas políticas del modo «Carrera desde cero» (§R15 fase 2): candidaturas (requisitos legales, territorio, primarias, renuncia por
## la inhabilidad del art. 57), tu red (contactos con nombre y rival), región (mudarte), comisiones del Congreso y proyecto regional.
## Cada función devuelve las filas de la hoja; los toques llaman a `hacer(accion)`. Solo presentación.


static func candidaturas(v: CarreraVida, hacer: Callable) -> Array[Control]:
	## Todos los cargos reales con sus requisitos; se inscribe lo que hoy se cumple, con primarias si el partido no nomina directo.
	var out: Array[Control] = []
	var actual := String(v.st["cargo"])
	if actual != "":
		var col0 := FilasUI.col(6)
		col0.add_child(Tema.etiqueta(CarreraTextos.tr_f("Ejerces la %s.", [CarreraTextos.nombre_cargo(v, actual).to_lower()]), 15, Tema.TEXTO, true))
		if (v.cat["inhabilidad"]["cargos"] as Array).has(actual):
			col0.add_child(Tema.etiqueta(Idioma.t("Para ir al Congreso tienes que dejar este cargo más de un año antes de la elección (art. 57 de la Constitución): renuncia a más tardar en el primer semestre del año de las municipales."), 11, Tema.TEXTO_SUAVE))
		var ren := CarreraHojas.fila([[Idioma.t("Renunciar al cargo"), 14, Tema.TEXTO, true], [Idioma.t("Pierdes el sueldo y la gestión; quedas libre para otra candidatura."), 11, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return CarreraPolitica.renunciar(v)), 60.0, "puerta")
		ren.name = "Renunciar"
		col0.add_child(ren)
		out.append(FilasUI.tarjeta(CarreraHojas._margen(col0)))
	for cargo in v.cat["orden_cargos"]:
		var c: Dictionary = v.cat["cargos"][cargo]
		var col := FilasUI.col(6)
		var cab := HBoxContainer.new()
		cab.add_theme_constant_override("separation", 10)
		cab.add_child(CarreraIcono.medallon(String(CarreraIcono.DE.get(String(cargo), "candidaturas")), Tema.CREMA, 32.0))
		var nom := Tema.etiqueta(Idioma.t(String(c["nombre"])), 15, Tema.TEXTO, true)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cab.add_child(nom)
		var desde := CarreraFila.ficha(CarreraTextos.tr_f("desde %d años", [int(c["edad_min"])]), Tema.ORO if v.edad() >= int(c["edad_min"]) else Tema.TEXTO_SUAVE, "si" if v.edad() >= int(c["edad_min"]) else "calendario")
		desde.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cab.add_child(desde)
		col.add_child(cab)
		col.add_child(Tema.etiqueta(Idioma.t(String(c["requisitos"])), 11, Tema.TEXTO_SUAVE))
		var terr := _territorio(v, String(cargo))
		if terr != "":
			col.add_child(Tema.etiqueta(terr, 12, Tema.CREMA))
		if not bool(c["jugable"]):
			col.add_child(Tema.etiqueta(CarreraTextos.tr_f("Llega en la fase %d del modo carrera.", [int(c["fase"])]), 12, Tema.CREMA))
		elif c.has("nombramiento"):  # §R15c: no se postula; lo da el gobierno de turno o un concurso (hoja «Gobierno»)
			col.add_child(Tema.etiqueta(Idioma.t("No se postula: te nombra el gobierno de turno. Mira la hoja «Gobierno».") if String(c["nombramiento"]) == "gobierno" else Idioma.t("Se gana por concurso público: mira la hoja «Gobierno»."), 12, Tema.CREMA))
		elif cargo == "presidente":
			_presidente(v, col, hacer)
		else:
			var r2: Dictionary = CarreraPolitica.requisitos(v, cargo)
			var tipo := String(c["eleccion"])
			var cuando := CarreraTextos.tr_f("Próxima inscripción: a los %d años (primer semestre).", [v.edad(CarreraPolitica.proxima_inscripcion(v, tipo))])
			var b := CarreraHojas.fila([[Idioma.t("Inscribir candidatura"), 14, Tema.ORO if bool(r2["ok"]) else Tema.TEXTO, true], [cuando if bool(r2["ok"]) else Idioma.t("Aún no cumples los requisitos"), 11, Tema.TEXTO_SUAVE]], bool(r2["ok"]), hacer.bind(func() -> Dictionary: return CarreraPolitica.postular(v, cargo)), 56.0, "candidaturas")
			b.name = "Inscribir_%s" % cargo
			col.add_child(b)
			if not bool(r2["ok"]):
				col.add_child(Tema.etiqueta("%s %s" % [CarreraTextos.razon(v, String(r2["razon"])), cuando], 11, Tema.TEXTO_SUAVE))
			_primaria(v, String(cargo), r2, col, hacer)
		out.append(FilasUI.tarjeta(CarreraHojas._margen(col)))
	out.append(FilasUI.nota(Idioma.t("Requisitos según la Constitución y las leyes chilenas vigentes; cada cargo cita su artículo. Votos, listas y rivales, ilustrativos.")))
	return out


static func _territorio(v: CarreraVida, cargo: String) -> String:
	match cargo:
		"diputado":
			return CarreraTextos.tr_f("Tu distrito: el %d, con %d escaños.", [int(CarreraListas.distrito(v)[0]), CarreraListas.escanos(v, cargo)])
		"senador":
			var a := CarreraPolitica.proxima_inscripcion(v, "presidencial") / int(v.cat["semestres_por_anio"])
			var vota := CarreraListas.renueva_senado(v, a)
			return CarreraTextos.tr_f("Tu región elige %d senadores. En la próxima elección %s." , [CarreraListas.escanos(v, cargo), Idioma.t("le toca") if vota else Idioma.t("no le toca")])
		"core":
			return CarreraTextos.tr_f("Tu provincia elige %d consejeros regionales.", [CarreraListas.escanos(v, cargo)])
	return ""


static func _primaria(v: CarreraVida, cargo: String, r: Dictionary, col: VBoxContainer, hacer: Callable) -> void:
	if String(r["razon"]) != "sin_apoyo_partido" or not (v.cat["primarias"]["cargos"] as Array).has(cargo):
		return
	var falta := CarreraPolitica.apoyo_requerido(v, v.cat["cargos"][cargo]) * float(v.cat["primarias"]["apoyo_fraccion"])
	var ok := float(v.st["apoyo_partido"]) >= falta
	var l2 := Idioma.t("Compites con otra figura de tu partido; si pierdes, no puedes ir por este cargo en esta elección.") if ok else CarreraTextos.razon(v, "sin_primaria")
	var b := CarreraHojas.fila([[Idioma.t("Ir a primarias (Ley 20.640)"), 14, Tema.ORO if ok else Tema.TEXTO, true], [l2, 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return CarreraPolitica.primaria(v, cargo)), 56.0, "personas")
	b.name = "Primaria_%s" % cargo
	col.add_child(b)


static func _presidente(v: CarreraVida, col: VBoxContainer, hacer: Callable) -> void:
	var nombres := {"partido": "Con tu partido", "independiente": "Como independiente (con firmas)", "propio": "Fundando tu propio partido"}
	for via in ["partido", "independiente", "propio"]:
		var r: Dictionary = CarreraPolitica.requisitos(v, "presidente", via)
		var ok := bool(r["ok"])
		var b := CarreraHojas.fila([[Idioma.t(String(nombres[via])), 14, Tema.ORO if ok else Tema.TEXTO, true], [Idioma.t("Disponible: pasas a la campaña presidencial") if ok else Idioma.t("Aún no cumples los requisitos"), 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return CarreraPresidencia.ir_a_presidencia(v, via)), 56.0, "reputacion")
		b.name = "Presidencia_%s" % via
		col.add_child(b)
		if not ok:
			col.add_child(Tema.etiqueta(CarreraTextos.razon(v, String(r["razon"])), 11, Tema.TEXTO_SUAVE))
		if via == "partido":
			_primaria(v, "presidente", r, col, hacer)


static func red(v: CarreraVida, datos: Dictionary) -> Array[Control]:
	## Contactos con nombre (tipo, vínculo, qué aportan), rival y lo que arrastras de tu pasado.
	var out: Array[Control] = []
	out.append(Tema.etiqueta(Idioma.t("Tus contactos suman votos según su tipo y lo cercanos que sean. El vínculo baja si no los cuidas: elige «Hacer contactos» como foco para cultivarlos."), 12, Tema.TEXTO_SUAVE))
	var tipos: Dictionary = v.cat["contactos"]["tipos"]
	if (v.st["contactos"] as Array).is_empty():
		out.append(Tema.etiqueta(Idioma.t("Aún no tienes contactos cercanos."), 13, Tema.CREMA))
	for c in v.st["contactos"]:
		var col := FilasUI.col(4)
		var cab := HBoxContainer.new()
		cab.add_theme_constant_override("separation", 10)
		cab.add_child(CarreraCabecera.marco(CarreraCabecera.rostro(String(c["nombre"]), 0, 1, "cara", "contento" if float(c["vinculo"]) >= 60.0 else ("preocupado" if float(c["vinculo"]) < 25.0 else "neutral")), false))
		var nom := Tema.etiqueta(String(c["nombre"]), 15, Tema.TEXTO, true)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cab.add_child(nom)
		cab.add_child(Tema.etiqueta_corta(CarreraTextos.tipo_contacto(v, String(c["tipo"])), 12, Tema.ORO))
		col.add_child(cab)
		col.add_child(Tema.etiqueta(Idioma.t(String(tipos[String(c["tipo"])]["texto"])), 11, Tema.TEXTO_SUAVE))
		col.add_child(Tema.etiqueta(CarreraTextos.tr_f("Vínculo: %d", [roundi(float(c["vinculo"]))]), 12, Tema.CREMA))
		col.add_child(FilasUI.chip_barra(float(c["vinculo"]), Tema.color_aprobacion(float(c["vinculo"]))))
		out.append(FilasUI.tarjeta(CarreraHojas._margen(col)))
	var r: Dictionary = v.st["rival"]
	var colr := FilasUI.col(4)
	colr.add_child(FilasUI.titulo(Idioma.t("Tu rival")))
	if r.is_empty():
		colr.add_child(Tema.etiqueta(Idioma.t("Aparecerá con tu primera candidatura: alguien de tu generación que te seguirá toda la carrera."), 12, Tema.TEXTO_SUAVE))
	else:
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 10)
		hr.add_child(CarreraCabecera.marco(CarreraCabecera.rostro(String(r["nombre"]), v.edad(), 1, "cara", "molesto"), false))
		var nr := Tema.etiqueta("%s · %s" % [String(r["nombre"]), CarreraTextos.partido(datos, String(r["partido"]))], 14, Tema.TEXTO, true)
		nr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hr.add_child(nr)
		colr.add_child(hr)
		var cargo_r := String(r["cargo"])
		colr.add_child(Tema.etiqueta(CarreraTextos.tr_f("Fuerza %d · duelos %d · ganaste %d.", [roundi(float(r["fuerza"])), int(r["duelos"]), int(r["ganados"])]) + ("" if cargo_r == "" else " " + CarreraTextos.tr_f("Hoy: %s.", [CarreraTextos.nombre_cargo(v, cargo_r).to_lower()])), 12, Tema.CREMA))
		colr.add_child(FilasUI.chip_barra(float(r["fuerza"]), Tema.BAJA))
	out.append(FilasUI.tarjeta(CarreraHojas._margen(colr)))
	var lastre := CarreraRed.lastre(v)
	if lastre > 0.0:
		out.append(Tema.etiqueta(CarreraTextos.tr_f("Lo que arrastras de tu pasado te resta %s puntos en cada elección.", [Tema.dec(lastre, 1)]), 12, Tema.BAJA_TEXTO))
	out.append(FilasUI.nota(Idioma.t("Personas ficticias; votos ilustrativos.")))
	return out


static func region(v: CarreraVida, datos: Dictionary, hacer: Callable, abrir: Callable) -> Array[Control]:
	## Cambiarse de región: costo, contactos locales, trabajo y plazo de residencia de dos años.
	var out: Array[Control] = []
	var r: Dictionary = v.cat["residencia"]
	out.append(Tema.etiqueta(CarreraTextos.tr_f("Vives en %s hace %d años. Mudarte cuesta %s, conservas parte de tu red, pierdes tus contactos de barrio y tu trabajo, y debes vivir %d años en la nueva región para postular allá (salvo a senador o Presidente).", [CarreraTextos.region(datos, v.region()), floori(CarreraRed.anios_residencia(v)), CarreraTextos.plata(float(r["costo"])), int(r["anios_requisito"])]), 12, Tema.TEXTO_SUAVE))
	if CarreraListas.distritos(v, v.region()).size() > 1:  # §R15c: cambiarte de distrito sin dejar tu región
		var cd := CarreraHojas.fila([[Idioma.t("Cambiarte de distrito en tu región"), 14, Tema.TEXTO, true], [CarreraTextos.tr_f("Hoy: distrito %d", [int(CarreraListas.distrito(v)[0])]), 11, Tema.TEXTO_SUAVE]], String(v.st["cargo"]) == "", abrir.bind("distritos", v.region()), 56.0, "hogar")
		cd.name = "CambiarDistrito"
		out.append(cd)
	for reg in datos["regiones"]:
		var id := String(reg["id"])
		if id == v.region():
			continue
		var dis: Array = v.cat["distritos"].get(id, [])
		var esc := 0
		for d in dis:
			esc += int(d[1])
		var l2 := CarreraTextos.tr_f("%d diputados · %d senadores", [esc, int(v.cat["senado"]["escanos"].get(id, 0))])
		var al_tocar: Callable = abrir.bind("distritos", id) if dis.size() > 1 else hacer.bind(func() -> Dictionary: return CarreraRed.mudarse(v, id))
		var b := CarreraHojas.fila([[CarreraTextos.region(datos, id), 14, Tema.TEXTO, true], [l2 + (" · " + CarreraTextos.tr_f("%d distritos: eliges el tuyo", [dis.size()]) if dis.size() > 1 else ""), 11, Tema.TEXTO_SUAVE]], true, al_tocar, 56.0, "region")
		b.name = "Mudarse_%s" % id
		out.append(b)
	return out


static func comisiones(v: CarreraVida, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	out.append(Tema.etiqueta(Idioma.t("Integrar una comisión acelera tu moción y te da gestión cuando se vota un proyecto de su tema. Cambiarte reinicia tu moción."), 12, Tema.TEXTO_SUAVE))
	var actual := String(v.st["mandato"].get("comision", ""))
	for k in v.cat["congreso"]["comisiones"]:
		var c: Dictionary = v.cat["congreso"]["comisiones"][k]
		var b := CarreraHojas.fila([[Idioma.t(String(c["nombre"])), 14, Tema.ORO if String(k) == actual else Tema.TEXTO, true], [Idioma.t(String(c["texto"])), 11, Tema.TEXTO_SUAVE]], String(k) != actual, hacer.bind(func() -> Dictionary: return CarreraMandato.elegir_comision(v, String(k))), 56.0, "personas", {}, String(k) == actual)
		b.name = "Comision_%s" % k
		out.append(b)
	return out


static func proyectos(v: CarreraVida, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	out.append(Tema.etiqueta(Idioma.t("Tu proyecto emblemático avanza cuando lo empujas, y más rápido con el consejo regional a favor. Cambiarlo pierde el avance."), 12, Tema.TEXTO_SUAVE))
	var actual := String(v.st["mandato"].get("proyecto", ""))
	for p in v.cat["gobierno_regional"]["proyectos"]:
		var id := String(p["id"])
		var hecho := (v.st["obras"] as Array).has(id)
		var l2 := Idioma.t("Ya inaugurado.") if hecho else "%s · %s" % [Idioma.t(String(p["texto"])), CarreraTextos.tr_f("avance %d", [roundi(float(p["avance"]))])]
		var b := CarreraHojas.fila([[Idioma.t(String(p["nombre"])), 14, Tema.ORO if id == actual else Tema.TEXTO, true], [l2, 11, Tema.TEXTO_SUAVE]], not hecho and id != actual, hacer.bind(func() -> Dictionary: return CarreraMandato.elegir_proyecto(v, id)), 60.0, "obra", {}, id == actual)
		b.name = "Proyecto_%s" % id
		out.append(b)
	out.append(FilasUI.nota(Idioma.t("Proyectos genéricos; avance y efectos ilustrativos.")))
	return out
