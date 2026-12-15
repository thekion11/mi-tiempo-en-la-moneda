class_name AlcaldiasTexto
extends RefCounted
## Alcaldías visibles en la ficha de la región (issue #111; docs/MEJORAS_PRUEBA_03DIC.md crítica 8): antes las alcaldías
## existían solo como conteo dentro de MotorIntermedias. Sin sistema nuevo: lee data/leyes.json › intermedias › alcaldias
## (comunas por región, Servel) y, después de las municipales de la partida, el resultado guardado en estado.intermedias.


static func linea(motor: MotorTurno, region_id: String) -> String:
	## «Alcaldías: 12 de 30 afines» tras las municipales; antes, «30 comunas · municipales en N semanas» (o solo las comunas).
	var cfg: Dictionary = motor.catalogo_leyes.get("intermedias", {})
	var total := int(cfg.get("alcaldias", {}).get(region_id, 0))
	if total <= 0:
		return ""
	var res: Dictionary = motor.intermedias.resultado()
	for f in res.get("regiones", []):
		if String(f.get("id", "")) == region_id and f.has("alcaldias_oficialismo"):
			var afines := int(f["alcaldias_oficialismo"])
			return Idioma.t("Alcaldías: %d de %d %s") % [afines, int(f.get("alcaldias_total", total)), Idioma.t("afín") if afines == 1 else Idioma.t("afines")]
	var prox: Dictionary = motor.intermedias.proxima()
	var comunas := Tema.cuantos(total, "comuna", "comunas")
	if motor.estado.etapa == "gobierno" and prox.has("semanas_restantes") and int(prox["semanas_restantes"]) > 0:
		return Idioma.t("%s · municipales en %s") % [comunas, Tema.cuantos(int(prox["semanas_restantes"]), "semana", "semanas")]
	return comunas



static func gobernador(motor: MotorTurno, region_id: String) -> String:
	## Mejora #137: «Gobernación regional: oficialismo» (u «oposición», o «en segunda vuelta») tras las regionales de la
	## partida; vacío antes. Lee el resultado guardado en estado.intermedias, sin sistema nuevo.
	var res: Dictionary = motor.intermedias.resultado()
	for f in res.get("regiones", []):
		if String(f.get("id", "")) == region_id and f.has("gobernador"):
			var g := String(f["gobernador"])
			var txt := {"oficialismo": Idioma.t("la gana el oficialismo"), "oposicion": Idioma.t("la gana la oposición"), "segunda_vuelta": Idioma.t("se define en segunda vuelta")}
			return Idioma.t("Gobernación regional: ") + String(txt.get(g, g))
	return ""

## Lista de bots #8: alcaldes visibles sin pantalla nueva. Una sola fuente: los alcaldes ficticios de data/regiones_voz.json (tres
## comunas reales por región, la capital primero; los del elenco toman su nombre de data/elenco_ampliado.json, sin el segundo apellido).
static var _alcaldes: Dictionary = {}  # región -> [[comuna, nombre]] (se lee una vez)


static func _leer() -> Dictionary:
	if not _alcaldes.is_empty():
		return _alcaldes
	var voz: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/regiones_voz.json"))
	var el: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/elenco_ampliado.json"))
	var nombres := {}
	if el is Dictionary:
		for p in el.get("personajes", []):
			nombres[String(p["id"])] = " ".join(String(p["nombre"]).split(" ").slice(0, -1))
	if voz is Dictionary:
		for a in voz.get("alcaldes", []):
			var r := String(a["region"])
			if not _alcaldes.has(r):
				_alcaldes[r] = []
			var n := String(nombres.get(String(a["id"]), "")) if bool(a.get("elenco", false)) else String(a.get("nombre", ""))
			(_alcaldes[r] as Array).append([String(a["comuna"]), n])
	return _alcaldes


static func alcaldes(region_id: String) -> String:
	## «Alcaldes: Temuco, Ana María Catrileo · Villarrica, Diego Henríquez»; vacío si la región no está. Los nombres son ficticios:
	## quien lo muestra agrega la nota al pie (FilasUI.nota, #196).
	var partes: PackedStringArray = []
	for par in _leer().get(region_id, []):
		partes.append("%s, %s" % [par[0], par[1]])
	return "" if partes.is_empty() else Idioma.t("Alcaldes: ") + " · ".join(partes)
