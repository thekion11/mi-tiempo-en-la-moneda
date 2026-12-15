class_name EmpresasPropiedad
extends RefCounted
## Propiedad de las empresas del Estado (V3-09, V3-10 y P07-09; docs/DISENO_SISTEMAS_V3.md §D, docs/PEDIDOS_07DIC.md). Crear una empresa
## nueva eligiendo su modelo de gestión (servicio público, Estado empresario o mixta), privatizarla (venta parcial o total: ingreso único
## a la caja, pierde el flujo, cuesta aprobación), cerrarla o cambiarle el modelo; cada una es una ley simple que cuesta capital político.
## Retiro anual (V3-10): la Ley de Presupuestos lo fija con fijar_retiros_ley; si no lo hace, en la última semana de su plazo el
## directorio de cada empresa con modelo aplica el retiro de su modelo. Estado solo tras actuar: estado.extra["empresas_prop"] =
## {creadas: {id: sector}, vendida: {id: fracción}, cerradas: {id: true}, modelos: {id: modelo}, retiros: {año: "ley"|"directorio"}}.
## Cifras en data/leyes.json › empresas_estado › propiedad. Lo usa MotorEmpresas (motor.mod.empresas.prop).

const ACCIONES := ["crear", "privatizar", "cerrar", "modelo"]
const PREFIJO := "creada_"

var _ref: WeakRef
var _azar := RandomNumberGenerator.new()
var _vig_h := -1  # §FB: la lista vigente se arma de nuevo solo si cambió la propiedad (con empresas creadas se pedía varias veces por semana)
var _vig_base: Array = []
var _vig: Array = []
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Cifras de propiedad ({} si leyes.json no las trae).
	if _cfg_c.is_empty():  # caché de la sección (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("empresas_estado", {}).get("propiedad", {})
	return _cfg_c


var _cfg_c: Dictionary = {}


func _st() -> Dictionary:
	var base := {"creadas": {}, "vendida": {}, "cerradas": {}, "modelos": {}, "retiros": {}}
	base.merge((_ref.get_ref() as MotorTurno).estado.extra.get("empresas_prop", {}), true)
	return base


func _guardar(st: Dictionary) -> void:
	(_ref.get_ref() as MotorTurno).estado.extra["empresas_prop"] = st


func modelo_de(id: String) -> String:
	## Modelo de gestión elegido para la empresa ("" si conserva el de partida).
	return String((_ref.get_ref() as MotorTurno).estado.extra.get("empresas_prop", {}).get("modelos", {}).get(id, ""))  # sin copiar el estado (se llama por empresa en cada periodo)


func resultado_modelo(id: String) -> float:
	## Fracción de |resultado base| que el modelo suma al año (0 sin modelo).
	var mo := modelo_de(id)
	return float(cfg()["modelos"][mo]["resultado"]) if mo != "" else 0.0


func vigentes(base: Array) -> Array:
	## Catálogo real sin las cerradas ni las vendidas del todo (las vendidas en parte quedan como «parcial» con su parte) más las creadas.
	## La lista que devuelve es de solo lectura (se reutiliza mientras la propiedad no cambie).
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("empresas_prop"):
		return base  # sin cambios de propiedad: el catálogo tal cual, sin armar el estado (§EX)
	var h: int = (_m.estado.extra["empresas_prop"] as Dictionary).hash()
	if h == _vig_h and is_same(base, _vig_base):
		return _vig
	var st := _st()
	var res: Array = []
	for e in base:
		_agregar(res, e, st)
	for id in st["creadas"].keys():
		var sec: Dictionary = cfg()["sectores"][String(st["creadas"][id])]
		var mo: Dictionary = cfg()["modelos"][String(st["modelos"][id])]
		_agregar(res, {"id": String(id), "nombre": String(sec["nombre"]), "sector": String(sec["sector"]), "control": "total", "creada": true,
				"participacion_estado": int(mo["participacion"]), "ministerio_relacionado": String(sec["ministerio"]), "ligada_a": null,
				"resultado_anual_ilustrativo": float(sec["resultado"]), "dotacion": int(sec["dotacion"]), "fuente": "empresa creada en la partida"}, st)
	_vig_h = h
	_vig_base = base
	_vig = res
	return res


func _agregar(res: Array, e: Dictionary, st: Dictionary) -> void:
	var id := String(e["id"])
	var f := float(st["vendida"].get(id, 0.0))
	if st["cerradas"].has(id) or f >= 1.0:
		return
	if f <= 0.0:
		res.append(e)
		return
	var c: Dictionary = e.duplicate()
	c["control"] = "parcial"
	c["participacion_estado"] = roundi(float(e["participacion_estado"]) * (1.0 - f))
	c["resultado_anual_ilustrativo"] = float(e["resultado_anual_ilustrativo"]) * (1.0 - f)
	res.append(c)


func flujo_perdido_anual(base: Array) -> float:
	## Resultado base anual de las empresas reales vendidas o cerradas que ya no llega a la caja (en la caja de partida sí estaba).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("empresas_prop"):
		return 0.0
	var st := _st()
	if not is_same(base, _fp_base) or base.size() != _fp_n:  # índice id -> posiciones en el catálogo (el catálogo no cambia en la partida)
		_fp_base = base
		_fp_n = base.size()
		_fp_pos = {}
		for i in range(base.size()):
			var k := String(base[i]["id"])
			var pos: PackedInt32Array = _fp_pos.get(k, PackedInt32Array())
			pos.append(i)  # los Packed*Array son valores: se vuelve a guardar
			_fp_pos[k] = pos
	var idx := PackedInt32Array()  # §EX: solo suman las cerradas y las vendidas (las demás aportan 0 × base, que no cambia la suma)
	for id in st["cerradas"]:
		idx.append_array(_fp_pos.get(String(id), PackedInt32Array()))
	for id in st["vendida"]:
		idx.append_array(_fp_pos.get(String(id), PackedInt32Array()))
	idx.sort()
	var s := 0.0
	var prev := -1
	for i in idx:  # en el orden del catálogo, como el recorrido completo
		if i == prev:
			continue
		prev = i
		var e: Dictionary = base[i]
		var id := String(e["id"])
		var f := 1.0 if st["cerradas"].has(id) else float(st["vendida"].get(id, 0.0))
		s += f * float(e["resultado_anual_ilustrativo"])
	return s


var _fp_base: Variant = null
var _fp_n := -1
var _fp_pos: Dictionary = {}


func n_creadas() -> int:
	## Empresas creadas en la partida (también las ya vendidas o cerradas).
	return (_st()["creadas"] as Dictionary).size()


func limite_creadas() -> int:
	## Empresas que se pueden crear en la carrera (§DU): creadas_por_gobierno por cada gobierno, el actual y los cerrados (acumulable).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var gob := 1
	for entrada in _m.estado.carrera:
		gob += 1 if String(entrada.get("resultado", "")) in ["fin_mandato", "crisis"] else 0
	var por_gob := int(cfg()["creadas_por_gobierno"])
	return por_gob * gob if por_gob > 0 else 1 << 30  # §FB: 0 = sin límite (dueño, 12-dic-2026: «existe un limite de empresas estatales, eso no deberia ser»)


func costo_crear(modelo: String) -> float:
	## Caja fiscal que cuesta crear una empresa con ese modelo (el socio privado de la mixta pone parte); sube con cada empresa ya creada.
	var c := cfg()
	return float(c["capital_fiscal"]) * float(c["modelos"][modelo]["aporte_fiscal"]) * (1.0 + float(c["costo_creciente"]) * float(n_creadas()))


func venta(e: Dictionary, b: String) -> float:
	## Ingreso único por privatizar («parcial» o «total») la parte que hoy tiene el Estado: múltiplo × resultado de hoy, con piso.
	var r: float = maxf((_ref.get_ref() as MotorTurno).mod.empresas.resultado_anual(e), 0.0)
	var frac := float(cfg()["privatizar"]["parcial"]) if b == "parcial" else 1.0
	return maxf(float(cfg()["privatizar"]["piso"]), float(cfg()["privatizar"]["multiplo"]) * r) * frac


func indemnizacion(e: Dictionary) -> float:
	## Costo fiscal de cerrar la empresa (indemnizaciones por su dotación).
	return float(e.get("dotacion", 0)) * float(cfg()["cerrar"]["indemnizacion_por_persona"])


func verificar(accion: String, a: String, b: String) -> Dictionary:
	## crear (a = sector, b = modelo), privatizar (a = id, b = parcial|total), cerrar (a = id) o modelo (a = id, b = modelo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := cfg()
	if c.is_empty() or not (accion in ACCIONES):
		return {"ok": false, "razon": "empresa_invalida"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "empresa_sin_gobierno"}
	if _m.estado.ind("capital") < float(c["costo_capital_ley"]):
		return {"ok": false, "razon": "empresa_sin_capital"}
	if accion == "crear":
		if not c["sectores"].has(a) or not c["modelos"].has(b):
			return {"ok": false, "razon": "empresa_parametro"}
		if _st()["creadas"].has(PREFIJO + a):
			return {"ok": false, "razon": "empresa_ya_creada"}
		if n_creadas() >= limite_creadas():
			return {"ok": false, "razon": "empresa_tope"}
		if _m.estado.ind("fiscal") < costo_crear(b):
			return {"ok": false, "razon": "empresa_sin_caja"}
		return {"ok": true}
	var me: MotorEmpresas = _m.mod.empresas
	var e := me.buscar(a)
	if e.is_empty():
		return {"ok": false, "razon": "empresa_invalida"}
	if String(e["control"]) != "total" and not (accion == "privatizar" and b == "total" and _st()["vendida"].has(a)):
		return {"ok": false, "razon": "empresa_parcial"}
	if int(me.estado_de(a)["ult"]) == _m.estado.turno_actual:
		return {"ok": false, "razon": "empresa_ya_semana"}
	match accion:
		"privatizar":
			if not (b in ["parcial", "total"]) or (b == "parcial" and _st()["vendida"].has(a)):
				return {"ok": false, "razon": "empresa_parametro"}
		"cerrar":
			if _m.estado.ind("fiscal") < indemnizacion(e):
				return {"ok": false, "razon": "empresa_sin_caja"}
		"modelo":
			if not c["modelos"].has(b) or modelo_de(a) == b:
				return {"ok": false, "razon": "empresa_parametro"}
	return {"ok": true}


func aplicar(accion: String, a: String, b: String) -> String:
	## Aplica una acción ya verificada (la registra MotorEmpresas). Devuelve el texto para el jugador.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := cfg()
	var motivo := String(c["texto_motivo"])
	var st := _st()
	var me: MotorEmpresas = _m.mod.empresas
	_m.fx.sumar_ind("capital", -float(c["costo_capital_ley"]), motivo)
	var texto := ""
	match accion:
		"crear":
			var id := PREFIJO + a
			_m.fx.sumar_ind("fiscal", -costo_crear(b), motivo)
			st["creadas"][id] = a
			st["modelos"][id] = b
			_guardar(st)
			me.fijar_retiro(id, float(c["modelos"][b]["retiro_anual"]) / 100.0)
			texto = "Ley aprobada: nace %s con modelo «%s»." % [String(c["sectores"][a]["nombre"]), String(c["modelos"][b]["nombre"])]
			a = id
		"privatizar":
			var e := me.buscar(a)
			_m.fx.sumar_ind("fiscal", venta(e, b), motivo)
			var previa := float(st["vendida"].get(a, 0.0))
			st["vendida"][a] = 1.0 if b == "total" else previa + float(c["privatizar"]["parcial"]) * (1.0 - previa)
			_m.fx.delta_aprobacion(float(c["privatizar"]["aprobacion_" + b]), "")
			_guardar(st)
			texto = "Privatización %s: entra la venta a la caja y se pierde su flujo." % ("parcial" if b == "parcial" else "total")
		"cerrar":
			_m.fx.sumar_ind("fiscal", -indemnizacion(me.buscar(a)), motivo)
			st["cerradas"][a] = true
			_m.fx.delta_aprobacion(float(c["cerrar"]["aprobacion"]), "")
			_guardar(st)
			texto = "Empresa cerrada: se pagan las indemnizaciones y deja de sumar o restar a la caja."
		"modelo":
			st["modelos"][a] = b
			_guardar(st)
			texto = "Nuevo modelo de gestión: %s." % String(c["modelos"][b]["nombre"])
	me.marcar_semana(a)
	return texto


func periodo() -> void:
	## Cada periodo: aprobación de cada modelo y, en el Estado empresario, posibles críticas por competir con privados (azar sembrado).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("empresas_prop"):
		return
	var st := _st()
	var me: MotorEmpresas = _m.mod.empresas
	for id in st["modelos"].keys():
		if me.buscar(String(id)).is_empty():
			continue
		var mo: Dictionary = cfg()["modelos"][String(st["modelos"][id])]
		if not is_zero_approx(float(mo["aprobacion_periodo"])):
			_m.fx.delta_aprobacion(float(mo["aprobacion_periodo"]), "")
		_azar.seed = Huella.fnv32("%d:%d:%d:%s:critica" % [_m.estado.semilla, _m.estado.ciclo, _m.estado.turno_actual, String(id)])
		if _azar.randf() < float(mo["prob_critica"]):
			_m.fx.delta_aprobacion(float(mo["critica_aprobacion"]), "")


func verificar_retiros(retiros: Variant) -> Dictionary:
	## ¿Sirve este reparto de retiros {id: porcentaje} para la Ley de Presupuestos? Solo empresas vigentes de control total y
	## porcentajes de la lista empresas_estado › acciones › retiros. {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not (retiros is Dictionary):
		return {"ok": false, "razon": "empresa_parametro"}
	var me: MotorEmpresas = _m.mod.empresas
	var lista: Array = _m.catalogo_leyes["empresas_estado"]["acciones"]["retiros"]
	for id in (retiros as Dictionary).keys():
		var e := me.buscar(String(id))
		if e.is_empty() or String(e["control"]) != "total":
			return {"ok": false, "razon": "empresa_parcial" if not e.is_empty() else "empresa_invalida"}
		var p: Variant = retiros[id]
		if not (p is int or p is float) or not (float(roundi(float(p))) in lista):
			return {"ok": false, "razon": "empresa_parametro"}
	return {"ok": true}


func fijar_retiros_ley(anio: int, retiros: Variant) -> Dictionary:
	## Gancho de V3-10 para la Ley de Presupuestos (sim/motor_ley_presupuestos.gd): fija el retiro de utilidades {id: porcentaje} del
	## año `anio` y marca ese año como fijado por ley (el directorio ya no lo toca). No registra entrada: la registra la ley y se
	## reproduce al reproducir la ley. {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_retiros(retiros)
	if not bool(v["ok"]):
		return v
	for id in (retiros as Dictionary).keys():
		_m.mod.empresas.fijar_retiro(String(id), float(roundi(float(retiros[id]))) / 100.0)
	var st := _st()
	st["retiros"][str(anio)] = "ley"
	_guardar(st)
	return {"ok": true}


func retiro_anual() -> void:
	## V3-10 autónomo: en la última semana del plazo de la Ley de Presupuestos, si esa ley no fijó los retiros del año, el directorio
	## de cada empresa con modelo aplica el retiro de su modelo. Sin empresas con modelo no hace nada (no crea estado).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st0: Variant = _m.estado.extra.get("empresas_prop")
	if st0 == null or ((st0 as Dictionary).get("modelos", {}) as Dictionary).is_empty():  # = _st()["modelos"], sin armar la copia
		return
	var v: Dictionary = _m.mod.ley_presupuestos.ventana()
	if not bool(v["abierta"]) or int(v["semanas_restantes"]) > 0 or ((st0 as Dictionary).get("retiros", {}) as Dictionary).has(str(int(v["anio"]))):
		return
	var st := _st()
	for id in st["modelos"].keys():
		var e: Dictionary = _m.mod.empresas.buscar(String(id))
		if not e.is_empty() and String(e["control"]) == "total":
			_m.mod.empresas.fijar_retiro(String(id), float(cfg()["modelos"][String(st["modelos"][id])]["retiro_anual"]) / 100.0)
	st = _st()
	st["retiros"][str(int(v["anio"]))] = "directorio"
	_guardar(st)


func retiro_fijado(anio: int) -> String:
	## Quién fijó los retiros de ese año: "ley", "directorio" o "" si nadie todavía.
	return String(_st()["retiros"].get(str(anio), ""))


# --- Leyes que crean empresas (§FB) ---

func sector_de_carta(carta_id: String) -> String:
	## Sector del catálogo que crea esta carta de ley ("" si la carta no crea una empresa).
	return String(cfg().get("cartas_crean", {}).get(carta_id, ""))


func existe(sector: String) -> bool:
	## ¿Ya hay una empresa vigente de ese sector creada en la partida? (las del catálogo real con el mismo nombre también cuentan)
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if not c.get("sectores", {}).has(sector):
		return false
	var st: Dictionary = _m.estado.extra.get("empresas_prop", {})
	if st.get("creadas", {}).has(PREFIJO + sector):
		return not st.get("cerradas", {}).has(PREFIJO + sector) and float(st.get("vendida", {}).get(PREFIJO + sector, 0.0)) < 1.0
	var lista: Array = _m.mod.empresas.empresas()  # ids y nombres de las vigentes, armados una vez por lista (vigentes() la reutiliza mientras no cambie)
	if not is_same(lista, _ex_de) or lista.size() != _ex_n:
		_ex_de = lista
		_ex_n = lista.size()
		_ex_ids = {}
		_ex_nom = {}
		for e in lista:
			_ex_ids[String(e["id"])] = true
			_ex_nom[String(e.get("nombre", ""))] = true
	return _ex_ids.has(PREFIJO + sector) or _ex_nom.has(String(c["sectores"][sector]["nombre"]))


var _ex_de: Variant = null  # caché de existe() (no es estado)
var _ex_n := -1
var _ex_ids: Dictionary = {}
var _ex_nom: Dictionary = {}


func carta_repetida(carta_id: String) -> bool:
	## §FB (dueño: «hay proyectos de ley que crean empresas del estado aun estas ya habiendo siendo creada»): true si la carta crea una empresa que ya existe.
	var sec := sector_de_carta(carta_id)
	return sec != "" and existe(sec)


func crear_por_ley(carta_id: String) -> String:
	## La ley de la carta ya se aprobó y se pagó: crea la empresa (modelo de la ley, sin volver a cobrar). Si ya existía, la capitaliza.
	## Devuelve el texto para el jugador ("" si la carta no crea empresa).
	var sec := sector_de_carta(carta_id)
	if sec == "":
		return ""
	var c := cfg()
	var me: MotorEmpresas = (_ref.get_ref() as MotorTurno).mod.empresas
	if existe(sec):
		me.capitalizar(PREFIJO + sec)
		return "%s ya existía: la ley la capitaliza." % String(c["sectores"][sec]["nombre"])
	var st := _st()
	var mo := String(c.get("modelo_por_ley", "servicio"))
	st["creadas"][PREFIJO + sec] = sec
	st["modelos"][PREFIJO + sec] = mo
	_guardar(st)
	me.fijar_retiro(PREFIJO + sec, float(c["modelos"][mo]["retiro_anual"]) / 100.0)
	return "Nace %s por ley." % String(c["sectores"][sec]["nombre"])
