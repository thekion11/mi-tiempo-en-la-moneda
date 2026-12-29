extends SceneTree
## Carpetas de indulto que el fin del gobierno deja a medias (registro de la semana del 29-dic, punto 48; docs/DECISIONES.md §IN): si el
## gobierno termina antes de que llegue el epílogo, el informe final lo cuenta (sin aplicar sus efectos); también el caso que iba a volver a tu
## escritorio y la carpeta que seguía sin respuesta. Sin nada pendiente, la sección no aparece.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO INDULTO FIN: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _textos(raiz: Node) -> String:
	var r := PackedStringArray()
	for n in raiz.find_children("*", "Label", true, false):
		r.append((n as Label).text)
	return "\n".join(r)


func _forzar(m: MotorTurno, id: String) -> void:
	m.mod.indultos._abrir(m, m.mod.indultos.estado(), id, false, m.eventos.semana_abs())


func _fin(m: MotorTurno, datos: Dictionary) -> PantallaFin:
	m.estado.etapa = "crisis"  # el gobierno cae antes de tiempo
	var f := PantallaFin.new()
	f.motor = m
	f.datos = datos
	root.add_child(f)
	return f


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var casos: Dictionary = datos["leyes"]["indultos"]["casos"]
	var m := AyudaV2.gobierno(datos, 7, [])
	m.terminar_turno()
	var i := m.mod.indultos
	i.estado()["prox"] = 9999
	_forzar(m, "puerta_del_patio")
	i.decidir(0)  # el epílogo llega en 8 semanas
	_forzar(m, "agua_de_arriba")
	i.decidir(1)  # la segunda carpeta volvería en 5 semanas
	_forzar(m, "cuatro_segundos")  # y esta queda en el escritorio
	var pend: Array[Dictionary] = i.sin_cerrar()
	_check(pend.size() == 3, "tres cosas a medias: %d" % pend.size())
	var tipos: Array = pend.map(func(x: Dictionary) -> String: return String(x["tipo"]))
	_check(tipos == ["epilogo", "vuelve", "escritorio"], "tipos: %s" % str(tipos))
	var despues := String(casos["puerta_del_patio"]["opciones"][0]["despues"])
	_check(not pend.is_empty() and String(pend[0]["texto"]) == despues, "el epílogo pendiente se cuenta entero")
	var antes := m.estado.ind("cohesion")
	var f := _fin(m, datos)
	await process_frame
	var t := _textos(f)
	_check(t.contains(Idioma.t("Indultos que quedaron a medias")), "el informe final tiene la sección")
	_check(t.contains(Idioma.t(despues)), "el informe final cuenta el epílogo que no alcanzó a llegar")
	_check(t.contains(Idioma.t(String(casos["agua_de_arriba"]["titulo"]))) and t.contains(Idioma.t(String(casos["cuatro_segundos"]["titulo"]))), "nombra el caso que iba a volver y la carpeta sin respuesta")
	_check(is_equal_approx(m.estado.ind("cohesion"), antes), "contarlo no aplica los efectos del epílogo")
	f.queue_free()
	await process_frame
	LiberarMotor.liberar(m)
	var m2 := AyudaV2.gobierno(datos, 8, [])  # sin carpetas a medias: no hay sección
	m2.terminar_turno()
	m2.mod.indultos.estado()["prox"] = 9999
	_check(m2.mod.indultos.sin_cerrar().is_empty(), "sin carpetas, nada a medias")
	var f2 := _fin(m2, datos)
	await process_frame
	_check(not _textos(f2).contains(Idioma.t("Indultos que quedaron a medias")), "sin nada a medias, no hay sección")
	f2.queue_free()
	await process_frame
	LiberarMotor.liberar(m2)
	print("test_indulto_fin: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
