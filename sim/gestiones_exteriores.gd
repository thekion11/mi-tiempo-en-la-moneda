class_name GestionesExteriores
extends RefCounted
## Cachés de MotorEventos.gestiones_exteriores y relacion_exterior (§R12-R14 rendimiento, 23-dic-2026). Antes, cada consulta de la relación
## con un país recorría todo el registro de acciones (todas las cartas de la carrera) y todo el catálogo de eventos: con las visitas de
## Estado de la ronda 12 y el mapa del mundo (193 países), el costo crecía con la partida (en el tercer gobierno, ~6 ms por consulta).
## Ahora las gestiones se ponen al día solo con las acciones nuevas del registro (como IndiceRegistro) y los eventos de cada país se
## indexan una vez por catálogo. Mismo resultado, sumado en el mismo orden. No es estado: se rehace igual desde el registro.
## El país de una carta ya registrada solo cambia en MotorMundo._destino, que llama a invalidar().

const _NADA: Array = []

var _reg: Array = []  # registro con que se armaron las gestiones (el mismo arreglo del estado)
var _n := 0  # acciones ya revisadas
var _ult: Variant = null  # la última acción revisada: si en su lugar hay otra, el registro se vació y volvió a llenarse
var _pid: Dictionary = {}  # cartas por id con que se revisaron (y su tamaño)
var _pid_n := -1
var _res := {}  # iso -> [{carta, titulo, relacion, turno}]

var _cat_n := -1  # catálogo de eventos indexado: tamaño y los objetos de las puntas
var _cat_a: Variant = null
var _cat_z: Variant = null
var _por_pais := {}  # iso -> [[id del evento, relacion_delta], ...] en el orden del catálogo


func invalidar() -> void:
	## Se rehacen las gestiones en la próxima consulta (cambió el país de una carta ya registrada).
	_reg = []
	_n = 0
	_ult = null
	_res = {}


func gestiones(_m: MotorTurno) -> Dictionary:
	## = el recorrido de todo el registro de MotorEventos.gestiones_exteriores, revisando solo lo nuevo. Solo lectura para quien la pide.
	var reg := _m.estado.registro_acciones
	var n := reg.size()
	var pid := _m._cartas_por_id
	if not is_same(reg, _reg) or n < _n or (_n > 0 and not is_same(reg[_n - 1], _ult)) or not is_same(pid, _pid) or pid.size() != _pid_n:
		invalidar()
		_reg = reg
		_pid = pid
		_pid_n = pid.size()
	var res := _res
	for i in range(_n, n):
		var a: Dictionary = reg[i]
		if String(a["tipo"]) != "carta":
			continue
		var c: Dictionary = pid.get(String(a["detalle"]["id"]), {})
		if not c.has("exterior"):
			continue
		var iso := String(a["detalle"].get("pais", c["exterior"]["pais"]))  # §EE: arrastrada sobre otro país del mapa
		var lista: Array = res.get(iso, [])
		lista.append({"carta": String(c["id"]), "titulo": String(c["titulo"]), "relacion": float(c["exterior"]["relacion"]), "turno": int(a["turno"])})
		res[iso] = lista
	_n = n
	_ult = reg[n - 1] if n > 0 else null
	return res


func eventos_de(cat: Array, iso: String) -> Array:
	## Eventos «vecino» del catálogo con ese país: [[id, relacion_delta], ...] en el orden del catálogo (índice armado una vez por catálogo).
	var n := cat.size()
	if n != _cat_n or (n > 0 and (not is_same(cat[0], _cat_a) or not is_same(cat[n - 1], _cat_z))):
		_por_pais = {}
		for evt in cat:
			(_por_pais.get_or_add(String(evt.get("pais", "")), []) as Array).append([String(evt["id"]), float(evt.get("relacion_delta", 0.0))])
		_cat_n = n
		_cat_a = cat[0] if n > 0 else null
		_cat_z = cat[n - 1] if n > 0 else null
	return _por_pais.get(iso, _NADA)
