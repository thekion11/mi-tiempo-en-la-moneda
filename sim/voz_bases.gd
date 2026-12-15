class_name VozBases
extends RefCounted
## Relación de partida de las autoridades regionales (VozRegional.bases), con las lecturas comunes (sección relacion de
## leyes.json › regiones_voz y ejes de tu partido) hechas una vez por pase en vez de una vez por autoridad. Mismo resultado que
## VozRegional._base_de para cada puesto.


static func calcular(v: VozRegional, s: Dictionary) -> PackedFloat64Array:
	## Relación de partida de los gobernadores en ejercicio y luego de los alcaldes (ver VozRegional.bases).
	var n := v.ids.size()
	var na := v.na
	var res := PackedFloat64Array()
	res.resize((1 + na) * n)
	var e := v.m.estado
	var r: Dictionary = v.cfg()["relacion"]
	var rb := float(r["base"])
	var dmax := float(r["distancia_max"])
	var ak := float(r["afinidad_k"])
	var ral := float(r["aliado"])
	var pe := float(e.partido.get("eje_eco", 0.0))
	var pin := float(e.partido.get("eje_inst", 0.0))
	var gi: Array = s["gi"]
	for x in range((1 + na) * n):
		var es_gob := x < n
		var j := 2 * x + int(gi[x]) if es_gob else x - n
		var pid := v.g_pid[j] if es_gob else v.a_pid[j]
		if pid == "":
			res[x] = rb
			continue
		var de := (v.g_eco[j] if es_gob else v.a_eco[j]) - pe
		var di := (v.g_inst[j] if es_gob else v.a_inst[j]) - pin
		var af := 1.0 - clampf(sqrt(de * de + di * di) / dmax, 0.0, 1.0)
		res[x] = clampf(rb + ak * (af - 0.5) * 2.0 + (ral if v.aliado(pid) else 0.0), 0.0, 100.0)
	return res
