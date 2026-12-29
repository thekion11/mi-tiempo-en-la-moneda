class_name TrazoLinea
extends RefCounted
## Curvas y marcha de una línea trazada por el jugador (AnalisisLinea). Un tren no dobla como un bus: cada tipo tiene su radio mínimo y el
## que prefiere (`curva_m`), corta los quiebres chicos de las calles (`corta_m`) y frena en las curvas que le quedan cerradas. Cuenta pura.
## Solo suma, multiplica y saca raíces, para que el recorrido salga idéntico en cualquier equipo al rehacer la partida.

const PASOS := 4  # puntos por curva


static func radio(a: Vector2, b: Vector2, c: Vector2, esc: Vector2) -> float:
	## Radio en metros de la curva más amplia que cabe en el vértice b, usando hasta la mitad de cada lado; INF si va derecho.
	var u := (b - a) * esc
	var v := (c - b) * esc
	var t := _tan_medio(u, v)
	return INF if t <= 0.0 else minf(u.length(), v.length()) * 0.5 / t


static func _tan_medio(u: Vector2, v: Vector2) -> float:
	## Tangente de la mitad del ángulo que se dobla al pasar de u a v.
	if u.is_zero_approx() or v.is_zero_approx():
		return 0.0
	var c := clampf(u.normalized().dot(v.normalized()), -1.0, 1.0)
	return sqrt((1.0 - c) / maxf(1.0 + c, 0.0001))


static func limpiar(tramos: Array[PackedVector2Array], mo: Dictionary, esc: Vector2) -> float:
	## Quita de cada tramo los quiebres que ese tipo no puede doblar, si cortar por ahí no lo aleja más de `corta_m` de la calle. Las
	## estaciones no se tocan. Devuelve los km que quedan fuera de la calle.
	var minimo := float(mo["curva_m"][0])
	var corta := float(mo["corta_m"])
	var km := 0.0
	if corta <= 0.0:
		return km
	for k in range(tramos.size()):
		var t := tramos[k]
		while t.size() > 2:
			var peor := minimo
			var cual := -1
			for j in range(1, t.size() - 1):
				var r := radio(t[j - 1], t[j], t[j + 1], esc)
				if r < peor and Geometry2D.get_closest_point_to_segment(t[j] * esc, t[j - 1] * esc, t[j + 1] * esc).distance_to(t[j] * esc) <= corta:
					peor = r
					cual = j
			if cual < 0:
				break
			km += ((t[cual + 1] - t[cual - 1]) * esc).length() / 1000
			t.remove_at(cual)
		tramos[k] = t
	return km


static func curvar(tramos: Array[PackedVector2Array], mo: Dictionary, esc: Vector2) -> Dictionary:
	## El recorrido con sus curvas, pasando por las estaciones: {pts, km_tramos, km, cerradas: [{p, m, i: estación anterior}], radios}.
	var base := PackedVector2Array()
	var est := {}  # vértice -> estación
	for k in range(tramos.size()):
		est[maxi(0, base.size() - 1)] = k
		base.append_array(tramos[k] if base.is_empty() else tramos[k].slice(1))
	est[base.size() - 1] = tramos.size()
	var quiere := float(mo["curva_m"][1])
	var pts := PackedVector2Array([base[0]])
	var radios := PackedFloat32Array()
	var cerradas: Array = []
	var kms := PackedFloat32Array()
	var desde := 0  # en pts, la última estación
	var ult := 0
	for i in range(1, base.size()):
		var b := base[i]
		if i == base.size() - 1:
			pts.append(b)
		else:
			var r := radio(base[i - 1], b, base[i + 1], esc)
			ult = int(est.get(i - 1, ult))
			if r < INF:
				radios.append(r)
				if r < float(mo["curva_m"][0]):
					cerradas.append({"p": b, "m": r, "i": ult})
			var en_estacion := _doblar(pts, base[i - 1], b, base[i + 1], minf(quiere, r * 0.9), esc, est.has(i))
			if est.has(i):
				kms.append(_largo(pts, desde, en_estacion, esc))
				desde = en_estacion
	kms.append(_largo(pts, desde, pts.size() - 1, esc))
	var km := 0.0
	for x in kms:
		km += x
	return {"pts": pts, "km_tramos": kms, "km": km, "cerradas": cerradas, "radios": radios}


static func _largo(pts: PackedVector2Array, a: int, b: int, esc: Vector2) -> float:
	var m := 0.0
	for j in range(a, b):
		m += ((pts[j + 1] - pts[j]) * esc).length()
	return m / 1000


static func _doblar(pts: PackedVector2Array, a: Vector2, b: Vector2, c: Vector2, r: float, esc: Vector2, pasa: bool) -> int:
	## Agrega la curva del vértice b. Si b es una estación (`pasa`), la curva pasa por ella. Devuelve el lugar que ocupa b en pts.
	var u := ((b - a) * esc).normalized()
	var v := ((c - b) * esc).normalized()
	var largo := r * _tan_medio((b - a) * esc, (c - b) * esc) if r < INF else 0.0
	var medio := (u + v).normalized()
	if largo < 1.0 or medio.is_zero_approx():  # casi derecho, o se devuelve
		pts.append(b)
		return pts.size() - 1
	var m := b * esc
	var p := m - u * largo
	var q := m + v * largo
	if not pasa:
		for k in range(PASOS + 1):
			var t := float(k) / PASOS
			pts.append((p * ((1.0 - t) * (1.0 - t)) + m * (2.0 * (1.0 - t) * t) + q * (t * t)) / esc)
		return pts.size() - 1
	for k in range(PASOS):  # de p a la estación, llegando con el rumbo del medio, y de ahí a q
		pts.append(_hermite(p, m, u * largo, medio * largo, float(k) / PASOS) / esc)
	pts.append(b)
	var en := pts.size() - 1
	for k in range(1, PASOS + 1):
		pts.append(_hermite(m, q, medio * largo, v * largo, float(k) / PASOS) / esc)
	return en


static func _hermite(p: Vector2, q: Vector2, tp: Vector2, tq: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return p * (2.0 * t3 - 3.0 * t2 + 1.0) + tp * (t3 - 2.0 * t2 + t) + q * (3.0 * t2 - 2.0 * t3) + tq * (t3 - t2)


static func minutos(kms: PackedFloat32Array, radios: PackedFloat32Array, ma: Dictionary) -> float:
	## Minutos de punta a punta. `ma`: {kmh: velocidad máxima, acel: m/s², parada_s, cruces_s: segundos por km en semáforos, lateral: m/s² que se
	## toleran en curva}. Entre estaciones muy juntas no se alcanza la velocidad máxima; en las curvas cerradas se frena y se vuelve a acelerar.
	var v := float(ma["kmh"]) * 1000 / 3600
	var ac := float(ma["acel"])
	var s := 0.0
	for k in kms:
		var m := k * 1000
		s += (m / v + v / ac if m > v * v / ac else 2.0 * sqrt(m / ac)) + float(ma["parada_s"]) + k * float(ma["cruces_s"])
	for r in radios:
		var vc := sqrt(float(ma["lateral"]) * r)
		if vc < v:
			s += (v - vc) * (v - vc) / (ac * v)
	return s / 60
