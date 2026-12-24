class_name SistemasR8
extends RefCounted
## Sistemas de la revisión ronda 8 (§R8: «sistemas que hoy no cambian nada»), en un módulo aparte para no crecer los motores que ya están
## en su tope de líneas. Cifras en data/leyes.json › sistemas_r8.
## 1. Preparación ante el Tribunal Constitucional: antes de que una ley llegue al TC puedes encargar un informe en derecho (sube la
##    probabilidad de que el TC falle a tu favor) o negociar con la oposición (baja la probabilidad de que presenten requerimiento).
##    Cada preparación dura unas semanas; MotorLegal.resolver_tc la lee por regla_legal(). La bala «nombramiento» deja un blindaje
##    ante el TC por el resto del mandato.
## 2. Combinaciones de cartas: jugar en la misma semana cartas de dos categorías que se refuerzan da un efecto extra (con espera).
## 3. Cartas dilema: el castigo a un grupo (una región o tu coalición) llega al amanecer siguiente a jugarlas.
## 4. Comercio y vecinos: una tensión alta con un vecino corta exportaciones y caja cada semana hasta que la bajes.
## 5. Empresas del Estado: la capacidad ganada empuja inversión, crecimiento y exportaciones; retirar más utilidades que lo normal
##    frena su inversión (solo el efecto económico; la gestión de las empresas es de MotorEmpresas).
## Estado: estado.extra["r8"] = {inf: semana_abs hasta, neg: semana_abs hasta, bli: ciclo, cmb: {combo: semana_abs}, vis: turno visto}.
## Cada preparación es una entrada «ext» (módulo «r8»).

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


## Sección sistemas_r8 de leyes.json (TC, combinaciones, castigos, vecinos, empresas).
func cfg() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes["sistemas_r8"]


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("r8", {})


func _st_rw() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("r8"):
		e.extra["r8"] = {"inf": -1, "neg": -1, "bli": -1, "cmb": {}, "vis": -1}
	return e.extra["r8"]


# ------------------------------------------------------------------ 1. Tribunal Constitucional
func regla_legal(clave: String) -> float:
	## Lo que MotorLegal suma a una regla: reformas, habilidades y tecnologías, más la preparación vigente ante el TC.
	var _m: MotorTurno = _ref.get_ref()
	var v := _m.mod.reglas.suma(clave)
	if clave != "tc_exito" and clave != "tc_recurso":
		return v
	if clave == "tc_exito":
		v += SillasTC.aporte(_m, _m.mod.nom)  # §IN: las diez sillas del Tribunal (0 mientras ninguna cambió)
	var s := _st()
	if s.is_empty():
		return v
	var c: Dictionary = cfg()["tc"]
	var ahora := _m.eventos.semana_abs()
	if clave == "tc_exito":
		if ahora < int(s["inf"]):
			v += float(c["informe"]["tc_exito"])
		if int(s["bli"]) == _m.estado.ciclo:
			v += float(c["blindaje_tc_exito"])
	elif ahora < int(s["neg"]):
		v += float(c["negociar"]["tc_recurso"])
	return v


func semanas_tc(accion: String) -> int:
	## Semanas que le quedan a una preparación vigente (0 si no hay).
	var s := _st()
	if s.is_empty():
		return 0
	return maxi(0, int(s["inf" if accion == "informe" else "neg"]) - m.eventos.semana_abs())


func costo_tc(accion: String) -> Dictionary:
	## Costo de la preparación hoy: {movimientos, capital, fiscal, cohesion}. Negociar cuesta menos con el nodo «Mesa de coalición».
	var c: Dictionary = cfg()["tc"][accion]
	var cap := float(c.get("capital", 0.0))
	if accion == "negociar":
		cap *= maxf(0.0, 1.0 - m.mod.reglas.suma("tc_negociar_descuento"))
	return {"movimientos": int(c.get("movimientos", 0)), "capital": cap, "fiscal": float(c.get("fiscal", 0.0)), "cohesion": float(c.get("cohesion", 0.0))}


func verificar_tc(accion: String) -> Dictionary:
	## ¿Se puede preparar ahora? {ok, costo} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	if accion != "informe" and accion != "negociar":
		return {"ok": false, "razon": "tc_prep_invalida"}
	if _m.estado.etapa != "gobierno" or _m.legal.sin_congreso():
		return {"ok": false, "razon": "tc_prep_fuera"}
	if semanas_tc(accion) > 0:
		return {"ok": false, "razon": "tc_prep_vigente"}
	var k := costo_tc(accion)
	if _m.estado.pa_actual < int(k["movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(k["movimientos"])}
	if _m.estado.ind("capital") < float(k["capital"]):
		return {"ok": false, "razon": "tc_prep_sin_capital"}
	if _m.estado.ind("fiscal") < float(k["fiscal"]):
		return {"ok": false, "razon": "fiscal_insuficiente"}
	return {"ok": true, "costo": k}


func preparar_tc(accion: String) -> Dictionary:
	## Encarga el informe en derecho o negocia con la oposición. {ok, semanas} o {ok:false, razon} sin cambiar nada.
	var v := verificar_tc(accion)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "r8", "accion": "tc_" + accion, "a": "", "b": ""})
	return _preparar(accion, v["costo"])


func _preparar(accion: String, k: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["tc"][accion]
	var motivo := String(cfg()["tc"]["texto_motivo"])
	_m.estado.pa_actual -= int(k["movimientos"])
	if float(k["capital"]) > 0.0:
		_m.fx.sumar_ind("capital", -float(k["capital"]), motivo)
	if float(k["fiscal"]) > 0.0:
		_m.fx.sumar_ind("fiscal", -float(k["fiscal"]), motivo)
	if float(k["cohesion"]) != 0.0:
		_m.fx.sumar_ind("cohesion", -float(k["cohesion"]), motivo)
	_st_rw()["inf" if accion == "informe" else "neg"] = _m.eventos.semana_abs() + int(c["semanas"])
	_m.estado.registrar_accion("tc_preparacion", {"accion": accion})
	return {"ok": true, "semanas": int(c["semanas"])}


func cae_tc() -> void:
	## §R12: el Tribunal Constitucional derribó una ley del gobierno: cuesta capital (tc › capital_perdido_si_cae) y aprobación
	## (tc › aprobacion_si_cae): una ley que cae en el TC es una derrota pública.
	var _m: MotorTurno = _ref.get_ref()
	var t: Dictionary = _m.catalogo_leyes["tc"]
	var motivo := String(t.get("texto_motivo", "el Tribunal Constitucional derribó una ley"))
	_m.fx.sumar_ind("capital", -float(t["capital_perdido_si_cae"]), motivo)
	var ap := float(t.get("aprobacion_si_cae", 0.0))
	if ap > 0.0 and _m.estado.etapa == "gobierno":
		_m.fx.delta_aprobacion(-ap, "")
		_m.fx.anotar("aprobacion", motivo, -ap)


func blindar_tc() -> void:
	## Bala «nombramiento»: el TC queda más favorable el resto del mandato.
	_st_rw()["bli"] = (_ref.get_ref() as MotorTurno).estado.ciclo


func frenar_crisis() -> int:
	## Bala «estado de excepción»: quita los ecos negativos que la sala de crisis cobra cada semana. Devuelve cuántos quitó.
	var sala: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get("sala", {})
	var eco: Array = sala.get("eco", [])
	var quedan: Array = []
	for x in eco:
		if float(x[1]) >= 0.0:
			quedan.append(x)
	var n := eco.size() - quedan.size()
	if n > 0:
		sala["eco"] = quedan
	return n


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo r8.
	var a := String(ent["accion"])
	if a.begins_with("tc_"):
		var v := verificar_tc(a.trim_prefix("tc_"))
		if bool(v["ok"]):
			_preparar(a.trim_prefix("tc_"), v["costo"])


# ------------------------------------------------------------------ Paso semanal
## Paso semanal: aplica comercio, vecinos y empresas antes del turno.
func amanecer() -> void:
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.etapa != "gobierno":
		return
	_cartas_semana()
	_vecinos()
	_empresas()


func _cartas_semana() -> void:
	## Combinaciones y castigos de las cartas jugadas la semana que se cerró (el registro de acciones, del final hacia atrás).
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var turno := e.turno_actual - 1
	if turno < 1:
		return
	var cats := {}
	var castigos: Array = []
	var reg := e.registro_acciones
	var cpi := _m._cartas_por_id
	var pos: Array = _m.mod.reg_idx.al_dia(reg).de("carta")  # solo las cartas, del final hacia atrás (el registro va en orden de turno y etapa)
	for j in range(pos.size() - 1, -1, -1):
		var a: Dictionary = reg[pos[j]]
		var ta: int = a["turno"]
		if ta < turno or a["etapa"] != "gobierno":
			break
		if ta != turno:
			continue
		var carta: Variant = cpi.get(a["detalle"]["id"])
		if carta == null:
			continue
		cats[carta["categoria"]] = true
		if carta.has("castigo"):
			castigos.append(carta["castigo"])
	if cats.is_empty():
		return
	var c: Dictionary = cfg()["combos"]
	var ahora := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	for co in c["lista"]:
		var par: Array = co["categorias"]
		if not (cats.has(par[0]) and cats.has(par[1])):
			continue
		var cmb: Dictionary = _st().get("cmb", {})
		if ahora < int(cmb.get(String(co["id"]), -1000)) + int(c["espera_semanas"]):
			continue
		_st_rw()["cmb"][String(co["id"])] = ahora
		for ef in co["efectos"]:
			_m.fx.aplicar_efecto(ef, 1.0, "")
			_m.fx.anotar(String(ef["ind"]), String(co["nombre"]), float(ef["delta"]))
		e.registrar_accion("combo", {"id": String(co["id"])})
	for k in castigos:
		_castigo(k)


func _castigo(k: Dictionary) -> void:
	## El grupo afectado por una carta dilema reacciona: una región (aprobación regional) o la coalición (cohesión).
	var _m: MotorTurno = _ref.get_ref()
	var motivo := String(k.get("texto", cfg()["combos"]["texto_castigo"]))
	if k.has("region") and _m.regiones.existe(String(k["region"])):
		_m.fx.delta_aprobacion(float(k["aprobacion"]), String(k["region"]))
	if k.has("cohesion"):
		_m.fx.sumar_ind("cohesion", float(k["cohesion"]), motivo)
	if k.has("capital"):
		_m.fx.sumar_ind("capital", float(k["capital"]), motivo)
	_m.estado.registrar_accion("castigo_carta", {"texto": motivo})


func _vecinos() -> void:
	## Tensión alta con un vecino: el comercio se resiente cada semana (exportaciones y caja), además de lo que cobra MotorExterior.
	var _m: MotorTurno = _ref.get_ref()
	var ex: MotorExterior = _m.mod.exterior
	if not ex.activo():
		return
	var c: Dictionary = cfg()["vecinos"]
	var eco := {}
	var fis := 0.0
	for iso in ex.st()["ten"]:
		var ef: Dictionary = c["por_nivel"].get(ex.nivel(String(iso)), {})
		for k in ef.get("economia", {}):
			eco[k] = float(eco.get(k, 0.0)) + float(ef["economia"][k])
		fis += float(ef.get("fiscal", 0.0))
	if not eco.is_empty():
		_m.economia.ajustar(eco)
	if fis != 0.0:
		_m.fx.sumar_ind("fiscal", fis, String(c["texto_motivo"]))


func _empresas() -> void:
	## Efecto económico de la gestión de las empresas del Estado (capacidad ganada y retiros sobre lo normal), con tope semanal.
	var _m: MotorTurno = _ref.get_ref()
	var est: Dictionary = _m.estado.extra.get("empresas", {})
	if est.is_empty():
		return
	var c: Dictionary = cfg()["empresas"]
	var acc: Dictionary = _m.catalogo_leyes.get("empresas_estado", {}).get("acciones", {})
	var turno := _m.estado.turno_actual
	var ret0 := float(acc.get("retiro_defecto", 0.0))
	var cap := 0.0
	var cap_exp := 0.0
	var ret := 0.0
	var exportadoras: Array = c["exportadoras"]
	for id in est:
		var s: Variant = est[id]
		if not (s is Dictionary):
			continue
		var g := maxf(0.0, float(s.get("cap", 0.0)))
		var lista := int(s.get("mod_lista", -1))
		if lista >= 0 and turno >= lista:
			g += float(s.get("mod_cap", 0.0))
		cap += g
		if exportadoras.has(String(id)):
			cap_exp += g
		ret += maxf(0.0, float(s.get("retiro", ret0)) - ret0)
	var eco := {}
	var topes: Dictionary = c["tope"]
	var pc: Dictionary = c["por_capacidad"]
	var pr: Dictionary = c["por_retiro"]
	for k in pc:
		var tk := float(topes[k])
		eco[k] = clampf(cap * float(pc[k]) - ret * float(pr.get(k, 0.0)), -tk, tk)
	pc = c["por_capacidad_exportadora"]
	for k in pc:
		eco[k] = float(eco.get(k, 0.0)) + minf(cap_exp * float(pc[k]), float(topes[k]))
	for k in eco:
		if float(eco[k]) != 0.0:
			_m.economia.ajustar(eco)
			break
