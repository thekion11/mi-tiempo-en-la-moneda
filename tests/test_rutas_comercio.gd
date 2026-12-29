extends SceneTree
## Rutas de exportación y relieve del mapa del continente (RutasComercio, registro de pendientes n.º 63): datos coherentes, el color sigue a
## la tensión del acuerdo, nada en otra época y todo cabe en el mapa.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_c.call_deferred()


func _c() -> void:
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 7)
	var l := RutasComercio.de(m)
	var suma := 0.0
	var antes := INF
	for x in l:
		suma += float(x["parte"])
		_check(not m.mod.acuerdos.acuerdo(String(x["acuerdo"])).is_empty(), "%s tiene acuerdo" % x["nombre"])
		_check(m.mod.acuerdos.acuerdo(String(x["acuerdo"]))["socios"].has(x["iso"]), "%s es socio de ese acuerdo" % x["nombre"])
		_check(String(x["estado"]) == "", "sin tensión, la línea es la normal")
		antes = minf(antes, float(x["parte"]))
	_check(l.size() == 9 and suma > 70.0 and suma < 100.0 and antes > 0.0, "nueve destinos suman %.1f %%" % suma)
	SuspensionAcuerdos._poner(m.mod.acuerdos, "china", {"f": "suspendido", "t": 1, "propia": false})
	SuspensionAcuerdos._poner(m.mod.acuerdos, "japon", {"f": "aviso", "t": 1, "propia": false})
	l = RutasComercio.de(m)
	_check(RutasComercio.color(String(l[0]["estado"])) == Tema.ROJO and RutasComercio.color(String(l[2]["estado"])) == Tema.ORO, "la línea cambia con el acuerdo")
	var cont := MapaContinente.new()
	cont.size = Vector2(366, 420)
	cont.rutas = l
	cont.cargar(PanelNacionCompleto.datos_sudamerica(), PanelNacionCompleto.datos_vecinos())
	root.add_child(cont)
	await process_frame
	var r := cont._area()
	for x in l:
		for p: Array in x["trazo"]:
			_check(r.grow(8.0).has_point(cont.punto_geo(float(p[0]), float(p[1]), r)), "la ruta a %s no se sale del mapa" % x["nombre"])
	_check(cont._relieve != null and absf(cont._relieve.get_size().aspect() - float(cont._geo["ancho_rel"])) < 0.01, "el relieve calza con el mapa")
	cont.free()
	var v := AyudaV2.gobierno(datos, 7)
	v.estado.partido["escenario"] = {EscenarioCalendario.CAMPO: {"inicio": "1938-12-24"}}
	_check(EscenarioCalendario.otro_tiempo(v.estado.partido["escenario"]) and RutasComercio.de(v).is_empty(), "en otra época no hay cifras de hoy")
	print("RUTAS ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
