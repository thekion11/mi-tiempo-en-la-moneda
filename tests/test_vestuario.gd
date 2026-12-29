extends SceneTree
## Lo que cada personaje lleva puesto (RostroVestuario, registro de pendientes n.º 60): casi todos los `rasgo_visual` de los datos se
## dibujan, cada objeto cambia el retrato y la cara de siempre no se mueve.

const SIN_DIBUJO := 5  # botas, placa al cinturón y lo que va en los bolsillos: no caben en un busto

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var gente: Array = []
	for ruta in ["res://data/elenco_ampliado.json", "res://data/regiones_voz.json"]:
		gente.append_array(RostroRasgos._leer(ruta).filter(func(e: Dictionary) -> bool: return (e.get("retrato", {}) as Dictionary).has("rasgo_visual")))
	var cat := RostroRasgos.catalogo()
	var sin := 0
	var objetos := {}
	for e: Dictionary in gente:
		var texto := String(e["retrato"]["rasgo_visual"])
		var d := RostroVestuario.leer(texto)
		if d.is_empty():
			sin += 1
			continue
		var r: Dictionary = cat[String(e["id"])]
		var limpio := r.duplicate(true)
		for k in ["lleva", "tonos"]:
			limpio.erase(k)
		for x: String in r.get("lleva", []):
			var solo := limpio.duplicate(true)
			solo["accesorio"] = ""
			var con := solo.duplicate(true)
			con["lleva"] = [x]
			if x != "sin_corbata" and x != "corbata" and not objetos.has(x):
				objetos[x] = true
				_check(str(_rejilla(solo)) != str(_rejilla(con)), "«%s» cambia el retrato (%s)" % [x, texto])
		for tono: String in (r.get("tonos", {}) as Dictionary).values():
			_check(tono == "lana" or RostroVestuario.color(tono) != RostroVestuario.color("lana"), "el tono «%s» existe" % tono)
		for f in range(12, 21):  # ojos, nariz y boca quedan a la vista
			_check(_rejilla(r)[f].slice(13, 19) == _rejilla(limpio)[f].slice(13, 19) or (r.get("lleva", []) as Array).has("bufanda_lana"), "nada tapa la cara (%s)" % texto)
	_check(gente.size() >= 146 and sin <= SIN_DIBUJO, "casi todos se dibujan: %d de %d" % [gente.size() - sin, gente.size()])
	_check(objetos.size() >= 25, "hay variedad de objetos: %d" % objetos.size())
	_check(RostroVestuario.leer("casco blanco en la mano")["lleva"] == ["casco_mano"] and RostroVestuario.leer("casco blanco y chaleco reflectante")["tonos"] == {"casco": "claro", "ropa": "naranjo"}, "lee dónde va cada cosa y de qué color")
	_check(RostroVestuario.leer("agenda de cuero")["lleva"] == ["carpeta"] and not RostroVestuario.leer("agenda de cuero").has("ropa"), "la agenda no es una chaqueta")
	_check(RostroVestuario.leer("camiseta deportiva bajo la chaqueta")["ropa"] == "camiseta" and RostroVestuario.leer("chaqueta roja y megáfono")["lleva"] == ["megafono"], "ni la camiseta ni el megáfono se pierden")
	_check(RostroVestuario.leer("trarilonco y chaqueta")["lleva"] == ["trarilonco_tejido"] and RostroVestuario.leer("trarilonco de plata")["lleva"] == ["trarilonco"] and RostroVestuario.leer("aros de cobre")["tonos"] == {"metal": "cobre"}, "de qué está hecho cada cosa")
	var cura := {"ropa": "traje", "extras": [], "fem": 0, "forma": "ovalada", "pelo": "corto"}
	RostroVestuario.vestir(cura, "alzacuello y chaleco gastado")
	_check(not _rejilla(cura).any(func(f: PackedInt32Array) -> bool: return f.has(RostroPixel.CORBATA)), "quien lleva alzacuello no lleva corbata")
	var con := {"ropa": "sueter", "extras": [], "fem": 0, "forma": "ovalada", "pelo": "corto"}
	RostroVestuario.vestir(con, "corbata con escudo comunal")
	_check(_rejilla(con).any(func(f: PackedInt32Array) -> bool: return f.has(RostroPixel.CORBATA)), "la corbata se ve")
	_check(RostroVestuario.leer("botas de campo").is_empty() and RostroVestuario.leer("botas de goma").is_empty() and RostroVestuario.leer("").is_empty(), "lo que no cabe en un busto no se dibuja")
	print("VESTUARIO ", "OK" if _fallos == 0 else "%d fallos" % _fallos, " (%d objetos)" % objetos.size())
	quit(1 if _fallos > 0 else 0)


func _rejilla(r: Dictionary) -> Array[PackedInt32Array]:
	return RostroPixel.cuadricula(r, "", "neutral", false, false)
