class_name EscenarioCamaras
extends RefCounted
## Congreso de la época de un escenario (§FD, motor de épocas: docs/EPOCAS.md «Lo que falta» 4 y «Propuesta» 3; docs/ESCENARIOS.md).
## Dos campos opcionales de la raíz, que no van juntos:
## - `"congreso": {"senadores": N, "diputados": M}`: el tamaño de cada cámara. Escenario.aplicar lo pone en una COPIA de las leyes
##   (hemiciclo.total_senadores y total_diputados): de ahí lo leen los quórums de MotorLegal (votos mínimos por tipo de ley), las
##   votaciones, el hemiciclo de la interfaz, MotorCoalicion, MotorEventos y AutoridadesEstado. Los cupos por región de la elección
##   parlamentaria (congreso_electo) se llevan a esos totales por restos mayores (EscenarioCongreso.restos_mayores) y se elige por región
##   (sin los 28 distritos de hoy, que no caben en una cámara de 72). Los escaños de los partidos se miden contra estos totales
##   (Escenario.errores con `datos_con`).
##   Opcional `"institucionales": {"senadores": N, "partidos": [ids]}`: senadores no electos (designados y vitalicios de 1990-2006,
##   EpocaDesignados): la elección parlamentaria reparte solo los electos, sus partidos no entran a la coalición y cuentan en el quórum.
## - `"sin_congreso": true`: no hay Congreso que funcione (Colonia, juntas, régimen militar de 1973 a 1990): se gobierna por decreto.
##   En la copia de las leyes, todo tipo de ley se promulga sin votación ni Tribunal Constitucional (decreto ley), no hay elección
##   parlamentaria (congreso_electo apagado) y hemiciclo.sin_congreso marca el resto: MotorLegal no vota acuerdos del Senado ni
##   acusaciones, los eventos con votación se aplican como decreto (MotorEventos) y la pestaña Congreso muestra «Sin Congreso en esta
##   época». El apoyo de la coalición queda neutro porque no hay votos que mover.
## Las leyes de los datos nunca se tocan (copia por nivel: hemiciclo, tipos_ley, congreso_electo y distritos_electorales, los únicos
## que cambian; tipos_ley va entera porque MotorLegal.configurar le escribe los votos mínimos). Sin azar. El escenario viaja en el
## guardado, así que el replay y la instantánea aplican lo mismo. Seguridad: enteros de 1 al tamaño de hoy de cada cámara.

const CAMPO := "congreso"
const SIN := "sin_congreso"
const CLAVES := ["senadores", "diputados"]
const TOTALES := {"senadores": "total_senadores", "diputados": "total_diputados"}
const BASES := {"senadores": "total_senadores_hoy", "diputados": "total_diputados_hoy"}  # tamaño de hoy, para escalar votos fijos de los datos
const CUPOS := {"senadores": ["senadores_por_region"], "diputados": ["diputados_por_region", "diputados_por_region_2029"]}
const INST := "institucionales"  # dentro de `congreso`: {"senadores": N, "partidos": [ids]}, senadores no electos (EpocaDesignados, 1990-2006)
const HC_INST := "senadores_institucionales"  # en la copia del hemiciclo: cuántos senadores no se eligen
const HC_INST_PARTIDOS := "partidos_institucionales"  # y sus partidos, que no entran a la coalición (MotorCoalicion.unirse)


static func hay(e: Dictionary) -> bool:
	## true si el escenario cambia el Congreso (tamaño propio o sin Congreso).
	return e.get(CAMPO) is Dictionary or es_sin(e)


static func es_sin(e: Dictionary) -> bool:
	## true si el escenario no tiene Congreso (se gobierna por decreto).
	return e.get(SIN) is bool and bool(e[SIN])


static func sin_congreso(leyes: Dictionary) -> bool:
	## true si las leyes de la partida (catalogo_leyes) son las de un escenario sin Congreso.
	return bool((leyes.get("hemiciclo", {}) as Dictionary).get(SIN, false))


static func forma_valida(e: Dictionary) -> bool:
	## Tipos de los campos (la usa Escenario.forma_valida, que no tiene los catálogos).
	return (not e.has(CAMPO) or e[CAMPO] is Dictionary) and (not e.has(SIN) or e[SIN] is bool)


static func errores(e: Dictionary, datos: Dictionary, out: Array[String]) -> void:
	## Errores de `congreso` y `sin_congreso` (seguridad; no dependen de reglas.json).
	if e.has(SIN) and not (e[SIN] is bool):
		out.append("«sin_congreso» debe ser verdadero o falso.")
	if not e.has(CAMPO):
		return
	var c: Variant = e[CAMPO]
	if es_sin(e):
		out.append("«congreso» y «sin_congreso» no van juntos.")
	if not (c is Dictionary):
		out.append("«congreso» lleva «senadores» y «diputados».")
		return
	var hc: Dictionary = datos["leyes"]["hemiciclo"]
	for k in (c as Dictionary).keys():
		if not (String(k) in CLAVES) and String(k) != INST:
			out.append("«congreso»: campo desconocido «%s»." % String(k))
	for k in CLAVES:
		var tope := int(hc[TOTALES[k]])
		if not Escenario._entero(c.get(k)) or int(c[k]) < 1 or int(c[k]) > tope:
			out.append("«congreso.%s» va de 1 a %d." % [k, tope])
	if (c as Dictionary).has(INST):
		_errores_inst(c, out)


static func _errores_inst(c: Dictionary, out: Array[String]) -> void:
	## `congreso.institucionales`: {senadores: de 1 a los senadores menos uno, partidos: lista de ids distintos, al menos uno}.
	var i: Variant = c[INST]
	var ok := i is Dictionary and (i as Dictionary).size() == 2 and Escenario._entero(i.get("senadores")) and i.get("partidos") is Array
	if ok:
		var ps: Array = i["partidos"]
		var tope := int(c["senadores"]) - 1 if Escenario._entero(c.get("senadores")) else 0
		ok = int(i["senadores"]) >= 1 and int(i["senadores"]) <= tope and not ps.is_empty() \
				and ps.all(func(x: Variant) -> bool: return x is String and ps.count(x) == 1)
	if not ok:
		out.append("«congreso.institucionales» lleva «senadores» (menos que el Senado) y «partidos» (ids distintos).")


static func valido(e: Dictionary, datos: Dictionary) -> bool:
	## true si `congreso` y `sin_congreso` no tienen errores (o no están).
	var out: Array[String] = []
	errores(e, datos, out)
	return out.is_empty()


static func datos_con(datos: Dictionary, e: Dictionary) -> Dictionary:
	## `datos` con el hemiciclo del escenario (copia de los niveles que cambian), para medir los escaños de los partidos contra el
	## Congreso de la época; `datos` tal cual si el escenario no trae un `congreso` válido.
	if not (e.get(CAMPO) is Dictionary) or not valido(e, datos):
		return datos
	var d := datos.duplicate()
	var l: Dictionary = (datos["leyes"] as Dictionary).duplicate()
	var hc: Dictionary = (l["hemiciclo"] as Dictionary).duplicate()
	for k in CLAVES:
		hc[TOTALES[k]] = int(e[CAMPO][k])
	l["hemiciclo"] = hc
	d["leyes"] = l
	return d


static func partidos(total_partidos: int, total_hoy: int, total_epoca: int) -> int:
	## Escaños que reparten los partidos en una cámara de `total_epoca`: la misma fracción que hoy (los partidos del juego suman 44 de 50
	## senadores y 149 de 155 diputados; el resto son independientes). Hacia abajo, para no pasar del total.
	@warning_ignore("integer_division")
	return total_partidos * total_epoca / maxi(1, total_hoy)


static func totales_partidos(datos: Dictionary, e: Dictionary) -> Dictionary:
	## {senado, camara}: escaños que reparten los partidos del escenario (los del juego en una partida normal o sin `congreso`).
	var t := {"senado": 0, "camara": 0}
	for p in datos.get("coalicion", []):
		t["senado"] += int(p.get("escanos_senado", 0))
		t["camara"] += int(p.get("escanos_camara", 0))
	if e.get(CAMPO) is Dictionary and valido(e, datos):
		var hc: Dictionary = datos["leyes"]["hemiciclo"]
		t["senado"] = partidos(int(t["senado"]), int(hc["total_senadores"]), int(e[CAMPO]["senadores"]))
		t["camara"] = partidos(int(t["camara"]), int(hc["total_diputados"]), int(e[CAMPO]["diputados"]))
	return t


static func leyes(l: Dictionary, e: Dictionary) -> Dictionary:
	## Leyes de la partida con el Congreso del escenario (copia; `l` no cambia). Sin los campos, las mismas leyes.
	if not hay(e):
		return l
	var d := l.duplicate()
	var hc: Dictionary = (l["hemiciclo"] as Dictionary).duplicate()
	var tipos: Array = (l.get("tipos_ley", []) as Array).duplicate(true)
	var ce: Dictionary = (l.get("congreso_electo", {}) as Dictionary).duplicate()
	if es_sin(e):
		hc[SIN] = true
		for t in tipos:  # decreto ley: sin votación ni Tribunal Constitucional
			t["requiere_votacion"] = false
			t["puede_ir_tc"] = false
			t["control_preventivo_tc"] = false
		ce["activo"] = false
		for t in tipos:  # decreto: se promulga en los días del decreto supremo, no en el trámite de una ley
			t["dias_tramitacion_base"] = _dias_decreto(l)
	else:
		var inst: Variant = (e[CAMPO] as Dictionary).get(INST)
		var n_inst := int(inst["senadores"]) if inst is Dictionary else 0
		if n_inst > 0:  # senadores no electos: cuentan en el Senado, no en la elección ni en la coalición
			hc[HC_INST] = n_inst
			hc[HC_INST_PARTIDOS] = (inst["partidos"] as Array).duplicate()
		for k in CLAVES:
			hc[BASES[k]] = int(l["hemiciclo"][TOTALES[k]])
			hc[TOTALES[k]] = int(e[CAMPO][k])
			for clave in CUPOS[k]:
				if ce.get(clave) is Dictionary:
					ce[clave] = _escalar(ce[clave], int(e[CAMPO][k]) - (n_inst if k == "senadores" else 0))
		if l.get("distritos_electorales") is Dictionary:  # los distritos de hoy no caben en otra cámara: se elige por región
			var de: Dictionary = (l["distritos_electorales"] as Dictionary).duplicate()
			de["activo"] = false
			d["distritos_electorales"] = de
	d["hemiciclo"] = hc
	d["tipos_ley"] = tipos
	d["congreso_electo"] = ce
	return d


static func institucionales(hc: Dictionary) -> int:
	## Senadores no electos de la partida (0 en una partida normal y fuera de 1990-2006).
	return int(hc.get(HC_INST, 0))


static func es_institucional(hc: Dictionary, partido_id: String) -> bool:
	## true si el partido es un bloque de senadores no electos (no entra a la coalición).
	return (hc.get(HC_INST_PARTIDOS, []) as Array).has(partido_id)


static func firmes(votos: int, hc: Dictionary, camara: String = "senadores") -> int:
	## Votos firmes de un evento de los datos (votos_firmes_base, pensados para el Senado de hoy) en la cámara de la partida: llevados a la
	## misma fracción cuando el escenario trae su propio Congreso y topados en el tamaño de la cámara. En una partida normal, los mismos.
	var n := int(hc.get(TOTALES[camara], votos))
	var hoy := int(hc.get(BASES[camara], 0))
	var v := roundi(float(votos) * float(n) / float(hoy)) if hoy > 0 else votos
	return clampi(v, 0, n)


static func eventos_con_congreso(datos: Dictionary) -> Array:
	## Ids de los eventos del juego que solo tienen sentido con un Congreso (en el orden del catálogo): acusaciones constitucionales
	## (votacion.modo «acusacion») y votaciones del gobierno rival donde decide tu bancada (opciones con «congreso»). Epoca.a_escenario
	## los suma a «quitar_eventos» en las épocas sin Congreso. Los eventos con una votación de ley sí quedan: se aplican como decreto.
	var out: Array = []
	for ev in datos.get("eventos", []):
		var v: Variant = ev.get("votacion")
		var ops: Variant = ev.get("opciones", [])
		if (v is Dictionary and String(v.get("modo", "")) == "acusacion") or (ops is Array and (ops as Array).any(func(o: Variant) -> bool: return o is Dictionary and o.has("congreso"))):
			out.append(String(ev["id"]))
	return out


static func _dias_decreto(l: Dictionary) -> int:
	## Días de tramitación de un decreto supremo (tipos_ley de los datos; el menor si no está: un decreto nunca tarda más que una ley).
	var menor := -1
	for t in l.get("tipos_ley", []):
		var d := int(t.get("dias_tramitacion_base", 0))
		if String(t.get("id", "")) == "decreto_supremo":
			return d
		menor = d if menor < 0 else mini(menor, d)
	return maxi(0, menor)


static func _escalar(cupos: Dictionary, total: int) -> Dictionary:
	## Cupos por región llevados a `total` por restos mayores (en el orden de las regiones).
	var pesos: Array = []
	for reg in cupos.keys():
		pesos.append(int(cupos[reg]))
	var rep := EscenarioCongreso.restos_mayores(pesos, total)
	var out := {}
	var i := 0
	for reg in cupos.keys():
		out[reg] = rep[i]
		i += 1
	return out


static func de_epoca(datos: Dictionary, cfg: Dictionary, epoca: Dictionary, g: Dictionary) -> Dictionary:
	## Campos del Congreso para un gobierno de una época: {"sin_congreso": true} si la época o el gobierno no tienen Congreso
	## (indice.json › escenario.congreso: tipos de régimen y gobiernos curados), {"congreso": {…}} con los totales del régimen de la época
	## si los trae y difieren de los de hoy, o {} (los del juego).
	var cc: Dictionary = cfg.get("congreso", {})
	var reg: Dictionary = epoca.get("regimen", {})
	if String(reg.get("tipo", "")) in cc.get("sin_congreso_tipos", []) or String(g.get("id", "")) in cc.get("sin_congreso_gobiernos", []):
		return {SIN: true}
	var hc: Dictionary = datos["leyes"]["hemiciclo"]
	var por_gob: Variant = ((cfg.get("cascara", {}) as Dictionary).get("congreso", {}) as Dictionary).get(String(g.get("id", "")))
	var s: Variant = (por_gob as Dictionary).get("senadores") if por_gob is Dictionary else reg.get("escanos_total_senado")  # cámaras con fuente
	var c: Variant = (por_gob as Dictionary).get("diputados") if por_gob is Dictionary else reg.get("escanos_total_camara")  # (R2: 1823-1891)
	if not Escenario._entero(s) or not Escenario._entero(c) or (int(s) == int(hc["total_senadores"]) and int(c) == int(hc["total_diputados"])):
		return {}
	return {CAMPO: {"senadores": int(s), "diputados": int(c)}}
