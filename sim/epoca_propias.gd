class_name EpocaPropias
extends RefCounted
## Cartas y eventos genéricos escritos para las épocas (docs/EPOCAS.md › «Cartas y eventos de la época»). Las épocas antiguas quedaban con
## pocas cartas del juego (la Colonia, 13) y pocos eventos genéricos (3): el contenido curado de tools/epocas_cartas_propias.json y
## tools/epocas_eventos_propios.json, que tools/importar_epocas.py copia a indice.json › escenario.propias, se lleva al escenario de cada
## gobierno cuya ventana (`ventana`) no está vacía, en el orden del archivo:
## - `cartas` (las cartas propias del escenario, EscenarioCartasPropias), hasta reglas.json › max_cartas.
## - Eventos genéricos de la época al final de `eventos` (EscenarioEventos): id «esc_g_…», programados en la etapa de gobierno, sin fecha
##   real (no son un hecho: pueden volver en otro periodo de la carrera), cada uno dentro de su ventana (repartidos parejo los que la
##   comparten: el k-ésimo de n en lo + (2k + 1) × largo / (2n)) y corridos una semana, sin salir de ella, si caen en la semana de un hecho
##   del gobierno o de otro evento; el que no cabe en su ventana queda fuera, nunca se coloca igual. Hasta reglas.json › max_eventos contando
##   los hechos; se colocan primero los de fecha fija y las decisiones de la mecánica del gobierno, y después los de ventana más corta. Una entrada con «fecha» (AAAA-MM-DD; ronda 2) va
##   en su día si cae dentro de la ventana. Días comprimidos como los hechos (EpocaEventos.eventos). Una con «salvo_hechos» (ids de
##   hechos reales; R1-épocas #317) no se suma a un gobierno que ya trae alguno de esos hechos.
## Ventana (repaso conjunto 2, R1 · C-G1, C-G2, D-G1, E1, E3; 29-dic-2026): el cruce del rango «desde»/«hasta» de la entrada (un año entero
## = su 1 de enero o su 31 de diciembre; o una fecha AAAA-MM-DD) con el período real del gobierno, [desde, hasta): el día del relevo es del
## gobierno que entra (1973-09-11 es de la Junta, no de Allende). No se alarga con el fin constitucional: un gobierno que evita su final
## histórico no recibe después lo de su época. «gobiernos» (solo esos) y «no_gobiernos» (nunca esos) separan bandos (la Reconquista).
## Determinista, sin azar ni reloj: el escenario lleva todo lo que necesita (el replay no lee data/epocas/).

const PREFIJO_EVENTO := "esc_g_"  # los hechos del gobierno son «esc_» + su id (EpocaEventos): los genéricos llevan su propio prefijo


static func anio(v: Variant) -> int:
	## Año de un límite «desde»/«hasta»: el número, o los cuatro primeros dígitos de una fecha AAAA-MM-DD.
	return int(String(v).left(4)) if v is String else int(v)


static func _limite(v: Variant, fin: bool, ce: Dictionary) -> int:
	## Días desde 1970 de un límite: una fecha AAAA-MM-DD es ese día; un año, su 1 de enero («desde») o su 31 de diciembre («hasta»).
	if v is String:
		return EpocaEventos._dias(String(v), ce)
	return EpocaEventos._dias(("%d-12-31" if fin else "%d-01-01") % int(v), ce)


static func ventana(x: Dictionary, g: Dictionary, ce: Dictionary) -> Array:
	## [primer día, último día] (días desde 1970) en que la entrada `x` vale para el gobierno `g` (ver la cabecera); [] si no lo toca.
	var gid := String(g.get("id", ""))
	if (x.get("gobiernos") is Array and not (x["gobiernos"] as Array).has(gid)) or (x.get("no_gobiernos", []) as Array).has(gid):
		return []
	var g0 := EpocaEventos._dias(String(g["desde"]), ce)
	var a := maxi(_limite(x.get("desde", 0), false, ce), g0)
	var b := mini(_limite(x.get("hasta", 0), true, ce), maxi(EpocaEventos._dias(String(g.get("hasta", g["desde"])), ce) - 1, g0))
	return [a, b] if a <= b else []


static func cartas(datos: Dictionary, cfg: Dictionary, g: Dictionary, r: Dictionary) -> Array:
	## Cartas propias para el gobierno `g`: copias de las de indice.json › escenario.propias.cartas cuya ventana no está vacía, en el orden
	## del archivo y hasta max_cartas. Si la ventana empieza o termina dentro del gobierno, la carta lleva su «vigencia» (días del mandato
	## de `datos`, con el calendario de la época, comprimidos como los eventos): entra en el mazo el día de su fecha y sale al terminar su
	## rango (EscenarioCartasPropias; repaso conjunto 2: con años enteros, una carta de 1823 quedaba todo el mandato de O'Higgins). Si su
	## rango sigue después del fin real del gobierno, sigue hasta el final del mandato del juego.
	var ce: Dictionary = cfg.get("eventos", {})
	var dur := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var d0 := EpocaEventos._dias(String(g["desde"]), ce)
	var fin := EpocaEventos._dias(String(g.get("hasta", g["desde"])), ce)
	var out: Array = []
	for x in (cfg.get("propias", {}) as Dictionary).get("cartas", []):
		var v := ventana(x, g, ce)
		if out.size() >= int(r.get("max_cartas", 0)) or v.is_empty():
			continue
		var c := (x["carta"] as Dictionary).duplicate(true)
		var lo := _dia(int(v[0]), d0, dur, maxi(fin - d0, 1))
		var hi := dur if _limite(x.get("hasta", 0), true, ce) >= fin - 1 else _dia(int(v[1]), d0, dur, maxi(fin - d0, 1))
		if lo > 1 or hi < dur:
			c[EscenarioCartasPropias.VIGENCIA] = [lo, hi]
		out.append(c)
	return out


static func eventos(datos: Dictionary, cfg: Dictionary, g: Dictionary, inicio: String, hechos: Array, r: Dictionary) -> Array:
	## Eventos genéricos de la época para el gobierno `g` (ver la cabecera): copias con id, tipo, etapa y día; `hechos` son los eventos que
	## el escenario ya trae (sus semanas se evitan y cuentan para max_eventos).
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	var dur := int(h["duracion_mandato_dias"])
	var dpt := int(h["dias_por_turno"])
	var ce: Dictionary = cfg.get("eventos", {})
	var d0 := EpocaEventos._dias(String(g.get("desde", inicio)), ce)
	var dur_gob := maxi(EpocaEventos._dias(String(g.get("hasta", inicio)), ce) - d0, 1)
	var cand: Array = []  # [orden (0 = fecha fija; si no, largo de la ventana), índice en el archivo, día buscado, primer día, último día]
	var grupos := {}  # ventana «lo-hi» → índices en `cand` de los que se reparten en ella
	var lista: Array = (cfg.get("propias", {}) as Dictionary).get("eventos", [])
	var decide := {}  # eventos propios que son decisiones de la mecánica del gobierno (EpocaMecanica): se colocan primero, como los de fecha
	for mc in (cfg.get("propias", {}) as Dictionary).get("mecanicas", []):
		if (mc["gobiernos"] as Array).has(String(g.get("id", ""))):
			for dx in (mc["medidor"] as Dictionary).get("decisiones", []):
				decide[String(dx["evento"]).trim_prefix(PREFIJO_EVENTO)] = true
	var propios := {}  # ids de los hechos reales del gobierno: un evento con «salvo_hechos» no va junto al mismo suceso (R1-épocas #317)
	for ev in g.get("eventos", []):
		propios[String((ev as Dictionary).get("id", ""))] = true
	for i in range(lista.size()):
		var x: Dictionary = lista[i]
		var v := ventana(x, g, ce)
		if v.is_empty() or (x.get("salvo_hechos", []) as Array).any(func(hh: Variant) -> bool: return propios.has(String(hh))):
			continue  # el terremoto genérico no se suma al de Valparaíso (1906), Chillán (1939) o Valdivia (1960)
		var lo := _dia(int(v[0]), d0, dur, dur_gob)
		var hi := _dia(int(v[1]), d0, dur, dur_gob)
		var dia := 0
		if x.get("fecha") is String:
			var f := EpocaEventos._dias(String(x["fecha"]), ce)
			if f < int(v[0]) or f > int(v[1]):
				continue  # su fecha no es de este gobierno
			dia = _dia(f, d0, dur, dur_gob)
		else:
			var clave := "%d-%d" % [lo, hi]
			if not grupos.has(clave):
				grupos[clave] = []
			(grupos[clave] as Array).append(cand.size())
		cand.append([0 if dia > 0 or decide.has(String(x["evento"]["id"])) else hi - lo + 1, i, dia, lo, hi])
	for idx: Array in grupos.values():
		for k in range(idx.size()):
			var c: Array = cand[idx[k]]
			c[2] = int(c[3]) + (2 * k + 1) * (int(c[4]) - int(c[3]) + 1) / (2 * idx.size())
	var ocupados := {}
	for ev in hechos:
		ocupados[(int(ev["dia_objetivo"]) - 1) / dpt] = true
	cand.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
	var puestos := {}  # índice en el archivo → día
	for c in cand:
		if hechos.size() + puestos.size() >= int(r.get("max_eventos", 0)):
			break
		var dia := _libre(int(c[2]), int(c[3]), int(c[4]), dpt, ocupados)
		if dia > 0:
			ocupados[(dia - 1) / dpt] = true
			puestos[int(c[1])] = dia
	var out: Array = []
	for i in range(lista.size()):
		if puestos.has(i):
			var ev: Dictionary = (lista[i]["evento"] as Dictionary).duplicate(true)
			ev["id"] = PREFIJO_EVENTO + String(ev["id"])
			ev["tipo"] = "programado"
			ev["etapa"] = "gobierno"
			ev["dia_objetivo"] = puestos[i]
			out.append(ev)
	return out


static func _dia(d: int, d0: int, dur: int, dur_gob: int) -> int:
	## Día del mandato de la fecha `d` (días desde 1970), comprimido como los hechos si el gobierno dura más que el mandato del juego.
	var off := d - d0
	return clampi((off * (dur - 1) / dur_gob if dur_gob >= dur else off) + 1, 1, dur)


static func _libre(dia: int, lo: int, hi: int, dpt: int, ocupados: Dictionary) -> int:
	## El día buscado o, si su semana está ocupada, el mismo día de otra semana dentro de [lo, hi] (primero adelante, después atrás); 0 si
	## no queda ninguna libre: el evento queda fuera.
	var d := dia
	while ocupados.has((d - 1) / dpt) and d + dpt <= hi:
		d += dpt
	if not ocupados.has((d - 1) / dpt):
		return d
	d = dia
	while ocupados.has((d - 1) / dpt) and d - dpt >= lo:
		d -= dpt
	return 0 if ocupados.has((d - 1) / dpt) else d
