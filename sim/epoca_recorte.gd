class_name EpocaRecorte
extends RefCounted
## Bandos de un gobierno de época que no caben en el máximo de partidos del escenario (Epoca.a_escenario). Sale de sim/epoca.gd para que
## ese archivo quede bajo el tope de líneas. Sin azar.


static func recortar(bandos: Array, cam: Array, sen: Array, maximo: int, cfg: Dictionary) -> Array:
	## Con más bandos que el máximo de partidos se quedan los de más peso en la Cámara (empates por orden) y el resto se une en «Otros
	## bandos» (pesos sumados, ideología promedio ponderada). Devuelve [bandos, cam, sen] en el orden original.
	if maximo <= 0 or bandos.size() <= maximo:
		return [bandos, cam, sen]
	var orden: Array = range(bandos.size())
	orden.sort_custom(func(a: int, b: int) -> bool: return float(cam[a]) > float(cam[b]) or (float(cam[a]) == float(cam[b]) and a < b))
	var quedan := {}
	for k in range(maximo - 1):
		quedan[int(orden[k])] = true
	var nb: Array = []
	var nc: Array = []
	var ns: Array = []
	var otros: Dictionary = (cfg.get("otros", {}) as Dictionary).duplicate(true)
	var sueltos: Array = []
	var oc := 0.0
	var os := 0.0
	for i in range(bandos.size()):
		if quedan.has(i):
			nb.append(bandos[i])
			nc.append(cam[i])
			ns.append(sen[i])
		else:
			sueltos.append(i)
			oc += float(cam[i])
			os += float(sen[i])
	var eco := 0.0
	var inst := 0.0
	for i in sueltos:
		var peso := float(cam[i]) if oc > 0.0 else 1.0  # ponderada por la Cámara; sin peso, promedio simple
		eco += float(bandos[i]["ideologia"].get("eco", 0.0)) * peso
		inst += float(bandos[i]["ideologia"].get("inst", 0.0)) * peso
	var div := oc if oc > 0.0 else float(sueltos.size())
	otros["ideologia"] = {"eco": eco / div, "inst": inst / div}
	otros["lider"] = null
	nb.append(otros)
	nc.append(oc)
	ns.append(os)
	return [nb, nc, ns]
