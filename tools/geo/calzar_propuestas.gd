extends SceneTree
## Dibuja las variantes del Comité con el mismo motor de las líneas propias (LineasLibres) y las hace calzar con la red real: el recorrido va por
## las calles sin volver sobre sus pasos, con las curvas de su tipo, y donde pasa junto a una línea sin combinar corre hasta ahí la estación más
## cercana o agrega una. Parte de las `estaciones` de data/propuestas.json y escribe `estaciones` y `trazado`; costos, plazos y efectos no se tocan.
## Uso: godot --headless --path . -s tools/geo/calzar_propuestas.gd [-- escribir]

const COMBINA := 296.0  # la regla es 300 (lineas_libres.json › combina_m); se deja holgura por el redondeo
const MUEVE := [900.0, 1600.0]  # hasta aquí se corre una estación sin pensarlo; hasta la segunda, solo si no se puede agregar otra
const PESO_LEJOS := 1000.0
const SEPARA := {"metro": 600.0, "viaducto": 600.0, "tren": 600.0, "tranvia": 400.0, "buses": 400.0}
const DESVIO := 0.7  # km de más que se aceptan por llegar a una combinación
const MAX_ESTACIONES := 7  # tope de validate_data.py
const PESO_AGREGA := 250.0  # correr sale mejor que agregar, si da casi lo mismo

var _m: MotorTurno
var _an: AnalisisLinea
var _red: Dictionary


func _init() -> void:
	var datos := Datos.cargar_todo()
	_m = Partida.crear(datos, 7, GeneradorPartido.construir_partido("P", "P", "metropolitana", [], datos["ideologia"]))
	_an = _m.mod.lineas.mapa()
	_red = _an.red([])
	var props: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/propuestas.json"))
	for p in props:
		for v in p["variantes"]:
			var modo := _m.mod.lineas.modo_comite(String(p["id"]), String(v["id"]))
			var antes: Array = (v["estaciones"] as Array).duplicate()
			var a0 := _an.analizar(_pts(antes), modo, _red)
			var hecho: Array[String] = []
			var est := _calzar(antes, modo, hecho)
			var a := _an.analizar(_pts(est), modo, _red)
			print("| %s %s | %s → %s | %d → %d | %s | %s | %s | %s | %s | %s |" % [p["titulo"], v["id"], Tema.dec(_km(v["trazado"]), 1), Tema.dec(a["km"], 1), antes.size(), est.size(), ", ".join(a0["lineas"]), ", ".join(a["lineas"]),
					"; ".join(hecho) if not hecho.is_empty() else "solo el recorrido", _pct(a, a0, "costo"), Tema.dec_signo(float(a["plazo"]) - float(a0["plazo"]), 1), _pct(a, a0, "viajes")])
			for x in a["pierde"]:
				print("    sin combinar con ", x["l"], " en ", x["n"], " (el recorrido pasa a ", roundi(x["m"]), " m)")
			if est != antes and not v.has("estaciones_antes"):
				v["estaciones_antes"] = antes  # las partidas guardadas con esas estaciones las necesitan (LineasJugador)
			v["estaciones"] = est
			v["trazado"] = _m.mod.lineas.trazado_comite(String(p["id"]), String(v["id"]), est)
	if "escribir" in OS.get_cmdline_user_args():
		var f := FileAccess.open("res://data/propuestas.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(_enteros(props), " ", false))
	quit()


func _enteros(x: Variant) -> Variant:
	## JSON lee todo número con decimales: los enteros vuelven a escribirse como enteros, para no tocar el resto del archivo.
	if x is Array:
		return (x as Array).map(_enteros)
	if x is Dictionary:
		var r := {}
		for k in x:
			r[k] = _enteros(x[k])
		return r
	return int(x) if x is float and x == floorf(x) else x


func _pct(a: Dictionary, b: Dictionary, k: String) -> String:
	return "%s %%" % Tema.dec_signo((float(a[k]) / float(b[k]) - 1.0) * 100.0, 0)


func _km(tz: Array) -> float:
	var s := 0.0
	for i in range(1, tz.size()):
		s += _an.metros(Vector2(tz[i][0], tz[i][1]), Vector2(tz[i - 1][0], tz[i - 1][1])) / 1000.0
	return s


func _pts(ids: Array) -> PackedVector2Array:
	return PackedVector2Array(ids.map(func(n: String) -> Vector2: return _m.grafo.pos[n]))


func _calzar(est: Array, modo: String, hecho: Array[String]) -> Array:
	## De a un cambio, el que combina con menos rodeo. Correr va antes que agregar cuando se acerca el tope de estaciones.
	while true:
		var a := _an.analizar(_pts(est), modo, _red)
		var mejor := {}
		for falta in a["pierde"]:
			var x := _mejor(est, modo, a, falta)
			if not x.is_empty() and (mejor.is_empty() or float(x["nota"]) < float(mejor["nota"])):
				mejor = x
				mejor["falta"] = falta
		if mejor.is_empty():
			return est
		est = mejor["est"]
		hecho.append(("corre una a %s (%s)" if mejor["corre"] else "agrega %s (%s)") % [mejor["falta"]["n"], ", ".join(mejor["falta"]["l"])])
	return est


func _mejor(est: Array, modo: String, a: Dictionary, falta: Dictionary) -> Dictionary:
	var mejor := {}
	for n in _m.grafo.pos:
		var d := _an.metros(_m.grafo.pos[n], falta["p"])
		if d > COMBINA or est.has(n):
			continue
		var pruebas: Array = []
		for i in range(1, est.size() - 1):  # los terminales no se corren
			var lejos := _an.metros(_m.grafo.pos[est[i]], falta["p"])
			if lejos <= float(MUEVE[1]):
				var x := est.duplicate()
				x[i] = n
				pruebas.append([x, true, 0.0 if lejos <= float(MUEVE[0]) else PESO_LEJOS])
		var y := est.duplicate()
		y.insert(int(falta["tramo"]) + 1, n)
		if y.size() <= MAX_ESTACIONES:
			pruebas.append([y, false, PESO_AGREGA])
		for t in pruebas:
			var ps := _pts(t[0])
			var bien := true
			for i in range(1, ps.size()):
				bien = bien and _an.metros(ps[i], ps[i - 1]) >= float(SEPARA[modo])
			if not bien:
				continue
			var b := _an.analizar(ps, modo, _red)
			for id in (a["lineas"] as Array) + (falta["l"] as Array):
				bien = bien and (b["lineas"] as Array).has(id)
			var mas := float(b["km"]) - float(a["km"])
			if not bien or int(b["vuelta"]) >= 0 or mas > DESVIO:
				continue
			var nota := maxf(0.0, mas) * 1000.0 + d + float(t[2])
			if mejor.is_empty() or nota < float(mejor["nota"]):
				mejor = {"est": t[0], "corre": t[1], "nota": nota}
	return mejor
