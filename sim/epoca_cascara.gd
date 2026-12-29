class_name EpocaCascara
extends RefCounted
## Motor de épocas: la cáscara de la época (R2-epocas_cascara, 23-dic-2026; docs/EPOCAS.md › Cáscara de época). Con la copia curada de
## indice.json › escenario.cascara (tools/epocas_cascara.json, con fuentes), arma para un gobierno los campos autocontenidos del escenario:
## - «cascara» (sim/escenario_cascara.gd): los cargos del gabinete que existían al empezar el gobierno con su nombre de época (el último de
##   «nombres» cuyo «desde» no pasa del año; cartera vacía = no existía) y, para los que no, el primero de «si_falta» que sí (o Interior);
##   las regiones fuera del territorio; los sistemas de hoy que se ocultan; y los personajes del elenco cuya institución no existía (y la
##   oposición parlamentaria si no hay Congreso). Nada si el gobierno es el de hoy (todo existe con su nombre de hoy).
## - «calendario.fin_mandato»: el fin real del gobierno, con un mínimo de semanas y, si trae un final histórico evitable, su fin
##   constitucional (si el jugador lo evita, el gobierno sigue).
## - «finales» (sim/escenario_finales.gd): la fecha histórica pasa a la semana del mandato que la contiene.
## Sin azar ni reloj.


static func _vigente(c: Dictionary, anio: int) -> bool:
	## ¿Existe en `anio`? Con «tramos» ([desde, hasta]; hasta null = sigue), dentro de alguno; si no, desde ≤ año (tools/epocas_cascara.py).
	if c.get("tramos") is Array:
		for t in c["tramos"]:
			if int(t[0]) <= anio and (t[1] == null or anio <= int(t[1])):
				return true
		return false
	return int(c.get("desde", 0)) <= anio


static func _nombre(c: Dictionary, anio: int) -> Dictionary:
	## El nombre del cargo vigente en `anio` ({} si el cargo no existía).
	var out := {}
	for n in c.get("nombres", []):
		if int(n["desde"]) <= anio:
			out = n
	return out if Escenario._s(out.get("cartera")) != "" else {}


static func ausentes(datos: Dictionary, cfg: Dictionary, anio: int) -> Array:
	## Cargos del juego que no existían al empezar un gobierno de `anio`, en el orden de data/ministros.json.
	var mins: Dictionary = (cfg.get("cascara", {}) as Dictionary).get("ministerios", {})
	var out: Array = []
	for s in EscenarioCascara._slots(datos).keys():
		if mins.has(s) and _nombre(mins[s], anio).is_empty():
			out.append(String(s))
	return out


static func eventos_fuera(datos: Dictionary, cfg: Dictionary, anio: int) -> Array:
	## Eventos del juego de un ministro cuyo cargo no existía («evt_min_educacion» antes de 1927): salen del catálogo con quitar_eventos.
	var ids := {}
	for ev in datos.get("eventos", []):
		ids[String(ev["id"])] = true
	var out: Array = []
	for s in ausentes(datos, cfg, anio):
		if ids.has("evt_" + String(s)):
			out.append("evt_" + String(s))
	return out


static func campo(datos: Dictionary, cfg: Dictionary, _g: Dictionary, anio: int, sin_congreso: bool) -> Dictionary:
	## El campo «cascara» del gobierno `g` que empieza en `anio` ({} si no cambia nada).
	var cc: Dictionary = cfg.get("cascara", {})
	if cc.is_empty():
		return {}
	var out := {}
	var mins: Dictionary = cc.get("ministerios", {})
	var lista: Array = []
	var absorbe := {}
	var igual := true
	var hoy := {}
	for m in datos.get("ministros", []):
		if not hoy.has(String(m["ministerio"])):
			hoy[String(m["ministerio"])] = String(m.get("cartera", ""))
	for s in hoy.keys():
		var n := _nombre(mins.get(s, {}), anio) if mins.has(s) else {"cartera": hoy[s], "corto": ""}
		if n.is_empty():
			igual = false
			var dest := "min_interior"
			for x in (mins[s] as Dictionary).get("si_falta", []):
				if not _nombre(mins.get(x, {}), anio).is_empty():
					dest = String(x)
					break
			absorbe[s] = dest
		else:
			igual = igual and String(n["cartera"]) == String(hoy[s])
			var item := {"id": String(s)}
			if String(n["cartera"]) != String(hoy[s]):  # con el nombre de hoy no hace falta escribirlo (escenario más liviano)
				item["cartera"] = String(n["cartera"])
				item["corto"] = String(n.get("corto", ""))
			lista.append(item)
	if not igual:
		out["ministerios"] = lista
		if not absorbe.is_empty():
			out["absorbe"] = absorbe
	var fuera: Array = []
	for reg in datos.get("regiones", []):
		var c: Variant = (cc.get("regiones", {}) as Dictionary).get(String(reg["id"]))
		if c is Dictionary and not _vigente(c, anio):
			fuera.append(String(reg["id"]))
	if not fuera.is_empty():
		out["regiones_fuera"] = fuera
	var ocultar: Array = []
	for k in EscenarioCascara.OCULTABLES:
		var c: Variant = (cc.get("sistemas", {}) as Dictionary).get(k)
		if c is Dictionary and not _vigente(c, anio):
			ocultar.append(k)
	if not ocultar.is_empty():
		out["ocultar"] = ocultar
	var quitar: Array = []
	var el: Variant = datos.get("elenco_ampliado", {})
	for p in ((el as Dictionary).get("personajes", []) if el is Dictionary else []):
		var c: Variant = (cc.get("elenco", {}) as Dictionary).get(String(p["id"]), (cc.get("elenco_grupos", {}) as Dictionary).get(String(p.get("grupo", ""))))
		if (c is Dictionary and not _vigente(c, anio)) or (sin_congreso and (cc.get("elenco_sin_congreso", []) as Array).has(String(p.get("grupo", "")))):
			quitar.append(String(p["id"]))
	if not quitar.is_empty():
		out["quitar_elenco"] = quitar
	return out


static func calendario(datos: Dictionary, cfg: Dictionary, g: Dictionary, inicio: String) -> Dictionary:
	## El campo «calendario» de un gobierno de época: su inicio y su fin real (al menos min_semanas; con un final histórico evitable,
	## su fin constitucional). Fechas parciales con la misma regla que los hechos (EpocaEventos._dias).
	var cc: Dictionary = cfg.get("cascara", {})
	var d0 := EscenarioCalendario.dias(inicio)
	var fin := EpocaEventos._dias(String(g["hasta"]), cfg.get("eventos", {}))
	for f in (cc.get("finales", {}) as Dictionary).get(String(g["id"]), []):
		if EscenarioCalendario.fecha_valida(f.get("fin_constitucional")):
			fin = maxi(fin, EscenarioCalendario.dias(String(f["fin_constitucional"])))
	if cc.has("min_semanas"):
		fin = maxi(fin, d0 + int(cc["min_semanas"]) * int(datos["leyes"]["hemiciclo"]["dias_por_turno"]))
	return {"inicio_mandato": inicio, "fin_mandato": EscenarioCalendario.iso(fin)}


static func finales(dl: Dictionary, cfg: Dictionary, g: Dictionary, inicio: String, r: Dictionary) -> Array:
	## Los finales históricos del gobierno, con la fecha pasada a la semana del mandato que la contiene (`dl`: datos con el calendario).
	var h: Dictionary = dl["leyes"]["hemiciclo"]
	var dpt := maxi(1, int(h["dias_por_turno"]))
	var semanas := int(h["duracion_mandato_dias"]) / dpt
	var d0 := EscenarioCalendario.dias(inicio)
	var out: Array = []
	for f in ((cfg.get("cascara", {}) as Dictionary).get("finales", {}) as Dictionary).get(String(g["id"]), []):
		var sem := clampi((EscenarioCalendario.dias(String(f["fecha"])) - d0) / dpt + 1, 1, semanas)
		var si: Array = []
		for s in f["si"]:
			si.append({"ind": String(s["ind"]), "bajo": s["bajo"]})
		out.append({"id": String(f["id"]), "semana": sem, "si": si,
			"titulo": Epoca._texto(String(f["titulo"]), int(r.get("max_titulo_evento", 0)), r),
			"texto": Epoca._texto(String(f["texto"]), int(r.get("max_texto_final", 0)), r),
			"evitado": Epoca._texto(String(f["evitado"]), int(r.get("max_texto_final", 0)), r),
			"fuente": Epoca._texto(String(f["fuente"]), int(r.get("max_fuente_evento", 0)), r)})
		for k in ["termina", "al_amanecer"]:  # termina (R25): evitado, el periodo termina ahí; al_amanecer (R1 · E5): se decide antes de los eventos
			if f.get(k) == true:
				out[-1][k] = true
		if f.get("al_elegir") is Array:  # repaso 2 (D-G2/E12): elegir renunciar termina el gobierno con este final
			out[-1]["al_elegir"] = (f["al_elegir"] as Array).map(func(x: Dictionary) -> Dictionary: return {"evento": String(x["evento"]), "opcion": int(x["opcion"])})
	return out.slice(0, int(r.get("max_finales", out.size())))
