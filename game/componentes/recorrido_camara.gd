class_name RecorridoCamara
extends RefCounted
## Camino de la cámara que sigue la línea nueva en RecorridoObra3D, calculado una vez: el punto que mira es la línea suavizada
## (no salta en un zigzag) y el rumbo se suaviza y se limita en grados por muestra, así una esquina cerrada se toma como una curva
## amplia, sin tirón. Solo presentación.

const MUESTRAS := 480
const VENTANA_POS := 0.035  # fracción del recorrido que promedia la posición (y al menos VENTANA_MIN unidades)
const VENTANA_RUMBO := 0.09  # fracción que promedia el rumbo
const VENTANA_MIN := 3.0
const GIRO_MAX := 0.9  # grados por muestra (~25 °/s a la velocidad media del seguimiento)
const MEZCLA := 0.22  # al empezar y al terminar el seguimiento el rumbo se acerca al de la vista de la ciudad y al de la final
const CERCA_ATRAS := 0.25  # el tramo cercano del comienzo: fracciones de la distancia, la altura y la mira del seguimiento
const CERCA_ALTO := 0.27
const CERCA_DELANTE := 0.0
const CERCA_LADO := 0.3
const MEDIO := 0.18  # en el medio del recorrido, cuánto se aleja hacia la altura del seguimiento (0 = siempre cerca)
const MEZCLA_MAX := 100.0  # grados: más que esto, el seguimiento no se tuerce hacia la vista de la ciudad o la final

var _centros: Array[Vector3] = []
var _rumbos: Array[float] = []  # en radianes, sin saltos de 2π
var _acerca: Array[float] = []  # cuánto se acerca la cámara (1 = nada) cerca del borde de los datos del mapa


func preparar(en: Callable, largo: float, rumbo_ini: float, rumbo_fin: float) -> void:
	## en: Callable(s: float) -> Vector3, el punto de la línea en la fracción s (0..1); largo: largo total en unidades. rumbo_ini y
	## rumbo_fin: hacia dónde miran la vista de la ciudad y la final; el seguimiento empieza y termina girando hacia ellos, así las
	## transiciones casi no giran (antes, pasar a la vista final podía girar más de 100 °/s).
	var crudos: Array[Vector3] = []
	for i in range(MUESTRAS + 1):
		crudos.append(en.call(float(i) / MUESTRAS))
	_centros = _promedio(crudos, _ventana(VENTANA_POS, largo))
	var rumbo_crudo: Array[float] = []
	var previo := 0.0
	for i in range(MUESTRAS + 1):
		var d := _centros[mini(i + 1, MUESTRAS)] - _centros[maxi(i - 1, 0)]
		var a := atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 0.0001 else previo
		while a - previo > PI:
			a -= TAU
		while a - previo < -PI:
			a += TAU
		rumbo_crudo.append(a)
		previo = a
	var suaves := _promedio_f(rumbo_crudo, _ventana(VENTANA_RUMBO, largo))
	var tope := deg_to_rad(GIRO_MAX)
	for i in range(suaves.size()):  # mezcla con el rumbo de la vista de la ciudad al inicio y de la final al cierre
		var s_i := float(i) / MUESTRAS
		var u_ini := 1.0 - smoothstep(0.0, MEZCLA, s_i)
		var u_fin := smoothstep(1.0 - MEZCLA, 1.0, s_i)
		suaves[i] = _mezcla(suaves[i], rumbo_ini, u_ini)
		suaves[i] = _mezcla(suaves[i], rumbo_fin, u_fin)
	for _pasada in range(2):  # ida y vuelta: el giro se reparte antes y después de la esquina
		for i in range(1, suaves.size()):
			suaves[i] = suaves[i - 1] + clampf(suaves[i] - suaves[i - 1], -tope, tope)
		for i in range(suaves.size() - 2, -1, -1):
			suaves[i] = suaves[i + 1] + clampf(suaves[i] - suaves[i + 1], -tope, tope)
	_rumbos = _promedio_f(suaves, maxi(2, MUESTRAS / 40))  # redondea el empezar y terminar de cada giro (sin cambios bruscos de velocidad)


static func _mezcla(rumbo: float, vista: float, u: float) -> float:
	## Acerca el rumbo al de la vista solo si difieren menos de MEZCLA_MAX: una línea que parte o termina hacia el otro lado
	## dejaría la cámara mirando hacia atrás buena parte del recorrido; ahí el giro lo hace la transición.
	var objetivo := _cerca(vista, rumbo)
	return rumbo if absf(objetivo - rumbo) > deg_to_rad(MEZCLA_MAX) else lerpf(rumbo, objetivo, u)


static func _cerca(a: float, ref: float) -> float:
	## El mismo ángulo a, con la vuelta más cercana a ref (para girar por el lado corto).
	return a + TAU * round((ref - a) / TAU)


func _ventana(frac: float, largo: float) -> int:
	var unidades := maxf(frac * largo, VENTANA_MIN)
	return clampi(int(round(unidades / maxf(largo, 0.001) * MUESTRAS)), 1, MUESTRAS)  # una línea muy corta no dispara la ventana


static func _promedio(v: Array[Vector3], w: int) -> Array[Vector3]:
	var r: Array[Vector3] = []
	for i in range(v.size()):
		var suma := Vector3.ZERO
		var peso := 0.0
		for k in range(-w, w + 1):
			var j := clampi(i + k, 0, v.size() - 1)
			var p := 1.0 - absf(float(k)) / float(w + 1)  # triangular: sin bordes duros
			suma += v[j] * p
			peso += p
		r.append(suma / peso)
	return r


static func _promedio_f(v: Array[float], w: int) -> Array[float]:
	var r: Array[float] = []
	for i in range(v.size()):
		var suma := 0.0
		var peso := 0.0
		for k in range(-w, w + 1):
			var j := clampi(i + k, 0, v.size() - 1)
			var p := 1.0 - absf(float(k)) / float(w + 1)
			suma += v[j] * p
			peso += p
		r.append(suma / peso)
	return r


func en(s: float, atras: float, altura: float, delante: float) -> Array:
	## [posición, mira] en la fracción s.
	var x := clampf(s, 0.0, 1.0) * MUESTRAS
	var i := mini(int(x), MUESTRAS - 1)
	var u := x - float(i)
	var c := _centros[i].lerp(_centros[i + 1], u)
	var a := lerpf(_rumbos[i], _rumbos[i + 1], u)
	var dir := Vector3(sin(a), 0.0, cos(a))
	return [c - dir * atras + Vector3(0, altura, 0), c + dir * delante]



func con_acercamiento(s: float, atras: float, altura: float, delante: float, paradas: Array[float]) -> Array:
	## Como en_borde(), pero baja y cerca, detrás del vehículo y algo de costado, casi todo el recorrido (tercer repaso del 29-dic:
	## dos tercios del recorrido iban desde arriba y el tren se veía plano). Entre el segundo y el cuarto andén se aleja apenas, a
	## MEDIO del camino hacia la altura del seguimiento, para que se lean las calles y las combinaciones; en el último tramo vuelve
	## a bajar: la subida a la vista final (subida()) parte desde cerca.
	var lejos := en_borde(s, atras, altura, delante)
	if paradas.size() < 2:
		return lejos
	var n := paradas.size()
	var f := MEDIO * smoothstep(paradas[1] if n >= 3 else paradas[0], paradas[mini(3, n - 1)] if n >= 3 else lerpf(paradas[0], paradas[1], 0.6), s)
	f *= 1.0 - smoothstep(paradas[n - 2], 1.0, s)  # llega bajo y cerca al último andén; sube solo la subida (quinto repaso: ~1 s desde arriba antes)
	if f >= 1.0:
		return lejos
	var cerca := en(s, atras * CERCA_ATRAS, altura * CERCA_ALTO, delante * CERCA_DELANTE)
	var rumbo := Vector3(cerca[1] - cerca[0]) * Vector3(1, 0, 1)
	if rumbo.length() > 0.001:  # un poco hacia el costado: se ven las puertas, las ventanas y la franja, no solo el techo
		cerca[0] = (cerca[0] as Vector3) + rumbo.normalized().cross(Vector3.UP) * atras * CERCA_LADO
	return [(cerca[0] as Vector3).lerp(lejos[0], f), (cerca[1] as Vector3).lerp(lejos[1], f)]


func preparar_borde(atras: float, altura: float, delante: float, datos: Rect2, aspecto: float, fov: float) -> void:
	## Cerca del borde de los datos del mapa (más allá no hay calles: solo terreno vacío) la cámara se acerca y se empina hasta que
	## el borde de arriba de la pantalla vuelva a caer dentro. Se calcula una vez y se suaviza: sin tirones al empinarse.
	var f: Array[float] = []
	for i in range(MUESTRAS + 1):
		var s := float(i) / MUESTRAS
		var lo := 1.0
		if not _ve_dentro(en(s, atras, altura, delante), datos, aspecto, fov):
			lo = 0.15
			var hi := 1.0
			for _k in range(10):
				var mid := (lo + hi) * 0.5
				if _ve_dentro(en(s, atras * mid, altura, delante * mid), datos, aspecto, fov):
					lo = mid
				else:
					hi = mid
		f.append(lo)
	var w := maxi(2, MUESTRAS / 20)
	var minimos: Array[float] = []  # primero el mínimo de la vecindad: al suavizar no vuelve a asomar el borde
	for i in range(f.size()):
		var m := 1.0
		for k in range(maxi(0, i - w), mini(f.size(), i + w + 1)):
			m = minf(m, f[k])
		minimos.append(m)
	_acerca = _promedio_f(minimos, w)


func en_borde(s: float, atras: float, altura: float, delante: float) -> Array:
	## Como en(), con la cámara acercada cerca del borde de los datos (preparar_borde).
	if _acerca.is_empty():
		return en(s, atras, altura, delante)
	var x := clampf(s, 0.0, 1.0) * MUESTRAS
	var i := mini(int(x), MUESTRAS - 1)
	var f := lerpf(_acerca[i], _acerca[i + 1], x - float(i))
	return en(s, atras * f, altura, delante * f)


static func _ve_dentro(cam: Array, datos: Rect2, aspecto: float, fov: float) -> bool:
	## ¿Los rayos del borde de arriba de la pantalla (centro y esquinas) tocan el suelo dentro de los datos?
	var pos: Vector3 = cam[0]
	var frente := (Vector3(cam[1]) - pos).normalized()
	var der := frente.cross(Vector3.UP).normalized()
	var arriba := der.cross(frente)
	var t := tan(deg_to_rad(fov * 0.5))
	for lado in [-1.0, 0.0, 1.0]:
		var rayo: Vector3 = frente + arriba * t + der * (t * aspecto * lado)
		if rayo.y >= -0.01:
			return false
		var suelo: Vector3 = pos + rayo * (pos.y / -rayo.y)
		if not datos.has_point(Vector2(suelo.x, suelo.z)):
			return false
	return true


static func encuadre(puntos: Array[Vector3], aspecto: float, fov: float, recorte := 1.0) -> Array:
	## [posición, mira] de una cámara alta y casi vertical que encuadra los puntos entre el título (arriba) y la ficha (abajo).
	## recorte < 1 deja salir algo de los lados (en vertical, para no mostrar terreno vacío arriba y abajo).
	var lo := puntos[0]
	var hi := puntos[0]
	for p in puntos:
		lo = lo.min(p)
		hi = hi.max(p)
	var tv := tan(deg_to_rad(fov) * 0.5)
	var alto_vis := maxf((hi.z - lo.z) * 0.5 / (tv * 0.56), (hi.x - lo.x) * 0.5 / (tv * aspecto * 0.62) * recorte) * 1.08  # margen a los lados para los nombres
	var mira := (lo + hi) * 0.5 + Vector3(0, 0, (hi.z - lo.z) * 0.05)
	return [mira + Vector3(0, alto_vis, alto_vis * 0.18), mira]


static func encuadre_eje(puntos: Array[Vector3], aspecto: float, fov: float, dir_fin: Vector3) -> Array:
	## Como encuadre(), pero en pantalla vertical gira la vista para que el eje largo de la línea quede de arriba abajo (quinto repaso:
	## un tranvía de este a oeste ocupaba una franja y dejaba media pantalla vacía). De los dos sentidos del eje, el que deja el norte
	## más arriba (un mapa de Santiago al revés desorienta); si el eje va casi de este a oeste, el más cercano a dir_fin (hacia donde
	## va el seguimiento al terminar), para que la subida gire poco.
	if aspecto >= 0.8 or puntos.size() < 2:
		return encuadre(puntos, aspecto, fov)
	var c := Vector3.ZERO
	for p in puntos:
		c += p
	c /= float(puntos.size())
	var sxx := 0.0
	var szz := 0.0
	var sxz := 0.0
	for p in puntos:
		sxx += (p.x - c.x) * (p.x - c.x)
		szz += (p.z - c.z) * (p.z - c.z)
		sxz += (p.x - c.x) * (p.z - c.z)
	var th := 0.5 * atan2(2.0 * sxz, sxx - szz)  # eje largo: (cos th, 0, sin th)
	var a := atan2(cos(th), sin(th))
	var norte := absf(angle_difference(a, PI))  # rumbo PI: mirar hacia el norte (-z), como la vista de la ciudad
	if absf(norte - PI * 0.5) < PI / 9.0:
		a = a if absf(angle_difference(a, atan2(dir_fin.x, dir_fin.z))) <= PI * 0.5 else a + PI
	elif norte > PI * 0.5:
		a += PI
	var f := Vector3(sin(a), 0.0, cos(a))  # arriba en pantalla, sobre el suelo
	var r := f.cross(Vector3.UP)  # derecha en pantalla
	var u0 := INF
	var u1 := -INF
	var v0 := INF
	var v1 := -INF
	for p in puntos:
		u0 = minf(u0, p.dot(r))
		u1 = maxf(u1, p.dot(r))
		v0 = minf(v0, p.dot(f))
		v1 = maxf(v1, p.dot(f))
	var tv := tan(deg_to_rad(fov) * 0.5)
	var alto_vis := maxf((v1 - v0) * 0.5 / (tv * 0.56), (u1 - u0) * 0.5 / (tv * aspecto * 0.62)) * 1.08
	var mira := r * (u0 + u1) * 0.5 + f * ((v0 + v1) * 0.5 - (v1 - v0) * 0.05)
	mira.y = c.y
	return [mira + Vector3(0, alto_vis, 0) - f * alto_vis * 0.18, mira]


static func bajada(desde: Vector3, hasta: Vector3, x: float) -> Vector3:
	## Posición de la cámara al bajar de la vista de la ciudad a la calle: la altura cae en proporción (la imagen se acerca a
	## ritmo parejo y frena suave) y el desplazamiento lateral termina antes, cuando aún se ve desde alto.
	var u := smoothstep(0.0, 1.0, x)
	var lado := smoothstep(0.0, 0.8, x)
	var p := desde.lerp(hasta, lado)
	if desde.y > 0.01 and hasta.y > 0.01:
		p.y = hasta.y * pow(desde.y / hasta.y, 1.0 - u)
	else:
		p.y = lerpf(desde.y, hasta.y, u)
	return p


static func subida(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, u: float) -> Array:
	## [posición, mira, giro] de la subida del seguimiento a la vista final en u (0..1): el giro va por el arco corto, el punto que
	## mira queda siempre al centro (antes, a medio camino la cámara miraba al horizonte y la línea quedaba en un borde) y la
	## distancia crece en proporción (de cerca a lejos se aleja parejo, sin que casi todo pase al final).
	var giro := mirar(p0, m0).slerp(mirar(p1, m1), u)
	var mira := m0.lerp(m1, u)
	var d0 := maxf(p0.distance_to(m0), 0.01)
	var d := d0 * pow(maxf(p1.distance_to(m1), 0.01) / d0, u)
	return [mira + Basis(giro) * Vector3(0.0, 0.0, d), mira, giro]


static func mirar(desde: Vector3, hacia: Vector3) -> Quaternion:
	## Giro de una cámara en desde que mira a hacia.
	return Basis.looking_at(hacia - desde, Vector3.UP).get_rotation_quaternion()


static func dentro(vista: Array, linea: Array[Vector3], red: Array[Vector3], aspecto: float, fov: float) -> Array:
	## Corre una toma horizontal hacia el centro de la red (menos campo vacío a un lado), sin sacar la línea ni sus nombres.
	var lo := red[0]
	var hi := red[0]
	for p in red:
		lo = lo.min(p)
		hi = hi.max(p)
	var x0 := INF
	var x1 := -INF
	for p in linea:
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
	var mira: Vector3 = vista[1]
	var medio := ((vista[0] as Vector3).y - mira.y) * tan(deg_to_rad(fov) * 0.5) * aspecto  # medio ancho visible
	var dx := clampf((lo.x + hi.x) * 0.5 - mira.x, x1 + medio * 0.4 - medio - mira.x, x0 - medio * 0.1 + medio - mira.x)  # hacia el centro de la red; la línea y los nombres de sus estaciones, dentro
	if aspecto < 1.2:
		dx = 0.0
	return [(vista[0] as Vector3) + Vector3(dx, 0, 0), mira + Vector3(dx, 0, 0)]
