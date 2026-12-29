class_name CarreraHerencia
extends RefCounted
## Lo que la vida del modo «Carrera desde cero» deja de verdad a la partida presidencial (§R15 fase 3, (e)). Se calcula una vez al
## inscribir la candidatura y queda escrito en el partido de la partida (partido.personaje y partido.vida), que se guarda con ella:
## la partida se reproduce igual aunque cambien los datos de la carrera. Tus contactos y tu rival pasan a ser las figuras de tu
## entorno (MotorPersonaje, V3-18) con su nombre y su vínculo; tus marcas abiertas, esqueletos en el clóset (V3-17); tu reputación,
## la reputación inicial de tu personaje; tu rival de generación es tu contendor en el debate presidencial (DebateTelevisado) y tu
## liderazgo en el partido suma cohesión inicial. Tus estudios y tu cargo o trabajo más alto dan puntos de habilidad (al_crear), y tu
## familia llega a La Moneda de noche (CarreraFamilia.herencia). Cifras ilustrativas en data/carrera_vida.json › herencia.


static func personaje(v: CarreraVida) -> Dictionary:
	## Extras para partido.personaje: relaciones, nombres y papeles de las figuras, pasado (ids y definiciones) y reputación inicial.
	var h: Dictionary = v.cat["herencia"]
	var rel := {}
	var nombres := {}
	var papeles := {}
	for fig in h["figuras"]:
		var c := CarreraRed.contacto(v, String(h["figuras"][fig]))
		if c.is_empty():
			continue
		rel[String(fig)] = snappedf(clampf((float(c["vinculo"]) - float(h["vinculo_centro"])) * float(h["vinculo_escala"]), -float(h["vinculo_tope"]), float(h["vinculo_tope"])), 0.1)
		nombres[String(fig)] = String(c["nombre"])
		papeles[String(fig)] = String(h["papeles"][fig])
	var r: Dictionary = v.st["rival"]
	if not r.is_empty():
		var hr: Dictionary = h["rival"]
		var x := float(hr["base"]) + float(hr["por_fuerza"]) * float(r["fuerza"]) + float(hr["por_duelo_ganado"]) * int(r["ganados"])
		rel["rival"] = snappedf(clampf(x, -float(hr["tope"]), float(hr["tope"])), 0.1)
		nombres["rival"] = String(r["nombre"])
		papeles["rival"] = String(h["papeles"]["rival"])
	var pasado: Array = []
	var defs := {}
	for f in v.st["flags"]:
		if (h["esqueletos"] as Dictionary).has(String(f)):
			pasado.append("carrera_" + String(f))
			defs["carrera_" + String(f)] = (h["esqueletos"][String(f)] as Dictionary).duplicate(true)
	var out := {"pasado": pasado, "pasado_def": defs, "nombres": nombres, "papeles": papeles,
		"reputacion_ini": snappedf(float(h["reputacion"]["base"]) + float(h["reputacion"]["por_reputacion"]) * float(v.st["reputacion"]), 0.1)}
	if not rel.is_empty():
		out["relaciones"] = rel
	return out


static func rival(v: CarreraVida) -> Dictionary:
	## Tu rival de generación como contendor presidencial: nombre, partido y competencia según su fuerza ({} si nunca apareció).
	var r: Dictionary = v.st["rival"]
	if r.is_empty():
		return {}
	var hr: Dictionary = v.cat["herencia"]["rival"]
	var comp := minf(float(hr["competencia_base"]) + float(hr["competencia_por_fuerza"]) * float(r["fuerza"]), float(hr["competencia_tope"]))
	return {"nombre": String(r["nombre"]), "partido": String(r["partido"]), "fuerza": snappedf(float(r["fuerza"]), 0.1), "competencia": snappedf(comp, 0.1)}


static func cohesion(v: CarreraVida) -> float:
	## Cohesión inicial que suma tu liderazgo partidario (el mayor entre vicepresidencia, presidencia y fundador).
	var c: Dictionary = v.cat["herencia"]["cohesion"]
	var x := 0.0
	var lider := String(v.st["hitos"].get("lider", ""))
	if c.has(lider):
		x = float(c[lider])
	if bool(v.st["hitos"].get("fundador", false)):
		x = maxf(x, float(c["fundador"]))
	return x


static func puntos_habilidad(v: CarreraVida, leyes: Dictionary) -> int:
	## Puntos de habilidad que deja la vida: por el título más alto, más el cargo o el trabajo más alto (el que dé más), hasta
	## leyes.json › puntos_habilidad › tope_carrera.
	var h: Dictionary = v.cat["herencia"]["habilidad"]
	var estudios := int(h["titulo"][v.nivel_titulo()])
	for ti in v.st["titulos"]:
		estudios = maxi(estudios, int(h["institucion"].get(String(ti["institucion"]), 0)))
	var hitos: Dictionary = v.st["hitos"]
	var oficio := maxi(int(h["laboral"][int(hitos.get("laboral", 0))]), int(h["empresa"][int(hitos.get("empresa", 0))]))
	return mini(estudios + maxi(int(h["cargo"].get(CarreraPresidencia.cargo_mayor(v), 0)), oficio), int(leyes["puntos_habilidad"]["tope_carrera"]))


static func al_crear(m: MotorTurno) -> void:
	## Al crear la partida (y al reproducirla): fija en el árbol los puntos que trae la Carrera, con el tope vigente. Sin ellos no hace nada.
	var n := mini(int((m.estado.partido.get("vida", {}) as Dictionary).get("habilidad", 0)), int(m.catalogo_leyes["puntos_habilidad"].get("tope_carrera", 0)))
	if n > 0:
		m.mod.habilidad.fijar_externos("carrera", n)


static func aplicar(partido: Dictionary, res: Dictionary) -> void:
	## Escribe la herencia en el partido de la partida: extras del personaje (si lo hay) y cohesión inicial (acotada a 0..100).
	var her: Dictionary = res.get("herencia", {})
	if her.is_empty():
		return
	if partido.get("personaje") is Dictionary and not (partido["personaje"] as Dictionary).is_empty():
		var extra: Dictionary = (her["personaje"] as Dictionary).duplicate(true)
		partido["personaje"].merge(extra, true)
	var ind: Dictionary = partido["indicadores_iniciales"]
	ind["cohesion"] = clampf(float(ind["cohesion"]) + float(her["cohesion"]), 0.0, 100.0)
