class_name RecorridoObra3D
extends RecorridoMapa3D
## Recorrido de inauguración de una línea hecha por el jugador (dueño, 26-dic-2026: «este modelo será el único de la inauguración,
## pero la idea es que se construya en base a lo real hecho por el usuario»: su trazado, los nombres de sus estaciones, los baños,
## el tipo de obra y el presupuesto, y las líneas ya inauguradas se ven en las siguientes). Estilo tomado del video de la Línea 9
## que mandó el dueño (sin copiar imágenes, marcas ni música): mapa claro con relieve, parques y comunas, líneas existentes con su
## número, la línea nueva que crece mientras la cámara la sigue y, al final, la vista entera con un tren que la recorre.
## No reemplaza ComiteMapa3D (el mapa de lo construido sigue igual): solo cambia lo que se dibuja en esta vista. Solo presentación.
## Los letreros (estaciones, números de línea, comunas, título y ficha) los dibuja RecorridoCapa encima, en 2D.

const ALTURA_VUELO := 15.0  # unidades 3D sobre el trazado (1 unidad = 100 m; relieve ×1,8); baja e inclinada, como el video del ministerio
const ATRAS := 17.0  # la cámara va detrás del punto de la línea que mira (unos 40° sobre el suelo: se ven el tren y las estaciones de lado)
const ADELANTE := 0.05  # fracción del recorrido que la cámara mira (y que la línea va dibujada) por delante
const T_ENTRADA := 0.11  # ritmo del video de referencia (37 s): ~4 s de ciudad y bajada, ~25 s siguiendo la línea, ~8 s de vista final
const T_SALIDA := 0.76  # desde aquí la cámara sube a la vista entera
const T_TREN := 0.86  # aquí la vista final ya llegó: líneas y tren con su ancho de lejos
const ALTO_VIADUCTO := 3.0  # exagerado, como el relieve, para que el viaducto se note desde arriba
const MARGEN_DATOS := 2.0  # unidades (200 m) de terreno sin calles que se aceptan al borde de la vista
const FOV := 58.0  # más abierto que el mapa del Comité (36): en pantalla vertical, 36 deja ver muy poco a los lados
const MIRA_DELANTE := 5.0  # unidades por delante del punto seguido que mira la cámara
const ANCHO_TREN := 0.85  # el vehículo va dentro del ancho de su línea (el color de la línea asoma a los lados)
const ALTO_ANDEN := 0.04  # el andén apenas sobre la línea: más alto, su aro tapaba los coches
const TREN_EN_VISTA := 0.06  # en la vista final el vehículo mide esta fracción del alto visible (a 0,12 en vertical se veía como una mancha)

var titulo := ""
var subtitulo := ""
var color_linea := Color.WHITE
var ficha: Array[String] = []
var banos := -1
var mostrar_ficha := false
var detalle_cercano := true
var vista_quieta := false  # pausa final: las etiquetas se quedan donde están
var al_terminar: Callable
var tipo := "metro"  # metro | tren | tranvia | bus (RecorridoVehiculo)
var obstaculos := PackedVector3Array()  # puntos de líneas y estaciones que un nombre de calle no debe tapar (RecorridoCapa)

var _camino: Array[Vector3] = []  # recorrido principal (sin ida y vuelta), ya separado de las líneas con que corre junto
var _largos: Array[float] = []
var _segmentos: MultiMesh
var _uniones: MultiMesh
var _sombra: MultiMesh  # RecorridoSombra: crece con los tramos
var _n_seg := 0
var _ramales: Array[Dictionary] = []  # {s, nodo, puntos}
var _estaciones_nuevas: Array[Dictionary] = []  # {s, rotulo, i, mm}
var _tren: Array[MeshInstance3D] = []
var _t := 0.0
var _duracion := 37.0
var _corriendo := false
var _altura := ALTURA_VUELO
var _camara := RecorridoCamara.new()
var _escala_tren := 1.0
var detalle_tren := true  # falso en calidad liviana: coches sin puertas, equipos ni bogies
var _paradas: Array[float] = [0.0, 1.0]  # la cabeza del tren al partir y en cada andén (RecorridoMarcha)
var _vista_ciudad_pos: Vector3
var _vista_ciudad_mira: Vector3
var _vista_final_pos: Vector3
var _vista_final_mira: Vector3


func poner_linea(linea: Dictionary, color: Color, elevada: bool, previas: Array = [], info: Dictionary = {}, duracion := -1.0) -> void:
	## linea: registro de EstadoSimulacion.lineas_jugador (trazado, estaciones, nombres_estaciones, nombre). previas: líneas del
	## jugador ya inauguradas ({linea, color}), que se dibujan quietas. info: {subtitulo, ficha: Array[String], banos: int}.
	_auto = false
	_duracion = duracion  # sin duración: una estación cada ~2 s (RecorridoMarcha.duracion, al final de _construir)
	_cam.fov = FOV
	for we in _vp.find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.background_color = Tema.CREMA  # si el cielo asoma en un giro, del color del mapa
	var traz: Array = linea.get("trazado", [])
	if traz.size() < 2:
		return
	titulo = String(linea.get("nombre", ""))
	subtitulo = String(info.get("subtitulo", ""))
	ficha.assign(info.get("ficha", []))
	banos = int(info.get("banos", -1))
	tipo = String(info.get("tipo", "metro"))
	color_linea = color
	rotulos.clear()
	var puntos: Array = traz.duplicate()
	for pv in previas:
		puntos.append_array(pv["linea"].get("trazado", []))
	var mn := Vector2(1, 1)
	var mx := Vector2.ZERO
	for q in puntos:
		mn = mn.min(Vector2(q[0], q[1]))
		mx = mx.max(Vector2(q[0], q[1]))
	var aspecto := size.x / size.y if size.y > 0.0 else 0.46
	var lado_m := (maxf((mx.x - mn.x) * REAL_W_M, (mx.y - mn.y) * REAL_H_M) * 1.9 + 5500.0) * maxf(1.25, aspecto * 1.2)  # que el mapa llene la vista final: en vertical quedaba una franja vacía arriba
	var tam := Vector2(lado_m / REAL_W_M, lado_m / REAL_H_M)
	cerca_ruta = traz
	_construir(Rect2((mn + mx) * 0.5 - tam * 0.5, tam))  # sin recortar al mapa: más allá del borde sigue el terreno, sin franja gris
	for h in _trazado_nodo.get_children():
		h.queue_free()
	var otras: Array[Vector3] = _metro_cerca.duplicate()
	for pv in previas:
		otras.append_array(_linea_quieta(pv["linea"], pv["color"]))
	otras_lineas = otras
	var alto := ALTO_VIADUCTO if elevada else 0.55  # sobre las líneas existentes (0,2) y sus estaciones (hasta 0,44)
	_altura = ALTURA_VUELO * (0.5 if elevada else 1.0)  # el viaducto se ve de más cerca y más de lado, para que se noten los pilares
	var partes := RecorridoTrazado.sin_ida_y_vuelta(traz)
	var base: Array[Vector3] = []
	var prin: Array = partes["principal"]
	var indice_prin: Array[int] = []  # dónde quedó cada punto original del recorrido principal entre los puntos densificados
	var niveles: Array = linea.get("niveles", [])  # por tramo (RecorridoFicha): en alto solo el viaducto y los puentes
	var indice := {}
	for k in range(traz.size()):
		indice[str(traz[k])] = k
	var altos: Array[float] = []
	for k in range(prin.size()):  # puntos cada ~50 m: la separación y el relieve se aplican también a mitad de cada tramo
		altos.append(alto if niveles.is_empty() else (ALTO_VIADUCTO if RecorridoFicha.elevado_en(niveles, int(indice.get(str(prin[k]), 0))) else 0.55))
		var a := _pos(prin[k], altos[k])
		if k > 0:
			var prev := base[-1]
			var pasos := ceili(prev.distance_to(a) / 0.5)
			for j in range(1, pasos):
				var u := float(j) / pasos
				var q := [lerpf(float(prin[k - 1][0]), float(prin[k][0]), u), lerpf(float(prin[k - 1][1]), float(prin[k][1]), u)]
				base.append(_pos(q, lerpf(altos[k - 1], altos[k], u)))  # rampa entre un nivel y otro
		indice_prin.append(base.size())
		base.append(a)
	var sep := (ANCHO_EXISTENTE + ANCHO_NUEVA) * grosor_final  # separada también de lejos, donde las líneas se ensanchan
	var corr := RecorridoTrazado.separacion(base, otras, sep * 0.9, sep * 0.85)  # con el ancho de lejos: en la vista final no se tocan
	_camino.clear()
	_largos.clear()
	var acum := 0.0
	var suave := RecorridoTrazado.redondear(base, corr, 2.0) if not linea.get("ya_suave", false) else Array(range(base.size()).map(func(i: int) -> Vector3: return base[i] + corr[i]), TYPE_VECTOR3, "", null)  # codos redondeados (~200 m, por distancia): también en la vista entera: el tren los sigue sin quedar en V
	for k in range(suave.size()):
		var p := suave[k]
		if k > 0:
			acum += p.distance_to(_camino[k - 1])
		_camino.append(p)
		_largos.append(acum)
	var ancho := ANCHO_NUEVA * _lod
	var grueso := 0.25 * _lod if elevada else 0.02
	var mat := grosor.material(color, false, 0.25, false, "nueva")  # con profundidad: sus estaciones y el tren van encima, y sobre las viejas por altura
	var mat_d := grosor.material(color, true, 0.25, false, "nueva")
	var tramos: Array[Transform3D] = []
	for k in range(_camino.size() - 1):
		tramos.append(_tramo(_camino[k], _camino[k + 1], ancho, grueso))
	_sombra = RecorridoSombra.armar(self, _camino, ancho)  # antes que la línea: queda debajo en el orden de dibujo
	var nodo_seg := _multi(tramos, mat, [], not elevada)  # subterránea: cinta plana como las demás; viaducto: con alto
	_segmentos = nodo_seg.multimesh
	_n_seg = tramos.size()
	_trazado_nodo.add_child(nodo_seg)
	var nodo_uni := _discos(_camino, ancho * 0.5, maxf(grueso, 0.02), mat_d)
	_uniones = nodo_uni.multimesh
	_trazado_nodo.add_child(nodo_uni)
	_ramales_de(partes, indice_prin, corr, alto, ancho, grueso, [mat, mat_d])
	if elevada:
		RecorridoPilares.armar(self, traz, niveles)
	_estaciones_de(linea, previas)
	_vistas(previas)
	var d_ini := _vista_ciudad_mira - _vista_ciudad_pos
	var d_fin := _vista_final_mira - _vista_final_pos
	_camara.preparar(_en, _largos[-1], atan2(d_ini.x, d_ini.z) if Vector2(d_ini.x, d_ini.z).length() > 0.01 else PI, atan2(d_fin.x, d_fin.z))
	var esq := _xz([0.0, 0.0])  # los datos del mapa en el mundo; un poco de terreno vacío en el borde se tolera
	_camara.preparar_borde(ATRAS, _altura, MIRA_DELANTE, Rect2(esq, _xz([1.0, 1.0]) - esq).abs().grow(MARGEN_DATOS), size.x / maxf(size.y, 1.0), FOV)
	var alto_final := _vista_final_pos.distance_to(_vista_final_mira) * 2.0 * tan(deg_to_rad(FOV) * 0.5)
	var n_coches := int(linea.get("coches", RecorridoVehiculo.FORMAS.get(tipo, RecorridoVehiculo.FORMAS["metro"])["coches"]))  # de la ficha, si lo trae
	var coches := RecorridoVehiculo.largo_coche(tipo) * n_coches * grosor_final
	_escala_tren = minf(maxf(1.0, alto_final * TREN_EN_VISTA / coches), 0.4 * _largos[-1] / maxf(coches, 0.001))  # en una línea corta, a lo más el 40 % de ella
	_tren = RecorridoVehiculo.armar(_trazado_nodo, tipo, color, grosor_final * _escala_tren, _material, ANCHO_NUEVA * grosor_final * ANCHO_TREN, detalle_tren, n_coches)
	var l := maxf(_largos[-1], 0.001)
	_paradas = RecorridoMarcha.paradas(_estaciones_nuevas.map(func(e: Dictionary) -> float: return e["s"]), RecorridoVehiculo.largo_coche(tipo) / l, 1.3 / l, _tren.size(),
			_estaciones_nuevas.map(func(e: Dictionary) -> float: return maxf(1.6, float(e["rotulo"]["radio"]) + 0.5) / l))  # una combinación con aro grande, más atrás
	if _duracion <= 0.0:
		_duracion = RecorridoMarcha.duracion(_paradas.size() - 1)
	obstaculos.clear()
	for k in range(_camino.size() - 1):  # la línea nueva cada ~50 m: una etiqueta no la tapa entre dos puntos
		var pasos := maxi(1, ceili(_camino[k].distance_to(_camino[k + 1]) / 0.5))
		for j in range(pasos):
			obstaculos.append(_camino[k].lerp(_camino[k + 1], float(j) / pasos))
	for k in range(otras.size()):  # cada ~30 m (líneas de Metro y del jugador): ningún letrero cabe entre dos puntos
		obstaculos.append(otras[k])
	obstaculos.append_array(PackedVector3Array(_est_existentes))
	for e in _estaciones_nuevas:
		obstaculos.append(e["rotulo"]["p"])
	ir_a(0.0)


func _ramales_de(partes: Dictionary, indice_prin: Array[int], corr: Array[Vector3], alto: float, ancho: float, grueso: float, mats: Array) -> void:
	_ramales.clear()
	for r in partes["ramales"]:
		var ancla := indice_prin[clampi(int(r["ancla"]), 0, indice_prin.size() - 1)]
		var pts: Array[Vector3] = []
		for q in r["puntos"]:
			pts.append(_pos(q, alto) + corr[ancla])
		var tr: Array[Transform3D] = []
		for k in range(pts.size() - 1):
			tr.append(_tramo(pts[k], pts[k + 1], ancho, grueso))
		var n := Node3D.new()
		n.add_child(_multi(tr, mats[0], [], grueso <= 0.02))
		n.add_child(_discos(pts, ancho * 0.5, maxf(grueso, 0.02), mats[1]))
		n.visible = false
		_trazado_nodo.add_child(n)
		_ramales.append({"s": _largos[ancla] / maxf(_largos[-1], 0.001), "nodo": n, "puntos": pts})


func _en_ciudad(pts: Array[Vector3]) -> Array[Vector3]:
	## Los puntos dentro del mapa de Gran Santiago (el tren a Valparaíso sale de él): solo ahí puede verse el nombre.
	var a := _pos([0.0, 0.0])
	var b := _pos([1.0, 1.0])
	var caja := Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2(absf(b.x - a.x), absf(b.z - a.z)))
	return Array(pts.filter(func(p: Vector3) -> bool: return caja.has_point(Vector2(p.x, p.z))), TYPE_VECTOR3, "", null)


func _linea_quieta(linea: Dictionary, color: Color) -> Array[Vector3]:
	## Una línea del jugador ya abierta: quieta, como parte de la ciudad, con su nombre. Devuelve sus puntos.
	var partes := RecorridoTrazado.sin_ida_y_vuelta(linea.get("trazado", []))
	var pts: Array[Vector3] = []
	for q in partes["principal"]:
		var p := _pos(q, 0.3)  # sobre las líneas de Metro (hasta 0,26)
		if not pts.is_empty():
			var pasos := maxi(1, ceili(pts[-1].distance_to(p) / 0.3))
			for j in range(1, pasos):
				pts.append(pts[-1].lerp(p, 1.0 / float(pasos - j + 1)))
		pts.append(p)
	var tramos: Array[Transform3D] = []
	for k in range(pts.size() - 1):
		tramos.append(_tramo(pts[k], pts[k + 1], ANCHO_EXISTENTE * _lod, 0.02))
	_trazado_nodo.add_child(_multi(tramos, grosor.material(color, false, 0.0, false, "previa"), [], true))
	_trazado_nodo.add_child(_discos(pts, ANCHO_EXISTENTE * _lod * 0.5, 0.02, grosor.material(color, true, 0.0, false, "previa")))
	var est: Array[Vector3] = []
	for p in linea.get("estaciones", []):
		est.append(_pos(p, 0.38))
	_trazado_nodo.add_child(_discos(est, 0.42 * _lod, 0.12, grosor.material(Tema.CREMA, true)))  # hasta 0,44: bajo la línea nueva
	if not pts.is_empty():
		rotulos.append({"p": pts[pts.size() / 2], "texto": String(linea.get("nombre", "")), "tipo": "previa", "color": color, "visible": true,
				"cands": RecorridoTrazado.repartidos(_en_ciudad(pts), 6.0)})  # cada ~600 m, dentro de la ciudad: de cerca y de lejos, algún punto libre queda en pantalla
	return pts


func _estaciones_de(linea: Dictionary, previas: Array) -> void:
	_estaciones_nuevas.clear()
	var existentes: Array = []
	for e in UrbanoBase.datos().get("estaciones", []):
		existentes.append({"p": e["p"], "l": e.get("l", [])})
	for pv in previas:  # las líneas del jugador ya abiertas también combinan
		for p in pv["linea"].get("estaciones", []):
			existentes.append({"p": p, "l": [String(pv["linea"].get("nombre", ""))], "color": pv["color"]})
	var nombres: Array = linea.get("nombres_estaciones", [])
	var ests: Array = linea.get("estaciones", [])
	var est_pos: Array[Vector3] = []
	var comb_pos: Array[Vector3] = []
	for i in range(ests.size()):
		var p: Array = ests[i]
		var combina: Array = []  # [{texto, color}] como los círculos con número de las combinaciones del video
		var destino: Array = []  # la estación existente más cercana con que combina: se une con un pasillo
		for e in existentes:
			if NombresEstacion.metros(p, e["p"]) >= NombresEstacion.COMBINA_M:  # la misma distancia con que el juego sugiere su nombre
				continue
			if destino.is_empty() or NombresEstacion.metros(p, e["p"]) < NombresEstacion.metros(p, destino):
				destino = e["p"]
			for id in e["l"]:
				var l := _linea_metro(String(id))
				if not l.is_empty() and UrbanoBase.abierta(l):
					combina.append({"texto": String(id).substr(1), "color": Color(String(l["color"]))})
				elif l.is_empty():  # línea del jugador: su nombre sin «Línea» («Independencia»), para que la etiqueta no tape medio mapa
					combina.append({"texto": String(id).trim_prefix("Línea ").trim_prefix("Linea "), "color": e.get("color", Tema.GRIS_CLARO)})
		if i < (linea.get("combina", []) as Array).size():  # la ficha (FichaLinea) dice con qué combina: manda sobre la distancia
			combina = RecorridoFicha.insignias(linea["combina"][i], previas)
			destino = destino if not combina.is_empty() else []
		combina = RecorridoPasillo.sin_repetir(combina)
		var cerca := _punto_cercano(_pos(p))
		var centro: Vector3 = cerca[0]
		var extra := 0.0  # el aro de una combinación abarca las dos estaciones: centro entre ellas, radio hasta la otra
		if not combina.is_empty() and not destino.is_empty():
			var dp := _pos(destino)
			centro = Vector3((centro.x + dp.x) * 0.5, centro.y, (centro.z + dp.z) * 0.5)
			extra = Vector2(dp.x - cerca[0].x, dp.z - cerca[0].z).length() * 0.5
		(est_pos if combina.is_empty() else comb_pos).append((cerca[0] as Vector3) + Vector3(0, ALTO_ANDEN, 0))  # el andén nuevo, bajo: el tren pasa por encima
		var nom := String(nombres[i]) if i < nombres.size() else "Estación %d" % (i + 1)
		var r := {"p": centro, "texto": nom, "tipo": "estacion", "color": color_linea, "visible": false, "banos": banos, "combina": combina}
		rotulos.append(r)
		_estaciones_nuevas.append({"s": cerca[1], "rotulo": r, "i": est_pos.size() - 1 if combina.is_empty() else comb_pos.size() - 1, "comb": not combina.is_empty(),
				"extra": extra, "a": cerca[0], "b": _pos(destino) if not destino.is_empty() else cerca[0]})
	var nodo := _discos(est_pos, 0.62 * _lod, 0.3 * _lod, grosor.material(Tema.CREMA, true))
	var nodo_c := _discos(comb_pos, 0.8 * _lod, 0.55 * _lod, grosor.material(Tema.CREMA, true))  # combinación: más grande y con borde más grueso
	_trazado_nodo.add_child(nodo)
	_trazado_nodo.add_child(nodo_c)
	var aro := _discos(est_pos, 0.74 * _lod, 0.26 * _lod, grosor.material(Tema.TINTA, true))  # borde oscuro: se despegan del fondo claro
	var aro_c := _discos(comb_pos, 1.02 * _lod, 0.5 * _lod, grosor.material(Tema.TINTA, true))
	_trazado_nodo.add_child(aro)
	_trazado_nodo.add_child(aro_c)
	for e in _estaciones_nuevas:
		e["mm"] = nodo_c.multimesh if e["comb"] else nodo.multimesh
		e["aro"] = aro_c.multimesh if e["comb"] else aro.multimesh
		e["radio"] = 0.8 if e["comb"] else 0.62
		e["rotulo"]["radio"] = ((1.02 if e["comb"] else 0.74) + float(e["extra"])) * _lod  # radio del aro en el mundo: la etiqueta se pone fuera de él
		if e["comb"] and float(e["extra"]) > 0.05:  # aro centrado en la línea nueva y un pasillo angosto hasta la otra estación
			e["rotulo"]["p"] = e["a"]
			e["rotulo"]["radio"] = 1.02 * _lod
			e["pasillo"] = RecorridoPasillo.armar(self, Vector3(e["a"].x, e["a"].y + ALTO_ANDEN, e["a"].z), e["b"], 0.11 * _lod, 0.05 * _lod, 0.06)  # angosto, más que la línea: un pasillo, no otra vía
		e["alto"] = 0.06 if e["comb"] else 0.05  # bajos: el tren va siempre encima de su andén (antes el aro tapaba un coche)


func _punto_cercano(q: Vector3) -> Array:
	return RecorridoMarcha.cercano(q, _camino, _largos, _ramales)


func _vistas(previas: Array) -> void:
	## Inicio: toda la red del jugador con la línea nueva. Final: la línea nueva entera, con sitio para el título y la ficha.
	var nueva: Array[Vector3] = _camino.duplicate()
	for r in _ramales:
		nueva.append_array(r["puntos"])
	var red: Array[Vector3] = nueva.duplicate()
	for pv in previas:
		for q in pv["linea"].get("trazado", []):  # solo dentro de Gran Santiago: el tren a Valparaíso alejaba la toma
			if float(q[0]) >= 0.0 and float(q[0]) <= 1.0 and float(q[1]) >= 0.0 and float(q[1]) <= 1.0:
				red.append(_pos(q))
	var aspecto := size.x / size.y if size.y > 0.0 else 0.46
	var vc := RecorridoCamara.encuadre(red, aspecto, FOV, 0.62 if aspecto < 0.8 else 1.0)
	_vista_ciudad_mira = vc[1]
	_vista_ciudad_pos = vc[0]
	var vf := RecorridoCamara.dentro(RecorridoCamara.encuadre(nueva, aspecto, FOV), nueva, red, aspecto, FOV)  # la línea entera; a los lados, la red
	_vista_final_mira = vf[1]
	_vista_final_pos = vf[0]


func _en(s: float) -> Vector3:
	return RecorridoMarcha.en(s, _camino, _largos)


func _seguir(s: float) -> Array:
	## [posición, mira] de la cámara que sigue la línea en la fracción s (RecorridoCamara: suavizada, sin giros bruscos, baja al comienzo).
	return _camara.con_acercamiento(s, ATRAS, _altura, MIRA_DELANTE, _paradas)


func ir_a(t: float) -> void:
	## Deja la escena en el instante t (0..1): sirve para reproducir y para grabar cuadro a cuadro.
	if _camino.size() < 2:
		return
	_t = clampf(t, 0.0, 1.0)
	var s := 0.0
	var pos: Vector3
	var mira: Vector3
	var giro := Quaternion.IDENTITY  # en las transiciones la cámara gira por el arco más corto (antes giraba hasta 100 °/s al subir)
	var con_giro := false
	if _t < T_ENTRADA:
		var u := smoothstep(0.0, 1.0, _t / T_ENTRADA)
		var c: Array = _seguir(RecorridoMarcha.camara((_t - T_ENTRADA) / (T_SALIDA - T_ENTRADA), _paradas))  # el destino ya se mueve al final
		pos = RecorridoCamara.bajada(_vista_ciudad_pos, c[0], _t / T_ENTRADA)  # baja en proporción a la altura: sin frenazo al llegar
		mira = _vista_ciudad_mira.lerp(c[1], u)
		giro = RecorridoCamara.mirar(_vista_ciudad_pos, _vista_ciudad_mira).slerp(RecorridoCamara.mirar(c[0], c[1]), u)
		con_giro = true
	elif _t < T_SALIDA:
		s = RecorridoMarcha.cabeza((_t - T_ENTRADA) / (T_SALIDA - T_ENTRADA), _paradas)  # el tren para en cada andén; la cámara, suave
		var c: Array = _seguir(RecorridoMarcha.camara((_t - T_ENTRADA) / (T_SALIDA - T_ENTRADA), _paradas))
		pos = c[0]
		mira = c[1]
	else:
		s = 1.0
		var u := smoothstep(0.0, 1.0, clampf((_t - T_SALIDA) / (T_TREN - T_SALIDA), 0.0, 1.0))
		var c: Array = _seguir(RecorridoMarcha.camara(1.0, _paradas))
		pos = (c[0] as Vector3).lerp(_vista_final_pos, u)  # al final, quieta: con la cámara detenida ninguna etiqueta se mueve
		mira = (c[1] as Vector3).lerp(_vista_final_mira, u)
		giro = RecorridoCamara.mirar(c[0], c[1]).slerp(RecorridoCamara.mirar(_vista_final_pos, _vista_final_mira), u)
		con_giro = true
	var punta := (_paradas[0] + ADELANTE) * smoothstep(0.55, 1.0, _t / T_ENTRADA) if _t < T_ENTRADA else minf(1.0, s + ADELANTE)  # crece al bajar; luego, delante de la cámara
	var n := mini(_largos.bsearch(punta * _largos[-1]), _n_seg)
	_segmentos.visible_instance_count = n
	_sombra.visible_instance_count = n
	_uniones.visible_instance_count = mini(n + 1, _camino.size()) if punta > 0.0 else 0
	for r in _ramales:
		(r["nodo"] as Node3D).visible = punta + 0.001 >= float(r["s"]) and punta > 0.0
	for e in _estaciones_nuevas:
		var llego := punta > 0.0 and punta + 0.002 >= float(e["s"])
		var crece := 1.0 if punta >= 1.0 else smoothstep(0.0, 1.0, (punta + 0.002 - float(e["s"])) / 0.03)  # crece al llegar, sin golpe; la del final, entera
		var i: int = e["i"]
		var mm: MultiMesh = e["mm"]
		var tr := mm.get_instance_transform(i)
		var radio: float = e["radio"]
		tr.basis = Basis().scaled(Vector3(radio * crece, float(e["alto"]), radio * crece) * _lod if llego else Vector3.ONE * 0.0001)  # oculta del todo hasta que llega la línea
		mm.set_instance_transform(i, tr)
		var am: MultiMesh = e["aro"]
		var ta := am.get_instance_transform(i)
		var borde := 0.22 if bool(e["comb"]) else 0.12
		ta.basis = Basis().scaled(Vector3((radio + borde) * crece, float(e["alto"]) - 0.03, (radio + borde) * crece) * _lod if llego else Vector3.ONE * 0.0001)
		am.set_instance_transform(i, ta)
		e["rotulo"]["visible"] = llego and _t >= T_ENTRADA * 0.9  # sin nombre durante la bajada: cambiaba de forma y de lado
		if e.has("pasillo"):
			(e["pasillo"] as Node3D).visible = llego
	var lejos := smoothstep(0.0, 1.0, (_t - T_SALIDA) / (T_TREN - T_SALIDA)) if _t >= T_SALIDA else 0.0
	grosor.poner(lerpf(grosor_final, 1.0, smoothstep(0.0, 1.0, _t / T_ENTRADA)) if _t < T_ENTRADA else lerpf(1.0, grosor_final, lejos))  # de cerca, medidas reales; de lejos, se leen
	grosor.resaltar(lejos, 0.55, 1.15, 0.7)  # en la vista final la línea nueva destaca sobre las demás
	vista_quieta = _t >= T_TREN
	_mover_tren(s if _t < T_SALIDA else 1.0, lejos)
	mostrar_ficha = _t >= T_TREN  # con la cámara ya quieta (repaso del 29-dic: aparecía en movimiento y cortada)
	detalle_cercano = _t < T_SALIDA and _t > T_ENTRADA * 0.6  # nombres de estaciones existentes y lugares: solo de cerca, en la vista final sobran
	if con_giro:
		_cam.global_transform = Transform3D(Basis(giro), pos)
	else:
		_cam.look_at_from_position(pos, mira, Vector3.UP)
	for et in comunas:  # el nombre de la comuna, tendido en el suelo, con la parte de arriba hacia donde mira la cámara
		if is_instance_valid(et):  # de cerca, tenue: en la toma baja las letras gigantes tapaban la escena
			et.rotation.y = _cam.global_rotation.y
			et.modulate.a = clampf((_cam.global_position.y - et.position.y) / 25.0, 0.2, 1.0)
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func _mover_tren(cabeza: float, lejos: float) -> void:
	## El tren va a la cabeza de la línea nueva; en la vista final se queda en el último andén, más grande para que se lea.
	var g := grosor.actual; var escala := lerpf(1.0, _escala_tren, lejos); var l := maxf(_largos[-1], 0.001)  # de cerca, del largo real
	var largo := RecorridoVehiculo.largo_coche(tipo) * g * escala / l  # fracción del recorrido que ocupa un coche
	var fin: Dictionary = {"s": 1.0, "radio": 0.0} if _estaciones_nuevas.is_empty() else _estaciones_nuevas.reduce(func(m: Dictionary, e: Dictionary) -> Dictionary: return e if float(e["s"]) > float(m["s"]) else m)
	var aro := maxf((float(fin["radio"]) + 0.22) * _lod, 1.1) * g / l  # la cabeza llega al borde del aro de la última, no antes ni encima
	var primero := cabeza if cabeza < 1.0 else maxf(float(fin["s"]) - aro - largo * 0.5, largo * _tren.size())
	for k in range(_tren.size()):
		var v := _tren[k]
		var f := primero - largo * k
		var nace := smoothstep(T_ENTRADA * 0.75, T_ENTRADA, _t)  # el tren aparece creciendo al terminar la bajada
		v.visible = nace > 0.0 and f >= 0.0
		if v.visible:
			var a := _en(f - largo * 0.45)  # sobre la línea y orientado según la cuerda de sus extremos: en una curva no se sale
			var b := _en(f + largo * 0.45)
			if a.distance_to(b) > 0.001:
				var sobre := Vector3(0, ANCHO_NUEVA * g * ANCHO_TREN * 0.2 + ALTO_ANDEN + 0.1, 0)  # sobre el andén más alto (combinación): su aro no cruza los coches
				v.look_at_from_position(_en(f) + sobre, _en(f) + (b - a) + sobre, Vector3.UP)
				v.scale = Vector3(g / grosor_final, g / grosor_final, g * escala / (grosor_final * _escala_tren)) * maxf(nace, 0.01)  # se armó con el tamaño de lejos


func empezar() -> void:
	## Reinicia la animación desde la vista de la ciudad.
	_t = 0.0
	_corriendo = true


func saltar() -> void:
	## Va directo al final: la línea entera y la vista final.
	ir_a(1.0)
	_corriendo = false
	if al_terminar.is_valid():
		al_terminar.call()


func _process(delta: float) -> void:
	if not _corriendo:
		return
	ir_a(_t + delta / _duracion)
	if _t >= 1.0:
		_corriendo = false
		if al_terminar.is_valid():
			al_terminar.call()


func pantalla(p: Vector3) -> Vector2:
	## Posición en pantalla (coordenadas globales) de un punto 3D, o INF si queda detrás de la cámara.
	if _cam.is_position_behind(p):
		return Vector2.INF
	var v := _cam.unproject_position(p)
	return get_global_transform() * (v * size / Vector2(_vp.size))
