class_name RecorridoAndenes
extends RefCounted
## Andenes de las estaciones de la línea nueva de RecorridoObra3D (cuarto repaso del 29-dic: de cerca, el tren entraba en el aro de
## la estación y parecía atravesarla). De cerca, cada estación es un par de andenes a los lados de la vía, del largo del tren, y el
## aro se encoge hasta desaparecer; de lejos (vista de la ciudad y final) vuelve el aro y los andenes no se ven. Solo presentación.

const LARGO := 2.6  # unidades (el tren de seis coches mide ~2,9): el tren se detiene entre los dos andenes
const ANCHO := 0.16
const ALTO := 0.1  # con algo de altura se lee como andén, no como pintura
const ACCESO := Vector3(0.35, 0.45, 0.55)  # caseta de acceso junto al andén: ancho, alto y largo


static func armar(o: Node, estaciones: Array) -> MultiMesh:
	## Un MultiMesh con dos andenes y un acceso por estación (en el orden de `estaciones`, instancias 3k a 3k + 2), ocultos hasta que
	## llega la línea.
	## Quinto repaso: del color de la línea (crema sobre crema no se veían), sin pasar del fin de la línea, más cortos en las curvas
	## (un andén recto sobresalía de la vía) y en las combinaciones (cruzaban la otra línea).
	var lod: float = o.get("_lod")
	var total: float = maxf((o.get("_largos") as Array)[-1], 0.001)
	var tr: Array[Transform3D] = []
	var otras: Array = o.get("otras_lineas")
	for e in estaciones:
		var largo := LARGO * lod * (0.6 if bool(e.get("comb", false)) else 1.0)
		var h := 0.5 * largo / total  # medio andén en fracción del recorrido
		for _i in range(3):  # en una curva, más corto: el centro del andén no se aparta de la vía más que un cuarto de su ancho
			var a: Vector3 = o.call("_en", maxf(float(e["s"]) - h, 0.0))
			var b: Vector3 = o.call("_en", minf(float(e["s"]) + h, 1.0))
			var m: Vector3 = o.call("_en", float(e["s"]))
			if (m - (a + b) * 0.5).length() <= ANCHO * lod * 0.25:
				break
			h *= 0.7
		var s := clampf(float(e["s"]), minf(h, 0.5), maxf(1.0 - h, 0.5))  # en una terminal, el andén queda dentro de la línea
		var a2: Vector3 = o.call("_en", maxf(s - h, 0.0))
		var b2: Vector3 = o.call("_en", minf(s + h, 1.0))
		var dir := (b2 - a2) * Vector3(1, 0, 1)
		var l := dir.length()
		dir = dir / l if l > 0.0001 else Vector3.FORWARD
		var p := (a2 + b2) * 0.5
		var lado := dir.cross(Vector3.UP).normalized() * (float(o.get("ANCHO_NUEVA")) * lod * 0.5 + ANCHO * lod * 0.5 + 0.03)
		var base := Basis.looking_at(dir, Vector3.UP)
		for k in [-1.0, 1.0]:
			tr.append(Transform3D(base.scaled_local(Vector3(ANCHO * lod, ALTO * lod, maxf(l, 0.01))), p + lado * k + Vector3(0, ALTO * lod * 0.5, 0)))
		var acceso := Vector3(ACCESO.x, ACCESO.y, ACCESO.z) * lod  # sexto repaso: sin volumen, la estación no se leía; un acceso con altura
		var lados: Array[Vector3] = []
		for k in [1.0, -1.0]:
			lados.append(p + lado * 1.6 * k + lado.normalized() * k * acceso.x * 0.5)
		var holgura := [_libre(lados[0], otras), _libre(lados[1], otras)]  # del lado sin otra línea (octavo repaso: pisaba la L4A y la L5)
		var donde: Vector3 = lados[0] if holgura[0] >= holgura[1] else lados[1]
		var cabe := maxf(holgura[0], holgura[1]) > acceso.x + acceso.y + float(o.get("ANCHO_EXISTENTE")) * lod  # con su alto: de lado tapaba la L4A
		tr.append(Transform3D(base.scaled_local(acceso if cabe else Vector3.ONE * 0.0001), donde + Vector3(0, acceso.y * 0.5, 0)))
	var grosor: RecorridoGrosor = o.get("grosor")
	var color := Color(o.get("color_linea")).lerp(Tema.CREMA, 0.5)  # más claro que la vía: se distingue de ella
	var nodo: MultiMeshInstance3D = o.call("_multi", tr, grosor.material(color, false), Array([], TYPE_COLOR, "", null), false)
	(o.get("_trazado_nodo") as Node).add_child(nodo)
	var mm := nodo.multimesh
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), tr[i].origin))
	mm.set_meta("andenes", tr)
	return mm


static func poner(mm: MultiMesh, k: int, visible: bool) -> void:
	## Muestra u oculta los andenes y el acceso de la estación k.
	var tr: Array = (mm.get_meta("andenes") if mm.has_meta("andenes") else [])
	for j in [3 * k, 3 * k + 1, 3 * k + 2]:
		if j < mm.instance_count and j < tr.size():
			mm.set_instance_transform(j, tr[j] if visible else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), (tr[j] as Transform3D).origin))


static func _libre(p: Vector3, otras: Array) -> float:
	## Distancia en planta de p a la otra línea más cercana (puntos cada ~30 m).
	var d := INF
	for q: Vector3 in otras:
		d = minf(d, Vector2(q.x - p.x, q.z - p.z).length())
	return d
