class_name MazoNativo
extends RefCounted
## Ruta nativa del mazo (NucleoMazo, C++; docs/NATIVO.md): robar, refiltrar la mano y descartar al cerrar la semana dan exactamente el
## mismo resultado que la ruta GDScript de MotorMazo, que sigue siendo la referencia (y la única en web o sin binario). Este objeto
## decide una vez por motor si hay ruta nativa, la configura con los índices del catálogo y responde lo que el núcleo pide a GDScript
## (categorías del gabinete, año de mandato, cartas sueltas, reponer el mazo con el RNG de la partida, empresas y costo fiscal),
## llamando a las mismas funciones que la ruta GDScript. No guarda estado de la partida.

const SIN_LIM := -(1 << 62)  ## = SIN_LIM de nativo/src/nucleo_mazo.cpp: la llamada no fijó MotorMazo._rec_lim

var nat: Object = null  ## NucleoMazo, o null: ruta GDScript
var _visto := false
var _mr: WeakRef  # motor (referencias débiles: el núcleo y este objeto no alargan la vida del motor ni del mazo)
var _zr: WeakRef  # MotorMazo
var _cl: Dictionary = {}  # leyes, índices y cartas por id con que se configuró el núcleo
var _ix: IndicesCartas = null
var _pid: Dictionary = {}


func listo(mz: MotorMazo, _m: MotorTurno) -> bool:
	## ¿Va este motor por la ruta nativa? (con las secciones de leyes de `mz` ya leídas; se reconfigura si cambian leyes o índices)
	if not _visto:
		_visto = true
		nat = Nativo.crear("NucleoMazo")
		_mr = weakref(_m)
		_zr = weakref(mz)
	if nat == null:
		return false
	if not is_same(_m.catalogo_leyes, _cl) or not is_same(_m.indices, _ix) or not is_same(_m._cartas_por_id, _pid):
		_cl = _m.catalogo_leyes
		_ix = _m.indices
		_pid = _m._cartas_por_id
		if not bool(nat.configurar(_ix, _pid, mz._lm, mz._sc, mz._crean)):
			nat = null  # datos que la ruta nativa no conoce: sigue la de GDScript
			return false
	return true


func robar(mz: MotorMazo, _m: MotorTurno, n: int) -> void:
	## = MotorMazo.robar(n) tras _secciones.
	var l: int = nat.robar(_m.estado, self, n, _m.catalogo_cartas.size())
	if l != SIN_LIM:
		mz._rec_lim = l


func refiltrar(mz: MotorMazo, _m: MotorTurno) -> void:
	## = MotorMazo.refiltrar_mano() tras _secciones.
	var l: int = nat.refiltrar(_m.estado, self, _m.catalogo_cartas.size())
	if l != SIN_LIM:
		mz._rec_lim = l


# Respuestas al núcleo (lo llama NucleoMazo): las mismas llamadas que hace la ruta GDScript.
func circula(cat: String) -> bool:
	## = MotorGabinete.categoria_circula (DisponibilidadMazo._clase).
	return (_mr.get_ref() as MotorTurno).gabinete.categoria_circula(cat)


func anio() -> int:
	## = MotorGabinete.anio_gobierno (DisponibilidadMazo._preparar_disp).
	return (_mr.get_ref() as MotorTurno).gabinete.anio_gobierno()


func disponible(carta: Dictionary) -> bool:
	## = MotorGabinete.disponible para una carta fuera del índice (DisponibilidadMazo._disp).
	return (_mr.get_ref() as MotorTurno).gabinete.disponible(carta)


func es_real(carta: Dictionary) -> bool:
	## = MotorCartas.es_real para una carta fuera del índice.
	return (_mr.get_ref() as MotorTurno).cartas.es_real(carta)


func reponer() -> bool:
	## = MotorMazo._reponer con la disponibilidad de GDScript preparada (baraja con el RNG de la partida). El núcleo repone en C++ y
	## solo llama a esto si una pila tiene una carta fuera de los índices compilados.
	var _m: MotorTurno = _mr.get_ref()
	var mz: MotorMazo = _zr.get_ref()
	mz._preparar_disp(_m, _m.estado)
	return mz._reponer(_m)


func rng() -> RandomNumberGenerator:
	## El RNG de la partida: el núcleo repone el mazo (= MotorMazo._reponer y MotorCartas.reales_para_mazo) y baraja con él.
	return (_mr.get_ref() as MotorTurno).rng


func repetida(id: String) -> bool:
	## = EmpresasPropiedad.carta_repetida (MotorMazo._robar).
	return (_mr.get_ref() as MotorTurno).mod.empresas.prop.carta_repetida(id)


func gasto(carta: Dictionary) -> bool:
	## = ¿es gasto? de MotorMazo._omitir_caja.
	return not ((_mr.get_ref() as MotorTurno).legal.costo_fiscal_carta(carta) < (_zr.get_ref() as MotorMazo)._sc_min)
