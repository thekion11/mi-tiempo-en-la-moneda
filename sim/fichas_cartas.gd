class_name FichasCartas
extends RefCounted
## Ficha compilada de cada carta (§EX, ronda 4 de rendimiento): lo que jugar una carta lee de su diccionario (categoría, si es única,
## ley, obra, propuesta, riesgo, diferido, costo fiscal y sus efectos con las banderas de aprobación y de signo), leído una sola vez
## por carta. Las cartas del catálogo no cambian durante la partida; la ficha vale mientras la carta sea el mismo diccionario (una
## carta suelta de una prueba con el mismo id se vuelve a compilar). Las fichas viven en los índices del catálogo (IndicesCartas.fichas),
## que se comparten entre partidas. Solo una caché: no guarda estado de la partida ni usa el RNG.

enum {
	CARTA,  # el diccionario de la carta (identidad con que se compiló)
	ID,
	CAT,
	UNICA,
	LEY,  # requisitos.ley (null si no es ley)
	PROP,  # abre_propuesta_comite (null si no abre propuesta)
	OBRA,  # obra (null si no tiene)
	EFS,  # carta["efectos"] (el mismo arreglo)
	APR,  # PackedByteArray: 1 si el efecto es de aprobación
	POS,  # PackedByteArray: 1 si su delta es positivo
	RIESGO,  # bool: tiene riesgo
	DIFERIDO,  # bool: tiene efecto diferido
	CF,  # costo fiscal (MotorLegal.costo_fiscal de sus efectos)
	CAP,  # capital que resta (MotorCartas.costo_capital)
}  # posición de cada campo en la ficha

var _ref: WeakRef  # referencia débil a MotorCartas (para llegar a los índices del motor)
var _ix: IndicesCartas = null  # índices del catálogo del motor (se leen la primera vez)
var _fichas: Dictionary = {}  # = _ix.fichas: id -> ficha


func _init(p_cartas: MotorCartas) -> void:
	_ref = weakref(p_cartas)


func de(carta: Dictionary) -> Array:
	## Ficha de la carta (la compila la primera vez que se juega o se consulta).
	if _ix == null:
		_ix = ((_ref.get_ref() as MotorCartas)._ref.get_ref() as MotorTurno).indices
		_fichas = _ix.fichas
	var f: Variant = _fichas.get(carta["id"])
	if f != null and is_same(f[CARTA], carta):
		return f
	return _compilar(carta)


func _compilar(carta: Dictionary) -> Array:
	var efs: Array = carta["efectos"]
	var apr := PackedByteArray()
	var pos := PackedByteArray()
	for ef in efs:
		apr.append(1 if ef["ind"] == "aprobacion" else 0)
		pos.append(1 if float(ef["delta"]) > 0.0 else 0)
	var ley: Variant = carta["requisitos"]["ley"]
	var prop: Variant = carta.get("abre_propuesta_comite", null)
	var id: String = carta["id"]
	var real: bool = _ix.es_real[id] if _ix.es_real.has(id) else IndicesCartas.tipo_real(carta)  # = MotorCartas.es_real con los índices del motor
	var unica := bool(carta.get("unica", false)) or ley != null or carta.has("obra") or real or prop != null  # = MotorCartas.es_unica
	var f: Array = [carta, String(carta["id"]), String(carta["categoria"]), unica, ley, prop, carta.get("obra", null), efs, apr, pos,
			carta.has("riesgo"), carta.has("diferido"), MotorLegal.costo_fiscal(efs), MotorCartas.costo_capital(carta)]
	_fichas[carta["id"]] = f
	return f
