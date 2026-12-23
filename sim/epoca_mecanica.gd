class_name EpocaMecanica
extends RefCounted
## Mecánica propia de la época para Epoca.a_escenario (ronda 2, área épocas; docs/EPOCAS.md › «Mecánicas de época»). Contenido curado en
## tools/epocas_mecanicas.json, que tools/importar_epocas.py copia a indice.json › escenario.propias.mecanicas:
##   {"mecanicas": [{"gobiernos": [ids], "medidor": {… como EscenarioMedidor, con «desde_fecha», «hasta_fecha» y «votacion.fecha»
##                   en vez de semanas …}, "economia": {"inflacion": {"inicial", "media", "max"}}}]}
## Arma el campo «medidor» del escenario (sim/escenario_medidor.gd): las fechas pasan a semanas del mandato con la regla de los hechos
## (EpocaLegitimidad._semana: comprimidas si el gobierno duró más que el mandato del juego); de `decisiones` quedan solo los eventos que el
## escenario trae con opciones (y a lo más un delta por opción), y el texto de cada opción que mueve el medidor dice cuánto
## («(Polarización −8)»), para que el jugador vea el juego de la época. `economia` se suma a la economía del escenario (la inflación sin tope
## de la Unidad Popular necesita un techo mayor que el de hoy). Determinista: sin azar ni reloj.

const MENOS := "−"


static func aplicar(datos: Dictionary, g: Dictionary, cfg: Dictionary, r: Dictionary, esc: Dictionary) -> void:
	## Agrega a `esc` el medidor del gobierno `g` (si la colección trae uno) y ajusta sus eventos y su economía.
	var lista: Array = (cfg.get("propias", {}) as Dictionary).get("mecanicas", []) if cfg.get("propias") is Dictionary else []
	var x: Dictionary = {}
	for m in lista:
		if String(g.get("id", "")) in (m.get("gobiernos", []) as Array):
			x = m
			break
	if x.is_empty():
		return
	var c: Dictionary = (x["medidor"] as Dictionary).duplicate(true)
	var ce: Dictionary = cfg.get("eventos", {})
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	var dur := int(h["duracion_mandato_dias"])
	var dpt := int(h["dias_por_turno"])
	var d0 := EpocaEventos._dias(String(g["desde"]), ce)
	var dur_gob := EpocaEventos._dias(String(g["hasta"]), ce) - d0
	var ultima := dur / maxi(1, dpt) + 1
	c["desde"] = _semana(c.get("desde_fecha"), d0, dur_gob, dur, dpt, ce, 1)
	c["hasta"] = maxi(int(c["desde"]), _semana(c.get("hasta_fecha"), d0, dur_gob, dur, dpt, ce, ultima))
	c.erase("desde_fecha")
	c.erase("hasta_fecha")
	if c.get("votacion") is Dictionary:
		var v: Dictionary = c["votacion"]
		v["semana"] = _semana(v.get("fecha"), d0, dur_gob, dur, dpt, ce, ultima)
		v.erase("fecha")
	if c.get("lectura") is Dictionary:  # integración R2: en un mandato real corto (Fernández Albano, 1910) la lectura cabe en sus semanas
		c["lectura"]["cada"] = clampi(int(c["lectura"].get("cada", 1)), 1, ultima)
	var evs: Array = esc.get("eventos", [])
	var pos := {}
	for i in range(evs.size()):
		pos[String(evs[i].get("id", ""))] = i
	var decs: Array = []
	for dx in c.get("decisiones", []):
		var i: int = pos.get(String(dx["evento"]), -1)
		if i < 0 or not (evs[i].get("opciones") is Array):
			continue
		var ev: Dictionary = (evs[i] as Dictionary).duplicate(true)
		var n := mini((dx["deltas"] as Array).size(), (ev["opciones"] as Array).size())
		decs.append({"evento": String(dx["evento"]), "deltas": (dx["deltas"] as Array).slice(0, n)})
		for k in range(n):
			var dv := float(dx["deltas"][k])
			if dv != 0.0:
				var cifra := str(int(absf(dv))) if absf(dv) == floorf(absf(dv)) else String.num(absf(dv), 1).replace(".", ",")
				var cola := " (%s %s%s)" % [String(c.get("rotulo", "")), "+" if dv > 0.0 else MENOS, cifra]
				var t := String(ev["opciones"][k]["texto"])
				ev["opciones"][k]["texto"] = Epoca._texto(t, int(r.get("max_opcion_evento", 0)) - cola.length(), r) + cola
		evs[i] = ev
	c["decisiones"] = decs
	esc[EscenarioMedidor.CAMPO] = c
	if x.get("economia") is Dictionary:
		var eco: Dictionary = esc.get(EscenarioEconomia.CAMPO, {})
		var inds: Dictionary = eco.get("indicadores", {})
		for id in (x["economia"] as Dictionary).keys():
			var ind: Dictionary = inds.get(id, {})
			ind.merge(x["economia"][id], true)
			inds[id] = ind
		eco["indicadores"] = inds
		esc[EscenarioEconomia.CAMPO] = eco


static func _semana(fecha: Variant, d0: int, dur_gob: int, dur: int, dpt: int, ce: Dictionary, defecto: int) -> int:
	## Semana del mandato de una fecha real (la de `defecto` si no trae fecha), como EpocaLegitimidad._semana.
	if not (fecha is String) or String(fecha) == "":
		return defecto
	var off := maxi(0, EpocaEventos._dias(String(fecha), ce) - d0)
	return EpocaLegitimidad._semana(off, maxi(dur_gob, 1), dur, dpt)
