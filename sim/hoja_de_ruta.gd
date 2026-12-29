class_name HojaDeRuta
extends RefCounted
## Hoja de ruta: árbol de metas de gobierno encadenadas (dueño, 23-dic-2026: «me gustaria implematr eso», sobre los árboles de enfoque nacional
## de los juegos de estrategia; «Sí a las tres», 24-dic-2026; docs/DECISIONES.md §HR). Desde la semana `semana_apertura` de cada gobierno el
## jugador elige un camino de cuatro que se excluyen (Estado protagonista, País emprendedor, Regiones con poder, Gran acuerdo) y avanza un paso
## a la vez, también en tres ramas abiertas. Cada paso dura semanas y cuesta `capital_semanal`; con capital bajo `capital_minimo` se pausa solo.
## Al terminar: sus efectos una vez, sus reglas (ReglasVigentes) mientras dure el gobierno, sus cartas al tope del mazo, un titular en la cinta
## del noticiero con `aprobacion_titular` y, si trae, una decisión la semana siguiente. El último paso de un camino deja su huella en los
## gobiernos siguientes. Sin azar. Apagada en las épocas históricas (los textos son del Chile de hoy). Cifras: data/leyes.json › hoja_de_ruta.
## Estado: estado.extra["ruta"] = {ciclo, camino, act, prog: {id: semanas}, dur: {id: semanas}, hechos, perdidos, excl, cambios, espera, pausa,
## huellas: {camino: ciclo en que se ganó}}. Al empezar otro periodo (otro ciclo) el árbol queda atrás sin tocarlo: lo nuevo se crea al escribir.
## Cada decisión es una entrada «ext» (módulo «ruta»): iniciar (a = paso), pausar y cambiar (a = camino).

const MODULO := "ruta"
const SIN_CICLO := -1

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _cfg_c: Dictionary = {}
var _pasos: Dictionary = {}  # id -> paso (se arma una vez: nada recorre el catálogo cada semana)
var _por_camino: Dictionary = {}  # camino -> [ids en orden de nivel]
var _titulares: Array[Dictionary] = []  # titulares de los pasos terminados en este amanecer (la cinta de la semana; no es estado)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("hoja_de_ruta", {})
		for p: Dictionary in _cfg_c.get("pasos", []):
			_pasos[String(p["id"])] = p
			(_por_camino.get_or_add(String(p["camino"]), []) as Array).append(String(p["id"]))
		for c in _por_camino:
			(_por_camino[c] as Array).sort_custom(func(a: String, b: String) -> bool: return int(_pasos[a]["nivel"]) < int(_pasos[b]["nivel"]) or (int(_pasos[a]["nivel"]) == int(_pasos[b]["nivel"]) and a < b))
	return _cfg_c


func _nuevo(huellas: Dictionary) -> Dictionary:
	return {"ciclo": (_ref.get_ref() as MotorTurno).estado.ciclo, "camino": EscenarioRuta.inicial(_ref.get_ref() as MotorTurno, _cfg()), "act": "", "prog": {}, "dur": {}, "hechos": [], "perdidos": [],
		"excl": [], "cambios": 0, "espera": 0, "pausa": false, "huellas": huellas}


func _est() -> Dictionary:
	## Estado del gobierno en curso, de lectura (no crea la clave). Un árbol de otro periodo se ve vacío, con sus huellas.
	var _m: MotorTurno = _ref.get_ref()
	var r: Variant = _m.estado.extra.get(MODULO)
	if r == null:
		return _nuevo({})
	if int((r as Dictionary)["ciclo"]) != _m.estado.ciclo:
		return _nuevo((r as Dictionary)["huellas"])
	return r


func _est_rw() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var r: Variant = _m.estado.extra.get(MODULO)
	if r == null or int((r as Dictionary)["ciclo"]) != _m.estado.ciclo:
		_m.estado.extra[MODULO] = _nuevo({} if r == null else (r as Dictionary)["huellas"])
		_invalidar()
	return _m.estado.extra[MODULO]


func _invalidar() -> void:
	var _m: MotorTurno = _ref.get_ref()
	if _m.mod != null and _m.mod.reglas != null:
		_m.mod.reglas.invalidar()


# --- Consultas (interfaz y pruebas) ---

func hay() -> bool: return not _cfg().is_empty() and not historico()  # ¿La partida trae la hoja de ruta? (no sin datos ni en una época).


func historico() -> bool:
	## Época histórica (escenario importado de data/epocas o con su propio calendario): la hoja de ruta se apaga.
	var esc: Variant = (_ref.get_ref() as MotorTurno).estado.partido.get("escenario")
	if not Escenario.hay(esc):
		return false
	return String((esc as Dictionary).get("id", "")).begins_with(Epoca.PREFIJO) or (esc as Dictionary).has("calendario")


func abierta() -> bool:
	## Gobernando y desde la semana de apertura.
	var _m: MotorTurno = _ref.get_ref()
	return hay() and _m.estado.etapa == "gobierno" and _m.estado.turno_actual >= int(_cfg()["semana_apertura"])


func paso(id: String) -> Dictionary: return _pasos.get(id, {}) if not _cfg().is_empty() else {}  # Paso del catálogo por id ({} si no existe).


func caminos(tipo: String) -> Array[String]:
	## Ids de los caminos («camino») o de las ramas abiertas («rama»), en el orden de los datos.
	var res: Array[String] = []
	var cam: Dictionary = _cfg().get("caminos", {})
	for c in cam:
		if String(cam[c]["tipo"]) == tipo:
			res.append(String(c))
	return res


func pasos_de(camino_id: String) -> Array: return _por_camino.get(camino_id, []) if not _cfg().is_empty() else []  # Ids del camino o rama, por nivel.
func camino() -> String: return String(_est()["camino"])  # Camino elegido en este gobierno ("" si aún no).
func activo() -> String: return String(_est()["act"])  # Paso en curso ("" si ninguno).
func espera() -> int: return int(_est()["espera"])  # Semanas sin avanzar que quedan tras cambiar de camino.
func hechos() -> Array: return _est()["hechos"]  # Pasos terminados en este gobierno que dan sus reglas.
func perdidos() -> Array: return _est()["perdidos"]  # Pasos terminados del camino que dejaste (sin reglas).
func avance(id: String) -> int: return int((_est()["prog"] as Dictionary).get(id, 0))  # Semanas avanzadas del paso.
func total_semanas(id: String) -> int: return int((_est()["dur"] as Dictionary).get(id, duracion(id)))  # Semanas que toma el paso (fijadas al empezar).
func semanas_restantes(id: String) -> int: return maxi(0, total_semanas(id) - avance(id))  # Semanas que le faltan al paso.
func cambios_restantes() -> int: return maxi(0, int(_cfg()["cambio_de_camino"]["veces"]) - int(_est()["cambios"]))  # Cambios de camino que quedan.


func sin_capital() -> bool: return bool(_est()["pausa"]) and activo() != ""  # El paso en curso espera capital (vuelve solo).


func huellas() -> Array[String]:
	## Caminos cuya huella sigue en este gobierno (terminados en un gobierno anterior).
	var res: Array[String] = []
	var h: Dictionary = _est()["huellas"]
	var ciclo := (_ref.get_ref() as MotorTurno).estado.ciclo
	for c in h:
		if int(h[c]) < ciclo:
			res.append(String(c))
	return res


func distancia(camino_id: String) -> float:
	## Distancia entre los ejes de tu partido y los del camino (las ramas no tienen ejes: 0).
	var c: Dictionary = _cfg()["caminos"].get(camino_id, {})
	if String(c.get("tipo", "")) != "camino":
		return 0.0
	var p := (_ref.get_ref() as MotorTurno).estado.partido
	return Vector2(float(p.get("eje_eco", 0.0)) - float(c["eje_eco"]), float(p.get("eje_inst", 0.0)) - float(c["eje_inst"])).length()


func afinidad(camino_id: String) -> String:
	## «cerca» (pasos más cortos), «lejos» (cada paso cuesta cohesión) o "".
	if String(_cfg()["caminos"].get(camino_id, {}).get("tipo", "")) != "camino":
		return ""
	var af: Dictionary = _cfg()["afinidad"]
	var d := distancia(camino_id)
	return "cerca" if d <= float(af["cerca"]) else ("lejos" if d >= float(af["lejos"]) else "")


func duracion(id: String) -> int:
	## Semanas que toma el paso para este partido (con la afinidad); el adelantado se ve en el avance inicial.
	var p := paso(id)
	var s := float(p.get("semanas", 0))
	if afinidad(String(p.get("camino", ""))) == "cerca":
		s *= float(_cfg()["afinidad"]["factor_semanas_cerca"])
	return maxi(1, roundi(s))


func estado_de(id: String) -> String:
	## «hecho», «perdido» (de un camino que dejaste), «en_curso», «sin_capital», «detenido» (con avance, sin correr), «disponible»,
	## «bloqueado» (falta algo: faltan()) o «cerrado» (elegiste otro camino u otro paso del mismo nivel).
	var e := _est()
	if (e["hechos"] as Array).has(id):
		return "hecho"
	if (e["perdidos"] as Array).has(id):
		return "perdido"
	if String(e["act"]) == id:
		return "sin_capital" if bool(e["pausa"]) else "en_curso"
	if _cerrado(e, id):
		return "cerrado"
	if (e["prog"] as Dictionary).has(id):
		return "detenido"
	return "disponible" if faltan(id).is_empty() else "bloqueado"


func _cerrado(e: Dictionary, id: String) -> bool:
	var p := paso(id)
	var c := String(p["camino"])
	if String(_cfg()["caminos"][c]["tipo"]) == "camino" and String(e["camino"]) != "" and String(e["camino"]) != c:
		return true
	return (e["excl"] as Array).has(id)


func faltan(id: String) -> Array[Dictionary]:
	## Lo que falta para empezar el paso, para la interfaz: {tipo: "semana", valor} | {tipo: "paso", ids: [...]} | {tipo: "pide", campo, valor, actual}.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var p := paso(id)
	var desde := int(_cfg()["semana_apertura"]) + int(_cfg().get("ramas_abiertas_desde", {}).get(String(p.get("camino", "")), 0))
	if _m.estado.etapa == "gobierno" and _m.estado.turno_actual < desde:
		res.append({"tipo": "semana", "valor": desde})
	var hechos_l: Array = _est()["hechos"]
	for r in p.get("requisitos", []):
		var alternativas := String(r).split("|")
		if not Array(alternativas).any(func(x: String) -> bool: return hechos_l.has(x)):
			res.append({"tipo": "paso", "ids": Array(alternativas)})
	if res.is_empty() and p.has("pide"):
		res.append_array(_condiciones(p["pide"], false))
	return res


func _condiciones(pide: Dictionary, solo_ok: bool) -> Array[Dictionary]:
	## Condiciones «<campo>_min» que no se cumplen ahora, leídas de Desenlaces.resumen (solo al tocar el botón o al pintar la pantalla).
	var res: Array[Dictionary] = []
	if pide.is_empty():
		return res
	var r := Desenlaces.resumen(_ref.get_ref() as MotorTurno)
	for k in pide:
		var campo := String(k).trim_suffix("_min")
		var actual := float(r.get(campo, 0.0))
		if actual < float(pide[k]):
			res.append({"tipo": "pide", "campo": campo, "valor": float(pide[k]), "actual": actual})
			if solo_ok:
				break
	return res


func adelantado(id: String) -> bool: return not (paso(id).get("adelantado", {}) as Dictionary).is_empty() and _condiciones(paso(id)["adelantado"], true).is_empty()  # ¿Parte por la mitad?


# --- Decisiones del jugador ---

func verificar_inicio(id: String) -> Dictionary:
	## ¿Se puede empezar (o retomar) el paso ahora? {ok} o {ok: false, razon[, falta]}.
	var _m: MotorTurno = _ref.get_ref()
	var p := paso(id)
	if p.is_empty():
		return {"ok": false, "razon": "ruta_desconocida"}
	if historico():
		return {"ok": false, "razon": "ruta_no_en_epoca"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "ruta_solo_gobierno"}
	var e := _est()
	if (e["hechos"] as Array).has(id) or (e["perdidos"] as Array).has(id):
		return {"ok": false, "razon": "ruta_ya_hecho"}
	if String(e["act"]) == id:
		return {"ok": false, "razon": "ruta_en_curso"}
	if _cerrado(e, id):
		return {"ok": false, "razon": "ruta_cerrado"}
	var f := faltan(id)
	if not f.is_empty():
		var tipo := String(f[0]["tipo"])
		return {"ok": false, "razon": "ruta_aun_no" if tipo == "semana" else ("ruta_sin_requisitos" if tipo == "paso" else "ruta_falta_condicion"), "falta": f[0]}
	return {"ok": true}


func iniciar(id: String) -> Dictionary:
	## Empieza (o retoma) un paso. Si otro corría, queda detenido con su avance. El primer paso de un camino cierra los otros tres.
	var v := verificar_inicio(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "iniciar", "a": id, "b": ""})
	_iniciar(id)
	return v


func pausar() -> Dictionary:
	## Detiene el paso en curso sin perder lo avanzado (deja de cobrar capital).
	if activo() == "":
		return {"ok": false, "razon": "ruta_sin_paso"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "pausar", "a": "", "b": ""})
	_pausar()
	return {"ok": true}


func verificar_cambio(nuevo: String) -> Dictionary:
	## ¿Se puede cambiar al camino `nuevo` ahora? {ok} o {ok: false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var cam: Dictionary = _cfg().get("caminos", {})
	if historico() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "ruta_solo_gobierno"}
	if not abierta():  # con un camino del escenario (EscenarioRuta) hay camino antes de abrir: la espera no corre antes de jugar
		return {"ok": false, "razon": "ruta_aun_no"}
	if not cam.has(nuevo) or String(cam[nuevo]["tipo"]) != "camino":
		return {"ok": false, "razon": "ruta_camino_desconocido"}
	if camino() == "":
		return {"ok": false, "razon": "ruta_sin_camino"}
	if camino() == nuevo:
		return {"ok": false, "razon": "ruta_mismo_camino"}
	if cambios_restantes() <= 0:
		return {"ok": false, "razon": "ruta_sin_cambios"}
	var cc: Dictionary = _cfg()["cambio_de_camino"]
	if _m.estado.ind("capital") < -float(cc["capital"]):
		return {"ok": false, "razon": "ruta_sin_capital", "capital": -float(cc["capital"])}
	return {"ok": true}


func cambiar(nuevo: String) -> Dictionary:
	## Cambia de camino (una vez por gobierno): cuesta capital y cohesión, unas semanas sin avanzar, y los pasos del camino viejo dejan de dar sus reglas.
	var v := verificar_cambio(nuevo)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "cambiar", "a": nuevo, "b": ""})
	_cambiar(nuevo)
	return v


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo ruta.
	match String(ent["accion"]):
		"iniciar":
			if bool(verificar_inicio(String(ent["a"]))["ok"]):
				_iniciar(String(ent["a"]))
		"pausar":
			if activo() != "":
				_pausar()
		"cambiar":
			if bool(verificar_cambio(String(ent["a"]))["ok"]):
				_cambiar(String(ent["a"]))


func _iniciar(id: String) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var e := _est_rw()
	var p := paso(id)
	var c := String(p["camino"])
	if String(_cfg()["caminos"][c]["tipo"]) == "camino" and String(e["camino"]) == "":
		e["camino"] = c
	for x in p.get("excluye", []):
		if not (e["excl"] as Array).has(String(x)):
			(e["excl"] as Array).append(String(x))
	if not (e["prog"] as Dictionary).has(id):
		var dur := duracion(id)
		e["dur"][id] = dur
		e["prog"][id] = floori(float(dur) * float(_cfg()["adelantado_factor"])) if adelantado(id) else 0
	e["act"] = id
	e["pausa"] = false
	_m.estado.registrar_accion("ruta", {"id": id, "accion": "iniciar"})


func _pausar() -> void:
	var e := _est_rw()
	e["act"] = ""
	e["pausa"] = false
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("ruta", {"accion": "pausar"})


func _cambiar(nuevo: String) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var e := _est_rw()
	var cc: Dictionary = _cfg()["cambio_de_camino"]
	var motivo := String(_cfg()["texto_motivo"])
	_m.fx.sumar_ind("capital", float(cc["capital"]), motivo)
	_m.fx.sumar_ind("cohesion", float(cc["cohesion"]), motivo)
	var viejo := String(e["camino"])
	var del_viejo: Array = pasos_de(viejo)
	var quedan: Array = []
	for h in e["hechos"]:
		if del_viejo.has(h):
			(e["perdidos"] as Array).append(h)
		else:
			quedan.append(h)
	e["hechos"] = quedan
	for id in del_viejo:
		(e["prog"] as Dictionary).erase(id)
		(e["dur"] as Dictionary).erase(id)
		(e["excl"] as Array).erase(id)
	if del_viejo.has(String(e["act"])):
		e["act"] = ""
		e["pausa"] = false
	e["camino"] = nuevo
	e["cambios"] = int(e["cambios"]) + 1
	e["espera"] = int(cc["semanas_espera"])
	_invalidar()
	_m.estado.registrar_accion("ruta", {"accion": "cambiar", "de": viejo, "a": nuevo})


# --- Semana ---

func amanecer() -> void:
	## Cada semana de gobierno: una resta y una comparación (o nada si no hay paso). Nunca recorre el catálogo ni lee el resumen.
	var _m: MotorTurno = _ref.get_ref()
	var r: Variant = _m.estado.extra.get(MODULO)
	if r == null:
		return
	var e: Dictionary = r
	if int(e["ciclo"]) != _m.estado.ciclo:
		return
	if int(e["espera"]) > 0:
		e["espera"] = int(e["espera"]) - 1
		return
	var id := String(e["act"])
	if id == "":
		return
	var c := _cfg()
	if _m.estado.ind("capital") < float(c["capital_minimo"]):
		e["pausa"] = true  # sin capital no avanza ni cobra; vuelve solo
		return
	e["pausa"] = false
	_m.fx.sumar_ind("capital", -float(c["capital_semanal"]), String(c["texto_motivo"]))
	var av := int(e["prog"][id]) + 1
	e["prog"][id] = av
	if av >= int(e["dur"][id]):
		_completar(e, id)


func _completar(e: Dictionary, id: String) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var c := _cfg()
	var p := paso(id)
	var motivo := String(c["texto_motivo"])
	(e["hechos"] as Array).append(id)
	(e["prog"] as Dictionary).erase(id)
	e["act"] = ""
	e["pausa"] = false
	_invalidar()
	for ef in p.get("efectos", []):
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
		_m.fx.anotar(String(ef["ind"]), motivo, float(ef["delta"]))
	if afinidad(String(p["camino"])) == "lejos":
		_m.fx.sumar_ind("cohesion", float(c["afinidad"]["cohesion_por_paso_lejos"]), motivo)
	_m.fx.delta_aprobacion(float(c["aprobacion_titular"]), "")
	_m.mod.vitrina.paso_ruta(p)  # entrada 4: pasos con «vitrina» (el gimnasio que abre de noche) suben deporte y cultura
	var nuevas := _m.mazo.incorporar(p.get("desbloquea", []))
	if p.has("evento"):
		_m.estado.pendientes.append({"tipo": "evento", "semana": _m.eventos.semana_abs() + 1, "origen": "ruta_" + id, "evento": String(p["evento"])})
	if p.has("huella") and not (e["huellas"] as Dictionary).has(String(p["camino"])):
		e["huellas"][String(p["camino"])] = _m.estado.ciclo
	_m.estado.registrar_accion("ruta", {"id": id, "accion": "completa", "cartas": nuevas})
	_titulares.append({"id": "ruta_" + id, "titulo": String(p["titular"]), "descripcion": String(p["texto"]), "hora": "09:00", "votacion": null,
		"efectos": [], "menor": true, "ruta": id})


func eventos_semana() -> Array[Dictionary]:
	## Titulares de los pasos que terminaron en el amanecer de esta semana: avisos menores (la cinta del noticiero), no pantallas.
	if _titulares.is_empty():
		return _titulares
	var res := _titulares.duplicate()
	_titulares.clear()
	return res


func fuentes_reglas() -> Array:
	## Para ReglasVigentes: reglas de los pasos hechos en este gobierno y huellas de gobiernos anteriores.
	var res: Array = []
	var e := _est()
	for id in e["hechos"]:
		var r: Dictionary = paso(String(id)).get("reglas", {})
		if not r.is_empty():
			res.append(r)
	for c in huellas():
		for id in pasos_de(c):
			if paso(String(id)).has("huella"):
				res.append(paso(String(id))["huella"])
	return res
