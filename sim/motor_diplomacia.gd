class_name MotorDiplomacia
extends RefCounted
## Diplomacia multilateral (docs/DECISIONES.md §CY; pedido del usuario: «el consejo de la onu, organisaciones internacionales que este chile
## o que pueda estarlo»). (1) Organismos internacionales: gestiones para ingresar o subir de categoría en los que Chile no es miembro pleno.
## (2) Consejo de Seguridad: candidatura a un asiento no permanente, gestiones por grupo regional, votación en la Asamblea General por dos
## tercios y, con el asiento, votaciones del Consejo. La situación real de Chile y las reglas están en data/mundo.json; la mecánica y sus
## cifras (data/leyes.json › diplomacia) son ilustrativas. Azar propio. Estado: estado.extra["dip"] = {ciclo, miembro, gestion, cs}.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _azar := RandomNumberGenerator.new()
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["diplomacia"]
	return _cfg_c


func _st() -> Dictionary:
	## Estado (solo lectura; se escribe al actuar). Las membresías ganadas duran toda la partida; las gestiones y la candidatura son de cada gobierno.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st: Dictionary = _m.estado.extra.get("dip", {})
	var limpio := {"ciclo": _m.estado.ciclo, "miembro": st.get("miembro", {}), "gestion": {}, "cs": {"fase": "", "desde": 0, "apoyo": {}, "ultima_gestion": -1, "ultimo_voto": 0, "votos": 0, "resueltas": 0}}
	if st.is_empty() or int(st["ciclo"]) != _m.estado.ciclo:
		if not st.is_empty() and String(st["cs"]["fase"]) in ["asiento", "espera"]:  # el asiento y la espera siguen su calendario aunque cambie el gobierno
			limpio["cs"] = st["cs"]
		return limpio
	return st


func _ahora() -> int:
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs()


func _candidato(id: String) -> Dictionary:
	for c in _cfg()["ingresos"]["candidatos"]:
		if String(c["id"]) == id:
			return c
	return {}


func _aplicar(efectos: Array) -> Array:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var hechos: Array = []
	for ef in efectos:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
		hechos.append({"ind": ef["ind"], "delta": float(ef["delta"])})
	return hechos


func _registrar(accion: String, a: String = "") -> void:
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "dip", "accion": accion, "a": a, "b": ""})


# --- Organismos internacionales ---

func estado_organismo(id: String) -> String:
	## Situación de Chile en el organismo en esta partida: la real del catálogo, o «miembro» si ya ganó el ingreso. "" si no existe.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for o in _m.mod.mundo.catalogo.get("organismos", []):
		if String(o["id"]) == id:
			return "miembro" if bool(_st()["miembro"].get(id, false)) else String(o["estado_chile"])
	return ""


func prob_ingreso(id: String) -> float:
	## Probabilidad de que la gestión de ingreso resulte: depende de la relación media con los países clave. 0 si no es un candidato.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _candidato(id)
	if c.is_empty():
		return 0.0
	var ing: Dictionary = _cfg()["ingresos"]
	var suma := 0.0
	for iso in c["paises_clave"]:
		suma += _m.mod.mundo.relacion(String(iso))
	var media := suma / float((c["paises_clave"] as Array).size())
	return clampf(float(c["exito_base"]) + float(ing["exito_por_relacion"]) * (media - float(_m.catalogo_leyes["mundo"]["relacion_neutral"])), float(ing["exito_min"]), float(ing["exito_max"]))


func verificar_ingreso(id: String) -> Dictionary:
	## ¿Se puede abrir una gestión de ingreso a este organismo? {ok, costo_capital, semanas, prob} o {ok:false, razon}.
	var e := (_ref.get_ref() as MotorTurno).estado
	var ing: Dictionary = _cfg()["ingresos"]
	if e.etapa != "gobierno":
		return {"ok": false, "razon": "dip_fuera_de_etapa"}
	if _candidato(id).is_empty() or estado_organismo(id) == "miembro":
		return {"ok": false, "razon": "dip_opcion_invalida"}
	if not (_st()["gestion"] as Dictionary).is_empty():
		return {"ok": false, "razon": "dip_gestion_en_curso"}
	if e.ind("capital") < float(ing["costo_capital"]):
		return {"ok": false, "razon": "dip_sin_capital"}
	return {"ok": true, "costo_capital": float(ing["costo_capital"]), "semanas": int(ing["semanas_gestion"]), "prob": prob_ingreso(id)}


func semanas_gestion() -> int:
	## Semanas que faltan para poder cerrar la gestión abierta (0 = lista para cerrar); -1 si no hay gestión.
	var g: Dictionary = _st()["gestion"]
	return -1 if g.is_empty() else maxi(0, int(g["hasta"]) - _ahora())


func _hacer(accion: String, a: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var cfg := _cfg()
	var st: Dictionary = _st().duplicate(true)
	var cs: Dictionary = st["cs"]
	var c: Dictionary = cfg["consejo"]
	match accion:
		"ingreso":
			var v := verificar_ingreso(a)
			if not bool(v["ok"]):
				return v
			_registrar(accion, a)
			_m.fx.sumar_ind("capital", -float(v["costo_capital"]))
			st["gestion"] = {"id": a, "hasta": _ahora() + int(v["semanas"])}
			e.extra["dip"] = st
			return {"ok": true, "semanas": int(v["semanas"])}
		"cerrar_ingreso":
			if e.etapa != "gobierno" or semanas_gestion() != 0:
				return {"ok": false, "razon": "dip_gestion_no_lista"}
			var id := String(st["gestion"]["id"])
			var cand := _candidato(id)
			_registrar(accion)
			_azar.seed = Huella.fnv32("%d:%d:dip:ingreso:%s" % [e.semilla, int(st["gestion"]["hasta"]), id])
			var exito := _azar.randf() < prob_ingreso(id)
			st["gestion"] = {}
			var hechos: Array = []
			if exito:
				st["miembro"][id] = true
				hechos = _aplicar(cand["efectos"])
				for iso in cand["relaciones"].keys():
					_m.mod.mundo.sumar_relacion(String(iso), float(cand["relaciones"][iso]))
			e.extra["dip"] = st
			e.registrar_accion("ingreso_organismo", {"id": id, "exito": exito})
			return {"ok": true, "exito": exito, "id": id, "efectos": hechos}
		"candidatura":
			var v := verificar_candidatura()
			if not bool(v["ok"]):
				return v
			_registrar(accion)
			_m.fx.sumar_ind("capital", -float(v["costo_capital"]))
			st["cs"] = {"fase": "campana", "desde": _ahora(), "apoyo": {}, "ultima_gestion": -1, "ultimo_voto": 0, "votos": 0, "resueltas": 0}
			e.extra["dip"] = st
			return {"ok": true, "semanas": int(c["semanas_campana"])}
		"gestion":
			var v := verificar_gestion(a)
			if not bool(v["ok"]):
				return v
			_registrar(accion, a)
			_m.fx.sumar_ind("capital", -float(v["costo_capital"]))
			cs["apoyo"][a] = int(cs["apoyo"].get(a, 0)) + 1
			cs["ultima_gestion"] = _ahora()
			e.extra["dip"] = st
			return {"ok": true, "estimado": votos_estimados()}
		"votacion":
			if e.etapa != "gobierno" or fase_consejo() != "campana" or semanas_para_votacion() > 0:
				return {"ok": false, "razon": "dip_votacion_no_lista"}
			_registrar(accion)
			_azar.seed = Huella.fnv32("%d:%d:dip:consejo" % [e.semilla, int(cs["desde"])])
			var votos := 1  # el voto de Chile
			for p in _m.mod.mundo.paises():
				if _puntaje(p, cs) + _azar.randf_range(-float(c["ruido_voto"]), float(c["ruido_voto"])) >= float(c["umbral_voto"]):
					votos += 1
			var gano := votos >= votos_necesarios()
			st["cs"] = {"fase": "asiento" if gano else "espera", "desde": _ahora(), "apoyo": {}, "ultima_gestion": -1, "ultimo_voto": _ahora(), "votos": votos, "resueltas": 0}
			e.extra["dip"] = st
			var hechos := _aplicar(c["efectos_eleccion" if gano else "efectos_derrota"])
			e.registrar_accion("eleccion_consejo", {"votos": votos, "gano": gano})
			return {"ok": true, "gano": gano, "votos": votos, "necesarios": votos_necesarios(), "efectos": hechos}
		"voto":
			var r := resolucion_pendiente()
			if e.etapa != "gobierno" or r.is_empty() or not (r["opciones"] as Dictionary).has(a):
				return {"ok": false, "razon": "dip_sin_resolucion"}
			_registrar(accion, a)
			var o: Dictionary = r["opciones"][a]
			for bloque in o["bloques"].keys():
				for iso in c["bloques"][bloque]:
					_m.mod.mundo.sumar_relacion(String(iso), float(o["bloques"][bloque]))
			cs["ultimo_voto"] = _ahora()
			cs["resueltas"] = int(cs["resueltas"]) + 1
			e.extra["dip"] = st
			var hechos := _aplicar(o["efectos"])
			e.registrar_accion("voto_consejo", {"resolucion": String(r["id"]), "postura": a})
			return {"ok": true, "resolucion": String(r["id"]), "efectos": hechos}
	return {"ok": false, "razon": "dip_opcion_invalida"}


func actuar(accion: String, a: String = "") -> Dictionary:
	## Acción de diplomacia: «ingreso» (a = organismo), «cerrar_ingreso», «candidatura», «gestion» (a = grupo regional), «votacion» (la elección
	## en la Asamblea General) o «voto» (a = favor, abstencion o contra, en la resolución pendiente). Se registra en el guardado.
	## {ok, …} o {ok:false, razon} sin cambiar nada.
	return _hacer(accion, a)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo de diplomacia.
	_hacer(String(ent["accion"]), String(ent["a"]))


# --- Consejo de Seguridad ---

func fase_consejo() -> String:
	## "" (sin candidatura), «campana», «asiento» o «espera» (no se puede postular todavía). El asiento y la espera vencen solos por calendario.
	var cs: Dictionary = _st()["cs"]
	var c: Dictionary = _cfg()["consejo"]
	var pasadas := _ahora() - int(cs["desde"])
	match String(cs["fase"]):
		"asiento":
			return "asiento" if pasadas < int(c["semanas_asiento"]) else ("espera" if pasadas < int(c["semanas_asiento"]) + int(c["semanas_sin_reeleccion"]) else "")
		"espera":
			return "espera" if pasadas < int(c["semanas_sin_reeleccion"]) else ""
	return String(cs["fase"])


func votos_necesarios() -> int:
	## Dos tercios de los Estados que votan (regla real; se supone que todos están presentes y votan).
	var c: Dictionary = _cfg()["consejo"]
	return ceili(float(int(c["votantes"]) * int(c["mayoria"][0])) / float(int(c["mayoria"][1])))


func _puntaje(p: Dictionary, cs: Dictionary) -> float:
	return float(p["relacion"]) + float(_cfg()["consejo"]["gestion_grupo"]["apoyo_por_gestion"]) * float(int(cs["apoyo"].get(String(p["grupo_onu"]), 0)))


func votos_estimados() -> int:
	## Votos que se esperan hoy (valor esperado, sin azar): cada país aporta su probabilidad de votar a favor; incluye el voto de Chile.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _cfg()["consejo"]
	var cs: Dictionary = _st()["cs"]
	var suma := 1.0
	for p in _m.mod.mundo.paises():
		suma += clampf((_puntaje(p, cs) + float(c["ruido_voto"]) - float(c["umbral_voto"])) / (float(c["ruido_voto"]) + float(c["ruido_voto"])), 0.0, 1.0)
	return roundi(suma)


func semanas_para_votacion() -> int:
	## Semanas de campaña que faltan para la votación en la Asamblea General (0 = ya se puede votar); -1 si no hay candidatura.
	if fase_consejo() != "campana":
		return -1
	return maxi(0, int(_cfg()["consejo"]["semanas_campana"]) - (_ahora() - int(_st()["cs"]["desde"])))


func verificar_candidatura() -> Dictionary:
	## ¿Se puede lanzar la candidatura al Consejo de Seguridad? {ok, costo_capital} o {ok:false, razon}.
	var e := (_ref.get_ref() as MotorTurno).estado
	if e.etapa != "gobierno":
		return {"ok": false, "razon": "dip_fuera_de_etapa"}
	if fase_consejo() != "":
		return {"ok": false, "razon": "dip_consejo_ocupado"}
	var costo := float(_cfg()["consejo"]["costo_capital_candidatura"])
	return {"ok": true, "costo_capital": costo} if e.ind("capital") >= costo else {"ok": false, "razon": "dip_sin_capital"}


func verificar_gestion(grupo: String) -> Dictionary:
	## ¿Se puede hacer una gestión de apoyo con este grupo regional esta semana? {ok, costo_capital} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var g: Dictionary = _cfg()["consejo"]["gestion_grupo"]
	var cs: Dictionary = _st()["cs"]
	if e.etapa != "gobierno" or fase_consejo() != "campana":
		return {"ok": false, "razon": "dip_fuera_de_etapa"}
	if not (_m.catalogo_leyes["mundo"]["relacion_base_grupo"] as Dictionary).has(grupo) or int(cs["apoyo"].get(grupo, 0)) >= int(g["max_por_grupo"]):
		return {"ok": false, "razon": "dip_opcion_invalida"}
	if int(cs["ultima_gestion"]) == _ahora():
		return {"ok": false, "razon": "dip_ya_esta_semana"}
	return {"ok": true, "costo_capital": float(g["costo_capital"])} if e.ind("capital") >= float(g["costo_capital"]) else {"ok": false, "razon": "dip_sin_capital"}


func resolucion_pendiente() -> Dictionary:
	## La resolución que el Consejo vota ahora, si Chile tiene asiento y ya pasó el plazo desde la anterior; si no, {}.
	if fase_consejo() != "asiento":
		return {}
	var c: Dictionary = _cfg()["consejo"]
	var cs: Dictionary = _st()["cs"]
	if _ahora() - int(cs["ultimo_voto"]) < int(c["semanas_entre_votos"]):
		return {}
	var lista: Array = c["resoluciones"]
	return lista[int(cs["resueltas"]) % lista.size()]


func vista() -> Dictionary:
	## Para la interfaz (solo lectura): {gestion: {id, semanas} o {}, fase, semanas_votacion, estimado, necesarios, apoyo, semanas_asiento}.
	var st := _st()
	var c: Dictionary = _cfg()["consejo"]
	var g: Dictionary = st["gestion"]
	var fase := fase_consejo()
	var pasadas := _ahora() - int(st["cs"]["desde"])
	return {"gestion": {} if g.is_empty() else {"id": String(g["id"]), "semanas": semanas_gestion()}, "fase": fase, "semanas_votacion": semanas_para_votacion(),
			"estimado": votos_estimados() if fase == "campana" else 0, "necesarios": votos_necesarios(), "apoyo": st["cs"]["apoyo"],
			"semanas_asiento": maxi(0, int(c["semanas_asiento"]) - pasadas) if fase == "asiento" else 0}
