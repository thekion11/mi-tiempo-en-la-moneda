class_name FlujoCarrera
extends RefCounted
## Enlace del modo «Carrera desde cero» (§R15) con Main: guardado propio por ranura (user://carrera.json; semilla + inicio + entradas,
## reproducido con CarreraGuardado), «Continuar» del menú, y el salto a la campaña presidencial: la pantalla del partido de siempre
## (test ideológico o confirmación de posturas) con el personaje y la afiliación que dejó la vida, y luego Main._iniciar_campana. §R23: la
## vuelta desde La Moneda a la Carrera («Buscar otro cargo público», desde_moneda).


static func ruta(ranura: int) -> String:
	return "user://carrera.json" if ranura <= 1 else "user://carrera_%d.json" % ranura


static func hay(ranura: int) -> bool:
	return FileAccess.file_exists(ruta(ranura))


static func huella(datos: Dictionary) -> String:
	## Huella de data/carrera_vida.json y data/carrera_liceo.json (§R24): un guardado de carrera solo se reproduce con los mismos datos.
	return Huella.sha({"vida": datos["carrera_vida"], "liceo": datos.get("carrera_liceo", {})})


static func borrar(ranura: int) -> void:
	for r in [ruta(ranura), ruta(ranura) + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))


static func nueva(main: Node) -> void:
	## Carrera nueva: como toda partida nueva, reemplaza a la anterior de la ranura (partida de gobierno o carrera).
	for r in [main.RUTA_RESPALDO, main.RUTA_GUARDADO, main.RUTA_CACHE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	borrar(Ajustes.ranura)
	FlujoEscenarios.elegir(null)  # §FD: la carrera empieza en la Chile ficticia de siempre; ni ella ni su campaña presidencial llevan escenario
	var p := PantallaCarrera.new()
	p.datos = main.datos
	p.semilla = int(Time.get_unix_time_from_system()) % 2000000000
	_conectar(main, p)
	main._cambiar(p)


static func continuar(main: Node) -> bool:
	## Si la ranura tiene una carrera en curso, la abre y devuelve true (si estaba dañada, vuelve al menú con un aviso).
	var r := ruta(Ajustes.ranura)
	if not FileAccess.file_exists(r):
		return false
	var g: Variant = Datos.leer_json(r)
	var misma := g is Dictionary and String(g.get("huella", "")) == huella(main.datos)
	# Con los datos de otra versión se convierte si cada entrada se puede volver a aplicar (estricto); si no, se descarta.
	var v := CarreraGuardado.reproducir(main.datos["carrera_vida"], _partidos(main.datos), g, main.datos.get("carrera_liceo", {}), not misma) \
			if g is Dictionary else null
	if v == null:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(r), ProjectSettings.globalize_path("user://carrera_descartada.json"))
		main.mostrar_menu(Idioma.t("No se pudo continuar tu carrera: el guardado estaba dañado o es de otra versión del juego."))
		return true
	if not misma:  # §R24: queda guardada con la huella nueva; la de antes, como respaldo
		DirAccess.copy_absolute(ProjectSettings.globalize_path(r), ProjectSettings.globalize_path("user://carrera_version_anterior.json"))
		GuardadoPartida.escribir(JSON.stringify(v.exportar(huella(main.datos))), r, r + ".bak")
	var p := PantallaCarrera.new()
	p.datos = main.datos
	p.vida = v
	p.semilla = v.semilla
	_conectar(main, p)
	main._cambiar(p)
	if not misma:
		main._avisar_atras(Idioma.t("Tu carrera se pasó a la versión nueva del juego y sigue donde la dejaste."))
	return true


static func desde_moneda(main: Node) -> bool:
	## §R23 «Buscar otro cargo público»: arma la vida que vuelve de La Moneda (CarreraMoneda), escribe carrera.json y lo comprueba
	## (se reproduce idéntica) ANTES de borrar la partida presidencial; después abre la Carrera. Si algo falla, la partida sigue intacta.
	var x := CarreraMoneda.desde_motor(main.motor)
	var v := CarreraVida.crear(main.datos["carrera_vida"], _partidos(main.datos), int(x["semilla"]), x["inicio"])
	var r := ruta(Ajustes.ranura)
	var ok := GuardadoPartida.escribir(JSON.stringify(v.exportar(huella(main.datos))), r, r + ".bak")
	if ok:
		var g: Variant = Datos.leer_json(r)
		var v2: CarreraVida = CarreraGuardado.reproducir(main.datos["carrera_vida"], _partidos(main.datos), g) if g is Dictionary else null
		ok = v2 != null and JSON.stringify(v2.st) == JSON.stringify(v.st)
	if not ok:
		borrar(Ajustes.ranura)
		main._avisar_atras(Idioma.t("No se pudo guardar la partida (¿disco lleno?). Tu avance anterior sigue a salvo."))
		return false
	for rp in [main.RUTA_RESPALDO, main.RUTA_GUARDADO, main.RUTA_CACHE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(rp))
	var p := PantallaCarrera.new()
	p.datos = main.datos
	p.vida = v
	p.semilla = v.semilla
	_conectar(main, p)
	main._cambiar(p)
	return true


static func _partidos(datos: Dictionary) -> Array:
	## Fichas de los partidos ficticios: la carrera usa su ideología, escaños y región fuerte (listas y bancada).
	return datos["coalicion"]


static func _conectar(main: Node, p: PantallaCarrera) -> void:
	p.guardar.connect(func() -> void:
		if not GuardadoPartida.escribir(JSON.stringify(p.vida.exportar(huella(main.datos))), ruta(Ajustes.ranura), ruta(Ajustes.ranura) + ".bak"):
			main._avisar_atras(Idioma.t("No se pudo guardar la partida (¿disco lleno?). Tu avance anterior sigue a salvo.")))
	p.al_menu.connect(func() -> void:
		borrar(Ajustes.ranura)
		main.mostrar_menu())
	p.a_presidencia.connect(func(res: Dictionary) -> void: presidencia(main, res))


static func presidencia(main: Node, res: Dictionary) -> void:
	## Pantalla del partido con la afiliación y el personaje de la carrera; al fundar se suman los bonos y empieza la partida presidencial.
	var base: Dictionary = {}
	for x in main.datos["coalicion"]:
		if String(x["id"]) == String(res["partido_base"]):
			base = x
	var p := PantallaPartido.new()
	p.datos = main.datos
	p.afiliacion = String(res["afiliacion"]) if String(res["afiliacion"]) != "existente" or not base.is_empty() else "independiente"
	p.base = base
	p.personaje = res["personaje"]
	if not (res.get("partido_propio", {}) as Dictionary).is_empty():  # §R15c: tu propio partido de la carrera llega con su nombre y sigla
		p.textos_previos = [String(res["partido_propio"]["nombre"]), String(res["partido_propio"]["sigla"])]
	p.fundado.connect(func(partido: Dictionary) -> void:
		CarreraPresidencia.aplicar_a_partido(partido, res)
		borrar(Ajustes.ranura)
		FlujoEscenarios.elegir(null)  # §FD: por si se eligió uno antes de «Continuar» la carrera
		main._iniciar_campana(partido)
		_ultima_sin_vida(main))
	main._cambiar(p)


static func _ultima_sin_vida(main: Node) -> void:
	## §R23: «Como la última vez» no repite la vida de la Carrera: el partido guardado como última configuración va sin la copia de la
	## vida ni el legado de tus gobiernos (solo los trae la partida que nace de la Carrera).
	var u: Variant = Datos.leer_json(main.RUTA_ULTIMA) if FileAccess.file_exists(main.RUTA_ULTIMA) else null
	if not (u is Dictionary) or not (u.has("previo") or (u.get("vida") is Dictionary and u["vida"].has("estado"))):
		return
	u.erase("previo")
	if u.get("vida") is Dictionary:
		for k in ["estado", "familia", "habilidad"]:  # tampoco tu familia ni los puntos: son de esa vida
			u["vida"].erase(k)
	var f := FileAccess.open(main.RUTA_ULTIMA, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(u))
		f.close()
