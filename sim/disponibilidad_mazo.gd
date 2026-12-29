class_name DisponibilidadMazo
extends RefCounted
## Base de MotorMazo: disponibilidad de las cartas para el mazo y la mano con la misma regla que MotorGabinete.disponible, pero con lo fijo de
## cada carta ya leído en IndicesCartas (clase = categoría y años; evento, fiscal y meta aparte) y la respuesta por clase guardada mientras no
## cambien sus entradas (firma del gabinete, etapa y año de mandato). No guarda el motor: se pasa en `_preparar_disp`.
## Consulta en línea (el estado no cambia entre `_preparar_disp` y las consultas), igual a `_disp(carta)`:
##   v = _dix.get(id); si v != null y carta es _dcart[v]: k = _dk[v]; b = _km[k] (0: _clase(k)); disponible = b == 2 and (_dr[v] < 0 or _rara(_dr[v]))

var _dx: IndicesCartas  # índice con que se ligaron los arreglos de abajo (referencias a los de IndicesCartas, de solo lectura)
var _dix: Dictionary = {}
var _dcart: Array[Dictionary] = []
var _dk := PackedInt32Array()
var _dr := PackedInt32Array()
var _desr: Dictionary = {}  # IndicesCartas.es_real (id -> bool), ligado con los demás
var _km := PackedByteArray()  # por clase: 0 sin calcular, 1 no disponible, 2 disponible (categoría, etapa y años)
var _co := PackedByteArray()  # por categoría de IndicesCartas.cats: 0 sin calcular, 1 no circula, 2 circula (= MotorGabinete.categoria_circula)
var _dgab: MotorGabinete
var _dest: EstadoSimulacion  # estado del recorrido (evento, fiscal y meta se leen de él solo para las cartas que los piden)
var _dfirma: int = 0  # hash del gabinete con que se calcularon _co y _km
var _detapa: String = ""
var _dopo: bool = false
var _dturno: int = -1  # semana y días por turno con que se leyó _danio
var _ddpt: int = -1
var _danio: int = 0
var _dv0: int = 0  # días del mandato de la semana en curso (en el gobierno; fuera de él, el día 1): la «vigencia» de las cartas propias
var _dv1: int = 0


func _preparar_disp(_m: MotorTurno, est: EstadoSimulacion) -> void:
	## Lee el estado del que depende la disponibilidad. Llamar antes de cada recorrido; entre esta llamada y las consultas el estado no debe cambiar.
	_dest = est
	var f := est.gabinete.hash()  # la misma firma con que MotorGabinete guarda sus categorías activas
	if f != _dfirma or est.etapa != _detapa or not is_same(_m.indices, _dx) or not is_same(_m.gabinete, _dgab):
		_dfirma = f
		_detapa = est.etapa
		_dopo = _detapa == "oposicion"
		_dgab = _m.gabinete
		var ix := _m.indices
		_dx = ix
		_dix = ix.d_ix
		_dcart = ix.d_cartas
		_dk = ix.d_k
		_dr = ix.d_rara
		_desr = ix.es_real
		_co.resize(ix.cats.size())
		_co.fill(0)
		_km.resize(ix.k_cat.size())
		_km.fill(0)
		_dturno = -1
	if est.turno_actual != _dturno or est.dias_por_turno != _ddpt:
		_dturno = est.turno_actual
		_ddpt = est.dias_por_turno
		var gob := est.etapa == "gobierno"
		_dv0 = (_dturno - 1) * _ddpt + 1 if gob else 1
		_dv1 = _dturno * _ddpt if gob else 1
		var a := _dgab.anio_gobierno()
		if a != _danio:
			_danio = a
			_km.fill(0)


func _clase(k: int) -> int:
	## Disponibilidad de la clase `k` (2 sí, 1 no) por categoría, etapa y años; la guarda en `_km`.
	var c := _dx.k_cat[k]
	var b := _co[c]
	if b == 0:
		b = 2 if _dgab.categoria_circula(_dx.cats[c]) else 1
		_co[c] = b
	if b == 2 and not _dopo and (_danio < _dx.k_desde[k] or _danio > _dx.k_hasta[k]):
		b = 1  # en la oposición circulan sus cartas sin mirar sus años (como en disponible)
	_km[k] = b
	return b


func _rara(r: int) -> bool:
	## Condiciones de evento, fiscal mínimo, meta y vigencia de la carta `r` de IndicesCartas.d_marca (se consultan solo si su clase está
	## disponible). Vigencia: la carta propia circula solo en las semanas que tocan sus días del mandato (Epoca: dentro de su fecha).
	if _dopo:
		return true
	var mk := _dx.d_marca[r]
	if (mk & 8) != 0 and (_dv1 < _dx.d_vlo[r] or _dv0 > _dx.d_vhi[r]):
		return false
	if (mk & 1) != 0 and not _dest.eventos_ocurridos.has(_dx.d_ev[r]):
		return false
	if (mk & 2) != 0 and float(_dest.indicadores.get("fiscal", 0.0)) < _dx.d_fmin[r]:
		return false
	return (mk & 4) == 0 or _dest.metas_cumplidas.has(_dx.d_meta[r])


func _disp(carta: Dictionary) -> bool:
	## = MotorGabinete.disponible(carta) con el estado de `_preparar_disp`; una carta fuera del índice (o una copia) se revisa como siempre.
	var v: Variant = _dix.get(carta.get("id"))
	if v == null or not is_same(carta, _dcart[v]):
		return _dgab.disponible(carta)
	var k := _dk[v]
	var b := _km[k]
	if b == 0:
		b = _clase(k)
	return b == 2 and (_dr[v] < 0 or _rara(_dr[v]))
