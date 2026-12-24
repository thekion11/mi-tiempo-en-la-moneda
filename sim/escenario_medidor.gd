class_name EscenarioMedidor
extends RefCounted
## Medidor de la época (ronda 2, área épocas: «una mecánica propia por época»; docs/ESCENARIOS.md › «Medidor» y docs/EPOCAS.md). Campo
## opcional de la raíz de un escenario, autocontenido (viaja en partido.escenario: el replay y la instantánea aplican lo mismo sin leer
## data/epocas/). Una sola pieza, con datos distintos, da a cada época su propio juego:
##   "medidor": {"id": "polarizacion", "rotulo": "Polarización", "descripcion": "…", "fuente": "…", "inicial": 40, "semanal": 0.4,
##     "desde": 1, "hasta": 208, "sigue": [{"ind": "cohesion", "peso": -0.6}], "decisiones": [{"evento": "esc_…", "deltas": [-8, 6]}],
##     "tramos": [{"desde": 55, "hasta": 101, "texto": "…", "efectos": [{"ind", "delta"}], "economia": {"inflacion": 1.5},
##                 "aviso": {"titulo": "…", "descripcion": "… $valor … $ministro … $nuevo"}, "censura": true}],
##     "carteras": ["min_interior", …], "rebote": 25, "votacion": {"semana": 6, "umbral": 50, "si": {…}, "no": {…}},
##     "lectura": {"cada": 13, "titulo": "…", "descripcion": "$rotulo: $valor de 100. $estado", "normal": "…"}}
## - Un valor de 0 a 100 que cada semana de gobierno del primer periodo (el de la época), entre `desde` y `hasta`, se mueve `semanal` más
##   lo que empujan los indicadores que `sigue` (peso × (indicador − 50) / 50: una coalición unida calma la polarización) y lo que movieron
##   las decisiones de la semana pasada en los eventos del escenario (`decisiones`: un delta por opción). Así una época se juega distinto:
##   la polarización de la Unidad Popular empeora si no se negocia, la hostilidad del Congreso parlamentario censura ministros, el frente de
##   una guerra avanza o retrocede y las garantías del plebiscito de 1988 deciden cómo se lee su resultado.
## - `tramos` (bandas [desde, hasta)): mientras el valor está dentro (y la semana entre `desde` y `hasta`), cada semana sus `efectos` (indicadores del juego, con `texto` como
##   motivo) y su empuje a la `economia` (MotorEconomia.ajustar: la inflación sin tope de 1972-1973). La primera vez que se entra se avisa
##   (`aviso`). Un tramo con `censura` hace caer, cada vez que se entra, al ministro de la siguiente cartera de `carteras` (el Congreso lo
##   censura: MotorGabinete.revisar_renuncia con fuerza) y el valor baja `rebote` (la rotativa ministerial de 1891-1924).
## - `lectura`: cada `cada` semanas entre `desde` y `hasta`, un aviso con el valor; «$estado» es el texto del primer tramo donde está el
##   valor (o `normal`). Así el jugador ve el medidor sin una pantalla nueva.
## - `votacion`: la semana indicada se compara el valor con `umbral`: «si» (valor ≥ umbral) o «no», con su aviso y sus efectos. No cambia la
##   historia escrita: cambia lo que pasa en tu partida.
## Seguridad (sin reglas.json): tipos, claves conocidas, cifras finitas dentro de sus rangos (valor 0-100; deltas y efectos dentro del rango
## de los indicadores), eventos de `decisiones` que el escenario trae con a lo más tantos deltas como opciones, indicadores del juego y de la
## economía, carteras que existen. Política (reglas.json): largos de los textos y topes max_semanal_medidor (semanal, efectos de un tramo y
## peso), max_delta_medidor (delta de una decisión) y max_tramos_medidor. tools/validar_escenarios_medidor.py aplica las mismas reglas.
## Estado: estado.extra["medidor"] = {v: valor, d: {evento: opción contada}, t: {tramo: true}, n: censuras, voto: bool, av: [avisos]}.
## Sin azar: todo sale del escenario, de los indicadores y de las decisiones del jugador.

const CAMPO := "medidor"
const MODULO := "medidor"
const CLAVES := ["id", "rotulo", "descripcion", "fuente", "inicial", "semanal", "desde", "hasta", "sigue", "decisiones", "tramos", "carteras",
		"rebote", "votacion", "lectura"]
const CLAVES_TRAMO := ["desde", "hasta", "texto", "efectos", "economia", "aviso", "censura"]
const CLAVES_AVISO := ["titulo", "descripcion", "efectos"]
const CLAVES_LECTURA := ["cada", "titulo", "descripcion", "normal"]
const ESCALA := 100.0  # el valor va de 0 a ESCALA (como los indicadores del juego: leyes.limites_indicadores)
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


static func de(esc: Variant) -> Dictionary:
	## El campo `medidor` del escenario ({} si no lo trae).
	return (esc as Dictionary)[CAMPO] if Escenario.hay(esc) and (esc as Dictionary).get(CAMPO) is Dictionary else _NADA


static func forma_valida(e: Dictionary) -> bool:
	## ¿El campo, si está, es un objeto? (Escenario.forma_valida, antes de mirar el detalle).
	return not e.has(CAMPO) or e[CAMPO] is Dictionary


static func _num(v: Variant, lo: float, hi: float) -> bool:
	return ((v is int) or ((v is float) and is_finite(float(v)))) and float(v) >= lo and float(v) <= hi


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores del campo (ver la cabecera: seguridad siempre; política con `politica`).
	if not e.has(CAMPO):
		return
	var c: Variant = e[CAMPO]
	if not (c is Dictionary):
		out.append("«medidor» debe ser un objeto.")
		return
	for k in (c as Dictionary).keys():
		if not (String(k) in CLAVES):
			out.append("«medidor»: campo desconocido «%s»." % String(k))
	if not (c.get("id") is String) or Escenario.en_blanco(String(c["id"])):
		out.append("«medidor»: falta el id.")
	for par in [["rotulo", "max_alias", true], ["descripcion", "max_texto_evento", false], ["fuente", "max_fuente_evento", false]]:
		var m := Escenario._texto_ok(c.get(par[0]), int(r.get(par[1], 0)), par[2], r, politica)
		if m != "":
			out.append("«medidor.%s» %s." % [String(par[0]), m])
	var lim: Dictionary = datos["leyes"]["limites_indicadores"]
	var rango := float(lim["max"]) - float(lim["min"])
	var semanal := minf(rango, float(r.get("max_semanal_medidor", rango))) if politica else rango
	var delta := minf(rango, float(r.get("max_delta_medidor", rango))) if politica else rango
	var dias := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var semanas := maxi(1, dias / maxi(1, int(datos["leyes"]["hemiciclo"]["dias_por_turno"])) + 1)
	if not _num(c.get("inicial"), 0.0, ESCALA):
		out.append("«medidor.inicial» va de 0 a %d." % int(ESCALA))
	if c.has("semanal") and not _num(c["semanal"], -semanal, semanal):
		out.append("«medidor.semanal» va de -%s a %s." % [String.num(semanal), String.num(semanal)])
	if c.has("rebote") and not _num(c["rebote"], 0.0, ESCALA):
		out.append("«medidor.rebote» va de 0 a %d." % int(ESCALA))
	var d: Variant = c.get("desde", 1)
	var h: Variant = c.get("hasta", semanas)
	if not Escenario._entero(d) or not Escenario._entero(h) or int(d) < 1 or int(d) > int(h) or int(h) > semanas:
		out.append("«medidor»: «desde» y «hasta» son semanas del mandato, de 1 a %d." % semanas)
	for s in (c.get("sigue", []) if c.get("sigue", []) is Array else [null]):
		if not (s is Dictionary) or (s as Dictionary).size() != 2 or not EstadoSimulacion.IND_DEFECTO.has(Escenario._s(s.get("ind"))) or not _num(s.get("peso"), -semanal, semanal):
			out.append("«medidor.sigue» lleva {ind, peso}: un indicador del juego y un peso de -%s a %s." % [String.num(semanal), String.num(semanal)])
			break
	_errores_decisiones(c, e, delta, out)
	_errores_carteras(c, datos, out)
	var ts: Variant = c.get("tramos", [])
	if not (ts is Array) or (politica and (ts as Array).size() > int(r.get("max_tramos_medidor", 0))):
		out.append("«medidor.tramos» es una lista de hasta %d tramos." % int(r.get("max_tramos_medidor", 0)))
	else:
		for i in range((ts as Array).size()):
			_errores_tramo(ts[i], "«medidor.tramos» n.º %d" % (i + 1), datos, r, out, politica, semanal)
	if c.has("votacion"):
		var v: Variant = c["votacion"]
		if not (v is Dictionary) or not Escenario._entero(v.get("semana")) or int(v.get("semana", 0)) < 1 or int(v.get("semana", 0)) > semanas \
				or not _num(v.get("umbral"), 0.0, ESCALA) or (v as Dictionary).size() != 4:
			out.append("«medidor.votacion» lleva {semana, umbral, si, no}: una semana del mandato y un umbral de 0 a %d." % int(ESCALA))
		else:
			for lado in ["si", "no"]:
				_errores_aviso(v.get(lado), "«medidor.votacion.%s»" % lado, datos, r, out, politica, true)
	if c.has("lectura"):
		_errores_lectura(c["lectura"], semanas, r, out, politica)


static func _errores_lectura(x: Variant, semanas: int, r: Dictionary, out: Array[String], politica: bool) -> void:
	if not (x is Dictionary) or (x as Dictionary).keys().any(func(k: Variant) -> bool: return not (String(k) in CLAVES_LECTURA)) \
			or not Escenario._entero(x.get("cada")) or int(x.get("cada", 0)) < 1 or int(x.get("cada", 0)) > semanas:
		out.append("«medidor.lectura» lleva {cada, titulo, descripcion, normal}: «cada» va de 1 a %d semanas." % semanas)
		return
	for par in [["titulo", "max_titulo_evento", true], ["descripcion", "max_texto_evento", true], ["normal", "max_texto_presion", false]]:
		var m := Escenario._texto_ok(x.get(par[0]), int(r.get(par[1], 0)), par[2], r, politica)
		if m != "":
			out.append("«medidor.lectura.%s» %s." % [String(par[0]), m])


static func _errores_decisiones(c: Dictionary, e: Dictionary, delta: float, out: Array[String]) -> void:
	var ops := {}
	for ev in (e.get("eventos", []) if e.get("eventos") is Array else []):
		if ev is Dictionary and ev.get("opciones") is Array:
			ops[Escenario._s(ev.get("id"))] = (ev["opciones"] as Array).size()
	var ds: Variant = c.get("decisiones", [])
	if not (ds is Array) or (ds as Array).size() > ops.size():
		out.append("«medidor.decisiones» es una lista de eventos del escenario con opciones.")
		return
	var vistos := {}
	for x in ds:
		var id := Escenario._s(x.get("evento")) if x is Dictionary else ""
		var ok: bool = x is Dictionary and (x as Dictionary).size() == 2 and ops.has(id) and not vistos.has(id) and x.get("deltas") is Array \
				and not (x["deltas"] as Array).is_empty() and (x["deltas"] as Array).size() <= int(ops.get(id, 0))
		if ok:
			for v in x["deltas"]:
				ok = ok and _num(v, -delta, delta)
		if not ok:
			out.append("«medidor.decisiones»: «%s» debe ser un evento del escenario con opciones, sin repetir, con un delta de -%s a %s por opción." % [id, String.num(delta), String.num(delta)])
			return
		vistos[id] = true


static func _errores_carteras(c: Dictionary, datos: Dictionary, out: Array[String]) -> void:
	var cs: Variant = c.get("carteras", [])
	var slots := {}
	for mi in datos.get("ministros", []):
		slots[String(mi.get("ministerio", mi.get("id", "")))] = true
	var ok: bool = cs is Array and (cs as Array).size() <= slots.size()
	if ok:
		for x in cs:
			ok = ok and x is String and slots.has(String(x))
	if not ok:
		out.append("«medidor.carteras» es una lista de ministerios del juego.")


static func _errores_tramo(t: Variant, quien: String, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool, tope: float) -> void:
	if not (t is Dictionary):
		out.append("%s debe ser un objeto." % quien)
		return
	for k in (t as Dictionary).keys():
		if not (String(k) in CLAVES_TRAMO):
			out.append("%s: campo desconocido «%s»." % [quien, String(k)])
	if not _num(t.get("desde"), 0.0, ESCALA) or not _num(t.get("hasta", ESCALA + 1.0), 0.0, ESCALA + 1.0) or float(t.get("desde", 0)) >= float(t.get("hasta", ESCALA + 1.0)):
		out.append("%s: «desde» y «hasta» van de 0 a %d, con «desde» menor." % [quien, int(ESCALA) + 1])
	var m := Escenario._texto_ok(t.get("texto"), int(r.get("max_texto_presion", 0)), true, r, politica)
	if m != "":
		out.append("%s: «texto» %s." % [quien, m])
	if t.has("censura") and not (t["censura"] is bool):
		out.append("%s: «censura» debe ser verdadero o falso." % quien)
	_errores_efectos(t.get("efectos", []), quien, tope, out)
	var defs := {}
	for ind in datos["leyes"]["economia"]["indicadores"]:
		defs[String(ind["id"])] = ind
	var eco: Variant = t.get("economia", {})
	var ok := eco is Dictionary
	if ok:
		for k in (eco as Dictionary).keys():
			var d: Dictionary = defs.get(k, _NADA) if k is String else _NADA
			ok = ok and not d.is_empty() and _num(eco[k], -EscenarioEconomia.techo(d), EscenarioEconomia.techo(d))
	if not ok:
		out.append("%s: «economia» es un objeto {indicador económico: empuje semanal}." % quien)
	if t.has("aviso"):
		_errores_aviso(t["aviso"], quien + " (aviso)", datos, r, out, politica, false)


static func _errores_aviso(a: Variant, quien: String, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool, con_efectos: bool) -> void:
	if not (a is Dictionary) or (a as Dictionary).keys().any(func(k: Variant) -> bool: return not (String(k) in CLAVES_AVISO)) or (not con_efectos and a.has("efectos")):
		out.append("%s lleva «titulo» y «descripcion»%s." % [quien, " y, si quiere, «efectos»" if con_efectos else ""])
		return
	for par in [["titulo", "max_titulo_evento"], ["descripcion", "max_texto_evento"]]:
		var m := Escenario._texto_ok(a.get(par[0]), int(r.get(par[1], 0)), true, r, politica)
		if m != "":
			out.append("%s: «%s» %s." % [quien, String(par[0]), m])
	var lim: Dictionary = datos["leyes"]["limites_indicadores"]
	var rango := float(lim["max"]) - float(lim["min"])
	_errores_efectos(a.get("efectos", []), quien, minf(rango, float(r.get("max_delta_evento", rango))) if politica else rango, out)


static func _errores_efectos(efs: Variant, quien: String, tope: float, out: Array[String]) -> void:
	var ok := efs is Array
	for ef in (efs if efs is Array else []):
		ok = ok and ef is Dictionary and (ef as Dictionary).size() == 2 and EstadoSimulacion.IND_DEFECTO.has(Escenario._s(ef.get("ind"))) and _num(ef.get("delta"), -tope, tope)
	if not ok:
		out.append("%s: los efectos van como {ind, delta} con un indicador del juego y un delta de -%s a %s." % [quien, String.num(tope), String.num(tope)])


# ---------------------------------------------------------------- simulación

func _st(c: Dictionary) -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has(MODULO):
		e.extra[MODULO] = {"v": float(c.get("inicial", 0.0)), "d": {}, "t": {}, "n": 0, "voto": false, "av": []}
	return e.extra[MODULO]


func valor() -> float:
	## Valor actual del medidor (-1 si la partida no tiene uno).
	var m: MotorTurno = _ref.get_ref()
	var c := de(m.estado.partido.get("escenario"))
	if c.is_empty():
		return -1.0
	return float((m.estado.extra.get(MODULO, _NADA) as Dictionary).get("v", c.get("inicial", 0.0)))


func amanecer() -> void:
	## Paso semanal (solo gobierno y primer periodo): decisiones de la semana pasada, deriva, tramos y votación (ver la cabecera).
	var m: MotorTurno = _ref.get_ref()
	var e := m.estado
	var c := de(e.partido.get("escenario"))
	if c.is_empty() or e.etapa != "gobierno" or e.ciclo != 1:
		return
	var st := _st(c)
	var s := LunaDeMiel.semana(e)
	var v := float(st["v"])
	for x in c.get("decisiones", []):
		var id := String(x["evento"])
		if e.decisiones.has(id) and not (st["d"] as Dictionary).has(id):
			var i := int(e.decisiones[id])
			st["d"][id] = i
			if i < (x["deltas"] as Array).size():
				v += float(x["deltas"][i])
	var activo := s >= int(c.get("desde", 1)) and s <= int(c.get("hasta", s))
	if activo:
		v += float(c.get("semanal", 0.0))
		for g in c.get("sigue", []):
			v += float(g["peso"]) * (e.ind(String(g["ind"])) - ESCALA / 2.0) / (ESCALA / 2.0)
	v = clampf(v, 0.0, ESCALA)
	var ts: Array = c.get("tramos", []) if activo else []
	for i in range(ts.size()):
		var t: Dictionary = ts[i]
		var dentro := v >= float(t["desde"]) and v < float(t.get("hasta", ESCALA + 1.0))
		if not dentro:
			if bool(t.get("censura", false)):
				st["t"].erase(str(i))  # al salir del tramo, la próxima entrada vuelve a censurar
			continue
		for ef in t.get("efectos", []):
			m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), String(t["texto"]))
		if not (t.get("economia", _NADA) as Dictionary).is_empty():
			m.economia.ajustar(t["economia"])
		if (st["t"] as Dictionary).has(str(i)):
			continue
		st["t"][str(i)] = true
		var vals := {"valor": int(roundf(v)), "rotulo": String(c.get("rotulo", "")), "ministro": "", "nuevo": ""}
		if bool(t.get("censura", false)):
			var sale := _censurar(c, st)
			vals.merge(sale, true)
			v = maxf(0.0, v - float(c.get("rebote", 0.0)))
		if t.get("aviso") is Dictionary:
			(st["av"] as Array).append(_aviso(t["aviso"], vals, s, "t%d_%d" % [i, int(st["n"])]))
	st["v"] = v
	var lec: Dictionary = c.get("lectura", _NADA)
	if activo and not lec.is_empty() and (s - int(c.get("desde", 1)) + 1) % maxi(1, int(lec["cada"])) == 0:
		var vals := {"valor": int(roundf(v)), "rotulo": String(c.get("rotulo", "")), "estado": String(lec.get("normal", ""))}
		for t in ts:
			if v >= float(t["desde"]) and v < float(t.get("hasta", ESCALA + 1.0)):
				vals["estado"] = String(t["texto"]) + "."
				break
		(st["av"] as Array).append(_aviso(lec, vals, s, "lectura"))
	var vot: Dictionary = c.get("votacion", _NADA)
	if not vot.is_empty() and s >= int(vot["semana"]) and not bool(st["voto"]):
		st["voto"] = true
		var lado: Dictionary = vot["si" if v >= float(vot["umbral"]) else "no"]
		for ef in lado.get("efectos", []):
			m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), String(lado["titulo"]))
		(st["av"] as Array).append(_aviso(lado, {"valor": int(roundf(v)), "rotulo": String(c.get("rotulo", ""))}, s, "voto"))


func _censurar(c: Dictionary, st: Dictionary) -> Dictionary:
	## El Congreso censura al ministro de la siguiente cartera (en orden, saltando las vacías): asume el mejor candidato restante.
	var m: MotorTurno = _ref.get_ref()
	var cs: Array = c.get("carteras", [])
	for k in range(cs.size()):
		var slot := String(cs[(int(st["n"]) + k) % cs.size()])
		var r := m.gabinete.revisar_renuncia(slot, true)
		if not r.is_empty():
			st["n"] = int(st["n"]) + k + 1
			m.mazo.refiltrar_mano()
			return {"ministro": String(r["ministro"]), "nuevo": String(r["nuevo"])}
	st["n"] = int(st["n"]) + 1
	return {}


static func _aviso(a: Dictionary, vals: Dictionary, s: int, clave: String) -> Dictionary:
	## Aviso de la semana; en sus textos «$valor», «$rotulo», «$ministro», «$nuevo» y «$estado» se reemplazan (las llaves no van en los textos).
	return {"id": "medidor_%s_%d" % [clave, s], "hora": "09:00", "votacion": null, "efectos": [],
		"titulo": _formato(String(a["titulo"]), vals), "descripcion": _formato(String(a["descripcion"]), vals)}


static func _formato(t: String, vals: Dictionary) -> String:
	var out := t
	for k in ["ministro", "nuevo", "rotulo", "valor", "estado"]:
		out = out.replace("$" + k, str(vals.get(k, "")))
	return out


func eventos_semana() -> Array[Dictionary]:
	## Paso 2: los avisos que dejó el amanecer (tramo nuevo, censura o votación). Se entregan una vez.
	var res: Array[Dictionary] = []
	var st: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	if st.is_empty() or (st["av"] as Array).is_empty():
		return res
	for a in st["av"]:
		res.append((a as Dictionary).duplicate())
	st["av"] = []
	return res
