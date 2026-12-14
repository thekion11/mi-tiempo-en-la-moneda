class_name MotorActores
extends RefCounted
## Consecuencias del marco de actores (PR-24). Las instituciones con quienes ya decidiste algo (medios, Contraloría, Banco
## Central, Fiscalía, Tribunal Constitucional, comisiones del Congreso) te ayudan cada semana de gobierno si la relación es
## alta y te estorban si es baja. Cifras en data/leyes.json › actores › consecuencias. Los ministerios tienen las suyas en
## el gabinete (renuncia y «rinde más»). Todo se deriva de estado.decisiones: sin estado ni entrada de guardado nuevos y sin RNG.

var _ref: WeakRef
var _lista_cache: Array[Dictionary] = []  # lista de relaciones (MotorEventos.relaciones_memo) con que se calculó _cache: cambia solo al decidir
var _cache: Array[Dictionary] = []
var _hay_cache := false
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["actores"].get("consecuencias", {})
	return _cfg_c


func regla(id: String) -> Dictionary:
	## Regla de consecuencias de un actor ({} si no tiene): primero el id exacto, luego una clave-prefijo terminada en «_».
	var por: Dictionary = _cfg().get("por_actor", {})
	if not is_same(por, _rg_de):  # memoria por id (los datos no cambian en la partida): se busca el prefijo una vez por actor
		_rg_de = por
		_rg = {}
	var r: Variant = _rg.get(id)
	if r != null:
		return r
	var res: Dictionary = {}
	if por.has(id):
		res = por[id]
	else:
		for k in por.keys():
			if String(k).ends_with("_") and id.begins_with(String(k)):
				res = por[k]
				break
	_rg[id] = res
	return res


var _rg_de: Variant = null
var _rg: Dictionary = {}


func consecuencias() -> Array[Dictionary]:
	## [{id, nombre, relacion, estado: aliado|hostil|neutral, ind, delta, texto}] de los actores con regla y relación conocida.
	_llenar()
	return _cache.duplicate(true)


func _llenar() -> void:
	## Recalcula la caché solo si cambiaron las decisiones (amanecer la recorre sin copiarla).
	var _m: MotorTurno = _ref.get_ref()
	var lista := _m.eventos.relaciones_memo()  # misma lista (el mismo objeto) mientras no cambien las decisiones (§EX)
	if _hay_cache and is_same(lista, _lista_cache):
		return
	_lista_cache = lista
	var c := _cfg()
	var res: Array[Dictionary] = []
	if c.is_empty():
		_cache = res
		_hay_cache = true
		return
	for a in lista:
		var r := regla(String(a["id"]))
		if r.is_empty():
			continue
		var rel := float(a["relacion"])
		var est := "neutral"
		var delta := 0.0
		var texto := ""
		if rel >= float(c["umbral_aliado"]):
			est = "aliado"
			delta = float(r["aliado"])
			texto = String(r["texto_aliado"])
		elif rel <= float(c["umbral_hostil"]):
			est = "hostil"
			delta = float(r["hostil"])
			texto = String(r["texto_hostil"])
		res.append({"id": String(a["id"]), "nombre": String(a["nombre"]), "relacion": rel, "estado": est, "ind": String(r["ind"]), "delta": delta, "texto": texto})
	_cache = res
	_hay_cache = true


func estado_de(id: String) -> String:
	## «aliado», «hostil» o «neutral» (también para un actor sin regla o sin decisiones).
	_llenar()
	for x in _cache:
		if String(x["id"]) == id:
			return String(x["estado"])
	return "neutral"


func amanecer() -> void:
	## Cada semana de gobierno: aplica la ayuda o el estorbo de cada institución aliada u hostil, con su causa en los motivos.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	_llenar()  # llena la caché si cambiaron las decisiones; se recorre sin copiarla
	for x in _cache:
		if float(x["delta"]) != 0.0:
			_m.fx.sumar_ind(String(x["ind"]), float(x["delta"]), String(x["texto"]))
