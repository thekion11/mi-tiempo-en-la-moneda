extends SceneTree
## §R9b (29-dic-2026): los guardados hechos con la versión 0.9.5 publicada en itch.io (código 976f2142, formato 20, otra huella de datos)
## se abren con «Continuar» y quien gobernaba sigue gobernando. Los 7 archivos de tests/fixtures/guardados_095/ se hicieron con ese código
## (ver docs en version-nueva/preparacion.md, punto 3). En C, D, F y G la primera vuelta, repetida con los datos nuevos, ya no se ganaba
## (43-50 % contra 52 %): la partida volvía a la campaña con la segunda vuelta por jugar. Ahora la migración conserva el resultado del
## guardado y el aviso lo dice. Comprueba, con los archivos copiados a user:// (respaldados y restaurados):
## 1) los 7 abren por el camino del botón «Continuar» y quedan en la misma etapa y la misma semana que tenían en 0.9.5;
## 2) el original queda copiado tal cual en guardado_version_anterior.json y el guardado nuevo es del formato vigente;
## 3) el guardado migrado se vuelve a abrir como uno normal (sin otro aviso) y da exactamente la misma partida;
## 4) el aviso dice lo que se conservó y lo que cambió, en español y en inglés;
## 5) la deducción del resultado original de cada elección (segunda vuelta, electo, derrota, sin dato);
## 6) EleccionFijada conserva también la derrota; 7) una carrera sintética que perdió y siguió en la oposición sigue perdida.
## Uso: godot --headless --path . -s tests/test_guardados_095.gd

const DIR := "res://tests/fixtures/guardados_095/"
const ARCHIVOS := ["guardado.json", "guardado.cache", "guardado.bak", "guardado_descartado.json", "guardado_version_anterior.json"]
## nombre -> [etapa en 0.9.5, semana en 0.9.5, ¿la elección habría salido distinta con los datos nuevos?]
const CASOS := {
	"A_rapida_gobierno30": ["gobierno", 31, false], "B_rapida_campana5": ["campana", 6, false],
	"C_desafio_gobierno10": ["gobierno", 11, true], "D_escenario_gobierno12": ["gobierno", 13, true],
	"E_rapida_humano_gobierno10": ["gobierno", 11, false], "F_desafio_codicioso_gobierno10": ["gobierno", 11, true],
	"G_rapida_codicioso_s11_gobierno10": ["gobierno", 11, true],
}
var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO GUARDADOS 0.9.5: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _borrar() -> void:
	for a in ARCHIVOS:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + a))


func _escribir(ruta: String, texto: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


func _abrir() -> Node:
	## Main nuevo y «Continuar», como el botón del menú.
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.continuar_guardado()
	for _i in range(3):
		await process_frame
	return main


static func _aviso(main: Node) -> String:
	## El aviso de la migración: con el día a la vista lo dice la asistente (M1 de la revisión de 0.10.0); si no, el toast de siempre.
	if main._pantalla is PantallaDia:
		var dlg := ((main._pantalla as PantallaDia)._capa).find_children("*", "DialogoPersonaje", true, false)
		return String((dlg[0] as DialogoPersonaje)._lineas[0]["texto"]) if dlg.size() == 1 else ""
	return String(main._aviso_atras.text) if main._aviso_atras != null else ""


func _cerrar(main: Node) -> void:
	main.queue_free()
	for _i in range(2):
		await process_frame


func _caso(nombre: String, esperado: Array) -> void:
	_borrar()
	var texto := FileAccess.get_file_as_string(DIR + nombre + ".json")
	_escribir("user://guardado.json", texto)
	var main := await _abrir()
	var m: MotorTurno = main.motor
	_check(m != null and main._pantalla is PantallaDia, "%s: debe abrir la partida en el día" % nombre)
	if m == null:
		await _cerrar(main)
		return
	var etapa := String(esperado[0])
	var semana := int(esperado[1])
	_check(m.estado.etapa == etapa and m.estado.turno_actual == semana, "%s: debía seguir en %s, semana %d (quedó en %s, semana %d)" % [nombre, etapa, semana, m.estado.etapa, m.estado.turno_actual])
	_check(FileAccess.get_file_as_string("user://guardado_version_anterior.json") == texto, "%s: el original debe quedar copiado tal cual" % nombre)
	var g2: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://guardado.json"))
	_check(g2 is Dictionary and int(g2["version"]) == ValidarGuardado.VERSION and String(g2["huella_datos"]) == String(main._huella_datos), "%s: el guardado nuevo debe ser del formato y los datos vigentes" % nombre)
	var fijada := false
	if g2 is Dictionary:
		for e in g2["entradas"]:
			fijada = fijada or (String(e["tipo"]) == "eleccion" and e.has("fijar"))
	_check(fijada == bool(esperado[2]), "%s: elección fijada en el guardado nuevo: %s (se esperaba %s)" % [nombre, str(fijada), str(esperado[2])])
	var aviso := _aviso(main)
	if bool(esperado[2]):
		_check(aviso.begins_with("El juego se actualizó y tu partida sigue: se mantuvo el resultado de tu elección y sigues gobernando (semana %d)." % semana), "%s: el aviso debe decir que se mantuvo la elección y la semana (%s)" % [nombre, aviso])
		_check(aviso.contains("habría salido distinta") and aviso.contains("Tu archivo anterior quedó guardado aparte."), "%s: el aviso debe decir qué cambió (%s)" % [nombre, aviso])
	else:
		_check(aviso.begins_with("El juego se actualizó") and not aviso.contains("elección"), "%s: sin elección fijada el aviso es el de siempre (%s)" % [nombre, aviso])
	var huella := m.estado.calcular_huella()
	await _cerrar(main)
	# 3) el guardado migrado se abre después como uno normal, sin migrar de nuevo, y da la misma partida
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://guardado_version_anterior.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://guardado.cache"))  # sin instantánea: se reproduce el historial (con «fijar»)
	var main2 := await _abrir()
	var m2: MotorTurno = main2.motor
	_check(m2 != null and m2.estado.calcular_huella() == huella, "%s: al volver a abrirlo debe dar exactamente la misma partida" % nombre)
	_check(not FileAccess.file_exists("user://guardado_version_anterior.json"), "%s: la segunda apertura no debe migrar otra vez" % nombre)
	if m2 != null and MotorTurno.ETAPAS_JUEGO.has(m2.estado.etapa):  # y se puede seguir jugando
		m2.terminar_turno()
		_check(m2.estado.turno_actual == semana + 1 and m2.estado.etapa == etapa, "%s: la semana siguiente debe avanzar normal" % nombre)
	await _cerrar(main2)
	print("%s: %s, semana %d; aviso: %s" % [nombre, etapa, semana, aviso])


func _avisos() -> void:
	## 4) el texto, en los dos idiomas.
	var es := MigracionGuardado.aviso(152, 14, 1, 11)
	_check(es == "El juego se actualizó y tu partida sigue: se mantuvo el resultado de tu elección y sigues gobernando (semana 11). Con el contenido nuevo, la elección presidencial habría salido distinta. 14 de tus 152 decisiones ya no aplican con el contenido nuevo y quedaron fuera. Tu archivo anterior quedó guardado aparte.", "aviso en español: " + es)
	_check(MigracionGuardado.aviso(40, 0, 1, 0) == "El juego se actualizó y tu partida sigue: se mantuvo el resultado de tu elección. Con el contenido nuevo, la elección presidencial habría salido distinta. Tu archivo anterior quedó guardado aparte.", "aviso sin gobierno ni pérdidas")
	TranslationServer.set_locale("en")
	var en := MigracionGuardado.aviso(152, 14, 1, 11)
	_check(en == "The game was updated and your save carries on: your election result was kept and you are still in government (week 11). With the new content, the presidential election would have turned out differently. 14 of your 152 decisions no longer apply with the new content and were left out. Your previous file was saved separately.", "aviso en inglés: " + en)
	_check(MigracionGuardado.aviso(40, 0, 1, 0).begins_with("The game was updated and your save carries on: your election result was kept."), "aviso en inglés sin gobierno")
	TranslationServer.set_locale("es")


func _deduccion() -> void:
	## 5) resultado original de cada elección según lo que vino después en el guardado viejo.
	var c := func(n: int) -> Array:
		var r: Array = []
		for _i in range(n):
			r.append({"tipo": "cerrar"})
		return r
	var el := {"tipo": "eleccion"}
	var gob: Array = [el] + c.call(10)
	_check(Partida._elecciones_originales(gob, 4) == {0: "electo"}, "diez cierres tras votar = electo")
	_check(Partida._elecciones_originales([el, {"tipo": "meta"}], 4) == {0: "electo"}, "una meta (solo gobernando) = electo")
	_check(Partida._elecciones_originales([el] + c.call(2), 4).is_empty(), "dos cierres sin otra pista: no se fija (podía ser segunda vuelta)")
	_check(Partida._elecciones_originales([el], 4).is_empty(), "guardado justo al votar: no se fija")
	_check(Partida._elecciones_originales([el] + c.call(4) + [el] + c.call(1), 4) == {0: "balotaje", 5: "electo"}, "segunda vuelta y luego electo")
	_check(Partida._elecciones_originales([el] + c.call(4) + [el], 4) == {0: "balotaje"}, "segunda vuelta perdida o recién votada: solo la primera se fija")
	_check(Partida._elecciones_originales(gob + [{"tipo": "continuar"}] + c.call(9) + [el] + c.call(9), 4) == {0: "electo", 21: "electo"}, "dos campañas separadas por «continuar»")
	# revisión del 29-dic: derrota, acciones que en 0.9.5 solo existían gobernando y la segunda vuelta en curso
	var cont := {"tipo": "continuar"}
	_check(Partida._elecciones_originales([el, cont] + c.call(3), 4) == {0: "derrota"}, "votar y «continuar» sin cierres = derrota (sigue en la oposición)")
	_check(Partida._elecciones_originales([el] + c.call(4) + [el, cont], 4) == {0: "balotaje", 5: "derrota"}, "segunda vuelta perdida y «continuar» = derrota")
	for t in ["adp", "bala", "presupuesto", "ley_presupuestos"]:
		_check(Partida._elecciones_originales([el, {"tipo": t}], 4) == {0: "electo"}, "«%s» (solo gobernando en 0.9.5) = electo" % t)
	_check(Partida._elecciones_originales([el, {"tipo": "camp"}] + c.call(2), 4) == {0: "balotaje"}, "«camp» tras votar = segunda vuelta en curso")


func _fijar() -> void:
	## 6) EleccionFijada: la derrota también se conserva; sin `fijar` no cambia nada.
	_check(EleccionFijada.resolver("derrota", 1, true, false) == [false, false, true], "fijar derrota sobre un triunfo nuevo")
	_check(EleccionFijada.resolver("derrota", 2, true, false) == [false, false, true], "fijar derrota en segunda vuelta")
	_check(EleccionFijada.resolver("derrota", 1, false, true) == [false, false, true], "fijar derrota sobre una segunda vuelta nueva")
	_check(EleccionFijada.resolver("derrota", 1, false, false) == [false, false, false], "derrota que igual salió: no se marca")
	_check(EleccionFijada.resolver("electo", 1, false, false) == [true, false, true], "fijar electo")
	_check(EleccionFijada.resolver("balotaje", 2, false, false) == [false, false, false], "balotaje en segunda vuelta no aplica")
	_check(EleccionFijada.resolver("", 1, true, false) == [true, false, false], "sin fijar: lo votado")
	_check(EleccionFijada.nota({"fijada": true}) == EleccionFijada.NOTA and EleccionFijada.nota({}) == "", "nota del hito")
	TranslationServer.set_locale("en")
	_check(TranslationServer.translate(EleccionFijada.NOTA) == "(result kept from your previous version)", "nota del hito en inglés")
	TranslationServer.set_locale("es")


func _derrota_sintetica() -> void:
	## 7) Una carrera de 0.9.5 que perdió y siguió en la oposición: el guardado A con la elección como derrota (entrada «continuar»
	## inmediata). Con los datos nuevos esa elección se gana; al migrar debe seguir perdida (sin semanas de oposición jugadas como gobierno).
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "A_rapida_gobierno30.json"))
	var ents: Array = g["entradas"]
	var iv := -1
	for i in range(ents.size()):
		if String(ents[i]["tipo"]) == "eleccion":
			iv = i
			break
	_check(iv >= 0, "A debe tener una elección")
	if iv < 0:
		return
	g["entradas"] = ents.slice(0, iv + 1) + [{"tipo": "continuar", "fecha": true}]
	_check(Partida._elecciones_originales(g["entradas"], 4) == {iv: "derrota"}, "la deducción da derrota en el guardado sintético")
	var datos := Datos.cargar_todo()
	var r := Partida.migrar(datos, g)
	_check(not r.is_empty(), "el guardado sintético debe migrar")
	if r.is_empty():
		return
	var m: MotorTurno = r["motor"]
	_check(m.estado.etapa != "gobierno" and int(r["fijadas"]) == 1, "la derrota se conserva: no gobierna (etapa %s, fijadas %d)" % [m.estado.etapa, int(r["fijadas"])])
	var fj := ""
	for e in m.estado.entradas:
		fj = String(e.get("fijar", fj)) if String(e["tipo"]) == "eleccion" else fj
	_check(fj == "derrota", "la entrada guarda fijar = derrota (%s)" % fj)
	var nota := ""
	for h in m.mandato.hitos(100):
		nota = String(h["nota"]) if String(h["nota"]) != "" else nota
	_check(nota == EleccionFijada.NOTA, "el hito de la elección lleva la nota del resultado conservado")
	m.cerrar()


func _correr() -> void:
	var respaldo := {}
	for a in ARCHIVOS:
		if FileAccess.file_exists("user://" + a):
			respaldo[a] = FileAccess.get_file_as_bytes("user://" + a)
	TranslationServer.set_locale("es")
	_deduccion()
	_fijar()
	_derrota_sintetica()
	_avisos()
	for nombre in CASOS:
		await _caso(nombre, CASOS[nombre])
	_borrar()
	for a in respaldo:
		var fa := FileAccess.open("user://" + a, FileAccess.WRITE)
		fa.store_buffer(respaldo[a])
		fa.close()
	print("test_guardados_095: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
