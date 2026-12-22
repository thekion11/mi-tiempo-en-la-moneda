class_name CarreraHojas
extends RefCounted
## Hojas del modo «Carrera desde cero» (§R15): formulario de inicio, estudios, trabajo, partido y candidaturas. Cada una devuelve las filas
## que la pantalla pone en su lista; los toques llaman a `hacer(accion: Callable)`, que ejecuta la acción de la simulación, guarda y redibuja.
## Solo presentación: toda regla vive en CarreraVida y CarreraPolitica.


static func fila(lineas: Array, activa: bool, al_tocar: Callable, alto: float = 64.0) -> Button:
	## Fila táctil de dos o tres líneas (título y detalle); apagada si no se puede elegir.
	var b := FilasUI.fila_boton(lineas, FilasUI.HONDO if activa else Tema.OCEANO.lightened(0.06), alto)
	b.disabled = not activa
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if activa:
		b.pressed.connect(al_tocar)
	return b


static func estudios(v: CarreraVida, elegir_pago: Callable) -> Array[Control]:
	## Carreras por institución; al tocar una se elige el financiamiento (elegir_pago(carrera, institucion)).
	var out: Array[Control] = []
	if v.estudiando():
		var e: Dictionary = v.st["estudio"]
		var c := v.carrera(String(e["carrera"]))
		out.append(Tema.etiqueta(CarreraTextos.tr_f("Estudias %s: %d de %d semestres aprobados, promedio %s.", [CarreraTextos.nombre_carrera(v, String(e["carrera"])), int(e["aprobados"]), int(c["semestres"]), Tema.dec(v.promedio(), 1)]), 13, Tema.TEXTO))
		out.append(Tema.etiqueta(Idioma.t("Elige «Estudiar a fondo» como foco del semestre para subir tus notas. Con promedio 6,0 o más desde el segundo semestre, el arancel corre por una beca."), 12, Tema.TEXTO_SUAVE))
		return out
	out.append(Tema.etiqueta(Idioma.t("Notas de 1,0 a 7,0: apruebas el semestre con 4,0. Si repruebas más de tres, pierdes la carrera."), 12, Tema.TEXTO_SUAVE))
	for c in v.cat["carreras"]:
		for inst in c["instituciones"]:
			var i: Dictionary = v.cat["instituciones"][String(inst)]
			var l1 := "%s · %s" % [Idioma.t(String(c["nombre"])), Idioma.t(String(i["nombre"]))]
			var l2 := CarreraTextos.tr_f("%d semestres · arancel %s por semestre", [int(c["semestres"]), CarreraTextos.plata(float(i["arancel"]))])
			out.append(fila([[l1, 14, Tema.TEXTO, true], [l2, 12, Tema.TEXTO_SUAVE]], true, elegir_pago.bind(String(c["id"]), String(inst))))
	return out


static func pagos(v: CarreraVida, carrera: String, institucion: String, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	out.append(Tema.etiqueta(CarreraTextos.tr_f("¿Cómo pagas %s?", [CarreraTextos.nombre_carrera(v, carrera)]), 15, Tema.TEXTO, true))
	out.append(Tema.etiqueta(Idioma.t("La gratuidad cubre a estudiantes de hogares del 60 por ciento de menores ingresos en instituciones adscritas, por la duración nominal de la carrera. Montos ilustrativos."), 12, Tema.TEXTO_SUAVE))
	for k in v.cat["pagos"]:
		var p: Dictionary = v.cat["pagos"][k]
		var ok := v.pago_disponible(String(k))
		var l2 := Idioma.t(String(p["texto"])) if ok else CarreraTextos.razon(v, "pago_invalido")
		out.append(fila([[Idioma.t(String(p["nombre"])), 14, Tema.TEXTO, true], [l2, 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return v.estudiar(carrera, institucion, String(k))), 76))
	return out


static func trabajos(v: CarreraVida, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	if String(v.st["trabajo"]) != "":
		out.append(fila([[Idioma.t("Renunciar a tu trabajo"), 14, Tema.TEXTO, true], [Idioma.t(String(v.trabajo(String(v.st["trabajo"]))["nombre"])), 12, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return v.tomar_trabajo(""))))
	var sectores := {"privado": "Sector privado", "publico": "Sector público", "social": "Organizaciones sociales"}
	for w in v.cat["trabajos"]:
		var id := String(w["id"])
		if id == String(v.st["trabajo"]):
			continue
		var r := v.requisito_trabajo(id)
		var l2 := CarreraTextos.tr_f("%s · sueldo %s por semestre", [Idioma.t(String(sectores.get(String(w["sector"]), w["sector"]))), CarreraTextos.plata(float(w["sueldo"]))])
		out.append(fila([[Idioma.t(String(w["nombre"])), 14, Tema.TEXTO, true], [l2 if r == "" else CarreraTextos.razon(v, r), 12, Tema.TEXTO_SUAVE]], r == "", hacer.bind(func() -> Dictionary: return v.tomar_trabajo(id))))
	return out


static func partidos(v: CarreraVida, datos: Dictionary, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	out.append(Tema.etiqueta(Idioma.t("Militar te da apoyo para ser nominado; como independiente necesitas red de contactos para reunir firmas. Cambiar de partido borra el apoyo acumulado."), 12, Tema.TEXTO_SUAVE))
	if String(v.st["partido"]) != "":
		out.append(fila([[Idioma.t("Ser independiente"), 14, Tema.TEXTO, true], [Idioma.t("Renuncias a tu partido"), 12, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return v.afiliar(""))))
	for p in datos["coalicion"]:
		var id := String(p["id"])
		if id == String(v.st["partido"]):
			continue
		out.append(fila([[CarreraTextos.partido(datos, id), 14, Tema.TEXTO, true], [Idioma.t(String(p["alias_bloque"])), 12, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return v.afiliar(id))))
	out.append(FilasUI.nota(Idioma.t("Partidos ficticios, con cifras ilustrativas.")))
	return out


static func candidaturas(v: CarreraVida, hacer: Callable) -> Array[Control]:
	## Todos los cargos reales con sus requisitos legales; se puede inscribir solo lo que hoy cumple (concejal, alcalde y Presidente).
	var out: Array[Control] = []
	for cargo in v.cat["orden_cargos"]:
		var c: Dictionary = v.cat["cargos"][cargo]
		var col := FilasUI.col(6)
		var cab := HBoxContainer.new()
		var nom := Tema.etiqueta(Idioma.t(String(c["nombre"])), 15, Tema.TEXTO, true)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cab.add_child(nom)
		cab.add_child(Tema.etiqueta_corta(CarreraTextos.tr_f("desde %d años", [int(c["edad_min"])]), 12, Tema.ORO))
		col.add_child(cab)
		col.add_child(Tema.etiqueta(Idioma.t(String(c["requisitos"])), 11, Tema.TEXTO_SUAVE))
		if not bool(c["jugable"]):
			col.add_child(Tema.etiqueta(CarreraTextos.tr_f("Llega en la fase %d del modo carrera.", [int(c["fase"])]), 12, Tema.CREMA))
		elif cargo == "presidente":
			for via in ["partido", "independiente", "propio"]:
				var r: Dictionary = CarreraPolitica.requisitos(v, "presidente", via)
				var nombres := {"partido": "Con tu partido", "independiente": "Como independiente (con firmas)", "propio": "Fundando tu propio partido"}
				var ok := bool(r["ok"])
				col.add_child(fila([[Idioma.t(String(nombres[via])), 14, Tema.ORO if ok else Tema.TEXTO, true], [Idioma.t("Disponible: pasas a la campaña presidencial") if ok else Idioma.t("Aún no cumples los requisitos"), 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return CarreraPolitica.ir_a_presidencia(v, via)), 60))
				if not ok:
					col.add_child(Tema.etiqueta(CarreraTextos.razon(v, String(r["razon"])), 11, Tema.TEXTO_SUAVE))
		else:
			var r2: Dictionary = CarreraPolitica.requisitos(v, cargo)
			var tipo := String(c["eleccion"])
			var cuando := CarreraTextos.tr_f("Próxima inscripción: a los %d años (primer semestre).", [v.edad(CarreraPolitica.proxima_inscripcion(v, tipo))])
			col.add_child(fila([[Idioma.t("Inscribir candidatura"), 14, Tema.ORO if bool(r2["ok"]) else Tema.TEXTO, true], [cuando if bool(r2["ok"]) else Idioma.t("Aún no cumples los requisitos"), 11, Tema.TEXTO_SUAVE]], bool(r2["ok"]), hacer.bind(func() -> Dictionary: return CarreraPolitica.postular(v, cargo)), 60))
			if not bool(r2["ok"]):
				col.add_child(Tema.etiqueta("%s %s" % [CarreraTextos.razon(v, String(r2["razon"])), cuando], 11, Tema.TEXTO_SUAVE))
		out.append(FilasUI.tarjeta(_margen(col)))
	out.append(FilasUI.nota(Idioma.t("Requisitos según la Constitución y las leyes chilenas vigentes; cada cargo cita su artículo. Votos y rivales, ilustrativos.")))
	return out


static func _margen(hijo: Control) -> MarginContainer:
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 12)
	m.add_child(hijo)
	return m


static func inicio(datos: Dictionary, campo: LineEdit, region: OptionButton, elegir_origen: Callable, origen: String) -> Array[Control]:
	## Formulario de inicio: nombre, región y origen familiar.
	var cat: Dictionary = datos["carrera_vida"]
	var out: Array[Control] = []
	out.append(Tema.etiqueta(Idioma.t("Tienes 18 años y acabas de terminar el liceo. Estudia, trabaja, milita o no, gana tus primeras elecciones y, desde los 35, postula a La Moneda. Cada decisión queda en tu historia."), 13, Tema.TEXTO_SUAVE))
	out.append(Tema.etiqueta(Idioma.t("Tu nombre"), 12, Tema.TEXTO_SUAVE))
	out.append(campo)
	out.append(Tema.etiqueta(Idioma.t("Tu región"), 12, Tema.TEXTO_SUAVE))
	out.append(region)
	out.append(Tema.etiqueta(Idioma.t("Tu familia"), 12, Tema.TEXTO_SUAVE))
	for k in cat["origenes"]:
		var o: Dictionary = cat["origenes"][k]
		var sel := String(k) == origen
		var b := fila([[Idioma.t(String(o["nombre"])), 14, Tema.ORO if sel else Tema.TEXTO, true], [Idioma.t(String(o["texto"])), 11, Tema.TEXTO_SUAVE]], true, elegir_origen.bind(String(k)), 64)
		b.name = "Origen_%s" % k
		if sel:
			Tema.colorear(b, FilasUI.HONDO, Tema.ORO, 14, Tema.ORO, 2)
		out.append(b)
	out.append(FilasUI.nota(Idioma.t("Personas, comunas, montos y rivales ficticios; cifras ilustrativas. Instituciones y requisitos de los cargos, reales.")))
	return out


static func selector_region(datos: Dictionary) -> OptionButton:
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(0, 48)
	for r in datos["regiones"]:
		ob.add_item(NombreRegion.largo(String(r["nombre"])))
		ob.set_item_metadata(ob.item_count - 1, String(r["id"]))
		if String(r["id"]) == "metropolitana":
			ob.select(ob.item_count - 1)
	return ob
