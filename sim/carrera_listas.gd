class_name CarreraListas
extends RefCounted
## Elecciones por listas y con segunda vuelta del modo «Carrera desde cero» (§R15 fase 2). Consejero regional, diputado y senador:
## tu lista (el pacto de tu partido ficticio o una lista de independientes) compite con tres listas rivales y los escaños se reparten
## con el método D'Hondt (EleccionParlamentaria.dhondt); dentro de la lista entran los más votados, y la lista lleva hasta un
## candidato más que escaños (Ley 18.700, art. 4). Distritos y escaños reales (Ley 20.840; senadores por región y mitades que se
## renuevan, como en data/leyes.json › congreso_electo). Gobernador: gana quien supera el 40 %; si nadie, segunda vuelta entre los
## dos primeros (art. 111 de la Constitución). Votos, listas rivales y compañeros de lista, ilustrativos (data › listas, balotaje).


static func distritos(v: CarreraVida, region: String) -> Array:
	## [[número, escaños], …] de los distritos de una región (Ley 20.840).
	return v.cat["distritos"].get(region, [[0, 3]])


static func distrito(v: CarreraVida) -> Array:
	## [número, escaños] del distrito donde vives: el que elegiste al mudarte o, si no, uno fijo para esta semilla y esta región.
	var ds := distritos(v, v.region())
	for d in ds:
		if int(d[0]) == int(v.st["distrito"]):
			return d
	return ds[Huella.fnv32("%d|distrito|%s" % [v.semilla, v.region()]) % ds.size()]


static func concejales(v: CarreraVida) -> int:
	## Concejales de tu comuna (6, 8 o 10 según sus electores, Ley 18.695): comuna ficticia, fija para tu región y tu distrito.
	var k: Dictionary = v.cat["concejo"]
	var op: Array = k["por_region"].get(v.region(), k["opciones"])
	return int(op[Huella.fnv32("%d|concejo|%s|%d" % [v.semilla, v.region(), int(distrito(v)[0])]) % op.size()])


static func escanos(v: CarreraVida, cargo: String) -> int:
	## Escaños en juego en tu territorio: distrito (diputado), región (senador) o circunscripción provincial (consejero).
	match cargo:
		"diputado":
			return int(distrito(v)[1])
		"senador":
			return int(v.cat["senado"]["escanos"].get(v.region(), 2))
		"core":
			return int(v.cat["core_escanos"].get(v.region(), 4))
		"concejal":
			return concejales(v)
	return 1


static func renueva_senado(v: CarreraVida, a: int) -> bool:
	## ¿Tu región elige senadores en la elección presidencial y parlamentaria del año `a` de la carrera? (Mitades alternadas.)
	var cal: Dictionary = v.cat["calendario"]["presidencial"]
	var ciclo := (a - int(cal["desfase"])) / int(cal["cada_anios"])
	return (v.cat["senado"]["grupo_a"] as Array).has(v.region()) == (ciclo % 2 == 0)


static func base_lista(v: CarreraVida) -> float:
	## Votos de partida de tu lista: el pacto de tu partido según su tamaño (y su región fuerte) o una lista de independientes.
	var l: Dictionary = v.cat["listas"]
	var id := String(v.st["partido"])
	if id == "":
		return float(l["lista_independiente"])
	var info := v.info_partido(id)
	if info.is_empty():
		return float(l["base_sin_datos"])
	var b := float(info["escanos_camara"]) / float(l["total_camara"]) * 100.0 * float(l["pacto_factor"])
	if String(info.get("region_fuerte", "")) == v.region():
		b += float(l["bono_region_fuerte"])
	return b + CarreraPartido.bono_lista(v)


static func fuerza(v: CarreraVida, cargo: String, con_ruido: bool) -> float:
	## Tu fuerza personal de 0 a 100 dentro de la lista: reputación, red, campaña, contactos y arraigo, y ser titular.
	var f: Dictionary = v.cat["listas"]["fuerza"]
	var cand: Dictionary = v.st["candidatura"]
	var x := float(f["base"]) + float(f["por_reputacion"]) * float(v.st["reputacion"]) + float(f["por_red"]) * float(v.st["red"])
	x += float(f["por_punto"]) * float(cand.get("puntos", 0.0)) + float(f["por_bono"]) * CarreraRed.bono(v, cargo)
	if String(v.st["cargo"]) == cargo:
		x += float(f["titular"]) + float(f["por_gestion"]) * float(v.st["gestion"])
	if con_ruido:
		x += (v.azar("fuerza") - 0.5) * float(f["ruido"])
	return clampf(x, 0.0, 100.0)


static func calcular(v: CarreraVida, cargo: String, con_ruido: bool) -> Dictionary:
	## Resultado (o proyección sin ruido) de una elección por listas: % de tu lista, escaños por D'Hondt, tu puesto en la lista.
	var l: Dictionary = v.cat["listas"]
	var m := escanos(v, cargo)
	var mia := fuerza(v, cargo, con_ruido)
	var tuya := base_lista(v) + float(l["arrastre"]) * (mia - 50.0) - CarreraRed.presion(v, "lista")
	if con_ruido:
		tuya += (v.azar("lista") - 0.5) * float(l["ruido_lista"])
	tuya = clampf(tuya, float(l["piso"]), float(l["techo"]))
	var votos: Array = [tuya]
	var reparto: Array = l["reparto_rivales"]
	for i in range(reparto.size()):
		var r := (100.0 - tuya) * float(reparto[i])
		if con_ruido:
			r += (v.azar("rival_lista%d" % i) - 0.5) * float(l["ruido_rival"])
		votos.append(maxf(r, 0.0))
	var esc := EleccionParlamentaria.dhondt(votos, m)
	var comp: Dictionary = l["companeros"]
	var puesto := 1
	for i in range(m):  # la lista lleva m + 1 candidaturas: tú y m compañeros
		if float(comp[cargo]) + (v.azar("companero%d" % i) - 0.5) * float(comp["spread"]) > mia:
			puesto += 1
	return {"modo": "lista", "lista": snappedf(tuya, 0.1), "escanos_lista": int(esc[0]), "escanos": m, "puesto": puesto,
		"gano": puesto <= int(esc[0])}


static func primera_vuelta(v: CarreraVida, con_ruido: bool) -> Dictionary:
	## Primera vuelta de gobernador: tú, tu rival principal y otras dos candidaturas, en % de los votos válidos.
	var b: Dictionary = v.cat["balotaje"]
	var tuyo := CarreraPolitica.voto(v, "gobernador", con_ruido)
	var rival := float(b["rival_base"]) + CarreraRed.presion(v, "gobernador")
	var otros: Array = []
	for i in range((b["otros"] as Array).size()):
		otros.append(float(b["otros_total"]) * float(b["otros"][i]))
	if con_ruido:
		rival += (v.azar("rival_g") - 0.5) * float(b["ruido"])
		for i in range(otros.size()):
			otros[i] = float(otros[i]) + (v.azar("otro_g%d" % i) - 0.5) * float(b["ruido"])
	var total := tuyo + maxf(rival, 1.0)
	for o in otros:
		total += maxf(float(o), 1.0)
	var pct := func(x: float) -> float: return snappedf(maxf(x, 1.0) / total * 100.0, 0.1)
	var r := {"modo": "balotaje", "tuyo": pct.call(tuyo), "rival": pct.call(rival), "otros": otros.map(func(o: float) -> float: return pct.call(o))}
	var lista: Array = [float(r["tuyo"]), float(r["rival"])] + (r["otros"] as Array)
	var orden := lista.duplicate()
	orden.sort()
	var primero := float(orden[-1])
	var segundo := float(orden[-2])
	r["decide"] = primero >= float(b["umbral"])
	r["gano"] = bool(r["decide"]) and float(r["tuyo"]) >= primero
	r["pasa"] = not bool(r["decide"]) and float(r["tuyo"]) >= segundo
	r["contra"] = float(r["rival"]) if float(r["tuyo"]) >= primero else primero  # con quién irías a segunda vuelta
	return r


static func segunda_vuelta(v: CarreraVida, con_ruido: bool) -> float:
	## Tu % en la segunda vuelta: parte de la diferencia de la primera y suma lo que hagas en las semanas que quedan.
	var b: Dictionary = v.cat["balotaje"]
	var cand: Dictionary = v.st["candidatura"]
	var v1: Dictionary = cand.get("v1", {})
	var x := 50.0 + (float(v1.get("tuyo", 0.0)) - float(v1.get("contra", 0.0))) * float(b["segunda_por_diferencia"])
	x += float(b["segunda_por_punto"]) * float(cand.get("puntos2", 0.0))
	if con_ruido:
		x += (v.azar("segunda") - 0.5) * float(b["segunda_ruido"])
	return snappedf(clampf(x, 0.0, 100.0), 0.1)
