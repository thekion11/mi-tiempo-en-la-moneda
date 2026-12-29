extends SceneTree
## PR-11 (U9): recuerdo opcional de otro gobierno al empezar una partida nueva. Sin recuerdo nada cambia; con uno, la aprobación inicial
## sube lo que dicen los datos, una sola vez; el guardado se rehace igual; los valores raros se descartan; el desafío, la historia, los
## escenarios y la Carrera no lo usan; y la fila solo aparece si este aparato tiene gobiernos terminados.

const TMP := "user://prueba_recuerdo_"

var _fallos := 0
var datos: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO RECUERDO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partido(extra: Dictionary = {}) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var p := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	return Partida.partido_nuevo(p.merged(extra), datos["leyes"])


func _aprobacion(partido: Dictionary) -> float:
	var m := Partida.crear(datos, 77, partido)
	var a := m.estado.ind("aprobacion")
	m.cerrar()
	return a


func _correr() -> void:
	datos = Datos.cargar_todo()
	Coleccion.prefijo = TMP
	_borrar()
	_efecto()
	_guardado()
	_raros()
	_ajenas()
	_ficha()
	_pantalla()
	_borrar()
	Coleccion.prefijo = "user://"
	print("RECUERDO LEGADO: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _borrar() -> void:
	if FileAccess.file_exists(Coleccion.ruta()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))


func _efecto() -> void:
	var leyes: Dictionary = datos["leyes"]
	var bonos: Dictionary = leyes["recuerdo_legado"]["bono"]
	var base := _aprobacion(_partido())
	for t in leyes["legado_carrera"]["tramos"]:
		var id := String(t["id"])
		_check(bonos.has(id) and float(bonos[id]) > 0.0 and float(bonos[id]) <= 1.5, "el bono de «%s» existe y es chico" % id)
		var con := _aprobacion(_partido({"recuerdo": {"nombre": "Alguien", "tramo": id}}))
		_check(con - base > 0.0 and absf(con - base - float(bonos[id])) < 0.05, "«%s» suma %.2f al empezar (sumó %.2f)" % [id, float(bonos[id]), con - base])
	_check(not bonos.has("caido") and RecuerdoLegado.bono_tramo("caido", leyes) == 0.0, "un gobierno caído no se ofrece ni suma")
	# Una sola vez: la base del partido, de la que parten las campañas siguientes, queda igual.
	var p := _partido({"recuerdo": {"nombre": "Alguien", "tramo": "recordado"}})
	_check(p["indicadores_iniciales"] == _partido()["indicadores_iniciales"], "la base del partido no cambia")
	var fin := {}
	for caso in [["sin", _partido()], ["con", p]]:
		var m := Partida.crear(datos, 61, caso[1])
		m.estado.indicadores["aprobacion"] = 50.0
		m.estado.etapa = "oposicion"
		m.mandato.cerrar_oposicion()
		fin[caso[0]] = m.estado.ind("aprobacion")
		m.cerrar()
	_check(is_equal_approx(float(fin["sin"]), float(fin["con"])), "la segunda campaña no lo suma")


func _guardado() -> void:
	# Sin la clave, la misma huella que un partido que nunca la conoció; con ella, el guardado y la instantánea dan la misma partida.
	var h: Array[String] = []
	for extra in [{}, {"recuerdo": {"nombre": "María Ñancupil", "tramo": "recordado"}}]:
		var m := Partida.crear(datos, 9, _partido(extra))
		for _i in range(12):
			m.terminar_turno()
			if m.estado.etapa == "previa" and m.estado.turno_actual == 2:
				m.mod.previa.inscribir_todas()
		h.append(m.estado.calcular_huella())
		var g: Dictionary = JSON.parse_string(JSON.stringify({"version": ValidarGuardado.VERSION, "huella_datos": "x", "semilla": 9, "partido": m.estado.partido, "entradas": m.estado.entradas}))
		_check(ValidarGuardado.guardado_valido(g), "el guardado vale")
		var r := Partida.reproducir(datos, g)
		_check(r != null and r.estado.calcular_huella() == h[-1], "se rehace igual (%s)" % str(extra))
		_check(m.estado.partido.has("recuerdo") == extra.has("recuerdo"), "la clave viaja solo si se eligió")
		var foto := Instantanea.leer(Instantanea.tomar(m, "x", "y"))
		var s := Instantanea.restaurar(datos, 9, foto)
		_check(s != null and s.estado.calcular_huella() == h[-1], "la instantánea también (%s)" % str(extra))
		for x in [m, r, s]:
			if x != null:
				x.cerrar()
	_check(h[0] != h[1], "con recuerdo la partida es otra")


func _raros() -> void:
	for raro in [null, 3, "texto", [], {}, {"nombre": "A"}, {"nombre": "A", "tramo": 2}, {"nombre": 1, "tramo": "correcto"}, {"nombre": "", "tramo": "correcto"},
			{"nombre": "x".repeat(500), "tramo": "correcto"}, {"nombre": "A\nB", "tramo": "correcto"}, {"nombre": "A", "tramo": "t".repeat(500)}, {"nombre": "A", "tramo": "correcto", "bono": 90}]:
		var p := _partido()
		p["recuerdo"] = raro
		_check(not ValidarGuardado.partido_valido(p), "se descarta %s" % str(raro).left(60))
		_check(RecuerdoLegado.bono(p, datos["leyes"]) == 0.0, "y no suma %s" % str(raro).left(60))
	var q := _partido({"recuerdo": {"nombre": "A", "tramo": "inventado"}})
	_check(ValidarGuardado.partido_valido(q) and is_equal_approx(_aprobacion(q), _aprobacion(_partido())), "un tramo desconocido no suma nada")
	# Lo anotado en el aparato también puede venir dañado.
	var buenos := RecuerdoLegado.ofrecidos([7, {}, {"nombre": "A", "tramo": "caido", "puntaje": 9, "clave": "1:1"}, {"nombre": "B", "tramo": "correcto", "puntaje": "x", "clave": "1:1"},
			{"nombre": "C", "tramo": "correcto", "puntaje": 1310.0, "clave": "2:1"}], datos["leyes"])
	_check(buenos.size() == 1 and buenos[0]["nombre"] == "C", "solo se ofrecen los que tienen forma: %s" % str(buenos))
	_check(RecuerdoLegado.ofrecidos("x", datos["leyes"]).is_empty(), "sin lista no hay qué ofrecer")


func _ajenas() -> void:
	var rec := {"nombre": "Alguien", "tramo": "recordado"}
	var leyes: Dictionary = datos["leyes"]
	for k in ["desafio", "historia", "escenario", "previo", "vida"]:
		_check(RecuerdoLegado.bono({"recuerdo": rec, k: {"id": "x"}}, leyes) == 0.0, "no vale con «%s»" % k)
	_check(RecuerdoLegado.bono({"recuerdo": rec, "escenario": null, "vida": {}}, leyes) > 0.0, "una clave vacía no cuenta")
	var clave := String(DesafioSemanal.semana_de_hoy()["clave"])
	var des := DesafioVerificar.partido_de_semana(clave, datos)
	_check(not des.has("recuerdo"), "el partido del desafío no lo trae")
	_check(is_equal_approx(_aprobacion(des), _aprobacion(des.merged({"recuerdo": rec}))), "y si viniera se ignora")
	_check(RecuerdoLegado.sin({"a": 1, "recuerdo": rec}) == {"a": 1}, "«como la última vez» no lo repite")


func _ficha() -> void:
	var tr: Array = datos["leyes"]["legado_carrera"]["tramos"]
	var leyes: Dictionary = datos["leyes"]
	var m := Partida.crear(datos, 5, _partido({"recuerdo": {"nombre": "Alguien", "tramo": "recordado"}}))
	var e := m.estado
	_check(RecuerdoLegado.ficha(m).is_empty(), "en plena partida no hay nada que anotar")
	e.resultado_final = {"puntaje": int(tr[1]["min_puntaje"])}
	e.etapa = "crisis"
	_check(RecuerdoLegado.ficha(m).is_empty(), "un gobierno caído no se anota")
	e.etapa = "fin_mandato"
	var f := RecuerdoLegado.ficha(m)
	_check(f.get("nombre") == "Partido Prueba" and f.get("tramo") == tr[1]["id"], "sin personaje va el nombre del partido: %s" % str(f))
	_check(f.get("tramo") == "correcto", "vale por su propio tramo, no por el recuerdo que traía")
	e.partido["personaje"] = {"nombre": "Rosa Maturana"}
	_check(RecuerdoLegado.ficha(m).get("nombre") == "Rosa Maturana", "con personaje, su nombre")
	for k in ["desafio", "historia", "escenario"]:
		e.partido[k] = {"id": "x"}
		_check(RecuerdoLegado.ficha(m).is_empty(), "no se anota un gobierno de «%s»" % k)
		e.partido.erase(k)
	e.partido["vida"] = {"habilidad": 1}
	_check(not RecuerdoLegado.ficha(m).is_empty(), "uno que viene de la Carrera sí")
	m.cerrar()
	# La lista guarda los tres mejores y el mismo gobierno entra una vez.
	var lista: Array = []
	for i in range(6):
		lista = Coleccion.con_gobierno(lista, {"nombre": "G%d" % i, "tramo": "correcto", "puntaje": 1300 + (i * 7) % 5, "clave": "%d:1" % i}, leyes)
		lista = Coleccion.con_gobierno(lista, {"nombre": "G%d" % i, "tramo": "correcto", "puntaje": 1300 + (i * 7) % 5, "clave": "%d:1" % i}, leyes)
	var sin_datos := leyes.duplicate()
	sin_datos.erase("recuerdo_legado")
	_check(Coleccion.con_gobierno(lista, {}, sin_datos) == lista and not lista.is_empty(), "terminar una partida con datos de antes no borra lo anotado")
	var of := RecuerdoLegado.ofrecidos(lista, leyes)
	_check(of.map(func(x: Dictionary) -> String: return x["nombre"]) == ["G2", "G4", "G1"], "los tres mejores: %s" % str(of))


func _pantalla_partido(ofrece: bool) -> PantallaPartido:
	var p := PantallaPartido.new()
	p.datos = datos
	p.con_recuerdo = ofrece
	for _i in p._preguntas():
		p._respuestas.append(_i["opciones"][1])
	p._paso = p._respuestas.size()
	root.add_child(p)
	return p


func _pantalla() -> void:
	var p := _pantalla_partido(true)
	_check(p.find_child("Recuerdo", true, false) == null, "sin gobiernos terminados la fila no aparece")
	p.free()
	var c := Coleccion.cargar()
	c["progreso"]["gobiernos"] = [{"nombre": "Rosa Maturana", "tramo": "recordado", "puntaje": 1600, "clave": "1:1"}]
	Coleccion.registrar("", [], "", c)
	p = _pantalla_partido(false)
	_check(p.find_child("Recuerdo", true, false) == null, "desde la Carrera la fila no aparece")
	p.free()
	p = _pantalla_partido(true)
	var op: OptionButton = p.find_child("Recuerdo", true, false)
	_check(op != null and op.item_count == 2 and op.selected == 0 and op.get_item_text(1).contains("Rosa Maturana"), "con uno aparece, en «Ninguno»")
	var salio: Array[Dictionary] = []
	p.fundado.connect(func(x: Dictionary) -> void: salio.append(x))
	p._fundar()
	op.select(1)
	op.item_selected.emit(1)
	_check((p.find_child("RecuerdoTexto", true, false) as Label).text.contains(Tema.dec(float(datos["leyes"]["recuerdo_legado"]["bono"]["recordado"]))), "la línea dice la cifra")
	p._fundar()
	_check(not salio[0].has("recuerdo") and salio[1]["recuerdo"] == {"nombre": "Rosa Maturana", "tramo": "recordado"}, "solo viaja si se elige")
	_check(ValidarGuardado.partido_valido(JSON.parse_string(JSON.stringify(salio[1]))), "y el partido vale")
	p.free()
	var m := Partida.crear(datos, 3, salio[1])
	_check(SelectorRecuerdo.linea_fin(m).contains("Rosa Maturana"), "la pantalla de fin lo menciona")
	m.cerrar()
