class_name EscenarioCartasPropias
extends RefCounted
## Cartas propias de un escenario (§FD, motor de épocas: «Cartas y eventos de la época», docs/EPOCAS.md y docs/ESCENARIOS.md). Campo
## opcional de la raíz `cartas`: lista de cartas en un subconjunto estricto del formato de las cartas del juego (data/cartas*.json), que
## viajan dentro del escenario (partido.escenario del guardado) como los `eventos`: el catálogo de cartas, que está en la huella, no cambia.
## - Claves (CLAVES): id con el prefijo «esc_c_», categoria, costo_pa, titulo, sabor, efectos, requisitos ({ley, quorum}), diferido
##   ({semanas, texto, efectos}), riesgo ({prob, efectos}), dato_real (el hecho histórico que se muestra en la ficha) y fuente (texto:
##   «institución: título», sin enlaces). Nada de obras, propuestas del Comité, metas ni disponibilidad: son cartas de uso libre o leyes.
## - Seguridad (sin reglas.json; con los datos del juego, que están en la huella): ids únicos con prefijo que no chocan con una carta del
##   juego; categoría de una carta del juego; costo entre mano.costo_min y mano.costo_max; ley de leyes.tipos_ley (y quórum = ley); cada
##   efecto con un indicador que usan las cartas del juego y un delta no mayor que el mayor del catálogo para el mismo costo, indicador y
##   alcance (`cotas`: efectos, riesgo y diferido; revisión de PR #262: antes la cota era la del indicador sin mirar costo ni alcance, y
##   una aprobación nacional de costo 1 aceptaba el mayor valor regional de costo 3); `alcance` y `campana` solo en la aprobación, con la
##   campaña acotada por costo y alcance; semanas del diferido y probabilidad del riesgo dentro de las del catálogo. Así una carta de
##   escenario nunca pide más que la carta más fuerte del juego de su mismo costo y alcance (sin números nuevos en sim/).
## - Política (reglas.json): cuántas cartas (max_cartas), largo de título, textos y fuente, cuántos efectos, patrón del id.
## - Se aplican en Escenario.aplicar: EscenarioCartas.armar las agrega al final de la copia de la lista de cartas y arma sus índices.
##   Cuentan para el piso del mazo (EscenarioCartas.errores recibe sus pozos): una carta propia de uso libre llena la mano como una del juego.
## - `vigencia` (opcional; repaso conjunto 2, 29-dic-2026): [primer día, último día] del mandato en que la carta circula (enteros desde 1).
##   Fuera de esas semanas no se roba y sale de la mano (DisponibilidadMazo._rara); en el piso del mazo cuenta solo en los años del mandato
##   que cubre enteros (`pozos`). Las épocas la ponen cuando la fecha de la carta empieza o termina dentro del gobierno (EpocaPropias).
## Las épocas las escriben desde tools/epocas_cartas_propias.json (copiada en indice.json › escenario.propias; EpocaPropias).

const CAMPO := "cartas"
const PREFIJO := "esc_c_"
const CLAVES := ["id", "categoria", "costo_pa", "titulo", "sabor", "efectos", "requisitos", "diferido", "riesgo", "dato_real", "fuente", "vigencia"]
const VIGENCIA := "vigencia"
const CLAVES_EFECTO := ["ind", "delta", "alcance", "campana"]
const ALCANCES := ["nacional", "regional"]
const APROBACION := "aprobacion"  # el único indicador con alcance y valor en campaña, como en las cartas del juego
const SECCIONES := ["riesgo", "diferido"]
static var _cotas: Array = []  # [cartas de los datos, cuántas, cotas]: lo que se lee del catálogo, una vez por lista de cartas
static var _norm: Array = []  # [lista del escenario, cartas normalizadas]: la última normalizada (armar la reutiliza)


static func hay(e: Dictionary) -> bool:
	## true si el escenario trae cartas propias.
	return e.get(CAMPO) is Array and not (e[CAMPO] as Array).is_empty()


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Array


static func cotas(datos: Dictionary) -> Dictionary:
	## Lo que permite el catálogo del juego: ids, categorías, el mayor |delta| por costo, indicador y alcance (en efectos, riesgo y diferido;
	## clave `clave(costo, ind, alcance)`, alcance "" si no lo trae), el mayor valor en campaña por costo y alcance (`clave(costo, "", alcance)`;
	## sin alcance, el mayor |delta| de la aprobación sin alcance de ese costo), las semanas del diferido más largo y la probabilidad del
	## riesgo más alta. Se calcula una vez por lista de cartas.
	var cartas: Array = datos.get("cartas", [])
	if _cotas.size() == 3 and is_same(_cotas[0], cartas) and int(_cotas[1]) == cartas.size():
		return _cotas[2]
	var c := {"ids": {}, "categorias": {}, "delta": {}, "campana": {}, "semanas": 0, "prob": 0.0}
	var costos := {}
	for carta in cartas:
		c["ids"][String(carta["id"])] = true
		c["categorias"][String(carta["categoria"])] = true
		var costo := int(carta["costo_pa"])
		costos[costo] = true
		var listas: Array = [carta["efectos"]]
		for s in SECCIONES:
			if carta.get(s) is Dictionary:
				listas.append(carta[s]["efectos"])
		if carta.get("diferido") is Dictionary:
			c["semanas"] = maxi(int(c["semanas"]), int(carta["diferido"]["semanas"]))
		if carta.get("riesgo") is Dictionary:
			c["prob"] = maxf(float(c["prob"]), float(carta["riesgo"]["prob"]))
		for efs in listas:
			for ef in efs:
				var alc := String(ef.get("alcance", ""))
				var k := clave(costo, String(ef["ind"]), alc)
				c["delta"][k] = maxf(float(c["delta"].get(k, 0.0)), absf(float(ef["delta"])))
				if ef.has("campana"):
					var kc := clave(costo, "", alc)
					c["campana"][kc] = maxf(float(c["campana"].get(kc, 0.0)), absf(float(ef["campana"])))
	for costo in costos:
		var sin := clave(costo, "", "")
		if not (c["campana"] as Dictionary).has(sin):
			c["campana"][sin] = float(c["delta"].get(clave(costo, APROBACION, ""), 0.0))
	_cotas = [cartas, cartas.size(), c]
	return c


static func clave(costo: int, ind: String, alcance: String) -> String:
	## Clave de `cotas`: costo, indicador («» para la campaña) y alcance («» si el efecto no lo trae).
	return "%d|%s|%s" % [costo, ind, alcance]


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores de `cartas` (ver la cabecera) y, después, los del mazo (EscenarioCartas.errores), con las cartas propias válidas contando
	## para el piso. Cada mensaje va escrito entero (plantillas de game/componentes/errores_escenario.gd).
	var extra: Array = []
	if e.has(CAMPO):
		var n0 := out.size()
		_errores(e[CAMPO], datos, r, out, politica)
		if out.size() == n0:
			extra = pozos(e, datos["leyes"])
	EscenarioCartas.errores(e, datos, out, extra)


static func _errores(lista: Variant, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	if not (lista is Array):
		out.append("«cartas» debe ser una lista de cartas.")
		return
	if politica and (lista as Array).size() > int(r.get("max_cartas", 0)):
		out.append("El escenario trae %d cartas propias y el máximo es %d." % [(lista as Array).size(), int(r.get("max_cartas", 0))])
	var cc := cotas(datos)
	var vistos := {}
	for i in range((lista as Array).size()):
		_errores_carta(lista[i], str(i + 1), datos, r, out, politica, cc, vistos)


static func _errores_carta(c: Variant, quien: String, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool, cc: Dictionary, vistos: Dictionary) -> void:
	if not (c is Dictionary):
		out.append("Carta «%s»: debe ser un objeto." % quien)
		return
	var d: Dictionary = c
	for k in d.keys():
		if not (String(k) in CLAVES):
			out.append("Carta «%s»: campo desconocido «%s»." % [quien, String(k)])
	var id := Escenario._s(d.get("id"))
	if id.length() <= PREFIJO.length() or not id.begins_with(PREFIJO) or vistos.has(id) or (cc["ids"] as Dictionary).has(id) \
			or (politica and not Escenario._calza(Escenario._s(r.get("patron_id_carta")), id)):
		out.append("Carta «%s»: el id debe empezar con «%s», en minúsculas, sin repetirse ni chocar con una carta del juego." % [quien, PREFIJO])
	else:
		quien = id
	vistos[id] = true
	if not (cc["categorias"] as Dictionary).has(Escenario._s(d.get("categoria"))):
		out.append("Carta «%s»: categoría desconocida." % quien)
	var mano: Dictionary = datos["leyes"]["mano"]
	if not Escenario._entero(d.get("costo_pa")) or int(d["costo_pa"]) < int(mano["costo_min"]) or int(d["costo_pa"]) > int(mano["costo_max"]):
		out.append("Carta «%s»: «costo_pa» va de %d a %d." % [quien, int(mano["costo_min"]), int(mano["costo_max"])])
	for par in [["titulo", "max_titulo_carta", true], ["sabor", "max_texto_carta", false], ["dato_real", "max_texto_carta", false], ["fuente", "max_fuente_evento", false]]:
		var m := Escenario._texto_ok(d.get(par[0]), int(r.get(par[1], 0)), par[2], r, politica)
		if m != "":
			out.append("Carta «%s»: «%s» %s." % [quien, String(par[0]), m])
	var costo := int(d["costo_pa"]) if Escenario._entero(d.get("costo_pa")) else -1  # costo inválido: ninguna cota (ya hay un error)
	if not (d.get("efectos") is Array) or (d["efectos"] as Array).is_empty():
		out.append("Carta «%s»: «efectos» debe ser una lista con al menos un efecto." % quien)
	else:
		_errores_efectos(d["efectos"], quien, r, out, politica, cc, costo)
	if d.has("requisitos"):
		var q: Variant = d["requisitos"]
		var tipos := {}
		for t in datos["leyes"]["tipos_ley"]:
			tipos[String(t["id"])] = true
		if not (q is Dictionary) or (q as Dictionary).size() != 2 or not q.has("ley") or not q.has("quorum") or q.get("quorum") != q.get("ley") \
				or (q["ley"] != null and not tipos.has(Escenario._s(q["ley"]))):
			out.append("Carta «%s»: «requisitos» va como {ley, quorum} con el mismo tipo de ley del juego (o null)." % quien)
	if d.has("diferido"):
		var df: Variant = d["diferido"]
		if not (df is Dictionary) or (df as Dictionary).keys().any(func(k: Variant) -> bool: return not (String(k) in ["semanas", "texto", "efectos"])) \
				or not Escenario._entero(df.get("semanas")) or int(df["semanas"]) < 1 or int(df["semanas"]) > int(cc["semanas"]) \
				or not (df.get("efectos") is Array) or (df["efectos"] as Array).is_empty():
			out.append("Carta «%s»: «diferido» va como {semanas, texto, efectos}, de 1 a %d semanas." % [quien, int(cc["semanas"])])
		else:
			var m := Escenario._texto_ok(df.get("texto"), int(r.get("max_texto_carta", 0)), false, r, politica)
			if m != "":
				out.append("Carta «%s»: «%s» %s." % [quien, "diferido.texto", m])
			_errores_efectos(df["efectos"], quien, r, out, politica, cc, costo)
	var vg: Variant = d.get(VIGENCIA, [])
	if d.has(VIGENCIA) and (not (vg is Array) or (vg as Array).size() != 2 or not Escenario._entero(vg[0]) or not Escenario._entero(vg[1]) \
			or int(vg[0]) < 1 or int(vg[1]) < int(vg[0])):
		out.append("Carta «%s»: «vigencia» va como [primer día, último día] del mandato, enteros desde 1 y en orden." % quien)
	if d.has("riesgo"):
		var rg: Variant = d["riesgo"]
		if not (rg is Dictionary) or (rg as Dictionary).size() != 2 or not ((rg.get("prob") is int) or (rg.get("prob") is float)) \
				or not is_finite(float(rg["prob"])) or float(rg["prob"]) <= 0.0 or float(rg["prob"]) > float(cc["prob"]) \
				or not (rg.get("efectos") is Array) or (rg["efectos"] as Array).is_empty():
			out.append("Carta «%s»: «riesgo» va como {prob, efectos}, con una probabilidad mayor que 0 y hasta %s." % [quien, String.num(float(cc["prob"]))])
		else:
			_errores_efectos(rg["efectos"], quien, r, out, politica, cc, costo)


static func _errores_efectos(efs: Array, quien: String, r: Dictionary, out: Array[String], politica: bool, cc: Dictionary, costo: int) -> void:
	## Cada efecto: {ind, delta} (y en la aprobación, `alcance` y `campana`) con un delta finito no mayor que el mayor del catálogo para el
	## mismo costo, indicador y alcance, y una campaña no mayor que la mayor del catálogo para ese costo y alcance.
	if politica and efs.size() > int(r.get("max_efectos_carta", 0)):
		out.append("Carta «%s»: más de %d efectos en una lista." % [quien, int(r.get("max_efectos_carta", 0))])
	var lim: Dictionary = cc["delta"]
	for ef in efs:
		var ok: bool = ef is Dictionary and ef.get("ind") is String and ((ef.get("delta") is int) or (ef.get("delta") is float)) \
				and not (ef as Dictionary).keys().any(func(k: Variant) -> bool: return not (String(k) in CLAVES_EFECTO)) \
				and (not ef.has("alcance") or ef.get("alcance") is String)
		var alc := String(ef.get("alcance", "")) if ok else ""
		var k := clave(costo, String(ef["ind"]), alc) if ok else ""
		if ok:
			ok = lim.has(k) and is_finite(float(ef["delta"])) and absf(float(ef["delta"])) <= float(lim[k])
		if ok and (ef.has("alcance") or ef.has("campana")):
			var cp: Variant = ef.get("campana", 0.0)
			ok = String(ef["ind"]) == APROBACION and (not ef.has("alcance") or alc in ALCANCES) \
					and ((cp is int) or (cp is float)) and is_finite(float(cp)) and absf(float(cp)) <= float((cc["campana"] as Dictionary).get(clave(costo, "", alc), 0.0))
		if not ok:
			out.append("Carta «%s»: cada efecto va como {ind, delta} con un indicador de las cartas del juego y un delta no mayor que el de la carta más fuerte (alcance y campana solo en la aprobación)." % quien)
			return


static func _efectos(efs: Array) -> Array:
	## Efectos en el formato del catálogo con números fijos (el guardado en JSON los devuelve como float: replay e instantánea iguales).
	var out: Array = []
	for ef in efs:
		var x := {"ind": String(ef["ind"]), "delta": float(ef["delta"])}
		if ef.has("alcance"):
			x["alcance"] = String(ef["alcance"])
		if ef.has("campana"):
			x["campana"] = float(ef["campana"])
		out.append(x)
	return out


static func cartas(e: Dictionary) -> Array:
	## Cartas propias del escenario en el formato completo del catálogo (supone el escenario ya validado), en su orden. Se reutiliza la
	## última normalización mientras la lista sea la misma (las fichas compiladas se guardan por identidad de la carta: FichasCartas).
	var lista: Array = e.get(CAMPO, [])
	if _norm.size() == 2 and (is_same(_norm[0], lista) or _norm[0] == lista):
		return _norm[1]
	var out: Array = []
	for c in lista:
		var req: Dictionary = c.get("requisitos", {"ley": null, "quorum": null})
		var x := {"id": String(c["id"]), "categoria": String(c["categoria"]), "costo_pa": int(c["costo_pa"]), "titulo": String(c["titulo"]),
			"sabor": String(c.get("sabor", "")), "efectos": _efectos(c["efectos"]), "requisitos": {"ley": req["ley"], "quorum": req["quorum"]},
			"corrector": null, "abre_propuesta_comite": null, "fuente": String(c.get("fuente", "")), "cifras_ilustrativas": true}
		if String(c.get("dato_real", "")) != "":
			x["dato_real"] = String(c["dato_real"])
		if c.get("diferido") is Dictionary:
			x["diferido"] = {"semanas": int(c["diferido"]["semanas"]), "texto": String(c["diferido"].get("texto", "")), "efectos": _efectos(c["diferido"]["efectos"])}
		if c.get("riesgo") is Dictionary:
			x["riesgo"] = {"prob": float(c["riesgo"]["prob"]), "efectos": _efectos(c["riesgo"]["efectos"])}
		if c.get(VIGENCIA) is Array:
			x[VIGENCIA] = [int(c[VIGENCIA][0]), int(c[VIGENCIA][1])]
		out.append(x)
	_norm = [lista.duplicate(true), out]
	return out


static func pozos(e: Dictionary, leyes: Dictionary) -> Array:
	## Pozos del piso del mazo a los que suma cada carta propia (EscenarioCartas._pozos): las de uso libre de las categorías de cualquier
	## gabinete que no son de gasto, y las de la oposición. Una carta con `vigencia` suma solo en los años del mandato (con el calendario
	## del escenario) en que circula todas las semanas, y nunca en la oposición.
	var out: Array = []
	var dur := EscenarioCalendario.dias_mandato(e, leyes)
	for c in cartas(e):
		var p := EscenarioCartas._pozos(c, leyes)
		if c.get(VIGENCIA) is Array:
			p = p.filter(func(a: int) -> bool: return a > 0 and _cubre(c[VIGENCIA], a, leyes, dur))
		if not p.is_empty():
			out.append(p)
	return out


static func _cubre(vg: Array, a: int, leyes: Dictionary, dur: int) -> bool:
	## ¿La vigencia `vg` toca todas las semanas del año `a` del mandato? (los años como MotorGabinete.anio_gobierno, las semanas como
	## DisponibilidadMazo._rara).
	var dpt := maxi(1, int(leyes["hemiciclo"]["dias_por_turno"]))
	var anios := maxi(1, int(leyes["gabinete"]["anios_mandato"]))
	var y := maxi(1, dur / anios)
	for t in range(1, dur / dpt + 1):
		if clampi(1 + (t - 1) * dpt / y, 1, anios) == a and (t * dpt < int(vg[0]) or (t - 1) * dpt + 1 > int(vg[1])):
			return false
	return true
