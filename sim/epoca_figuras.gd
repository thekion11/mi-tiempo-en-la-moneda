class_name EpocaFiguras
extends RefCounted
## Figuras de las épocas (docs/EPOCAS.md «Figuras»; dueño, 22-dic-2026: «la idea es tambien poder ser cualquier politico ya fallecido»).
## «Jugar como…» ya no es solo el gobernante: en cada gobierno de data/epocas/ se puede encarnar a un candidato que perdió, un ministro, un
## parlamentario, un alcalde, un dirigente de partido u otra figura política de la época, fallecida el 2021-12-22 o antes. La lista curada
## (tools/epocas_figuras.json, con fechas y fuente por persona) la revisa y copia tools/importar_epocas.py a data/epocas/figuras.json, que se
## lee aquí con la caché de Epoca (fuera de Datos.cargar_todo y de la huella).
## La figura entra a la partida como el modo «Jugar como» (EscenarioModos), con campos autocontenidos en la COPIA del escenario, así el
## replay, la instantánea y la pantalla final no leen data/epocas:
## - empieza en la campaña de ese gobierno (sin `inicio` ni `bancada_propia`): el camino del juego es campaña -> presidencia;
## - `jugador` = {partido: el bando de la figura en el escenario, nombre, cargo (quién era al empezar), resena (una o dos frases)};
## - `rival` = el gobernante real, si llegó por elección (figuras.json › rival_si_llego), su nombre es utilizable y es de otro bando:
##   le ganas a quien ganó en la historia real. Sin esas tres cosas, no hay rival real (la elección sigue siendo tu voto contra el umbral).
## Determinista: sin azar ni reloj.

const ARCHIVO := "figuras"
const CLAVE := "figuras"  # en el diccionario de modos que reciben HojaInicio y ListaFiguras (EpocaModos.info + esto)
const MODO := "figura"  # filtro «modo» de los logros de escenario (LogrosEscenario): un `jugador` con `cargo`


static func todo() -> Dictionary:
	## data/epocas/figuras.json ({} si falta o está dañado).
	return Epoca._leer(ARCHIVO)


static func tipos() -> Array:
	## [[id, etiqueta]] en el orden en que se agrupan en la interfaz.
	return todo().get("tipos", [])


static func de_gobierno(gob_id: String) -> Array:
	## Figuras jugables en el gobierno `gob_id`, agrupadas por tipo (orden de tipos) y, dentro, en el orden del archivo:
	## [{figura, nombre, nacimiento, fallecimiento, resena, fuente, bando, tipo, cargo}].
	var por_tipo := {}
	for f in todo().get("figuras", []):
		for j in (f as Dictionary).get("jugable", []):
			if String(j.get("gobierno", "")) == gob_id:
				var t := String(j.get("tipo", ""))
				if not por_tipo.has(t):
					por_tipo[t] = []
				(por_tipo[t] as Array).append({"figura": String(f["id"]), "nombre": String(f["nombre"]), "nacimiento": f.get("nacimiento"),
					"fallecimiento": String(f.get("fallecimiento", "")), "resena": String(f.get("resena", "")), "fuente": String(f.get("fuente", "")),
					"bando": String(j["bando"]), "tipo": t, "cargo": String(j.get("cargo", ""))})
	var out: Array = []
	for t in tipos():
		out.append_array(por_tipo.get(String(t[0]), []))
	return out


static func partido_de(esc: Dictionary, bando: String) -> String:
	## Id, dentro del escenario de Epoca.a_escenario, del bando `bando` del paquete ("" si no quedó en el escenario).
	var id := Epoca._id(Epoca.PREFIJO + bando, {}, Epoca.indice().get("escenario", {}))
	for p in (esc.get("partidos", {}) as Dictionary).get("agregar", []):
		if String(p.get("id", "")) == id:
			return id
	return ""


static func opciones(datos: Dictionary, epoca: Dictionary, gob_id: String, esc: Dictionary) -> Array:
	## Lo que ofrece «Jugar como…» en el gobierno: cada figura de de_gobierno cuyo bando está en el escenario `esc`, con `partido` y
	## `partido_nombre` del escenario y, si corresponde, `rival` ({nombre, partido, estilo?}; ver la cabecera).
	var g := Epoca.gobierno(epoca, gob_id)
	if g.is_empty():
		return []
	var r := Escenario.reglas(datos)
	var gob: Dictionary = g.get("gobernante", {})
	var pid_gob := EpocaModos.partido_gobernante(esc, g)
	var rival := {}
	if bool(gob.get("real", false)) and pid_gob != "" and String(g.get("como_llego", "")) in todo().get("rival_si_llego", []):
		rival = {"nombre": Epoca._texto(String(gob["nombre"]), int(r.get("max_alias", 0)), r), "partido": pid_gob}
		var pr: Variant = (g.get("rival_historico", {}) as Dictionary).get("presidente_real")
		var est := EpocaModos.sin_notas(String((pr as Dictionary).get("estilo", ""))) if pr is Dictionary and bool((pr as Dictionary).get("real", false)) else ""
		if est != "":
			rival["estilo"] = Epoca._texto(est, int(r.get("max_texto_evento", 0)), r)
	var out: Array = []
	for f in de_gobierno(gob_id):
		var pid := partido_de(esc, String(f["bando"]))
		if pid == "":
			continue
		var o: Dictionary = (f as Dictionary).duplicate()
		o["partido"] = pid
		o["partido_nombre"] = EpocaModos._nombre_partido(esc, pid)
		o["nombre"] = Epoca._texto(String(f["nombre"]), int(r.get("max_alias", 0)), r)
		o["cargo"] = Epoca._texto(String(f["cargo"]), int(r.get("max_cargo_jugador", 0)), r)
		o["resena"] = Epoca._texto(String(f["resena"]), int(r.get("max_resena_jugador", 0)), r)
		if not rival.is_empty() and String(rival["partido"]) != pid:
			o["rival"] = rival
		out.append(o)
	return out


static func con_figura(esc: Dictionary, op: Dictionary) -> Dictionary:
	## Copia del escenario para jugar como la figura `op` (una de opciones): desde la campaña, con `jugador` y, si lo trae, `rival`.
	var c := esc.duplicate(true)
	c.erase("inicio")
	c.erase("bancada_propia")  # solo sirve al empezar en el gobierno
	c[EscenarioModos.JUGADOR] = {"partido": String(op["partido"]), "nombre": String(op["nombre"]), "cargo": String(op["cargo"]),
		"resena": String(op["resena"])}
	c.erase(EscenarioModos.RIVAL)
	if op.get("rival") is Dictionary:
		c[EscenarioModos.RIVAL] = (op["rival"] as Dictionary).duplicate()
	return c


static func por_epoca() -> Array:
	## Para la vista «Personajes»: [{epoca: {id, titulo}, figuras: [{figura, nombre, nacimiento, fallecimiento, resena, fuente,
	## jugable: [{gobierno, gobernante, desde, cargo, tipo, bando}]}]}] en el orden del índice; cada figura en la época de su primer gobierno.
	var gob_epoca := {}
	var gob_info := {}
	for e in Epoca.indice().get("epocas", []):
		for x in e.get("gobiernos", []):
			gob_epoca[String(x["id"])] = String(e["id"])
			gob_info[String(x["id"])] = x
	var grupos := {}
	for f in todo().get("figuras", []):
		var js: Array = []
		for j in (f as Dictionary).get("jugable", []):
			var gid := String(j.get("gobierno", ""))
			if gob_info.has(gid):
				js.append({"gobierno": gid, "gobernante": String(gob_info[gid].get("gobernante", "")), "desde": String(gob_info[gid].get("desde", "")),
					"cargo": String(j.get("cargo", "")), "tipo": String(j.get("tipo", "")), "bando": String(j.get("bando", ""))})
		if js.is_empty():
			continue
		var ep := String(gob_epoca[String(js[0]["gobierno"])])
		if not grupos.has(ep):
			grupos[ep] = []
		(grupos[ep] as Array).append({"figura": String(f["id"]), "nombre": String(f["nombre"]), "nacimiento": f.get("nacimiento"),
			"fallecimiento": String(f.get("fallecimiento", "")), "resena": String(f.get("resena", "")), "fuente": String(f.get("fuente", "")), "jugable": js})
	var out: Array = []
	for e in Epoca.indice().get("epocas", []):
		if grupos.has(String(e["id"])):
			out.append({"epoca": {"id": String(e["id"]), "titulo": String(e.get("titulo", ""))}, "figuras": grupos[String(e["id"])]})
	return out


static func vida(f: Dictionary) -> String:
	## «1908-1973» (los años de nacimiento y muerte; «?» si no se sabe cuándo nació).
	var n: Variant = f.get("nacimiento")
	return "%s-%s" % [String(n).left(4) if n is String and String(n) != "" else "?", String(f.get("fallecimiento", "")).left(4)]
