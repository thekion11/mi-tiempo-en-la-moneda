class_name EleccionParlamentaria
extends RefCounted
## Elección parlamentaria conjunta con la 1ª vuelta presidencial (decisión 3, #190; docs/DISENO_CONGRESO_ELECCION.md).
## Reparte por región (suma de los distritos reales) con el método D'Hondt: 155 diputados y la mitad del Senado que toca
## (grupo «impar» en ciclos impares, como en 2025; «par» en los pares, como en 2029). Solo cálculo: no usa el azar de la partida.


static func dhondt(votos: Array, escanos: int) -> Array[int]:
	## Escaños por lista con el método D'Hondt (cocientes votos / 1, 2, 3...). Empates: gana la lista de índice menor.
	var r: Array[int] = []
	r.resize(votos.size())
	r.fill(0)
	for _i in escanos:
		var mejor := -1
		var mejor_c := -1.0
		for j in votos.size():
			var c := float(votos[j]) / float(r[j] + 1)
			if c > mejor_c:
				mejor_c = c
				mejor = j
		if mejor >= 0:
			r[mejor] += 1
	return r


static func grupo_senado(ciclo: int) -> String:
	## Mitad del Senado que se renueva en la elección de este ciclo de la carrera.
	return "impar" if ciclo % 2 == 1 else "par"


static func diputados_del_ciclo(cfg: Dictionary, ciclo: int) -> Dictionary:
	## Escaños por región que rigen en la elección de este ciclo: los de la Ley 20.840 (2017 a 2025) y, desde el ciclo
	## de 2029, la redistribución del Servel por el Censo 2024 (Res. O 129 de 2026, art. 189 de la Ley 18.700).
	if cfg.has("diputados_por_region_2029") and ciclo >= int(cfg.get("ciclo_redistribucion", 2)):
		return cfg["diputados_por_region_2029"]
	return cfg["diputados_por_region"]


static func calcular(filas: Array, cfg: Dictionary, ciclo: int, escanos_afiliacion: int, total_senadores: int, previo: Dictionary = {}, listas: Dictionary = {}, semilla: int = 0) -> Dictionary:
	## `filas`: detalle por región de VotoRegional.calcular ({id, voto}). `previo`: resultado anterior (sus senadores no renovados se conservan).
	## Un `previo` con `fijo` (bancada propia de un escenario, sin regiones) conserva su parte proporcional en la mitad que no se vota.
	## `listas`: candidaturas inscritas en la etapa previa ({id: {cupos, bono}}; vacío = automáticas, una lista completa por región):
	## sin candidaturas no hay escaños propios en la región; la lista gana a lo más tantos escaños como candidatos y suma su bono de voto.
	## §R13: el arrastre presidencial es más débil y variable: la lista saca base_lista + arrastre_lista × el voto presidencial de la región,
	## más un azar por región (± arrastre_ruido, fijo por semilla, ciclo y región) y el bono de sus candidaturas por bono_lista_mult. Sin
	## esas claves, el arrastre de siempre. `semilla`: la de la partida.
	## Devuelve {diputados, senadores, por_region: {id: {voto_lista, diputados, senadores, renovado}}, grupo}.
	var dip_cfg: Dictionary = diputados_del_ciclo(cfg, ciclo)
	var sen_cfg: Dictionary = cfg["senadores_por_region"]
	var grupo := grupo_senado(ciclo)
	var renovadas: Array = cfg["renovacion_senado"][grupo]
	var rivales: Array = cfg["reparto_rivales"]
	var arrastre := float(cfg["arrastre_lista"])
	var base_lista := float(cfg.get("base_lista", 0.0))
	var amp := float(cfg.get("arrastre_ruido", 0.0))
	var mult_bono := float(cfg.get("bono_lista_mult", 1.0))
	var prev_reg: Dictionary = previo.get("por_region", {})
	var no_renovados := 0
	for id in sen_cfg:
		if not renovadas.has(id):
			no_renovados += int(sen_cfg[id])
	var heredado := roundi(float(escanos_afiliacion) * float(cfg["senado_heredado_fraccion"]) * float(no_renovados) / float(maxi(1, total_senadores)))
	if prev_reg.is_empty() and bool(previo.get("fijo", false)):  # bancada fija de un escenario (InicioEscenario): no trae regiones; la mitad que
		heredado = roundi(float(previo.get("senadores", 0)) * float(no_renovados) / float(maxi(1, total_senadores)))  # no se vota conserva su parte
	heredado = clampi(heredado, 0, no_renovados)  # nunca más que la mitad que no se vota (una bancada mayor que el Senado de la época)
	var por_region := {}
	var dip := 0
	var sen := 0
	var pdip := 0
	var psen := 0
	var hay_pacto := false
	for f in filas:
		var id := String(f["id"])
		if not dip_cfg.has(id):
			continue
		var li: Dictionary = listas.get(id, {})
		var sin_tope := int(dip_cfg[id]) + int(sen_cfg.get(id, 0))  # candidaturas automáticas: nunca limitan
		var cupos := int(li.get("cupos", sin_tope)) if not listas.is_empty() else sin_tope
		var azar := VotoRegional.ruido(semilla, ciclo, int(cfg.get("ronda_arrastre", 0)), id, amp) if amp > 0.0 else 0.0
		var base := base_lista * clampf(float(f["voto"]) / float(cfg.get("base_desde", 1.0)), 0.0, 1.0) if base_lista > 0.0 else 0.0  # sin votos, sin base
		var propia := clampf(base + float(f["voto"]) * arrastre + (azar if float(f["voto"]) > 0.0 else 0.0) + mult_bono * float(li.get("bono", 0.0)), 0.0, 100.0) if cupos > 0 else 0.0
		var aportes: Array = li.get("pacto", [])  # pacto electoral (etapa 4, §EA): votos de los aliados de la lista común
		var lista := propia
		for a in aportes:
			lista += float(a)
		lista = clampf(lista, 0.0, 100.0)
		var votos: Array = [lista]
		for w in rivales:
			votos.append((100.0 - lista) * float(w))
		var dd := _dentro_pacto(dhondt(votos, int(dip_cfg[id]))[0], propia, aportes, cupos)
		var dist := por_distritos(cfg, ciclo, id, propia, cupos, aportes)
		if not dist.is_empty():  # etapa 6 (§EC): D'Hondt en cada uno de los distritos reales de la región
			dd = [0, 0]
			for x in dist:
				dd[0] += int(x["listas"][0])
				dd[1] += int(x["pacto"])
		var renovado := renovadas.has(id)
		var ss := [0, 0]
		if renovado:
			ss = _dentro_pacto(dhondt(votos, int(sen_cfg[id]))[0], propia, aportes, cupos)
		elif prev_reg.has(id):
			ss = [int(prev_reg[id]["senadores"]), 0]
		por_region[id] = {"voto_lista": lista, "diputados": dd[0], "senadores": ss[0], "renovado": renovado}
		if not listas.is_empty():
			por_region[id]["candidatos"] = maxi(0, cupos)
		if not dist.is_empty():
			por_region[id]["distritos"] = dist
		if not aportes.is_empty():
			hay_pacto = true
			por_region[id]["pacto_diputados"] = dd[1]
			por_region[id]["pacto_senadores"] = ss[1]
		dip += dd[0]
		sen += ss[0]
		pdip += dd[1]
		psen += ss[1]
	if prev_reg.is_empty():
		sen += heredado  # primera elección: la mitad que no se vota se reparte según la afiliación (escaños de 2021)
	var res := {"diputados": dip, "senadores": sen, "por_region": por_region, "grupo": grupo, "heredado": heredado if prev_reg.is_empty() else 0}
	if hay_pacto:  # solo con pacto (§EA): sin él, el resultado es el mismo de antes y las huellas de oro no cambian
		res["pacto_diputados"] = pdip
		res["pacto_senadores"] = psen
	return res


static func _dentro_pacto(escanos_lista: int, propia: float, aportes: Array, cupos: int) -> Array:
	## Reparto dentro de la lista común: D'Hondt entre tu partido y cada aliado del pacto según su aporte de votos
	## (Ley 18.700: dentro de la lista, entre partidos). Devuelve [tuyos (a lo más tus candidatos), de los aliados].
	if aportes.is_empty():
		return [mini(escanos_lista, cupos), 0]
	var partes: Array = [propia]
	partes.append_array(aportes)
	var r := dhondt(partes, escanos_lista)
	var aliados := 0
	for i in range(1, r.size()):
		aliados += r[i]
	return [mini(r[0], cupos), aliados]


static func con_distritos(ce: Dictionary, catalogo: Dictionary) -> Dictionary:
	## congreso_electo con la fila distritos_electorales de leyes.json (etapa 6, §EC); igual que ce si no existe o está inactiva.
	var de: Dictionary = catalogo.get("distritos_electorales", {})
	if de.is_empty() or not bool(de.get("activo", false)):
		return ce
	var r := ce.duplicate()
	r["distritos_electorales"] = de
	return r


static func distritos_de(cfg: Dictionary, region: String) -> Array:
	## Distritos reales de la región (leyes.json › distritos_electorales), en orden de número; [] si no hay datos por distrito.
	var r: Array = []
	for x in cfg.get("distritos_electorales", {}).get("distritos", []):
		if String(x["region"]) == region:
			r.append(x)
	return r


static func ruido_distrito(numero: int, ciclo: int, puntos: float) -> float:
	## Desvío ILUSTRATIVO del voto del distrito respecto del regional: determinista (solo depende del distrito y del ciclo; no usa el azar de la partida).
	var g := RandomNumberGenerator.new()
	g.seed = hash("distrito_%d_ciclo_%d" % [numero, ciclo])
	return g.randf_range(-puntos, puntos)


static func por_distritos(cfg: Dictionary, ciclo: int, region: String, voto_region: float, cupos: int, aportes: Array = []) -> Array:
	## Reparto de los diputados de la región distrito por distrito. Voto del distrito = voto regional + ruido centrado (el promedio ponderado
	## por escaños sigue siendo el regional). Las candidaturas de la región se reparten entre distritos por D'Hondt sobre el tope real de cada
	## uno (escaños + 1) y la lista no gana más escaños que candidatos en el distrito. Devuelve [{id, numero, escanos, voto_lista, candidatos,
	## listas: [tuyos, A, B, C], pacto}]; [] si no hay datos por distrito (reparto regional de la etapa 1). Con pacto (§EA), la lista común suma los
	## aportes de los aliados y sus escaños se reparten dentro del pacto en cada distrito (_dentro_pacto); los de los aliados quedan en `pacto`.
	var ds := distritos_de(cfg, region)
	if ds.is_empty():
		return []
	var clave := "escanos_2029" if cfg.has("diputados_por_region_2029") and ciclo >= int(cfg.get("ciclo_redistribucion", 2)) else "escanos"
	var puntos := float(cfg["distritos_electorales"].get("ruido_puntos", 0.0))
	var rivales: Array = cfg["reparto_rivales"]
	var ruidos: Array = []
	var topes: Array = []
	var media := 0.0
	var total := 0
	for x in ds:
		var n := int(x[clave])
		ruidos.append(ruido_distrito(int(x["numero"]), ciclo, puntos))
		topes.append(n + 1)
		media += float(ruidos[-1]) * float(n)
		total += n
	media /= float(maxi(1, total))
	var cand := dhondt(topes, mini(maxi(0, cupos), _suma(topes)))
	var r: Array = []
	for i in ds.size():
		var n := int(ds[i][clave])
		var desvio := float(ruidos[i]) - media
		var v := clampf(voto_region + desvio, 0.0, 100.0) if voto_region > 0.0 else 0.0
		var lista := v
		for a in aportes:
			lista += float(a)
		lista = clampf(lista, 0.0, 100.0)
		var votos: Array = [lista]
		for w in rivales:
			votos.append((100.0 - lista) * float(w))
		var reparto: Array = Array(dhondt(votos, n))
		var dd := _dentro_pacto(int(reparto[0]), v, aportes, int(cand[i]))
		if int(reparto[0]) != int(dd[0]):  # aliados del pacto o menos candidatos que escaños: el resto, por D'Hondt entre los rivales
			reparto = [int(dd[0])]
			reparto.append_array(dhondt(rivales, n - int(dd[0]) - int(dd[1])))
		r.append({"id": String(ds[i]["id"]), "numero": int(ds[i]["numero"]), "escanos": n, "voto_lista": v, "candidatos": int(cand[i]), "listas": reparto, "pacto": int(dd[1])})
	return r


static func _suma(a: Array) -> int:
	var s := 0
	for x in a:
		s += int(x)
	return s
