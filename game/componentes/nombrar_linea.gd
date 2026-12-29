class_name NombrarLinea
extends RefCounted
## Los nombres sugeridos para las estaciones de una línea propia (los que se ven en gris y se usan si no se escribe otro).


static func sugeridos(p: PantallaLinea) -> Array[String]:
	## Nombre sugerido por estación: el de la existente si combina y, si no, el de un lugar cercano. Ninguno se repite en la línea, con
	## lo que ya escribió el jugador, ni con una estación real o de otra línea suya con la que no combina.
	var primera := 0 if p.linea == "" else 1
	var combina := {}
	for i in p.mapa.combina:
		if String(p.mapa.combina[i]) != "":
			combina[int(i) - primera] = String(p.mapa.combina[i])
	var ajenas := {}
	for e in UrbanoBase.datos().get("estaciones", []):
		ajenas[NombresEstacion.en_letrero(String(e["n"])).to_lower()] = true
	var usados := {}
	for ln in p.l.propias():
		for parte in [ln] + (ln.get("ampliaciones", []) as Array):
			for x in parte["nombres_estaciones"]:
				(usados if String(ln["id"]) == p.linea else ajenas)[String(x).to_lower()] = true
	var pos := LineasLibres._pares(p.mapa.est)
	for k in range(pos.size()):
		usados[p.nombre_propio(k).to_lower()] = true
	var sug: Array[String] = []
	for k in range(pos.size()):
		var opciones := NombresEstacion.candidatos(pos[k])
		if combina.has(k):
			opciones.assign([combina[k]])
		var este := ""
		for o in opciones:  # el primero que nadie usa, en vez de numerar el más cercano
			var corto := NombresEstacion.en_letrero(o)
			if este == "" and not usados.has(corto.to_lower()) and (combina.has(k) or not ajenas.has(corto.to_lower())):
				este = corto
		var n := k + 1 if opciones.is_empty() else 2
		while este == "":
			var x := Idioma.t("Estación %d") % n if opciones.is_empty() else "%s %d" % [NombresEstacion.en_letrero(opciones[0], 23), n]
			if not usados.has(x.to_lower()) and not ajenas.has(x.to_lower()):
				este = x
			n += 1
		sug.append(este)
		if p.nombre_propio(k) == "":  # la que ya tiene nombre no gasta su sugerencia
			usados[este.to_lower()] = true
	return sug
