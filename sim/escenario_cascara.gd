class_name EscenarioCascara
extends RefCounted
## Cáscara de época de un escenario (R2-epocas_cascara, 23-dic-2026; docs/EPOCAS.md › Cáscara de época, docs/ESCENARIOS.md). Campo opcional
## de la raíz, autocontenido (viaja en partido.escenario: el replay y la instantánea aplican lo mismo sin leer data/epocas/):
##   "cascara": {"ministerios": [{"id": "min_interior", "cartera": "Ministerio del Interior", "corto": "Interior"}, {"id": "min_salud"}, …],
##               "absorbe": {"min_educacion": "min_justicia", …}, "regiones_fuera": ["arica", …], "ocultar": ["mundo", …],
##               "quitar_elenco": ["fiscal_alarcon", …]}
## - `ministerios`: los cargos del gabinete que existen (ids de ministerio del juego), con el nombre de la época. Escenario.aplicar deja en
##   la COPIA de los ministros solo los candidatos de esos cargos, con su cartera y su nombre corto, y fija el tamaño del gabinete
##   (leyes.gabinete.tamano). «cartera» y «corto» van juntos; sin ellos, el cargo lleva su nombre de hoy. Sin el campo, los 25 de hoy.
## - `absorbe`: a qué cargo que existe pasan las cartas de cada cargo que no existe (todos deben ir): en la copia de las leyes,
##   gabinete.categorias_alias lleva la categoría del cargo ausente a la del cargo que la absorbe, salvo que otro cargo presente ya la
##   tenga. Así la mano sigue igual de llena y el ministro de Justicia e Instrucción Pública lleva las cartas de educación. Los partidos
##   dejan de pedir los ministerios que no existen (ministerios_pedidos).
## - `regiones_fuera`: regiones que no eran parte del territorio (Arica antes de 1880, Magallanes antes de 1843…): en la copia su
##   población es 0, así que no pesan en la aprobación nacional ni en el voto; el mapa las muestra apagadas.
## - `ocultar`: sistemas de hoy que no calzan en la época (OCULTABLES): la interfaz no los muestra (Desbloqueos.visible); «continente» y
##   «redes» además se apagan en la copia de las leyes (APAGA: exterior.activo y redes.activo en false), así no hay incidentes con los
##   gobiernos vecinos de hoy (Colchane, el Estado Plurinacional) ni redes sociales que muevan la aprobación. «obras_voz» (repaso conjunto
##   2): las obras que piden gobernadores y alcaldes (data/regiones_voz.json) son de hoy; oculto, la copia no trae ninguna, así que no hay
##   pedidos de obra (la desaladora de Azapa en 1833) ni «lo que pide» en la ficha.
## - `quitar_elenco`: personajes del elenco ampliado cuya institución aún no existía (Fiscal Nacional antes de 1999…): salen de la copia
##   del elenco, con sus agendas y, si eran delegados, sus delegaciones.
## Seguridad: tipos, claves e ids conocidos, sin repetir; están los cargos OBLIGATORIOS (los usan la sala de crisis y la ejecución del
## presupuesto); cada cargo ausente tiene a dónde ir; queda al menos una región. Política (reglas.json): largos de cartera y nombre corto.
## Sin azar.

const CAMPO := "cascara"
const CLAVES := ["ministerios", "absorbe", "regiones_fuera", "ocultar", "quitar_elenco"]
const CLAVES_MIN := ["id", "cartera", "corto"]
const OCULTABLES := ["continente", "mundo", "empresas", "ciencia", "comite", "instituciones", "nombramientos", "fees", "redes", "obras_voz"]
const OBLIGATORIOS := ["min_interior", "min_hacienda"]
const APAGA := {"continente": "exterior", "redes": "redes"}  # sistema oculto -> sección de leyes.json que se apaga («activo» false) en la copia


static func de(esc: Variant) -> Dictionary:
	## El campo `cascara` del escenario ({} si no lo trae o no es un objeto).
	return (esc as Dictionary)[CAMPO] if Escenario.hay(esc) and (esc as Dictionary).get(CAMPO) is Dictionary else {}


static func oculto(esc: Variant, clave: String) -> bool:
	## ¿El escenario oculta este sistema de hoy? (lo consulta Desbloqueos.visible).
	return (de(esc).get("ocultar", []) as Array).has(clave) if de(esc).get("ocultar") is Array else false


static func regiones_fuera(esc: Variant) -> Array:
	## Ids de las regiones fuera del territorio de la época ([] sin el campo).
	var r: Variant = de(esc).get("regiones_fuera", [])
	return r if r is Array else []


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Dictionary


static func _slots(datos: Dictionary) -> Dictionary:
	## Cargo (ministerio) -> categoría afín de su primer candidato, en el orden de data/ministros.json.
	var out := {}
	for m in datos.get("ministros", []):
		if not out.has(String(m["ministerio"])):
			out[String(m["ministerio"])] = String(m.get("categoria_afin", ""))
	return out


static func _lista_ids(v: Variant, validos: Dictionary, quien: String, out: Array[String]) -> Array:
	## Lista de ids conocidos sin repetir; anota el error y devuelve los válidos.
	var ids: Array = []
	if not (v is Array):
		out.append("«cascara.%s» debe ser una lista." % quien)
		return ids
	for x in v:
		if not (x is String) or not validos.has(String(x)) or ids.has(String(x)):
			out.append("«cascara.%s»: «%s» no existe o está repetido." % [quien, str(x)])
		else:
			ids.append(String(x))
	return ids


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores del campo `cascara` (ver la cabecera: seguridad siempre; política con `politica`).
	if not e.has(CAMPO):
		return
	var c: Variant = e[CAMPO]
	if not (c is Dictionary):
		out.append("«cascara» debe ser un objeto.")
		return
	for k in (c as Dictionary).keys():
		if not (String(k) in CLAVES):
			out.append("«cascara»: campo desconocido «%s»." % String(k))
	var slots := _slots(datos)
	var presentes := {}
	if c.has("ministerios"):
		_errores_ministerios(c["ministerios"], slots, presentes, r, out, politica)
	else:
		for s in slots.keys():
			presentes[s] = true
	var ab: Variant = c.get("absorbe", {})
	if not (ab is Dictionary):
		out.append("«cascara.absorbe» debe ser un objeto.")
	else:
		for s in slots.keys():
			var dest: Variant = (ab as Dictionary).get(s)
			if presentes.has(s):
				if dest != null:
					out.append("«cascara.absorbe»: «%s» existe en la época y no se absorbe." % String(s))
			elif not (dest is String) or not presentes.has(String(dest)):
				out.append("«cascara.absorbe»: el cargo ausente «%s» necesita un cargo de la época que lleve sus cartas." % String(s))
		for k in (ab as Dictionary).keys():
			if not slots.has(String(k)):
				out.append("«cascara.absorbe»: cargo desconocido «%s»." % String(k))
	var regiones := {}
	for reg in datos.get("regiones", []):
		regiones[String(reg["id"])] = true
	if c.has("regiones_fuera") and _lista_ids(c["regiones_fuera"], regiones, "regiones_fuera", out).size() >= regiones.size():
		out.append("«cascara.regiones_fuera» debe dejar al menos una región.")
	if c.has("ocultar"):
		var ocu := {}
		for k in OCULTABLES:
			ocu[k] = true
		_lista_ids(c["ocultar"], ocu, "ocultar", out)
	if c.has("quitar_elenco"):
		var pids := {}
		var el: Variant = datos.get("elenco_ampliado", {})
		for p in ((el as Dictionary).get("personajes", []) if el is Dictionary else []):
			pids[String(p["id"])] = true
		_lista_ids(c["quitar_elenco"], pids, "quitar_elenco", out)
	var gs: Variant = e.get("gabinete_sugerido", {})
	if gs is Dictionary:
		for s in (gs as Dictionary).keys():
			if not presentes.has(String(s)):
				out.append("«gabinete_sugerido»: el cargo «%s» no existe en la época del escenario." % String(s))


static func _errores_ministerios(v: Variant, slots: Dictionary, presentes: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	if not (v is Array) or (v as Array).is_empty():
		out.append("«cascara.ministerios» debe ser una lista con al menos un cargo.")
		return
	for i in range((v as Array).size()):
		var m: Variant = v[i]
		var quien := "«cascara.ministerios» n.º %d" % (i + 1)
		if not (m is Dictionary):
			out.append("%s debe ser un objeto." % quien)
			continue
		for k in (m as Dictionary).keys():
			if not (String(k) in CLAVES_MIN):
				out.append("%s: campo desconocido «%s»." % [quien, String(k)])
		var id := Escenario._s(m.get("id"))
		if not slots.has(id) or presentes.has(id):
			out.append("%s: el cargo «%s» no existe o está repetido." % [quien, id])
		presentes[id] = true
		if (m as Dictionary).has("cartera") != (m as Dictionary).has("corto"):
			out.append("%s: «cartera» y «corto» van juntos (sin los dos, el nombre de hoy)." % quien)
		for par in [["cartera", "max_cartera"], ["corto", "max_corto_cartera"]]:
			var msg := Escenario._texto_ok(m.get(par[0]), int(r.get(par[1], 0)), true, r, politica) if (m as Dictionary).has(par[0]) else ""
			if msg != "":
				out.append("%s: «%s» %s." % [quien, String(par[0]), msg])
	for s in OBLIGATORIOS:
		if not presentes.has(s):
			out.append("«cascara.ministerios» debe incluir «%s»." % s)


static func aplicar(d: Dictionary, datos: Dictionary, e: Dictionary) -> void:
	## Aplica la cáscara sobre `d`, la copia de primer nivel de Escenario.aplicar (supone el escenario validado): ministros, leyes del
	## gabinete, pedidos de los partidos, población de las regiones fuera y elenco. `datos` no cambia.
	var c := de(e)
	if c.is_empty():
		return
	if c.get("ministerios") is Array:
		_ministerios(d, datos, c)
	for k in APAGA.keys():  # oculto y también apagado: sin incidentes con los vecinos de hoy ni redes que muevan la aprobación
		var sec := String(APAGA[k])
		if oculto(e, String(k)) and (d["leyes"] as Dictionary).get(sec) is Dictionary:
			var l: Dictionary = (d["leyes"] as Dictionary).duplicate()
			var x: Dictionary = (l[sec] as Dictionary).duplicate()
			x["activo"] = false
			l[sec] = x
			d["leyes"] = l
	if oculto(e, "obras_voz") and d.get("regiones_voz") is Dictionary:
		_sin_obras_voz(d)
	var fuera := regiones_fuera(e)
	if not fuera.is_empty():
		var regs: Array = []
		for reg in d.get("regiones", []):
			var q: Dictionary = (reg as Dictionary).duplicate()
			if fuera.has(String(q["id"])):
				q["poblacion_miles"] = 0.0  # fuera del territorio: no pesa en la aprobación nacional ni en el voto
				q["pob_pct"] = 0.0
			regs.append(q)
		d["regiones"] = regs
	var qe: Variant = c.get("quitar_elenco", [])
	if qe is Array and not (qe as Array).is_empty() and d.get("elenco_ampliado") is Dictionary:
		var el: Dictionary = (d["elenco_ampliado"] as Dictionary).duplicate()
		el["personajes"] = (el.get("personajes", []) as Array).filter(func(p: Dictionary) -> bool: return not (qe as Array).has(String(p["id"])))
		d["elenco_ampliado"] = el


static func _sin_obras_voz(d: Dictionary) -> void:
	## Copia de data/regiones_voz.json sin las obras que piden gobernadores (regiones › obras) y alcaldes (obra): son de hoy.
	var voz: Dictionary = (d["regiones_voz"] as Dictionary).duplicate()
	var regs := {}
	for k in (voz.get("regiones", {}) as Dictionary).keys():
		regs[k] = (voz["regiones"][k] as Dictionary).merged({"obras": []}, true)
	voz["regiones"] = regs
	voz["alcaldes"] = (voz.get("alcaldes", []) as Array).map(func(a: Dictionary) -> Dictionary: return a.merged({"obra": ""}, true))
	d["regiones_voz"] = voz


static func _ministerios(d: Dictionary, datos: Dictionary, c: Dictionary) -> void:
	var nombres := {}
	for m in c["ministerios"]:
		nombres[String(m["id"])] = m
	var lista: Array = []
	for m in d.get("ministros", []):
		var s := String(m["ministerio"])
		if nombres.has(s):
			var q: Dictionary = (m as Dictionary).duplicate(true)
			if (nombres[s] as Dictionary).has("cartera"):  # sin nombre de época: el de hoy (el corto de hoy lo pone TableroGabinete)
				q["cartera"] = String(nombres[s]["cartera"])
				q["corto"] = String(nombres[s]["corto"])
			lista.append(q)
	d["ministros"] = lista
	var slots := _slots(datos)
	var activas := {}
	for s in nombres.keys():
		activas[String(slots.get(s, ""))] = true
	var l: Dictionary = (d["leyes"] as Dictionary).duplicate()
	var gab: Dictionary = (l["gabinete"] as Dictionary).duplicate()
	gab["tamano"] = nombres.size()
	var alias: Dictionary = (gab.get("categorias_alias", {}) as Dictionary).duplicate()
	var ab: Dictionary = c.get("absorbe", {})
	for s in slots.keys():
		var cat := String(slots[s])
		if not nombres.has(s) and not activas.has(cat) and not alias.has(cat):
			alias[cat] = String(slots[String(ab[s])])  # sus cartas las lleva el cargo de la época que la absorbe
	gab["categorias_alias"] = alias
	l["gabinete"] = gab
	d["leyes"] = l
	var coal: Array = []
	for p in d.get("coalicion", []):
		var q: Dictionary = (p as Dictionary).duplicate()
		if q.get("ministerios_pedidos") is Array:
			q["ministerios_pedidos"] = (q["ministerios_pedidos"] as Array).filter(func(x: Variant) -> bool: return nombres.has(String(x)))
		coal.append(q)
	d["coalicion"] = coal


static func corto(mi: Dictionary, slot: String) -> String:
	## Nombre corto del cargo de un ministro: el de la época si la cáscara lo puso en la copia («Guerra y Marina»), si no "".
	return Escenario._s(mi.get("corto")) if String(mi.get("ministerio", slot)) == slot else ""
