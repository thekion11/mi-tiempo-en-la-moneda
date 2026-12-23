class_name EpocaRamas
extends RefCounted
## Ramas de los hechos de una época (ronda 2, área épocas; dueño: las protestas de 1957 y las huelgas reprimidas siguen siendo decisiones
## interactivas). Contenido curado en tools/epocas_ramas.json, que tools/importar_epocas.py copia a indice.json › escenario.propias.ramas:
##   {"ramas": [{"evento": "esc_ev_1957_abril", "opciones": [{texto, efectos, cadena: {evento: "r_…", semanas}}],
##               "siguientes": [{id: "r_…", titulo, descripcion, familia, fuente, historia, opciones: [...]}]}]}
## Para cada rama cuyo evento está en el escenario (un hecho «esc_…» o un evento de la época «esc_g_…»), sus opciones reemplazan a las del
## hecho (más de dos caminos, con fuente) y sus `siguientes` entran como eventos de tipo «cadena» (EscenarioEventos: llegan n semanas
## después de elegir la opción que los pide, no por fecha), con id «esc_r_…»; las «cadena» de las opciones se escriben con ese prefijo. Un
## aviso de memoria nunca recibe ramas (las matanzas no son decisiones). Si las ramas no caben en max_eventos, esa rama se salta entera.
## Determinista: sin azar ni reloj.

const PREFIJO := "esc_r_"


static func aplicar(cfg: Dictionary, evs: Array, r: Dictionary) -> Array:
	## Copia de `evs` con las ramas de cfg › ramas (ver la cabecera).
	var lista: Array = (cfg.get("propias", {}) as Dictionary).get("ramas", []) if cfg.get("propias") is Dictionary else []
	if lista.is_empty():
		return evs
	var out: Array = evs.duplicate()
	var pos := {}
	for i in range(out.size()):
		pos[String(out[i].get("id", ""))] = i
	for x in lista:
		var i: int = pos.get(String(x.get("evento", "")), -1)
		if i < 0 or bool(out[i].get("memoria", false)) or out.size() + (x.get("siguientes", []) as Array).size() > int(r.get("max_eventos", 0)):
			continue
		var ev: Dictionary = (out[i] as Dictionary).duplicate()
		ev["opciones"] = _opciones(x.get("opciones", []), r)
		out[i] = ev
		for sg in x.get("siguientes", []):
			var e := {"id": PREFIJO + String(sg["id"]), "tipo": "cadena", "etapa": "gobierno",
				"titulo": Epoca._texto(String(sg["titulo"]), int(r.get("max_titulo_evento", 0)), r),
				"descripcion": Epoca._texto(String(sg["descripcion"]), int(r.get("max_texto_evento", 0)), r),
				"familia": String(sg.get("familia", ev.get("familia", ""))), "efectos_base": [], "opciones": _opciones(sg.get("opciones", []), r)}
			for k in ["fuente", "historia"]:
				if String(sg.get(k, "")) != "":
					e[k] = Epoca._texto(String(sg[k]), int(r.get("max_fuente_evento" if k == "fuente" else "max_texto_evento", 0)), r)
			out.append(e)
	return out


static func _opciones(ops: Array, r: Dictionary) -> Array:
	var out: Array = []
	for op in ops:
		var o := {"texto": Epoca._texto(String(op["texto"]), int(r.get("max_opcion_evento", 0)), r), "efectos": (op.get("efectos", []) as Array).duplicate(true)}
		if op.get("cadena") is Dictionary:
			o["cadena"] = {"evento": PREFIJO + String(op["cadena"]["evento"]), "semanas": int(op["cadena"]["semanas"])}
		out.append(o)
	return out
