class_name MotorRecompensa
extends RefCounted
## Recompensa voluntaria por ver un video (D30, docs/DECISIONES.md §CK): un pequeño empujón de aprobación nacional, con tope por semana y por periodo.
## El motor no sabe de anuncios: la interfaz llama a `cobrar()` solo cuando el proveedor confirma que el video se vio entero. Queda en el guardado
## como una entrada más, así que la partida se reproduce igual. Cifras en data/leyes.json › recompensa_video (apagada mientras `activo` sea false).
## Estado: estado.recompensas = {ciclo, etapa, total, turno, en_turno, historico}. §DT (8-dic-2026): el video da solo aprobación y cosméticos;
## `historico` cuenta los videos de toda la carrera y desbloquea los cosméticos de recompensa_video › cosmeticos (solo apariencia).

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["recompensa_video"]
	return _cfg_c


func activa() -> bool:
	## ¿Está encendida la recompensa en los datos? Con `activo` en false la interfaz no la ofrece y `cobrar` la rechaza.
	return bool(_cfg()["activo"])


func activa_en(plataforma: String) -> bool:
	## ¿Se ofrece en esta plataforma? Encendida en los datos y la plataforma no está en `sin_plataformas` (Windows no tiene anuncios).
	return activa() and not (_cfg().get("sin_plataformas", []) as Array).has(plataforma)


func historico() -> int:
	## Videos vistos en toda la carrera (no se reinicia por periodo).
	return int((_ref.get_ref() as MotorTurno).estado.recompensas.get("historico", 0))


func cosmeticos() -> Array[Dictionary]:
	## Cosméticos de la recompensa con su estado: [{id, nombre, videos, desbloqueado}]. Solo apariencia: la simulación no los lee.
	var res: Array[Dictionary] = []
	var h := historico()
	for c in _cfg().get("cosmeticos", []):
		res.append({"id": String(c["id"]), "nombre": String(c["nombre"]), "videos": int(c["videos"]), "desbloqueado": h >= int(c["videos"])})
	return res


func usadas_periodo() -> int:
	## Recompensas cobradas en el periodo actual (campaña o gobierno de este ciclo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var r: Dictionary = _m.estado.recompensas
	return int(r.get("total", 0)) if int(r.get("ciclo", -1)) == _m.estado.ciclo and String(r.get("etapa", "")) == _m.estado.etapa else 0


func usadas_semana() -> int:
	## Recompensas cobradas en la semana en curso.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return int(_m.estado.recompensas.get("en_turno", 0)) if usadas_periodo() > 0 and int(_m.estado.recompensas.get("turno", -1)) == _m.estado.turno_actual else 0


func tope_periodo() -> int:
	## Tope de recompensas del periodo actual (0 si la etapa no las admite).
	return int((_cfg()["max_por_periodo"] as Dictionary).get((_ref.get_ref() as MotorTurno).estado.etapa, 0))


func estado() -> Dictionary:
	## Para la interfaz (solo lectura): {activa, delta, restantes_semana, restantes_periodo, ok, razon}; `ok` dice si hoy se puede cobrar una.
	var v := verificar()
	return {"activa": activa(), "delta": float(_cfg()["delta_aprobacion"]), "restantes_semana": maxi(0, int(_cfg()["max_por_semana"]) - usadas_semana()),
			"restantes_periodo": maxi(0, tope_periodo() - usadas_periodo()), "ok": bool(v["ok"]), "razon": String(v.get("razon", ""))}


func verificar() -> Dictionary:
	## Comprueba sin cambiar nada si se puede cobrar una recompensa ahora; {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activa():
		return {"ok": false, "razon": "recompensa_apagada"}
	if tope_periodo() <= 0:
		return {"ok": false, "razon": "recompensa_fuera_de_etapa"}
	if _m.estado.eleccion_pendiente(int(_m.catalogo_leyes["hemiciclo"]["semanas_campana"])):
		return {"ok": false, "razon": "recompensa_fuera_de_semana"}  # la campaña terminó y toca votar: no hay semana en curso
	if _m.estado.ind("aprobacion") >= float(_m.catalogo_leyes["limites_indicadores"]["max"]):
		return {"ok": false, "razon": "recompensa_sin_efecto"}  # la aprobación ya está en su máximo: no se gasta un video por nada
	if usadas_semana() >= int(_cfg()["max_por_semana"]):
		return {"ok": false, "razon": "recompensa_tope_semana"}
	if usadas_periodo() >= tope_periodo():
		return {"ok": false, "razon": "recompensa_tope_periodo"}
	return {"ok": true}


func cobrar() -> Dictionary:
	## Aplica la recompensa (aprobación nacional) y la registra en el guardado; {ok, delta} o {ok:false, razon} sin cambiar nada.
	## `delta` es el cambio medido: lo anunciado, salvo que una región tope en 100 (menos) o estuviera bajo su piso (ese ajuste pendiente se suma).
	var _m: MotorTurno = _ref.get_ref()
	var v := verificar()
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var antes := e.ind("aprobacion")
	e.recompensas = {"ciclo": e.ciclo, "etapa": e.etapa, "total": usadas_periodo() + 1, "turno": e.turno_actual, "en_turno": usadas_semana() + 1, "historico": historico() + 1}
	e.registrar_entrada("recompensa", {})
	_m.fx.delta_aprobacion(float(_cfg()["delta_aprobacion"]), "")  # lo anunciado, sin rendimientos decrecientes; respeta el máximo y el piso de cada región
	e.registrar_accion("recompensa_video", {"total": int(e.recompensas["total"])})
	var nuevos: Array = cosmeticos().filter(func(c: Dictionary) -> bool: return int(c["videos"]) == historico()).map(func(c: Dictionary) -> String: return String(c["id"]))
	return {"ok": true, "delta": e.ind("aprobacion") - antes, "cosmeticos_nuevos": nuevos}
