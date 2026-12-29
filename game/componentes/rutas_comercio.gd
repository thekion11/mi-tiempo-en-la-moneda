class_name RutasComercio
extends RefCounted
## A quién le vende Chile, en el mapa del continente (registro de pendientes n.º 63; dueño, 29-dic-2026: «esas 68 tambien agregalas»): una
## línea punteada por mar hacia nueve de los diez mayores compradores, más gruesa mientras más compra (Aduanas, 2024; data/rutas_comercio.json).
## Dorada si el acuerdo con ese país está en tensión y roja si se suspendió (SuspensionAcuerdos). El trazo es ilustrativo. Solo presentación.

const RUTA := "res://data/rutas_comercio.json"
const TRAMO := 5.0  # largo de cada punto de la línea
const HUECO := 4.0
const GRUESO_MIN := 1.3
const GRUESO_POR_PARTE := 0.1  # por cada 1 % de las exportaciones
const RENGLON := 11.0
const PASOS := 8  # puntos por tramo al suavizar


static func de(motor: MotorTurno) -> Array[Dictionary]:
	## [{nombre, parte, trazo, rotulo, estado: ""|"aviso"|"suspendido"}]; vacío en otra época, porque las cifras son de hoy.
	var r: Array[Dictionary] = []
	if EscenarioCalendario.otro_tiempo(motor.estado.partido.get("escenario")):
		return r
	var d: Variant = Datos.leer_json(RUTA)
	for x: Dictionary in (d["rutas"] if d is Dictionary else []):
		var fila := x.duplicate()
		fila["estado"] = String(SuspensionAcuerdos.situacion(motor.mod.acuerdos, String(x["acuerdo"])).get("f", ""))
		r.append(fila)
	return r


static func color(estado: String) -> Color:
	return Tema.ROJO if estado == "suspendido" else (Tema.ORO if estado == "aviso" else Tema.CELESTE)


static func ayuda() -> String:
	## El texto de ayuda del mapa cuando hay rutas.
	return Idioma.t("Toca un país para ver la relación. Alfiler: gestión; «!» o dorado: tensión; punteado: exportaciones, rojo si se suspenden.")


static func lineas(mapa: MapaContinente, rutas: Array[Dictionary], r: Rect2) -> void:
	## Los trazos, bajo los países: donde la curva roza la costa, gana la tierra.
	for x in rutas:
		var pts := curva(mapa, x, r)
		var falta := 0.0  # punteado parejo: el resto de un tramo sigue en el siguiente
		var dibuja := true
		var grueso := GRUESO_MIN + GRUESO_POR_PARTE * float(x["parte"])
		var col := color(String(x["estado"]))
		var hueco := HUECO if String(x["estado"]) != "suspendido" else HUECO * 2.5
		falta = TRAMO
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var largo := a.distance_to(pts[i])
			var dir := a.direction_to(pts[i])
			while largo > 0.0:
				var paso := minf(falta, largo)
				if dibuja:
					mapa.draw_line(a, a + dir * paso, col, grueso, true)
				a += dir * paso
				largo -= paso
				falta -= paso
				if falta <= 0.001:
					dibuja = not dibuja
					falta = TRAMO if dibuja else hueco


static func rotulos(mapa: MapaContinente, rutas: Array[Dictionary], r: Rect2, f: Font) -> void:
	## «China 37 %» al final de cada línea, con halo para leerse sobre el mar o la tierra.
	for x in rutas:
		var p := caja_rotulo(mapa, x, r, f).position + Vector2(0.0, 9.0)
		var col := Tema.CREMA if String(x["estado"]) == "" else color(String(x["estado"])).lightened(0.25)
		for parte in _texto(x).split("\n"):
			mapa.draw_string_outline(f, p, parte, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(Tema.OCEANO, 0.9))
			mapa.draw_string(f, p, parte, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
			p.y += RENGLON


static func _texto(x: Dictionary) -> String:
	return ("%s\n%d %%" if bool(x.get("dos_lineas", false)) else "%s %d %%") % [Idioma.t(String(x["nombre"])), roundi(float(x["parte"]))]


static func caja_rotulo(mapa: MapaContinente, x: Dictionary, r: Rect2, f: Font) -> Rect2:
	## Lo que ocupa el nombre: justo sobre el final de su línea, sin salirse del mapa.
	var p := mapa.punto_geo(float(x["rotulo"][0]), float(x["rotulo"][1]), r)
	var partes := _texto(x).split("\n")
	var w := 0.0
	for parte in partes:
		w = maxf(w, f.get_string_size(parte, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x)
	var alto := RENGLON * float(partes.size())
	return Rect2(minf(p.x, r.end.x - w), p.y - alto - 2.0, w, alto)


static func curva(mapa: MapaContinente, x: Dictionary, r: Rect2) -> PackedVector2Array:
	return _suave((x["trazo"] as Array).map(func(p: Array) -> Vector2: return mapa.punto_geo(float(p[0]), float(p[1]), r)))


static func _suave(p: Array) -> PackedVector2Array:
	## Curva que pasa por todos los puntos (Catmull-Rom).
	var r := PackedVector2Array()
	for i in range(p.size() - 1):
		var a: Vector2 = p[maxi(i - 1, 0)]
		var d: Vector2 = p[mini(i + 2, p.size() - 1)]
		for k in PASOS:
			r.append((p[i] as Vector2).cubic_interpolate(p[i + 1], a, d, float(k) / float(PASOS)))
	r.append(p[-1])
	return r
