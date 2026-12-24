class_name CifraViva
extends RefCounted
## Indicadores que se mueven cuando cambian: la cifra cuenta del valor anterior al nuevo, la barra se llena desde donde estaba, el
## elemento destella (verde si el cambio conviene, coral si no) y «+1,2» flota a su lado. Cada nodo recuerda su último valor: la
## primera pintura no cuenta desde cero ni inventa una variación, pintar otra vez lo mismo no repite nada y dos cambios seguidos
## terminan en el último. Lo que se rehace entero (fichas, hojas) recuerda por clave y por partida. Solo presentación.

const DUR := 0.55
const MINIMO := 0.05  # menos de media décima se escribiría «+0,0»: no se anuncia

static var _memoria: Dictionary = {}  # clave -> último valor visto de la partida `_dueno`
static var _dueno: int = 0
static var _vistos: Dictionary = {}  # clave -> marca de lo último que ya se animó


static func conviene(ind: String, delta: float) -> bool:
	## ¿El cambio es bueno para el jugador? Que suba el riesgo, la tensión o el rival es malo.
	return (delta > 0.0) != (ind in ["riesgo_ejecucion", "tension", "rival"])


static func cifra(l: Label, valor: float, formato: Callable, clave: String = "") -> float:
	## Pinta `valor` en la etiqueta y devuelve cuánto cambió (0 en la primera pintura o si la etiqueta pasa a mostrar otra cosa: `clave`).
	var conocido: bool = l.has_meta("_cv_valor") and String(l.get_meta("_cv_clave", "")) == clave
	var previo := float(l.get_meta("_cv_valor")) if conocido else valor
	var visto := float(l.get_meta("_cv_visto", previo)) if conocido else valor
	l.set_meta("_cv_valor", valor)
	l.set_meta("_cv_clave", clave)
	var cuenta := Movimiento.activo() and not Movimiento.lector() and l.is_visible_in_tree()
	if cuenta and conocido and previo == valor and _corriendo(l, "_cv_tw"):  # se repintó a mitad de la cuenta: que termine sola (igualdad exacta: una aproximada dejaba la cifra vieja si el cambio era mínimo)
		return 0.0
	_matar(l, "_cv_tw")
	if not cuenta or formato.call(visto) == formato.call(valor):
		l.set_meta("_cv_visto", valor)
		l.text = formato.call(valor)
		return valor - previo
	l.text = formato.call(visto)
	var tw := l.create_tween()
	l.set_meta("_cv_tw", tw)
	tw.tween_method(func(v: float) -> void:
		l.set_meta("_cv_visto", v)
		l.text = formato.call(v), visto, valor, DUR).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return valor - previo


static func llenar(c: Control, fraccion: float) -> void:
	## Barra dibujada con el meta «frac» (0 a 1): se llena desde donde está; la primera vez aparece ya en su valor.
	var conocida := c.has_meta("_cv_frac")
	var misma := conocida and is_equal_approx(float(c.get_meta("_cv_frac")), fraccion)
	c.set_meta("_cv_frac", fraccion)
	if misma and Movimiento.activo() and _corriendo(c, "_cv_tw_barra"):
		return
	_matar(c, "_cv_tw_barra")
	var ahora := float(c.get_meta("frac", fraccion))
	if not conocida or not Movimiento.activo() or is_equal_approx(ahora, fraccion):
		c.set_meta("frac", fraccion)
		c.queue_redraw()
		return
	var tw := c.create_tween()
	c.set_meta("_cv_tw_barra", tw)
	tw.tween_method(func(f: float) -> void:
		c.set_meta("frac", f)
		c.queue_redraw(), ahora, fraccion, DUR).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func resaltar(c: Control, ind: String, delta: float, capa: Control = null, critico: bool = false) -> void:
	## Destello y «+1,2» sobre el elemento. Si una pantalla de `capa` lo tapa (telón, noticiero, evento), espera a que se vaya y entonces
	## muestra la suma de lo que cambió mientras tanto. `critico`: cruzó a zona de peligro, late en rojo.
	if not Movimiento.activo():
		olvidar_pendiente(c)
		return
	if absf(delta) < 0.0001 and not critico:
		return
	c.set_meta("_cv_delta", float(c.get_meta("_cv_delta", 0.0)) + delta)
	c.set_meta("_cv_critico", bool(c.get_meta("_cv_critico", false)) or critico)
	if bool(c.get_meta("_cv_espera", false)):
		return
	c.set_meta("_cv_espera", true)
	_mostrar.call_deferred(c.get_instance_id(), capa.get_instance_id() if capa != null else 0, ind)


static func olvidar_pendiente(c: Control) -> void:
	## Borra la variación acumulada (el elemento pasa a mostrar otro indicador o se apagaron las animaciones).
	c.remove_meta("_cv_delta")
	c.remove_meta("_cv_critico")


static func _mostrar(id_c: int, id_capa: int, ind: String) -> void:
	var c := instance_from_id(id_c) as Control if is_instance_id_valid(id_c) else null
	if c == null:
		return
	if not c.is_inside_tree() or not Movimiento.activo():  # se cerró su panel o se apagaron las animaciones mientras esperaba: no queda nada pendiente
		olvidar_pendiente(c)
		c.set_meta("_cv_espera", false)
		return
	var capa := instance_from_id(id_capa) as Control if is_instance_id_valid(id_capa) else null
	var tapa := _tapa(capa, c)
	if tapa != null:
		_quitar_flotante(c)  # la cifra flotante de antes no asoma sobre la pantalla que tapa
		tapa.tree_exited.connect(func() -> void: _mostrar.call_deferred(id_c, id_capa, ind), CONNECT_ONE_SHOT)
		return
	var delta := float(c.get_meta("_cv_delta", 0.0))
	var critico := bool(c.get_meta("_cv_critico", false))
	olvidar_pendiente(c)
	c.set_meta("_cv_espera", false)
	if critico:
		Movimiento.latido(c, 1.16)
		_destellar(c, Tema.ROJO, 1.2)
	if absf(delta) < MINIMO:
		return
	var bueno := conviene(ind, delta)
	if not critico:
		_destellar(c, Tema.bien() if bueno else Tema.mal())
	if not _hay_aviso(capa, c):
		_flotar(c, delta, bueno)


static func _hay_aviso(capa: Control, c: Control) -> bool:
	## Con un aviso abierto bajo el elemento, la cifra flotante caería sobre su texto: basta el destello (la carta jugada ya muestra sus barras).
	if capa == null:
		return false
	var r := c.get_global_rect()
	var franja := Rect2(r.position.x, r.end.y, r.size.x, 32.0)
	return capa.get_children().any(func(h: Node) -> bool: return h is Toast and (h as Toast).visible and (h as Toast).get_global_rect().intersects(franja))


static func _tapa(capa: Control, c: Control) -> Control:
	## La pantalla de `capa` que cubre el elemento, si hay una (los avisos que dejan pasar el toque no cuentan).
	if capa == null:
		return null
	var centro := c.get_global_rect().get_center()
	for h in capa.get_children():
		var k := h as Control
		if k != null and not k is Toast and k.visible and k.mouse_filter == Control.MOUSE_FILTER_STOP and not k.is_queued_for_deletion() and k.get_global_rect().has_point(centro):
			return k
	return null


static func _destellar(c: Control, color: Color, dur: float = 0.6) -> void:
	## Como Movimiento.destello, pero el color nuevo reemplaza al destello anterior en vez de pelear con él.
	_matar(c, "_cv_tw_luz")
	c.modulate = Color.WHITE.lerp(color, 0.65)
	var tw := c.create_tween()
	c.set_meta("_cv_tw_luz", tw)
	tw.tween_property(c, "modulate", Color.WHITE, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func _flotar(c: Control, delta: float, bueno: bool) -> void:
	_quitar_flotante(c)  # dos cambios seguidos: no se enciman
	if not _a_la_vista(c):
		return
	var ancla := Control.new()  # bajo el elemento: la variación sube hasta su borde sin cruzarse con el rótulo ni con la cifra
	ancla.top_level = true
	ancla.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(ancla)
	var r := c.get_global_rect()
	ancla.size = Vector2(r.size.x, 1.0)
	ancla.global_position = Vector2(r.position.x, r.end.y + 17.0)
	c.set_meta("_cv_flotante", ancla.get_instance_id())
	Movimiento.variacion(ancla, Tema.dec_signo(delta), bueno)
	var tw := ancla.create_tween()
	tw.tween_interval(1.25)
	tw.tween_callback(ancla.queue_free)


static func _a_la_vista(c: Control) -> bool:
	## Dentro de una lista desplazada, lo que quedó fuera de su ventana no tiene dónde flotar: saldría encima de otra parte de la pantalla.
	var r := c.get_global_rect()
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer and not (p as Control).get_global_rect().has_point(Vector2(r.get_center().x, r.end.y)):
			return false
		p = p.get_parent()
	return true


static func _quitar_flotante(c: Control) -> void:
	var id := int(c.get_meta("_cv_flotante", 0))
	if id != 0 and is_instance_id_valid(id):
		(instance_from_id(id) as Node).queue_free()
	c.remove_meta("_cv_flotante")


static func contador(l: Label, n: int, marco: Control) -> void:
	## Contador pequeño (balas de plata): el número se escribe al tiro y su marco late si cambió.
	var previo := int(l.get_meta("_cv_valor", n))
	l.set_meta("_cv_valor", n)
	l.text = str(n)
	if previo != n:
		Movimiento.latido(marco, 1.14)


# ------------------------------------------------------------------ pantallas que se rehacen enteras
static func recordar(dueno: Object, clave: String, valor: float) -> float:
	## Último valor visto de `clave` en esta partida (el mismo `valor` si es la primera vez o si se cargó otra partida); guarda el nuevo.
	var id := dueno.get_instance_id() if dueno != null else 0
	if id != _dueno:
		_dueno = id
		_memoria.clear()
	var previo := float(_memoria.get(clave, valor))
	_memoria[clave] = valor
	return previo


static func rehecha(l: Label, dueno: Object, clave: String, valor: float, formato: Callable, ind: String = "") -> void:
	## Etiqueta recién creada que reemplaza a otra: cuenta desde lo que se vio la última vez, con destello y «+1,2».
	var previo := recordar(dueno, clave, valor)
	l.text = formato.call(valor)
	if not Movimiento.activo() or absf(valor - previo) < MINIMO:
		return
	l.set_meta("_cv_valor", valor)
	Movimiento.contar(l, valor, formato, previo, DUR)
	var bueno := conviene(ind, valor - previo)
	_destellar(l, Tema.bien() if bueno else Tema.mal())
	var tw := l.create_tween()  # un instante después: el contenedor ya ubicó la etiqueta
	tw.tween_interval(0.05)
	tw.tween_callback(func() -> void: _flotar(l, valor - previo, bueno))


static func es_nuevo(clave: String, marca: int) -> bool:
	## Verdadero solo la primera vez que se muestra algo con esa marca (el mismo informe abierto de nuevo no repite su animación).
	if int(_vistos.get(clave, 0)) == marca:
		return false
	_vistos[clave] = marca
	return true


# ------------------------------------------------------------------ gráficos
static func trazar(c: Control, dur: float = 0.9) -> void:
	## El gráfico se dibuja de 0 a 1 (meta «avance») cuando entra en pantalla: si está más abajo en la lista, espera a que se llegue a él.
	if not Movimiento.activo():
		c.set_meta("avance", 1.0)
		return
	c.set_meta("avance", 0.0)
	var ojo := VisibleOnScreenNotifier2D.new()
	var medir := func() -> void: ojo.rect = Rect2(0.0, c.size.y * 0.5, maxf(1.0, c.size.x), 4.0)
	medir.call()
	c.resized.connect(medir)
	c.add_child(ojo)
	ojo.screen_entered.connect(func() -> void:
		c.resized.disconnect(medir)
		ojo.queue_free()
		if not Movimiento.activo():  # se apagaron antes de llegar al gráfico
			c.set_meta("avance", 1.0)
			c.queue_redraw()
			return
		c.create_tween().tween_method(func(t: float) -> void:
			c.set_meta("avance", t)
			c.queue_redraw(), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)


static func recorte(linea: PackedVector2Array, t: float) -> PackedVector2Array:
	## Los primeros `t` (0 a 1) de una línea de puntos igualmente espaciados, con la punta interpolada.
	if t >= 1.0 or linea.size() < 2:
		return linea
	var x := clampf(t, 0.0, 1.0) * float(linea.size() - 1)
	var n := int(x)
	var r := linea.slice(0, n + 1)
	r.append(linea[n].lerp(linea[n + 1], x - float(n)))
	return r


static func _corriendo(n: Object, clave: String) -> bool:
	var tw := (n.get_meta(clave) if n.has_meta(clave) else null) as Tween
	return tw != null and tw.is_valid() and tw.is_running()


static func _matar(n: Object, clave: String) -> void:
	var tw := (n.get_meta(clave) if n.has_meta(clave) else null) as Tween
	if tw != null and tw.is_valid():
		tw.kill()
	n.remove_meta(clave)
