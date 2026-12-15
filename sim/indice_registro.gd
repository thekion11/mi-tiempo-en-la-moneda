class_name IndiceRegistro
extends RefCounted
## Índice por tipo del registro de acciones (estado.registro_acciones), compartido por los módulos que leen «lo nuevo del registro» cada
## semana (cadena nacional, debate, crisis de gabinete, jefes de instituciones, voces regionales). Rendimiento (dueño, 14-dic-2026:
## «aligera, optimiza mediante codigo hasta que baje de los 1 ms»): cada lector recorría todas las acciones nuevas para quedarse con uno o
## dos tipos; con el índice solo visita las de su tipo, en el mismo orden. Se pone al día con las acciones agregadas desde la última
## consulta y se rehace si el registro se vació o se reemplazó (gobierno nuevo, instantánea). No es estado: se rehace igual desde el registro.

var _reg: Array = []  # registro indexado (el mismo arreglo del estado)
var _n := 0  # acciones ya indexadas
var _ult: Variant = null  # la última acción indexada: si en su lugar hay otra, el registro se vació y volvió a llenarse
var _pos: Dictionary = {}  # tipo -> [posiciones en el registro], de menor a mayor
const _NADA: Array = []


func al_dia(reg: Array) -> IndiceRegistro:
	## Indexa las acciones agregadas desde la última consulta (o todo de nuevo si el registro cambió por otra vía). Devuelve el índice,
	## para leer después varios tipos con de() sin volver a revisar el registro.
	var n := reg.size()
	if n == _n and is_same(reg, _reg) and (n == 0 or is_same(reg[n - 1], _ult)):
		return self  # nada nuevo (lo común entre dos lectores de la misma semana)
	if not is_same(reg, _reg) or n < _n or (_n > 0 and not is_same(reg[_n - 1], _ult)):
		_reg = reg
		_n = 0
		_pos = {}
	var pos := _pos
	for i in range(_n, n):
		var t: String = reg[i]["tipo"]
		var v: Variant = pos.get(t)
		if v == null:
			pos[t] = [i]
		else:
			(v as Array).append(i)
	_n = n
	_ult = reg[n - 1] if n > 0 else null
	return self


func de(tipo: String) -> Array:
	## Posiciones de las acciones de ese tipo, de menor a mayor, según el último al_dia (solo lectura; vale hasta la próxima acción).
	return _pos.get(tipo, _NADA)


func posiciones(reg: Array, tipo: String) -> Array:
	## = al_dia(reg).de(tipo).
	return al_dia(reg).de(tipo)


static func desde_pos(lista: Array, desde: int) -> int:
	## Primer índice de `lista` (posiciones ordenadas) cuya posición es ≥ `desde`.
	return lista.bsearch(desde, true)
