class_name Nombramientos
extends RefCounted
## La quina de la Corte Suprema (idea del dueño, 23-dic-2026: «las instituciones del estado casi no hacen nada, faltan instituciones, la
## desiganacion del poder judicial es interesante y suma dinanismo»; diseño en el canal mis-anos, instituciones/DISENO_INSTITUCIONES.md;
## docs/DECISIONES.md §IN). Reemplaza los tres perfiles de Jefaturas en Ministro de la Corte Suprema y Fiscal Nacional:
## 1. Vacante con motivo (cumplió 75, renunció, terminó su período o fue destituido) y cupo (carrera judicial, abogados externos o fiscal).
##    Las semanas de las vacantes fijas son las de jefaturas (se comparan con la semana del mandato: nada se recorre cada semana); una
##    remoción que prospera (MotorRemocion.al_remover) abre otra en el acto.
## 2. Quina de cinco personas ficticias (leyes.json › instituciones › quina › candidatos), sorteada con un azar propio de la vacante; en el
##    cupo de carrera un lugar es del más antiguo (sello «Por antigüedad»). Un rechazado no vuelve: la Corte pone a otra persona.
## 3. Propones a una (1 movimiento), haces hasta dos gestiones y el Senado vota por los dos tercios en ejercicio (NombramientosSenado).
## 4. Si vence el plazo, cada semana resta aprobación (con tope) y después el cargo sigue con un suplente.
## Huella: el nombrado tiene nombre y cara en la ficha; un Fiscal independiente o cercano cambia los casos de corrupción; la Corte pesa en la
## remoción del Fiscal; un juez independiente puede fallarte en contra y uno cercano trae favores que cobrar.
## Apagado sin Congreso y antes de quina.anio_minimo (los cargos siguen con los perfiles de Jefaturas). Azar propio sembrado (Huella.fnv32).
## Estado (solo si hiciste algo o hubo una remoción): estado.extra["nom"] = {vac: {cargo: {ini, prop, fuera, ges, votos, visto, espera,
## ultimo, bono}}, rem: {cargo: ini}, hechas: {"cargo@ini": true}, jefes: {cargo: {...}}, usados: [id], prom: {b, sem}, sombras: [...],
## prog: [...], pend: {...}}. Entradas «ext» del módulo «inst» (quina_elegir, quina_gestion, quina_votar, quina_retirar, quina_reaccion,
## quina_decidir): el guardado no cambia de versión.

const MODULO := "inst"
const PREFIJO := "inst_"
const _NADA := {}
const _VACIA: Array = []

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _eventos: Array[Dictionary] = []
var _azar := RandomNumberGenerator.new()


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## leyes.json › instituciones › quina ({} si no existe).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("instituciones", _NADA).get("quina", _NADA)


var _act_de: Variant = null  # caché de activo() (las leyes de la partida no se reemplazan durante ella)
var _act := false


func activo() -> bool:
	## ¿La quina corre en esta partida? (sección activa, con Congreso y desde anio_minimo)
	var _m: MotorTurno = _ref.get_ref()
	if is_same(_act_de, _m.catalogo_leyes):
		return _act
	var c := cfg()
	_act_de = _m.catalogo_leyes
	_act = not c.is_empty() and bool(c.get("activo", false)) and not _m.legal.sin_congreso() \
			and int(String(_m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]).left(4)) >= int(c["anio_minimo"])
	return _act


func es_quina(cid: String) -> bool:
	## ¿Este cargo se nombra por quina en esta partida?
	return activo() and (cfg()["cargos"] as Dictionary).has(cid)


func leer() -> Dictionary:
	## Estado sin crearlo (solo lectura).
	return (_ref.get_ref() as MotorTurno).estado.extra.get("nom", _NADA)


func ciclo() -> int:
	## El periodo en curso de la partida (cambia al empezar otro gobierno, la oposición o una campaña).
	return (_ref.get_ref() as MotorTurno).estado.ciclo


func st() -> Dictionary:
	## Estado, creado al primer uso.
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("nom"):
		e.extra["nom"] = {"vac": {}, "rem": {}, "hechas": {}, "jefes": {}, "usados": [], "prom": {}, "sombras": [], "prog": [], "pend": {}}
	return e.extra["nom"]


func azar(clave: String) -> float:
	## Sorteo determinista 0..1 de la semilla y una clave (no toca el azar de la partida).
	_azar.seed = Huella.fnv32("%d:nom:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, clave])
	return _azar.randf()


func rng(clave: String) -> RandomNumberGenerator:
	## Generador propio sembrado con una clave (la votación del Senado).
	_azar.seed = Huella.fnv32("%d:nom:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, clave])
	return _azar


# ---------------------------------------------------------------- vacantes
func vacante(cid: String) -> Dictionary:
	## Vacante abierta hoy: {cargo, ini, clave, cupo, motivo, quedan, atraso, plazo} o {} (atraso: semanas después del plazo, desde 1).
	var _m: MotorTurno = _ref.get_ref()
	if not es_quina(cid) or _m.estado.etapa != "gobierno":
		return {}
	var c := cfg()
	var cc: Dictionary = c["cargos"][cid]
	var s := leer()
	var sem := _m.eventos.semana_abs()
	var plazo := int(_m.catalogo_leyes["instituciones"]["jefaturas"]["plazo_semanas"])
	var largo := plazo + int(c["atraso"]["tope_semanas"])
	var ini := -1
	var cupo := String(cc["cupos"][0])
	var motivo := ""
	var rem := int(s.get("rem", _NADA).get(cid, -1))
	if rem >= 0 and sem < rem + largo and not s.get("hechas", _NADA).has("%s@%d" % [cid, rem]):
		ini = rem
		motivo = "destituido"
	else:
		var j: Dictionary = s.get("jefes", _NADA).get(cid, _NADA)
		if j.is_empty() or not bool(j.get("rem", false)) or int(j.get("c", -1)) != _m.estado.ciclo:  # tras una remoción, no hay otra fija en el mismo gobierno
			var sg := LunaDeMiel.semana(_m.estado)
			var ws: Array = Jefaturas.cargo(_m, cid).get("semanas", _VACIA)
			for k in ws.size():
				var w := int(ws[k])
				if sg >= w and sg < w + largo:
					ini = sem - (sg - w)
					cupo = String(cc["cupos"][k % (cc["cupos"] as Array).size()])
					var mot: Array = cc["motivos"]
					motivo = String(mot[Huella.fnv32("%d:%s:%d" % [_m.estado.semilla, cid, ini]) % mot.size()])
					break
	if ini < 0:
		return {}
	var clave := "%s@%d" % [cid, ini]
	if s.get("hechas", _NADA).has(clave):
		return {}
	return {"cargo": cid, "ini": ini, "clave": clave, "cupo": cupo, "motivo": motivo, "plazo": plazo, "quedan": ini + plazo - sem, "atraso": sem - (ini + plazo) + 1}


func datos_vac(v: Dictionary, crear: bool = false) -> Dictionary:
	## Lo que hiciste en esta vacante ({} si nada): {ini, prop, fuera, ges, votos, visto, espera, ultimo, bono}.
	var s := st() if crear else leer()
	var d: Dictionary = s.get("vac", _NADA).get(String(v["cargo"]), _NADA)
	if not d.is_empty() and int(d["ini"]) == int(v["ini"]):
		return d
	if not crear:
		return {}
	d = {"ini": int(v["ini"]), "prop": "", "fuera": [], "ges": {}, "votos": {}, "visto": [], "espera": -1, "ultimo": {}, "bono": 0}
	s["vac"][String(v["cargo"])] = d
	return d


func al_remover(cid: String) -> void:
	## Gancho de MotorRemocion: la remoción del Fiscal Nacional abre su quina en el acto; la del Contralor abre su vacante en Jefaturas.
	var _m: MotorTurno = _ref.get_ref()
	if es_quina(cid):
		st()["rem"][cid] = _m.eventos.semana_abs()
	if _m.estado.etapa == "gobierno" and (es_quina(cid) or not Jefaturas.cargo(_m, cid).is_empty()):
		_aviso("rem_" + cid, "aviso_remocion", {"cargo": String(Jefaturas.cargo(_m, cid).get("cargo", cid))})


# ---------------------------------------------------------------- quina
func candidato(id: String) -> Dictionary:
	## Ficha de un candidato ficticio ({} si no existe).
	for x in cfg().get("candidatos", _VACIA):
		if String(x["id"]) == id:
			return x
	return {}


func quina(v: Dictionary) -> Array[Dictionary]:
	## Las cinco personas de la quina de una vacante (NombramientosQuina.de).
	return NombramientosQuina.de(_ref.get_ref() as MotorTurno, self, v)


func perfil_de(x: Dictionary) -> String:
	## «independiente», «cercano» o «neutro» según la independencia y la cercanía (quina › perfiles).
	var p: Dictionary = cfg()["perfiles"]
	if int(x["cercania"]) >= int(p["cercano"]["cerc_min"]):
		return "cercano"
	if int(x["independencia"]) >= int(p["independiente"]["indep_min"]) and int(x["cercania"]) <= int(p["independiente"]["cerc_max"]):
		return "independiente"
	return "neutro"


func reforma() -> bool:
	## ¿Está vigente la reforma de nombramientos judiciales?
	return ((_ref.get_ref() as MotorTurno).estado.extra.get("inst", _NADA) as Dictionary).get("vigentes", _NADA).has("nombramientos_judiciales")


func vacantes() -> Array[Dictionary]:
	## Vacantes de quina abiertas hoy (para la interfaz y los bots).
	var res: Array[Dictionary] = []
	for cid in cfg().get("cargos", _NADA):
		var v := vacante(String(cid))
		if not v.is_empty():
			res.append(v)
	return res


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: aviso de la vacante que se abre, reclamo de la Corte por el plazo vencido (con tope), la reforma que nombra
	## por la lista y, si hay estado, sombras que vuelven y eventos de los nombrados. Solo compara números con la semana.
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.etapa != "gobierno" or not activo():
		return
	var sg := _m.estado.turno_actual
	var en_v := _en_ventana(sg)
	var s0 := leer()
	if s0.is_empty() and not en_v:
		return  # lo común: sin nada hecho y fuera de las ventanas fijas (una comparación de números)
	var c := cfg()
	var sem := _m.eventos.semana_abs()
	if en_v or not (s0.get("rem", _NADA) as Dictionary).is_empty():
		_vacantes_semana(_m, c, sem)
	if en_v:
		SillasTC.semana(_m, self, sg)  # §IN paso 2: renovaciones del Tribunal Constitucional
	if en_v or not InstitucionesNuevas.pendiente(self).is_empty() or InstitucionesNuevas.espera_fallo(self):
		InstitucionesNuevas.semana(_m, self, sg)  # §IN paso 3: Cortes de Apelaciones, Consejo Fiscal y Libre Competencia
	var s := leer()
	if not s.is_empty():
		NombramientosSenado.semana(_m, self, s, sem)
		TomaRazon.semana(_m, self, s, sem)  # §IN paso 2: el decreto que devolvió la Contraloría
		if s.has("nue"):
			InstitucionesNuevas.fallos(_m, self, sem)


func _vacantes_semana(_m: MotorTurno, c: Dictionary, sem: int) -> void:
	for cid in c["cargos"]:
		var v := vacante(String(cid))
		if v.is_empty():
			continue
		var nom := String(Jefaturas.cargo(_m, String(cid))["cargo"])
		if int(v["ini"]) == sem and String(v["motivo"]) != "destituido":
			_aviso("vac_" + String(cid), "aviso_vacante", {"cargo": nom, "motivo": String(c["textos"]["motivos"][v["motivo"]]), "semanas": str(int(v["plazo"]))})
		var at := int(v["atraso"])
		if at < 1:
			continue
		if reforma():  # el nuevo sistema: vence el plazo y asume la primera persona de la lista
			var q := quina(v)
			if not q.is_empty():
				NombramientosSenado.nombrar(_m, self, v, q[0], {"senado": 0, "min_senado": 0, "total_senado": 0, "sin_votacion": true})
				_aviso("lista_" + String(cid), "aviso_lista", {"candidato": String(q[0]["nombre"])})
			continue
		for ef in c["atraso"]["efectos"]:
			_efecto(ef)
		if at == 1:
			_aviso("atraso_" + String(cid), "aviso_atraso", {"cargo": nom})
		if at == int(c["atraso"]["tope_semanas"]):
			_aviso("suplente_" + String(cid), "aviso_suplente", {"cargo": nom})


var _mascara := PackedByteArray()  # 1 en las semanas del mandato con una ventana fija (vacante, silla del Tribunal o evento): caché de los datos
var _mascara_de: Variant = null


func _en_ventana(sg: int) -> bool:
	var _m: MotorTurno = _ref.get_ref()
	if not is_same(_mascara_de, _m.catalogo_leyes):
		_mascara_de = _m.catalogo_leyes
		var v := PackedInt32Array()
		var largo := int(_m.catalogo_leyes["instituciones"]["jefaturas"]["plazo_semanas"]) + int(cfg()["atraso"]["tope_semanas"])
		for cid in cfg()["cargos"]:
			for w in Jefaturas.cargo(_m, String(cid)).get("semanas", _VACIA):
				v.append(int(w))
				v.append(int(w) + largo)
		v.append_array(SillasTC.ventanas(_m))
		v.append_array(InstitucionesNuevas.ventanas(_m))
		_mascara = PackedByteArray()
		for k in range(0, v.size(), 2):
			if v[k + 1] > _mascara.size():
				_mascara.resize(v[k + 1])
			for w in range(maxi(0, v[k]), v[k + 1]):
				_mascara[w] = 1
	return sg >= 0 and sg < _mascara.size() and _mascara[sg] == 1


func _efecto(ef: Dictionary, escala: float = 1.0) -> void:
	var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
	if String(ef["ind"]) == "aprobacion":
		e2["alcance"] = "nacional"
	(_ref.get_ref() as MotorTurno).fx.aplicar_efecto(e2, escala, "")


func efectos(lista: Array, escala: float = 1.0) -> Array:
	## Aplica una lista de efectos (aprobación nacional) y la devuelve como hechos [{ind, delta}].
	var res: Array = []
	for ef in lista:
		_efecto(ef, escala)
		res.append({"ind": ef["ind"], "delta": float(ef["delta"]) * escala})
	return res


func texto(clave: String, vals: Dictionary) -> String:
	## Texto de quina › textos con sus marcas llenas ({cargo}, {candidato}…).
	return texto_de(String(cfg()["textos"].get(clave, clave)), vals)


static func texto_de(t: String, vals: Dictionary) -> String:
	## Llena las marcas {clave} de un texto de los datos.
	for k in vals:
		t = t.replace("{%s}" % String(k), String(vals[k]))
	return t


func _aviso(id: String, clave: String, vals: Dictionary) -> void:
	## Aviso menor de la semana (no gasta fichas del ritmo de eventos).
	var _m: MotorTurno = _ref.get_ref()
	_eventos.append({"id": "nom_%s_%d" % [id, _m.eventos.semana_abs()], "hora": "10:00", "votacion": null, "menor": true, "efectos": [],
		"titulo": texto(clave, vals), "descripcion": texto(clave + "_texto", vals)})


func aviso(id: String, clave: String, vals: Dictionary) -> void:
	## Lo mismo, para NombramientosSenado.
	_aviso(id, clave, vals)


func aviso_texto(id: String, titulo: String, descripcion: String) -> void:
	## Aviso menor con el título y el texto ya armados (SillasTC, TomaRazon).
	var _m: MotorTurno = _ref.get_ref()
	_eventos.append({"id": "nom_%s_%d" % [id, _m.eventos.semana_abs()], "hora": "10:00", "votacion": null, "menor": true, "efectos": [], "titulo": titulo,
		"descripcion": descripcion})


func al_dictar(carta: Dictionary, escala: float, region: String, obra: bool, riesgo: bool) -> bool:
	## MotorCartas, antes de dictar una carta sin ley ni propuesta: una obra puede ir al Tribunal Ambiental (rige igual) y un decreto con
	## riesgo alto puede volver de la Contraloría (true: no rige todavía).
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.etapa != "gobierno" or not activo():
		return false
	if obra:
		InstitucionesNuevas.al_iniciar_obra(_m, self, carta, region)
		return false
	return riesgo and TomaRazon.interceptar(_m, self, carta, escala, region)


func encolar(ev: Dictionary) -> void:
	## Un evento con decisión de un nombrado (NombramientosSenado).
	_eventos.append(ev)


func cola() -> Array[Dictionary]:
	## Copia de los avisos y eventos que esperan entregarse esta semana (para la instantánea).
	return _eventos.duplicate(true)


func recuperar_cola(ev: Array) -> void:
	## La cola de la instantánea, al restaurar (Instantanea.restaurar).
	_eventos.assign(ev.duplicate(true))


func eventos_semana() -> Array[Dictionary]:
	## Avisos y eventos de la semana; se entregan una vez.
	var r := _eventos
	if not r.is_empty():
		_eventos = []
	return r


# ---------------------------------------------------------------- huella
func jefe(cid: String) -> Dictionary:
	## Quien nombraste en un cargo de quina ({} si nadie): {id, nombre, cargo, sem, perfil, indep, cerc, merito, c, rem}.
	return leer().get("jefes", _NADA).get(cid, _NADA)


func huella_fiscal() -> Dictionary:
	## Cómo cambia el Fiscal Nacional que nombraste los casos de corrupción: {acierto, semanas, escala} (ceros sin nombrado o neutro).
	var j := jefe("fiscal_nacional")
	var h: Dictionary = cfg().get("huella_fiscal", _NADA).get(String(j.get("perfil", "")), _NADA)
	if h.is_empty():
		return {"acierto": 0.0, "semanas": 0, "escala": 1.0}
	return {"acierto": float(h["acierto"]), "semanas": int(h["semanas"]), "escala": float(h["escala"])}


func ajuste_remocion(cid: String) -> float:
	## La Corte Suprema que nombraste pesa en la remoción del Fiscal Nacional (art. 89): suma a su probabilidad de éxito.
	var j := jefe("ministro_suprema")
	if cid != "fiscal_nacional" or j.is_empty():
		return 0.0
	return float(cfg()["huella_corte"]["remocion_fiscal"].get(String(j["perfil"]), 0.0))


func cara(institucion: String) -> Dictionary:
	## Quién encabeza la institución por tu nombramiento, para la ficha: {nombre, id, cargo, perfil} o {} (sigue el elenco fijo).
	## Contraloría y otros cargos de perfil: el nombre ficticio que le dio JefaturasNombres al nombrarlo. El cargo va en femenino si es mujer.
	var _m: MotorTurno = _ref.get_ref()
	for cid in cfg().get("cargos", _NADA):
		var j := jefe(String(cid))
		if not j.is_empty() and String(cfg()["cargos"][cid]["institucion"]) == institucion:
			var rt: Dictionary = candidato(String(j["id"])).get("retrato", _NADA)
			return {"nombre": String(j["nombre"]), "id": String(j["id"]), "cargo": JefaturasNombres.cargo(Jefaturas.cargo(_m, String(cid)), bool(rt.get("fem", false))),
				"perfil": String(j["perfil"]), "retrato": rt}
	var js: Dictionary = _m.estado.extra.get("jefes", _NADA)
	for c in _m.catalogo_leyes["instituciones"]["jefaturas"]["cargos"]:
		var cid := String(c["id"])
		if String(c["institucion"]) == institucion and js.has(cid) and not (bool(c.get("quina", false)) and activo()):  # sin quina, el Fiscal va por perfil
			var nn := JefaturasNombres.de(_m, cid)
			if nn.is_empty():
				return {}
			var n := String(nn["nombre"])
			return {"nombre": n, "id": "nom_" + cid + "_" + n.to_lower().replace(" ", "_"), "cargo": JefaturasNombres.cargo(c, bool(nn["fem"])),
				"perfil": String(js[cid]["perfil"]), "retrato": {"fem": bool(nn["fem"])}}  # la cara sale del nombre (RostroRasgos), con su presentación
	return {}


# ---------------------------------------------------------------- acciones (las reglas viven en NombramientosSenado)
func proponer(cid: String, cand: String) -> Dictionary:
	## Propones a una persona de la quina al Senado (cuesta quina › costo_proponer movimientos). {ok} o {ok:false, razon}.
	return NombramientosSenado.actuar(_ref.get_ref() as MotorTurno, self, "quina_elegir", cid, cand, "")


func gestion(cid: String, cand: String, gid: String, bid: String = "", oferta: String = "") -> Dictionary:
	## Una gestión antes de votar (audiencia_previa, defender_en_comision, negociar_bancada con bancada y oferta, reunion_privada).
	return NombramientosSenado.actuar(_ref.get_ref() as MotorTurno, self, "quina_gestion", cid, cand, "%s|%s|%s" % [gid, bid, oferta])


func votar(cid: String) -> Dictionary:
	## El Senado vota a quien propusiste. {ok, aprobada, voto, efectos, falto_uno}.
	return NombramientosSenado.actuar(_ref.get_ref() as MotorTurno, self, "quina_votar", cid, "", "")


func retirar(cid: String) -> Dictionary:
	## Retiras el nombre antes de votar (cuesta capital; la Corte pone a otra persona).
	return NombramientosSenado.actuar(_ref.get_ref() as MotorTurno, self, "quina_retirar", cid, "", "")


func reaccionar(cid: String, idx: int) -> Dictionary:
	## Tu reacción a un rechazo por un voto (quina › reaccion_un_voto).
	return NombramientosSenado.actuar(_ref.get_ref() as MotorTurno, self, "quina_reaccion", cid, "", str(idx))


func pendientes() -> Array[Dictionary]:
	## Eventos de las instituciones que esperan tu respuesta en la pestaña de instituciones (reparo de la Contraloría, terna, informe...).
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	for e in [TomaRazon.evento_pendiente(_m, self), InstitucionesNuevas.evento_pendiente(_m, self)]:
		if not (e as Dictionary).is_empty():
			res.append(e)
	return res


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Respuesta a un evento de un nombrado (prefijo «inst_»). Mismo formato que MotorEventos.decidir.
	return NombramientosSenado.actuar(_ref.get_ref() as MotorTurno, self, "quina_decidir", evento_id, "", str(idx))


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «inst» con acción quina_*.
	NombramientosSenado.reproducir(_ref.get_ref() as MotorTurno, self, ent)
