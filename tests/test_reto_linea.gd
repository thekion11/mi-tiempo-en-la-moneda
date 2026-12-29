extends SceneTree
## Reto semanal de transporte (n.º 41, 29-dic-2026): igual para todos cada semana, siempre posible, no toca la partida y guarda tu marca.

var _fallos := 0
var _datos: Dictionary


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO RETO LINEA: ", m)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Tutorial.marcar_visto()
	RegistroReto.ruta = "user://retos_prueba.json"
	_datos = Datos.cargar_todo()
	_semanas()
	_revisar()
	_registro()
	await _pantalla()
	await _ficha()
	if _fallos == 0:
		print("RETO LINEA OK")
	quit(0 if _fallos == 0 else 1)


func _semanas() -> void:
	var m := PantallaReto.ciudad(_datos)
	var l := m.mod.lineas
	for c in RetoLinea.centros(l.mapa()):
		_check(l.mapa().comuna_en(c["p"]) == int(c["i"]) or float(c["hab"]) <= 0.0, "el centro de %s está en %s" % [c["n"], c["n"]])
	var vistos := {}
	for w in ["2026-W53", "2027-W01", "2027-W02", "2027-W03", "2027-W10"]:
		var r := RetoLinea.de_semana(w, l)
		_check(float(r["meta"]) > 0.0 and String(r["a"]["n"]) != String(r["b"]["n"]) and float(r["tope"]) > 0.0, "%s se puede cumplir" % w)
		vistos["%s-%s" % [r["a"]["n"], r["b"]["n"]]] = true
	_check(vistos.size() >= 4, "las parejas cambian de una semana a otra (%s)" % [vistos.keys()])
	_check(RetoLinea.de_semana("2027-W03", l) == RetoLinea.de_semana("2027-W03", l), "la misma semana da el mismo reto")
	LiberarMotor.liberar(m)


static func _recta(r: Dictionary, n: int) -> PackedVector2Array:
	var est := PackedVector2Array()
	for i in range(n):
		est.append((r["a"]["p"] as Vector2).lerp(r["b"]["p"], float(i) / (n - 1)))
	return est


func _revisar() -> void:
	var m := PantallaReto.ciudad(_datos)
	var l := m.mod.lineas
	var r := RetoLinea.de_semana("2027-W04", l)  # solo por la calle
	var est := _recta(r, 8)
	var bien := l.estudiar({"modo": "buses", "est": est})
	_check(bool(RetoLinea.revisar(l, r, est, bien)["ok"]), "de una comuna a la otra cumple")
	var al_reves := est.duplicate()
	al_reves.reverse()
	_check(bool(RetoLinea.revisar(l, r, al_reves, l.estudiar({"modo": "buses", "est": al_reves}))["ok"]), "y al revés también")
	_check(RetoLinea.revisar(l, r, est, l.estudiar({"modo": "metro", "est": est}))["razon"] == "reto_tipo", "con un tipo que no se permite, no")
	_check(RetoLinea.revisar(l, r, _recta(r, 2), l.estudiar({"modo": "buses", "est": _recta(r, 2)}))["razon"] == "linea_pocas_estaciones", "dos estaciones no bastan, como en la partida")
	var corta := est.slice(0, 4)
	var falta := RetoLinea.revisar(l, r, corta, l.estudiar({"modo": "buses", "est": corta}))
	_check(falta["razon"] == "reto_llega" and falta["comuna"] == r["b"]["n"], "si no llega, dice a dónde falta (%s)" % falta)
	var cara := bien.duplicate()
	cara["costo"] = float(r["tope"]) + 5.0
	_check(RetoLinea.revisar(l, r, est, cara)["razon"] == "reto_caro", "si se pasa del presupuesto, lo dice")
	var meta := float(r["meta"])
	_check([RetoLinea.estrellas(l, r, meta * 0.5), RetoLinea.estrellas(l, r, meta), RetoLinea.estrellas(l, r, meta * 1.14), RetoLinea.estrellas(l, r, meta * 1.16)] == [1, 2, 2, 3], "una, dos y tres estrellas")
	LiberarMotor.liberar(m)


func _registro() -> void:
	_check(RegistroReto.anotar("2027-W01", {"viajes": 9000.0, "costo": 100.0, "modo": "buses"}, 1), "la primera es tu marca")
	_check(not RegistroReto.anotar("2027-W01", {"viajes": 8000.0, "costo": 100.0, "modo": "buses"}, 1) and int(RegistroReto.de("2027-W01")["viajes"]) == 9000, "una peor no la baja")
	RegistroReto.guardar_plan("2027-W01", "buses", PackedVector2Array([Vector2(0.2, 0.3), Vector2(0.4, 0.5)]))
	_check((RegistroReto.plan("2027-W01")["est"] as PackedVector2Array).size() == 2 and int(RegistroReto.de("2027-W01")["viajes"]) == 9000, "guarda el trazado sin perder la marca")
	for malo in ["{", "[]", "{\"2027-W01\": {\"plan\": {\"modo\": 3, \"est\": [[1]]}, \"viajes\": \"x\"}}", "{\"2027-W01\": {\"viajes\": 1e300, \"estrellas\": 9}}", "{\"2027-W01\": {\"viajes\": -5, \"estrellas\": 1}}", "{\"2027-W01\": 4}"]:
		var f := FileAccess.open(RegistroReto.ruta, FileAccess.WRITE)
		f.store_string(malo)
		f.close()
		_check(RegistroReto.plan("2027-W01").is_empty() and not RegistroReto.de("2027-W01").has("viajes"), "un archivo dañado no rompe nada: %s" % malo)


func _pantalla() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RegistroReto.ruta))
	var p := PantallaReto.crear_reto(_datos, "2027-W04")
	root.add_child(p)
	await process_frame
	p.modo = "buses"
	p._ir_a("traza")
	_check(p.por_que_no() == "" or p.estudio.is_empty(), "sin estaciones no reclama")
	p.mapa.aplicar(_recta(p.reto, 2))
	await process_frame
	_check(p.por_que_no() != "" and not p.mesa.boton.disabled == false, "con dos estaciones no se entrega y dice por qué (%s)" % p.por_que_no())
	p._presentar()
	_check(p.find_child("HojaReto", true, false) == null, "ni aunque se intente")
	p.mapa.aplicar(_recta(p.reto, 5).slice(0, 3))
	await process_frame
	_check(p.por_que_no().contains(String(p.reto["b"]["n"])), "si no llega, nombra la comuna que falta (%s)" % p.por_que_no())
	p.mapa.aplicar(_recta(p.reto, 8))
	await process_frame
	_check(bool(p.juicio["ok"]) and p.por_que_no() == "", "la línea cumple (%s)" % p.juicio)
	var av := HojaReto.avance(p)
	_check(av.find_children("*", "Label", true, false).any(func(x: Label) -> bool: return x.text == Tema.miles(PantallaReto._redondo(p.estudio["viajes"]))), "en el computador, la carta de avance dice los viajes")
	av.free()
	p._presentar()
	await process_frame
	var h := p.find_child("HojaReto", true, false)
	_check(h != null and h.find_child("CopiarReto", true, false) != null and int(RegistroReto.de("2027-W04")["intentos"]) == 1, "se entrega y queda anotada")
	_check(HojaReto.texto(p.reto, p.estudio, 1, p.l.cfg()).contains("2027-W04"), "el resultado se puede copiar")
	p.seguir_trazando()
	_check(p.find_child("HojaReto", true, false) == null and p.mesa.visible, "se puede mejorar")
	p._presentar()
	p._atras()
	_check(p.find_child("HojaReto", true, false) == null, "atrás cierra el resultado y deja el mapa")
	p.queue_free()  # sin pasar por «Salir»: la ventana cambió de forma o el sistema la cerró
	await process_frame
	var otra := PantallaReto.crear_reto(_datos, "2027-W04")
	root.add_child(otra)
	await process_frame
	_check(otra.mapa.est.size() == 8 and otra.modo == "buses", "al volver sigue donde la dejaste")
	otra._salir()
	await process_frame


func _ficha() -> void:
	var antes := JSON.stringify(Datos.cargar_todo()["leyes"]).hash()
	_check(JSON.stringify(_datos["leyes"]).hash() == antes, "el reto comparte las leyes sin tocarlas")
	FichaReto._hechos.clear()
	var corta := FichaReto.crear(_datos, "2027-W05")
	root.add_child(corta)
	await process_frame
	await process_frame
	corta.queue_free()  # se cierra antes de terminar de armarse
	await process_frame
	_check(not FichaReto._hechos.has("2027-W05"), "cerrarla a medias no deja un reto a medias")
	var des := PantallaDesafio.new()
	des.datos = _datos
	root.add_child(des)
	var b: Node = null
	for _i in range(600):
		await process_frame
		b = des.find_child("JugarReto", true, false)
		if b != null:
			break
	_check(b != null, "la carta del reto se arma sola en «Desafío de la semana»")
	if b != null:
		(b as Button).pressed.emit()
		await process_frame
		_check(des.find_child("PantallaReto", true, false) != null, "y abre el mapa")
	des.queue_free()
	await process_frame
