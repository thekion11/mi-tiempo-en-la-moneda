extends SceneTree
## Nombres de líneas en la inauguración (RecorridoNombreLinea), cuadro a cuadro como en el video: ninguno salta de un punto a
## otro estando a la vista, ninguno cruza el conector de una estación y en la vista final están todas las líneas del jugador y
## todos los números del Metro que tienen un tramo en pantalla. Repaso del 28-dic-2026: «Línea Transversal Sur» cruzaba la
## pantalla en un cuadro y faltaban el tren a Valparaíso y el Corredor Pajaritos en la vista final.

const ESCENAS := ["piloto", "norte_a"]
const TAMANOS: Array[Vector2] = [Vector2(390, 844), Vector2(432, 768), Vector2(1280, 720)]
const CUADROS := 300

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		if _fallos <= 100:
			print("FALLO NOMBRES LINEA: ", msg)


func _correr() -> void:
	for tam in TAMANOS:
		for cual in ESCENAS:
			await _escena(cual, tam)
	print("NOMBRES LINEA OK" if _fallos == 0 else "NOMBRES LINEA: %d fallos" % _fallos)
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
	capa.size = tam
	capa.mapa = mapa
	lienzo.add_child(capa)
	await process_frame
	var linea: Dictionary = e["linea"]
	mapa.poner_linea(linea, e["color"], linea["elevada"], e["previas"], {"subtitulo": linea["subtitulo"], "ficha": linea["ficha"],
			"banos": int(e["banos"]), "tipo": linea["tipo"]})
	var donde := "%s %dx%d" % [cual, int(tam.x), int(tam.y)]
	var antes := {}
	for i in range(CUADROS + 12):  # los últimos 12, quietos en la vista final: los nombres terminan de aparecer
		var t := minf(1.0, float(i) / float(CUADROS - 1))
		mapa.ir_a(t)
		capa.queue_redraw()
		await process_frame
		var ahora := {}
		for c in capa.colocados:
			if c["tipo"] != "linea":
				continue
			ahora[c["texto"]] = int(c["cand"])
			_check(not antes.has(c["texto"]) or int(antes[c["texto"]]) == int(c["cand"]), "%s t=%.3f: «%s» salta de un punto a otro" % [donde, t, c["texto"]])
			_check(not RecorridoNombreLinea.cruza((c["r"] as Rect2).grow(1.0), capa.guias), "%s t=%.3f: «%s» cruza un conector" % [donde, t, c["texto"]])
		antes = ahora
	var zona := Rect2(Vector2(30, 120), tam / capa._k - Vector2(60, 300))
	for r in mapa.rotulos:
		if r["tipo"] == "previa" or (r["tipo"] == "linea" and (r["cands"] as Array).any(func(q: Vector3) -> bool: return zona.has_point(capa._local(q)))):
			_check(antes.has(r["texto"]), "%s vista final: falta el nombre «%s»" % [donde, r["texto"]])
	lienzo.queue_free()
