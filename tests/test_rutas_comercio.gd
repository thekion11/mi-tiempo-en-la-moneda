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
	for idioma: String in ["es", "en"]:
		Idioma.aplicar(idioma)
		for tam: Vector2 in [Vector2(366, 420), Vector2(336, 330), Vector2(700, 520)]:
			_cruces(l, tam, "%s %s" % [idioma, tam])
	Idioma.aplicar("es")
	var v := AyudaV2.gobierno(datos, 7)
	v.estado.partido["escenario"] = {EscenarioCalendario.CAMPO: {"inicio": "1938-12-24"}}
	_check(EscenarioCalendario.otro_tiempo(v.estado.partido["escenario"]) and RutasComercio.de(v).is_empty(), "en otra época no hay cifras de hoy")
	print("RUTAS ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _cruces(l: Array[Dictionary], tam: Vector2, donde: String) -> void:
	## Ningún nombre pisa a otro ni queda cruzado por la línea de otro país.
	var cont := MapaContinente.new()
	cont.size = tam
	cont.cargar(PanelNacionCompleto.datos_sudamerica(), PanelNacionCompleto.datos_vecinos())
	root.add_child(cont)
	var r := cont._area()
	var f := Tema.fuente_texto(600)
	var ps := cont.punto_geo(float(MapaContinente.CAPITALES[0][1]), float(MapaContinente.CAPITALES[0][2]), r)
	var w := f.get_string_size("Santiago", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var santiago := Rect2(ps.x - 6.0 - w, ps.y - 5.5, w, 11.0)
	for x in l:
		var c := RutasComercio.caja_rotulo(cont, x, r, f)
		_check(not c.intersects(santiago), "%s: «%s» pisa a «Santiago»" % [donde, x["nombre"]])
		for y in l:
			if y["iso"] == x["iso"]:
				continue
			_check(not c.intersects(RutasComercio.caja_rotulo(cont, y, r, f)), "%s: «%s» pisa a «%s»" % [donde, x["nombre"], y["nombre"]])
			var pts := RutasComercio.curva(cont, y, r)
			var cruza := false
			for i in range(1, pts.size()):
				for k in 5:
					cruza = cruza or c.has_point(pts[i - 1].lerp(pts[i], float(k) / 4.0))
			_check(not cruza, "%s: la línea de %s cruza el nombre de %s" % [donde, y["nombre"], x["nombre"]])
	cont.free()
