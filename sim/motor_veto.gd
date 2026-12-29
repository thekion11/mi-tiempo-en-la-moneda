class_name MotorVeto
extends RefCounted
## Veto presidencial (dueño, 7-dic-2026: «si haz el veto»; art. 73 y 75 CPR). Cada `cada_semanas` semanas de gobierno el Congreso
## despacha una moción parlamentaria a tu escritorio. Puedes promulgarla (aplica sus efectos), vetarla del todo (cuesta capital: las Cámaras
## pueden insistir con dos tercios y entonces se promulga igual), vetarla en parte (veto supresivo: quitas lo caro y se promulga el resto) o
## con una observación aditiva (tu versión: el Congreso la aprueba como una ley simple; si no, puede insistir en el original o cae).
## Si no decides en `plazo_semanas`, se promulga sola. Vetar lo que propuso tu coalición o promulgar lo de la oposición cuesta con tus
## aliados (§R8). Cifras y mociones ilustrativas en data/leyes.json › veto.
## Estado: estado.extra["veto"] = {res: {semana_inicio: "promulgada"|"vetada"|"insistida"|"tacita"|"parcial"|"parcial_insistida"|"aditiva"|
## "aditiva_cae"|"aditiva_insistida"|"blindada"}}. Cada decisión es una entrada «ext» (módulo «veto»); la moción y la insistencia salen de un
## azar propio sembrado con la semilla y la semana.

const ACCIONES := ["promulgar", "vetar", "parcial", "aditivo"]
const DIAS_SEMANA := 7
var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _azar := RandomNumberGenerator.new()


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("veto", {})
	return _cfg_c


const _SIN_ST := {"res": {}}  # = estado.extra.veto antes de la primera decisión (solo lectura: _aplicar crea el propio)


func _res() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("veto", _SIN_ST)["res"]


func _semana_gob() -> int:
	return (_ref.get_ref() as MotorTurno).estado.turno_actual


func _inicio(sem: int) -> int:
	var c := _cfg()
	var desde := sem - int(c["primera_semana"])
	return -1 if desde < 0 else sem - posmod(desde, int(c["cada_semanas"]))


func _peso_gasto() -> int:
	## Peso en el sorteo de una moción de gasto (las demás pesan 1): sube con la reforma de la iniciativa de gasto (§R8).
	return 1 + int(_cfg().get("peso_gasto", 0)) * int((_ref.get_ref() as MotorTurno).mod.reglas.suma("peso_mociones_gasto"))


func mocion_de(inicio: int) -> Dictionary:
	## Moción que despacha el Congreso en el periodo que empieza en la semana de gobierno `inicio` (sorteo ponderado con un hash fijo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var lista := _vigentes(inicio)
	if lista.is_empty():
		return {}
	var total := 0
	var pg := _peso_gasto()  # el mismo para todas las de gasto del sorteo
	for mo in lista:
		total += pg if mo.get("gasto", false) else 1
	var h := Huella.fnv32("%d:%d:%d:mocion" % [_m.estado.semilla, _m.estado.ciclo, inicio]) % total
	for mo in lista:
		h -= pg if mo.get("gasto", false) else 1
		if h < 0:
			return _con_variante(mo, _fecha(inicio))
	return _con_variante(lista[0], _fecha(inicio))


static func _con_variante(mo: Dictionary, f: String) -> Dictionary:
	## La moción con el texto de su variante para la fecha `f` (leyes.json › veto › mociones › variantes: desde o hasta una fecha, con
	## fuente), cuando lo que pide ya es ley o una palabra aún no existía. Cambia el texto de la tarjeta, no los efectos ni el sorteo
	## (la prensa sigue con el título del catálogo: su texto entra en el azar de los titulares).
	for va in mo.get("variantes", []):
		if f >= String(va.get("desde", "")) and (not va.has("hasta") or f <= String(va["hasta"])):
			var out := mo.duplicate()
			for k in ["titulo", "detalle"]:
				if va.has(k):
					out[k] = va[k]
			for k in ["parcial", "aditivo"]:
				if va.has(k):
					var sub: Dictionary = (out[k] as Dictionary).duplicate()
					sub["texto"] = va[k]
					out[k] = sub
			return out
	return mo


func _fecha(inicio: int) -> String:
	## Fecha (ISO) del primer día de la semana de gobierno `inicio`, contada desde la semana en curso.
	var _m: MotorTurno = _ref.get_ref()
	return Time.get_date_string_from_unix_time(_m.mod.ley_presupuestos.dia_semana() - (_m.estado.turno_actual - inicio) * DIAS_SEMANA * 86400)


func _vigentes(inicio: int) -> Array:
	## Mociones que caben en la fecha de la semana `inicio`: «desde» y, si trae, «hasta» (el día antes de su ley), con sus fuentes en
	## leyes.json › veto › mociones. Antes de «todas_desde» caben pocas y una moción ya resuelta en este gobierno no vuelve (el feriado se
	## repetía unas 85 veces entre 1831 y 1851); si no queda ninguna, esa vez no llega nada. En una partida de hoy caben todas las de hoy
	## (las del siglo XIX ya son ley), en el mismo orden, y el sorteo es el de siempre.
	var f := _fecha(inicio)
	var vistas := _vistas(inicio) if f < String(_cfg().get("todas_desde", "")) else {}
	return (_cfg()["mociones"] as Array).filter(func(mo: Dictionary) -> bool:
		return f >= String(mo.get("desde", "")) and (not mo.has("hasta") or f <= String(mo["hasta"])) and not vistas.has(String(mo["id"])))


func _vistas(inicio: int) -> Dictionary:
	## Ids de las mociones resueltas en este gobierno antes de la semana `inicio` (estado.extra.veto.ids: «ciclo:semana» -> id).
	var _m: MotorTurno = _ref.get_ref()
	var out := {}
	var ids: Dictionary = _m.estado.extra.get("veto", _SIN_ST).get("ids", {})
	for k in ids:
		var p := String(k).split(":")
		if int(p[0]) == _m.estado.ciclo and int(p[1]) < inicio:
			out[ids[k]] = true
	return out


func pendiente() -> Dictionary:
	## Moción en tu escritorio: {inicio, mocion, vence, prob_insistencia} o {} si no hay.
	var _m: MotorTurno = _ref.get_ref()
	if _cfg().is_empty() or _m.estado.etapa != "gobierno" or _m.legal.sin_congreso():  # sin Congreso no hay mociones que vetar
		return {}
	var sem := _semana_gob()
	var ini := _inicio(sem)
	if ini < 0 or sem - ini >= int(_cfg()["plazo_semanas"]) or _res().has(str(ini)):
		return {}
	var mo := mocion_de(ini)
	if mo.is_empty():  # ninguna moción cabe en la fecha de esa semana
		return {}
	return {"inicio": ini, "mocion": mo, "vence": ini + int(_cfg()["plazo_semanas"]), "prob_insistencia": prob_insistencia()}


func prob_insistencia() -> float:
	## Probabilidad de que las Cámaras insistan con dos tercios: más alta cuanto más baja tu aprobación (menos con el nodo «Operador político»).
	var c := _cfg()
	var p := float(c["prob_insistencia_base"]) + float(c["prob_insistencia_por_aprobacion"]) * (50.0 - (_ref.get_ref() as MotorTurno).estado.ind("aprobacion"))
	if tercio_oficialista():
		p *= float(c["tercio_bloqueo"]["factor"])  # B5: la oposición sola no junta dos tercios
	p *= (_ref.get_ref() as MotorTurno).mod.reglas.factor("insistencia_veto")
	return clampf(p, float(c["prob_insistencia_min"]), float(c["prob_insistencia_max"]))


func prob_aditivo() -> float:
	## Probabilidad de que las Cámaras aprueben tu observación aditiva (las dos con el quórum de una ley simple, sin azar).
	var _m: MotorTurno = _ref.get_ref()
	if _m.legal.sin_congreso():
		return 1.0
	var p := _m.legal.prob_aprobacion(_m.estado, String(_cfg()["aditivo_tipo_ley"]))
	return float(p["senado"]) * float(p["camara"])


func tercio_oficialista() -> bool:
	## B5: ¿tu bancada más la coalición tienen al menos un tercio en las dos Cámaras? (data › veto.tercio_bloqueo.fraccion)
	var _m: MotorTurno = _ref.get_ref()
	var fr := float(_cfg()["tercio_bloqueo"]["fraccion"])
	for camara in [true, false]:
		var comp := _m.legal.composicion(_m.estado, camara)
		var bloque := int(comp["propios"]) + int(_m.estado.apoyo_coalicion["camara" if camara else "senado"])
		if float(bloque) < fr * float(comp["total"]):
			return false
	return true


func costo(accion: String, mo: Dictionary = {}) -> Dictionary:
	## Lo que cuesta una decisión: {capital, movimientos}. Vetar una moción de gasto no cuesta capital con el nodo «Disciplina fiscal».
	var c := _cfg()
	var cap := 0.0
	var mov := 0
	match accion:
		"vetar":
			cap = float(c["costo_capital_veto"])
		"parcial":
			cap = float(c["costo_capital_veto"]) * float(c["parcial_costo"])
		"aditivo":
			cap = float(c["aditivo_capital"])
			mov = int(c["aditivo_movimientos"])
	if bool(mo.get("gasto", false)) and (_ref.get_ref() as MotorTurno).mod.reglas.suma("veto_gasto_gratis") > 0.0:
		cap = 0.0
	return {"capital": cap, "movimientos": mov}


func verificar(accion: String) -> Dictionary:
	## ¿Se puede tomar esta decisión ahora? {ok, costo} o {ok:false, razon}.
	if not ACCIONES.has(accion):
		return {"ok": false, "razon": "veto_invalido"}
	var p := pendiente()
	if p.is_empty():
		return {"ok": false, "razon": "veto_sin_mocion"}
	var k := costo(accion, p["mocion"])
	var e := (_ref.get_ref() as MotorTurno).estado
	if e.ind("capital") < float(k["capital"]):
		return {"ok": false, "razon": "veto_sin_capital"}
	if e.pa_actual < int(k["movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(k["movimientos"])}
	return {"ok": true, "costo": k}


func verificar_veto() -> Dictionary:
	## ¿Se puede vetar del todo ahora? {ok} o {ok:false, razon}.
	return verificar("vetar")


func decidir(accion: String) -> Dictionary:
	## «promulgar», «vetar», «parcial» o «aditivo» la moción pendiente. {ok, resultado} o {ok:false, razon} sin cambiar nada.
	var v := verificar(accion)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "veto", "accion": accion, "a": "", "b": ""})
	return {"ok": true, "resultado": _aplicar(pendiente(), accion)}


func vetar_blindado() -> String:
	## Bala «veto»: la moción pendiente cae sin insistencia posible y sin costo de capital (la bala ya lo cobró).
	var p := pendiente()
	if p.is_empty():
		return ""
	return _aplicar(p, "blindado")


func _efectos(efs: Array) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for ef in efs:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")


func _promulgar(mo: Dictionary, version: String) -> void:
	## Aplica la versión promulgada: «total» (efectos, diferido y economía), «parcial» o «aditivo».
	var _m: MotorTurno = _ref.get_ref()
	if version == "total":
		_efectos(mo["efectos"])
		if mo.has("economia"):
			_m.economia.ajustar(mo["economia"])
		if mo.has("diferido"):
			var d: Dictionary = mo["diferido"]
			# «carta»: la consecuencia de una moción que tú promulgaste llega como aviso breve, igual que la de una carta (integración R7-R11:
			# con todas las rondas juntas las pantallas superaban un evento por semana, tests/test_ritmo.gd).
			_m.estado.pendientes.append({"tipo": "efecto", "semana": _m.eventos.semana_abs() + int(d["semanas"]), "origen": String(mo["id"]), "efectos": d["efectos"], "texto": String(d.get("texto", "")), "carta": true})
	else:
		_efectos(mo[version]["efectos"])


func _socios(mo: Dictionary, vetada: bool, factor: float) -> void:
	## Consecuencias con tus aliados (§R8): vetar lo de tu coalición o promulgar lo de la oposición tiene costo; lo contrario, premio.
	var _m: MotorTurno = _ref.get_ref()
	var s: Dictionary = _cfg().get("socios", {})
	var autor := String(mo.get("autor", "transversal"))
	var clave := ("vetar_" if vetada else "promulgar_") + autor
	if not s.has(clave):
		return
	var r: Dictionary = s[clave]
	var motivo := String(_cfg()["texto_motivo"])
	if r.has("cohesion"):
		_m.fx.sumar_ind("cohesion", float(r["cohesion"]) * factor, motivo)
	if r.has("capital"):
		_m.fx.sumar_ind("capital", float(r["capital"]) * factor, motivo)
	if r.has("satisfaccion"):
		for id in _m.estado.coalicion:
			var c: Dictionary = _m.estado.coalicion[id]
			c["satisfaccion"] = clampf(float(c["satisfaccion"]) + float(r["satisfaccion"]) * factor, 0.0, 100.0)


func _insisten(p: Dictionary, sufijo: String, factor: float) -> bool:
	var _m: MotorTurno = _ref.get_ref()
	_azar.seed = Huella.fnv32("%d:%d:%d:insiste%s" % [_m.estado.semilla, _m.estado.ciclo, int(p["inicio"]), sufijo])
	return _azar.randf() < float(p["prob_insistencia"]) * factor


func _aplicar(p: Dictionary, accion: String) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var mo: Dictionary = p["mocion"]
	var motivo := String(c["texto_motivo"])
	var resultado := "promulgada"
	var k := costo(accion, mo)
	if float(k["capital"]) > 0.0:
		_m.fx.sumar_ind("capital", -float(k["capital"]), motivo)
	_m.estado.pa_actual -= int(k["movimientos"])
	match accion:
		"promulgar", "tacita":
			resultado = "promulgada" if accion == "promulgar" else "tacita"
			_promulgar(mo, "total")
			_socios(mo, false, 1.0)
		"blindado":
			resultado = "blindada"
			_socios(mo, true, 1.0)
		"vetar":
			if _insisten(p, "", 1.0):
				resultado = "insistida"
				_m.fx.sumar_ind("capital", float(c["capital_si_insisten"]), motivo)
				_m.fx.delta_aprobacion(float(c["aprobacion_si_insisten"]), "")
				_promulgar(mo, "total")
			else:
				resultado = "vetada"
				_m.fx.sumar_ind("capital", float(c["capital_si_cae"]), motivo)  # B5: el veto se sostiene
			_socios(mo, true, 1.0)
		"parcial":
			if _insisten(p, "", float(c["parcial_insistencia"])):
				resultado = "parcial_insistida"
				_m.fx.sumar_ind("capital", float(c["capital_si_insisten"]) * float(c["parcial_costo"]), motivo)
				_promulgar(mo, "total")
			else:
				resultado = "parcial"
				_promulgar(mo, "parcial")
			_socios(mo, true, float(c["socios"]["factor_parcial"]))
		"aditivo":
			_azar.seed = Huella.fnv32("%d:%d:%d:aditivo" % [_m.estado.semilla, _m.estado.ciclo, int(p["inicio"])])
			if _azar.randf() < prob_aditivo():
				resultado = "aditiva"
				_promulgar(mo, "aditivo")
			elif _insisten(p, ":ad", 1.0):
				resultado = "aditiva_insistida"
				_promulgar(mo, "total")
			else:
				resultado = "aditiva_cae"
			_socios(mo, true, float(c["socios"]["factor_parcial"]))
	if not _m.estado.extra.has("veto"):
		_m.estado.extra["veto"] = {"res": {}}
	_m.estado.extra["veto"]["res"][str(int(p["inicio"]))] = resultado
	if _fecha(int(p["inicio"])) < String(c.get("todas_desde", "")):  # antes de todas_desde una moción resuelta no vuelve en el gobierno
		var ids: Dictionary = _m.estado.extra["veto"].get_or_add("ids", {})
		ids["%d:%d" % [_m.estado.ciclo, int(p["inicio"])]] = String(mo["id"])
	_m.estado.registrar_accion("veto", {"mocion": mo["id"], "resultado": resultado})
	return resultado


func amanecer() -> void:
	## Si la moción venció sin decisión, se promulga sola (art. 75 CPR).
	var _m: MotorTurno = _ref.get_ref()
	if _cfg().is_empty() or _m.estado.etapa != "gobierno" or _m.legal.sin_congreso():  # sin Congreso nada se promulga solo
		return
	var sem := _semana_gob()
	var ini := _inicio(sem)
	if ini < 0 or sem - ini != int(_cfg()["plazo_semanas"]) or _res().has(str(ini)):
		return
	var mo := mocion_de(ini)
	if not mo.is_empty():
		_aplicar({"inicio": ini, "mocion": mo, "prob_insistencia": 0.0}, "tacita")


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo veto.
	decidir_sin_registro(String(ent["accion"]))


func decidir_sin_registro(accion: String) -> void:
	## Aplica la decisión sin registrar la entrada (solo para el replay).
	if bool(verificar(accion)["ok"]):
		_aplicar(pendiente(), accion)
