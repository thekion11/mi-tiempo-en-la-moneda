extends SceneTree
## Inauguración de una línea (RecorridoObra3D + RecorridoCapa): nada se traspasa en ningún cuadro. Recorre cada escena en
## vertical y en horizontal y falla si un letrero pisa otro letrero, una línea (nueva, previa del jugador o del Metro) o el aro
## de otra estación; si la línea nueva corre encima de otra fuera de una combinación; o si el tren se sale de su línea o pisa el
## aro de la última estación. Dueño, 27-dic-2026: «las cosas se traspasan» (quinta muestra).

const ESCENAS := ["piloto", "norte_a", "tren"]
const TAMANOS: Array[Vector2] = [Vector2(390, 844), Vector2(1280, 720)]
const CUADROS := 72
const HOLGURA_PX := 2.0

var _fallos := 0
var _mostrados := 0
var _escenas := 0


func _init() -> void:
	_correr.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		if _mostrados < 200:
			_mostrados += 1
			print("FALLO CHOQUES: ", msg)


func _correr() -> void:
	for tam in TAMANOS:
		for cual in ESCENAS:
			await _escena(cual, tam)
	_check(_escenas == ESCENAS.size() * TAMANOS.size(), "se revisaron %d de %d escenas" % [_escenas, ESCENAS.size() * TAMANOS.size()])
	print("CHOQUES RECORRIDO OK" if _fallos == 0 else "CHOQUES RECORRIDO: %d choques" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _escena(cual: String, tam: Vector2) -> void:
	var e := EscenasRecorrido.armar(cual)
	UrbanoBase.fecha_iso = String(e["fecha"])
	root.size = Vector2i(tam)
	var lienzo := Control.new()
	lienzo.size = tam
	root.add_child(lienzo)
	var mapa := RecorridoObra3D.new()
	mapa.size = tam
	lienzo.add_child(mapa)
	var capa := RecorridoCapa.new()
	_check(mapa != null and capa != null, "%s: no se pudo armar la escena (¿error de script?)" % cual)
	if mapa == null or capa == null:
		return
	capa.size = tam
	capa.mapa = mapa
	lienzo.add_child(capa)
	await process_frame
	var linea: Dictionary = e["linea"]
	mapa.poner_linea(linea, e["color"], linea["elevada"], e["previas"], {"subtitulo": linea["subtitulo"], "ficha": linea["ficha"],
			"banos": int(e["banos"]), "tipo": linea["tipo"]})
	var donde := "%s %dx%d" % [cual, int(tam.x), int(tam.y)]
	_sin_encimarse(mapa, donde)
	for i in range(CUADROS):
		var t := float(i) / float(CUADROS - 1)
		mapa.ir_a(t)
		capa.queue_redraw()
		await process_frame
		_cuadro(mapa, capa, "%s t=%.2f" % [donde, t])
		if t >= RecorridoObra3D.T_ENTRADA:
			_tren(mapa, "%s t=%.2f" % [donde, t])
	var paradas: Array[float] = mapa.get("_paradas")
	var vistas := 0
	for k in range(801):  # además, un cuadro en cada andén, con el tren detenido
		var u := float(k) / 800.0
		if vistas < paradas.size() and absf(RecorridoMarcha.cabeza(u, paradas) - paradas[vistas]) < 0.00001:
			mapa.ir_a(RecorridoObra3D.T_ENTRADA + u * (RecorridoObra3D.T_SALIDA - RecorridoObra3D.T_ENTRADA))
			_tren(mapa, "%s andén %d" % [donde, vistas])
			vistas += 1
	_check(vistas == paradas.size(), "%s: el tren no se detiene en cada andén (%d de %d)" % [donde, vistas, paradas.size()])
	_escenas += 1
	lienzo.queue_free()
	await process_frame


func _sin_encimarse(mapa: RecorridoObra3D, donde: String) -> void:
	## La línea nueva no corre sobre otra: fuera de una estación de combinación, separada al menos por medio ancho de cada una.
	var camino: Array = mapa.get("_camino")
	var otras := mapa.otras_lineas
	var g := mapa.grosor_final
	var minimo := (RecorridoMapa3D.ANCHO_NUEVA + RecorridoMapa3D.ANCHO_EXISTENTE) * 0.5 * g * 0.9
	var combinan: Array[Vector3] = []
	for r in mapa.rotulos:
		if r["tipo"] == "estacion" and not (r.get("combina", []) as Array).is_empty():
			combinan.append(r["p"])
	var seguidos := 0  # puntos seguidos (cada ~100 m) sobre otra línea
	var cruza := false  # la otra línea pasa de un lado al otro dentro del tramo: es un cruce, no correr encima
	var lado_previo := 0.0
	var peor := 0
	for k in range(0, camino.size(), 2):
		var p: Vector3 = camino[k]
		var t: Vector3 = camino[mini(k + 1, camino.size() - 1)] - camino[maxi(k - 1, 0)]
		var cerca_q := Vector3.INF
		if not combinan.any(func(c: Vector3) -> bool: return Vector2(c.x - p.x, c.z - p.z).length() < 1.6 * g):  # en una combinación se tocan
			var mejor := minimo
			for q in otras:
				var d := Vector2(q.x - p.x, q.z - p.z).length()
				if d < mejor:
					mejor = d
					cerca_q = q
		if cerca_q == Vector3.INF:
			if seguidos > (8 if cruza else 3):  # un cruce en ángulo bajo ocupa hasta ~800 m; correr al lado, a lo más 300 m
				peor = maxi(peor, seguidos)
			seguidos = 0
			cruza = false
			lado_previo = 0.0
			continue
		var lado := signf(t.x * (cerca_q.z - p.z) - t.z * (cerca_q.x - p.x))
		cruza = cruza or (lado_previo != 0.0 and lado != lado_previo)
		lado_previo = lado
		seguidos += 1
	_check(peor == 0, "%s: la línea nueva corre encima de otra %d m seguidos" % [donde, peor * 100])


func _cuadro(mapa: RecorridoObra3D, capa: RecorridoCapa, donde: String) -> void:
	var puntos: Array[Vector2] = []
	var camino: Array = mapa.get("_camino")
	var visibles := mini(camino.size(), (mapa.get("_segmentos") as MultiMesh).visible_instance_count + 1)
	for k in range(visibles):
		puntos.append(capa._local(camino[k]))
	for q in mapa.otras_lineas:
		puntos.append(capa._local(q))
	var cols := capa.colocados.filter(func(c: Dictionary) -> bool: return not c.get("apagando", false))  # un nombre que se apaga ya cedió su lugar
	for i in range(cols.size()):
		var a: Dictionary = cols[i]
		var ra: Rect2 = a["r"]
		for j in range(i + 1, cols.size()):
			var rb: Rect2 = cols[j]["r"]
			_check(not ra.grow(-1.0).intersects(rb.grow(-1.0)), "%s: «%s» pisa «%s»" % [donde, a["texto"], cols[j]["texto"]])
		if a["tipo"] == "linea":
			continue  # el nombre de una línea va sobre ella, a propósito
		var pisa := 0
		for p in puntos:
			if p != Vector2.INF and _dentro(a, p):
				pisa += 1
		_check(pisa == 0, "%s: «%s» (%s) pisa una línea en %d puntos" % [donde, a["texto"], a["tipo"], pisa])
		for aro in capa.aros:
			if a["tipo"] == "estacion" and Vector2(aro["c"]) == Vector2(a["c"]):
				continue
			var cerca := Vector2(aro["c"]).clamp(ra.position, ra.end)
			_check(cerca.distance_to(aro["c"]) >= float(aro["r"]) - HOLGURA_PX, "%s: «%s» pisa el aro de otra estación" % [donde, a["texto"]])


func _dentro(a: Dictionary, p: Vector2) -> bool:
	if a["tipo"] == "calle":  # letrero girado a lo largo de la calle
		var d: Vector2 = p - Vector2(a["p"])
		var eje: Vector2 = a["eje"]
		return absf(d.dot(eje)) < float(a["w"]) * 0.5 - HOLGURA_PX and absf(d.dot(Vector2(-eje.y, eje.x))) < RecorridoCapa.TAM_CALLE * 0.5
	return (a["r"] as Rect2).grow(-HOLGURA_PX).has_point(p)


func _tren(mapa: RecorridoObra3D, donde: String) -> void:
	## Cada coche va sobre su línea y ninguno pisa el aro de una estación: el tren se detiene antes de cada andén.
	var camino: Array = mapa.get("_camino")
	var tren: Array = mapa.get("_tren")
	var t: float = mapa.get("_t")
	var paradas: Array[float] = mapa.get("_paradas")
	var u := (t - RecorridoObra3D.T_ENTRADA) / (RecorridoObra3D.T_SALIDA - RecorridoObra3D.T_ENTRADA)
	var cabeza := RecorridoMarcha.cabeza(u, paradas)
	var detenido := t >= RecorridoObra3D.T_SALIDA or paradas.any(func(x: float) -> bool: return absf(x - cabeza) < 0.00001)  # al pasar por una estación sí la cruza
	for v in tren:
		if not (v as Node3D).visible:
			continue
		var c: Vector3 = (v as Node3D).global_position
		var d := INF  # al tramo más cercano, no a sus puntos (que van cada ~50 m)
		for k in range(camino.size() - 1):
			var a2 := Vector2(camino[k].x, camino[k].z)
			var b2 := Vector2(camino[k + 1].x, camino[k + 1].z)
			d = minf(d, Geometry2D.get_closest_point_to_segment(Vector2(c.x, c.z), a2, b2).distance_to(Vector2(c.x, c.z)))
		var g := mapa.grosor.actual  # de cerca, medidas reales; en la vista final, el ancho de lejos
		_check(d <= RecorridoMapa3D.ANCHO_NUEVA * g * 0.5, "%s: un coche se sale de su línea (%.2f)" % [donde, d])
		for e in (mapa.get("_estaciones_nuevas") if detenido else []):  # para en cada andén, antes del aro, sin taparlo
			var q: Vector3 = e["rotulo"]["p"]
			var al_aro := Vector2(q.x - c.x, q.z - c.z).length()
			_check(al_aro >= 1.0 * g, "%s: un coche pisa el aro de %s (%.2f)" % [donde, e["rotulo"]["texto"], al_aro])
