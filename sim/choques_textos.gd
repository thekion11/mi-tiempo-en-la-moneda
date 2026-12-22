class_name ChoquesTextos
extends RefCounted
## Textos y avisos de los choques entre ministros (ChoquesMinistros): título, descripción, la línea de cada uno y las cinco cartas de
## respuesta, desde data/lineas_personajes.json › choques. El aviso lleva «choque» con lo que la escena necesita para dibujar sus caras
## (id, nombre, cargo, partido, rol, ánimo y línea de cada uno). Solo texto y presentación: no cambia la partida. La elección de cada línea
## es determinista (Huella.fnv32 de la semilla, la semana y la clave).

const _NADA := {}


static func _l(es: bool = false) -> Dictionary:
	## `es`: del original en español (el título que entra al estado, MotorRedes.foto, no cambia con el idioma).
	return (FichasPersonajes.lineas_es() if es else FichasPersonajes.lineas()).get("choques", _NADA)


static func _elegir(m: MotorTurno, lista: Variant, clave: String) -> String:
	if not lista is Array or (lista as Array).is_empty():
		return ""
	return String(lista[Huella.fnv32("%d:%d:%s" % [m.estado.semilla, m.eventos.semana_abs(), clave]) % (lista as Array).size()])


static func _llenar(t: String, v: Dictionary) -> String:
	for k in v:
		t = t.replace("{%s}" % String(k), String(v[k]))
	return t


static func sigla(m: MotorTurno, pid: String) -> String:
	## Sigla del partido (aliado de la coalición o tu propio partido); "" si es independiente o no se conoce.
	if pid == "" or pid == "independiente":
		return ""
	if m.coalicion.partidos.has(pid):
		return String(m.coalicion.partidos[pid].get("sigla", pid))
	return String(m.estado.partido.get("sigla", "")) if bool(m.estado.coalicion.get(pid, _NADA).get("propio", false)) else ""


static func lado(m: MotorTurno, ch: ChoquesMinistros, id: String, slot: String, linea: String) -> Dictionary:
	## Lo que la escena muestra de un ministro: {id, nombre, cargo, partido, rol, animo, linea}.
	var f := m.mod.profundidad.ficha(id)
	return {"id": id, "nombre": String(f.get("nombre", m.catalogo_ministros.get(id, _NADA).get("alias", id))),
		"cargo": String(m.catalogo_ministros.get(slot, _NADA).get("cartera", f.get("cargo", ""))), "partido": sigla(m, ch.partido_de(id)),
		"rol": LineasPersonajes.rol_de(f), "animo": "molesto", "linea": linea}


static func evento(m: MotorTurno, ch: ChoquesMinistros, p: Dictionary) -> Dictionary:
	## Aviso con decisión del choque abierto `p` (ChoquesMinistros.pendiente()).
	var l := _l()
	var t: Dictionary = l.get("tipos", _NADA).get(String(p["tipo"]), _NADA)
	var izq := lado(m, ch, String(p["a"]), String(p["slot_a"]), _elegir(m, t.get("linea_a"), "chq_a"))
	var der := lado(m, ch, String(p["b"]), String(p["slot_b"]), _elegir(m, t.get("linea_b"), "chq_b"))
	var v := {"a": izq["nombre"], "b": der["nombre"], "cargo_a": izq["cargo"], "cargo_b": der["cargo"]}
	var duro := bool(p["duro"])
	var nota := String(l.get("leve", ""))
	if duro:
		nota = String(l.get("duro_partidos" if ch.distintos(String(p["a"]), String(p["b"])) else "duro", ""))
	var desc := _llenar(_elegir(m, t.get("descripcion"), "chq_d"), v)
	var ops: Array = []
	var txt: Dictionary = l.get("opciones", _NADA)
	for o in ChoquesMinistros.OPCIONES:
		var clave := "respaldar" if String(o).begins_with("respaldar") else String(o)
		var nom := String(izq["nombre"]) if o == "respaldar_a" else String(der["nombre"])
		ops.append({"texto": String(txt.get(clave, clave)).replace("{nombre}", nom), "efectos": ch.efectos_opcion(String(o), duro)})
	var t_es: Dictionary = _l(true).get("tipos", _NADA).get(String(p["tipo"]), _NADA)
	return {"id": String(p["id"]), "titulo": _llenar(_elegir(m, t.get("titulo"), "chq_t"), v), "titulo_es": _llenar(_elegir(m, t_es.get("titulo"), "chq_t"), v), "descripcion": desc,
		"hora": "10:00", "votacion": null, "efectos": [], "menor": false, "opciones": ops,
		"choque": {"tipo": String(p["tipo"]), "duro": duro, "a": izq, "b": der, "nota": nota}}


static func portazo(m: MotorTurno, id: String, slot: String, ren: Dictionary) -> Dictionary:
	## Aviso: el ministro que perdió un choque duro renuncia.
	var t: Dictionary = _l().get("portazo", _NADA)
	var v := {"nombre": String(ren.get("ministro", id)), "cargo": String(m.catalogo_ministros.get(slot, _NADA).get("cartera", ""))}
	return {"id": "chq_portazo_%s_%d" % [id, m.eventos.semana_abs()], "titulo": _llenar(String(t.get("titulo", "")), v),
		"titulo_es": _llenar(String(_l(true).get("portazo", _NADA).get("titulo", "")), v),
		"descripcion": _llenar(String(t.get("descripcion", "")), v), "hora": "19:00", "votacion": null, "efectos": [], "menor": false}


static func sacados(m: MotorTurno, p: Dictionary, na: String, nb: String) -> Dictionary:
	## Aviso: sacaste a los dos del gabinete.
	var t: Dictionary = _l().get("sacados", _NADA)
	var v := {"a": na, "b": nb, "cargo_a": String(m.catalogo_ministros.get(String(p["slot_a"]), _NADA).get("cartera", "")),
		"cargo_b": String(m.catalogo_ministros.get(String(p["slot_b"]), _NADA).get("cartera", ""))}
	return {"id": "chq_sacados_%d" % m.eventos.semana_abs(), "titulo": _llenar(String(t.get("titulo", "")), v),
		"titulo_es": _llenar(String(_l(true).get("sacados", _NADA).get("titulo", "")), v),
		"descripcion": _llenar(String(t.get("descripcion", "")), v), "hora": "19:00", "votacion": null, "efectos": [], "menor": false}
