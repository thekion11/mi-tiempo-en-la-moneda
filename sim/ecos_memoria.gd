class_name EcosMemoria
extends RefCounted
## Consecuencias con memoria (ronda 17, 22-dic-2026; dueño: «profunidzar en mecanicas»). Los ecos diferidos de las cartas («dif_…») salían
## con el mismo texto cada vez que se repetían (la mitad de los ~200 ecos de un mandato repetía uno ya visto). Ahora la primera vez se lee
## el texto de la carta; desde la segunda, una variante que lo recuerda («Otra vez…», «Ya es la 3.ª vez…») con una referencia a lo que
## hiciste desde entonces: cuántas semanas pasaron, cuánto cambió tu aprobación y cuántas leyes del mismo tema aprobaste. Solo cambia el
## texto del aviso: los efectos son los de siempre. Lee el registro de acciones (consecuencias, cierres de semana y votaciones) con el
## índice compartido; no guarda estado (solo una caché que se rehace sola). Plantillas en data/lineas_personajes.json › ecos (con su traducción).

const _NADA := {}

var _ref: WeakRef
var _por_origen: Dictionary = {}  # caché (no es estado): origen -> posiciones de sus consecuencias en el registro
var _reg_visto: Array = []  # registro y lista del índice con que se armó la caché (si el índice se rehizo, la caché también)
var _pos_visto: Array = []
var _leidas := 0  # consecuencias del índice ya repartidas en la caché
var _vot_cat: Dictionary = {}  # caché (r14-rendimiento): categoría -> posiciones en la lista «votacion» del índice de las aprobadas de esa categoría
var _vot_visto: Array = []
var _vot_leidas := 0


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _plantillas() -> Dictionary:
	return FichasPersonajes.lineas().get("ecos", _NADA)


var _titulos: Dictionary = {}  # caché de titulo (no es estado): origen -> [título, largo, texto]


func titulo(origen: String) -> String:
	## «Consecuencia: «Título de la carta o evento»» en vez del mismo título genérico 260 veces por mandato (revisión 16-dic, E14).
	var _m: MotorTurno = _ref.get_ref()
	var t := String(_m._cartas_por_id.get(origen, _NADA).get("titulo", ""))
	if t == "":
		var ev := _m.eventos
		ev._indice()
		t = String(ev._por_id.get(origen, _NADA).get("titulo", ""))
	var n := int(_m.catalogo_leyes["director_eventos"]["largo_titulo_consecuencia"])
	var c: Variant = _titulos.get(origen)
	if c == null or c[0] != t or c[1] != n:  # el recorte y el texto solo se arman si cambió el título (idioma) o el largo
		c = [t, n, "Consecuencia: «%s»" % TextoEs.recortar(t, n) if t != "" else "Consecuencia de tu decisión"]  # corte por palabra (R1-contenido)
		_titulos[origen] = c
	return c[2]


func texto(p: Dictionary) -> String:
	## Texto del aviso de la consecuencia diferida `p` (un pendiente de carta que vence ahora), con memoria de las veces anteriores.
	var _m: MotorTurno = _ref.get_ref()
	var base := String(p.get("texto", ""))
	var pl := _plantillas()
	var origen := String(p["origen"])
	if pl.is_empty() or base == "":
		return base
	var reg := _m.estado.registro_acciones
	var ix := _m.mod.reg_idx.al_dia(reg)
	var antes: Array = _anteriores(reg, ix.de("consecuencia")).get(origen, [])  # las de la misma carta (en todo el registro: también otros gobiernos)
	var n := antes.size()
	if n == 0:
		return base
	var carta: Dictionary = _m._cartas_por_id.get(origen, _NADA)
	var titulo := String(carta.get("titulo", ""))
	if titulo == "":  # consecuencia de un evento, no de una carta: sin título que repetir
		return base
	var h := Huella.fnv32("%d:%s:%d" % [_m.estado.semilla, origen, n])
	var lista: Array = pl["racha"] if n >= int(pl.get("racha_desde", 4)) else pl["repetido"]
	var mem := _memoria(reg, ix, int(antes[0]), int(antes[-1]), String(carta.get("categoria", "")), h, pl["memoria"])
	return String(lista[(n + h) % lista.size()]).format({"titulo": titulo, "texto": base, "n": n + 1, "mem": mem})


func _anteriores(reg: Array, pos: Array) -> Dictionary:
	## Posiciones de las consecuencias por carta, al día con el registro (se agregan solo las nuevas; si el registro cambió, se rehace).
	if not is_same(reg, _reg_visto) or not is_same(pos, _pos_visto) or pos.size() < _leidas:
		_por_origen = {}
		_reg_visto = reg
		_pos_visto = pos
		_leidas = 0
	for k in range(_leidas, pos.size()):
		(_por_origen.get_or_add(String(reg[pos[k]]["detalle"].get("origen", "")), []) as Array).append(pos[k])
	_leidas = pos.size()
	return _por_origen


func _memoria(reg: Array, ix: IndiceRegistro, primera: int, ultima: int, cat: String, h: int, m: Dictionary) -> String:
	## Una referencia a lo que pasó desde la primera vez (o la última): semanas, aprobación o leyes del mismo tema. Rota entre las que aplican.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var ops: Array = []  # [clave de la plantilla, clave, valor] de las que aplican: solo se arma el texto de la elegida
	var semanas := (e.dia_actual - int(reg[primera]["dia"])) / maxi(1, e.dias_por_turno)
	if semanas > 0:
		ops.append(["hace_1" if semanas == 1 else "hace", "s", semanas])
	var cierres: Array = ix.de("cierre_turno")
	var i := IndiceRegistro.desde_pos(cierres, primera)
	if i < cierres.size():
		var apr := e.ind("aprobacion")
		var d := apr - float(reg[cierres[i]]["detalle"].get("aprobacion", apr))
		if absf(d) >= 1.0:
			var pts := roundi(absf(d))
			ops.append([("sube" if d > 0.0 else "baja") + ("_1" if pts == 1 else ""), "d", pts])
	var vs: Array = ix.de("votacion")
	var por_cat: Variant = _aprobadas(reg, vs).get(cat)  # = contar desde `ultima` las votaciones aprobadas de esa categoría, sin recorrerlas
	var leyes := 0 if por_cat == null else (por_cat as PackedInt32Array).size() - (por_cat as PackedInt32Array).bsearch(IndiceRegistro.desde_pos(vs, ultima))
	if leyes > 0:
		ops.append(["leyes_1" if leyes == 1 else "leyes", "k", leyes])
	if ops.is_empty():
		return String(m["siempre"])
	var op: Array = ops[(h >> 4) % ops.size()]
	return String(m[op[0]]).format({op[1]: op[2]})



func _aprobadas(reg: Array, vs: Array) -> Dictionary:
	## Posiciones (en la lista «votacion» del índice) de las votaciones aprobadas, por categoría de la carta; al día con el registro como _anteriores.
	if not is_same(reg, _reg_visto) or not is_same(vs, _vot_visto) or vs.size() < _vot_leidas:
		_vot_cat = {}
		_vot_visto = vs
		_vot_leidas = 0
	var cpi: Dictionary = (_ref.get_ref() as MotorTurno)._cartas_por_id
	for k in range(_vot_leidas, vs.size()):
		var dv: Dictionary = reg[vs[k]]["detalle"]
		if bool(dv.get("aprobada", false)):
			var c := String(cpi.get(String(dv.get("carta", "")), _NADA).get("categoria", ""))
			var l: PackedInt32Array = _vot_cat.get(c, PackedInt32Array())
			l.append(k)
			_vot_cat[c] = l
	_vot_leidas = vs.size()
	return _vot_cat
