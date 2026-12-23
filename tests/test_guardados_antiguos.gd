extends SceneTree
## Guardados de versiones anteriores del formato (tests/fixtures/guardado_v2.json, v3 y v4, generados con el código de cada versión) y de una versión futura: al «Continuar»
## el juego nunca se cae. Con otra huella de datos (§R9) se migra a los datos vigentes si tiene la forma válida y, si no, se descarta con mensaje claro (copia en guardado_descartado.json y sin el botón fallando de nuevo). Con la huella
## de datos vigente (datos sin cambios pero formato viejo) se carga y reproduce hasta el mismo punto, o se descarta con mensaje: nunca una partida a medias.
## Respalda y restaura los archivos de usuario. Uso: godot --headless --path . -s tests/test_guardados_antiguos.gd

const ARCHIVOS := ["guardado.json", "guardado.cache", "guardado.bak", "guardado_descartado.json", "guardado_version_anterior.json"]
var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _borrar() -> void:
	for a in ARCHIVOS:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + a))


func _caso(nombre: String, g: Dictionary, esperar_carga: bool, migrado := false) -> void:
	_borrar()
	var f := FileAccess.open("user://guardado.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(g))
	f.close()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.continuar_guardado()
	await process_frame
	var ok_pantalla: bool = main._pantalla != null and is_instance_valid(main._pantalla)
	_check(ok_pantalla, "%s: tras continuar no hay pantalla válida" % nombre)
	if ok_pantalla:
		var cargo: bool = main.motor != null
		if esperar_carga:
			_check(cargo, "%s: con datos vigentes y formato viejo debía cargar (pantalla %s)" % [nombre, str(main._pantalla.get_script().get_global_name())])
			if cargo:
				var rep: MotorTurno = Partida.migrar(main.datos, g).get("motor") if migrado else Partida.reproducir(main.datos, g)
				_check(rep != null and rep.estado.calcular_huella() == main.motor.estado.calcular_huella(), "%s: el motor cargado no coincide con la reproducción del guardado" % nombre)
		else:
			_check(not cargo or main.motor == null, "%s: un guardado incompatible no debe dejar un motor cargado" % nombre)
			_check(main._pantalla is PantallaMenu, "%s: un guardado incompatible debe volver al menú (pantalla %s)" % [nombre, str(main._pantalla.get_script().get_global_name())])
			_check(FileAccess.file_exists("user://guardado_descartado.json"), "%s: debe quedar la copia en guardado_descartado.json" % nombre)
			_check(not FileAccess.file_exists("user://guardado.json"), "%s: el guardado incompatible debe retirarse (si no, el botón reaparece fallando)" % nombre)
			var textos: Array[String] = []
			for l in main._pantalla.find_children("*", "Label", true, false):
				textos.append((l as Label).text)
			_check("\n".join(textos).contains("No se pudo continuar"), "%s: debe explicar por qué no se pudo continuar" % nombre)
	main.queue_free()
	await process_frame


func _correr() -> void:
	var respaldo := {}
	for a in ARCHIVOS:
		if FileAccess.file_exists("user://" + a):
			respaldo[a] = FileAccess.get_file_as_bytes("user://" + a)
	var datos := Datos.cargar_todo()
	var huella := Datos.huella_rapida(datos)
	for v in [2, 3, 4, 12, 15]:  # v12: último formato sin etapa previa; v15: con etapa previa (ver docs/FORMATO_GUARDADO.md)
		var g: Variant = Datos.leer_json("res://tests/fixtures/guardado_v%d.json" % v)
		_check(g is Dictionary and int(g["version"]) == v, "fixture v%d ilegible" % v)
		if not (g is Dictionary):
			continue
		if str(g["huella_datos"]) != huella:  # con los datos de entonces (§R9): se migra a los datos vigentes si tiene la forma válida; si no, se descarta
			await _caso("v%d con la huella de datos original" % v, g, ValidarGuardado.guardado_valido(g), true)
		var vig: Dictionary = g.duplicate(true)
		vig["huella_datos"] = huella
		await _caso("v%d con la huella de datos vigente" % v, vig, ValidarGuardado.guardado_valido(vig))
	await _migracion_etapa_previa(datos, huella)
	var base: Dictionary = (Datos.leer_json("res://tests/fixtures/guardado_v4.json") as Dictionary).duplicate(true)
	base["huella_datos"] = huella
	for ver in [ValidarGuardado.VERSION + 1, 99, 0, -1]:  # futuras y también 0 o negativas (nunca se escriben)
		var f: Dictionary = base.duplicate(true)
		f["version"] = ver
		await _caso("versión %d (futura o inválida)" % ver, f, false)
	var sin: Dictionary = base.duplicate(true)
	sin.erase("version")
	await _caso("sin clave version", sin, ValidarGuardado.guardado_valido(sin))
	_borrar()
	for a in respaldo:
		var fa := FileAccess.open("user://" + a, FileAccess.WRITE)
		fa.store_buffer(respaldo[a])
		fa.close()
	if _fallos == 0:
		print("test_guardados_antiguos: OK")
	quit(1 if _fallos > 0 else 0)


func _migracion_etapa_previa(datos: Dictionary, huella: String) -> void:
	## Guardado de versión anterior a la etapa previa: se reproduce empezando en la campaña aunque traiga la marca «previa» (Partida.reproducir la quita);
	## el de versión actual con «previa» sí pasa por la etapa previa. Ambos cargan desde Main igual que su reproducción.
	var v12: Dictionary = (Datos.leer_json("res://tests/fixtures/guardado_v12.json") as Dictionary).duplicate(true)
	v12["huella_datos"] = huella
	var con_marca: Dictionary = v12.duplicate(true)
	con_marca["partido"]["previa"] = true
	var a := Partida.reproducir(datos, v12)
	var b := Partida.reproducir(datos, con_marca)
	_check(a != null and b != null and a.estado.calcular_huella() == b.estado.calcular_huella(), "v12 con la marca previa debe reproducirse igual que sin ella (migración)")
	await _caso("v12 con la marca previa", con_marca, true)
	var v15: Dictionary = (Datos.leer_json("res://tests/fixtures/guardado_v15.json") as Dictionary).duplicate(true)
	v15["huella_datos"] = huella
	var sin_previa: Dictionary = v15.duplicate(true)
	sin_previa["partido"].erase("previa")
	var c := Partida.reproducir(datos, v15)
	_check(c != null and Partida.reproducir(datos, sin_previa).estado.calcular_huella() != c.estado.calcular_huella(), "v15 con «previa» debe pasar por la etapa previa (no se migra)")
	var cuenta := 0
	for e in v15["entradas"]:
		cuenta += 1 if String(e["tipo"]) == "cerrar" else 0
	_check(c != null and c.estado.etapa == "campana" and cuenta > 8, "v15: tras %d semanas cerradas (8 de etapa previa) debe estar en campaña (está en %s)" % [cuenta, c.estado.etapa if c else "nulo"])
