class_name RostroVestuario
extends RefCounted
## Lo que cada personaje lleva puesto según `rasgo_visual` de sus datos (poncho, gorro de lana, collar, casco en la mano): estaba escrito en
## 146 fichas y el retrato no lo dibujaba (registro de pendientes n.º 60; dueño, 29-dic-2026: «esas 68 tambien agregalas»). `vestir` lee
## el texto y lo deja en los rasgos como `ropa`, `lleva` (objetos) y `tonos` (colores); RostroAccesorios los dibuja. No cambia la cara ni
## `color_ropa`: los retratos que ya conocías siguen siendo los mismos. Lo que no cabe en un busto (botas, uñas) no se dibuja. Solo presentación.

const EN_LA_MANO := ["en la mano", "bajo el brazo"]
## Por palabra, en orden: {ropa, lleva, tono (de la ropa), extra, prenda (tono del objeto)}. Cada parte del texto toma la primera que calza.
const PRENDAS := [
	["botas", {}],
	["lana chilote", {"lleva": "gorro", "prenda": "azul"}], ["gorro", {"lleva": "gorro", "prenda": "rojo"}], ["jockey", {"lleva": "jockey", "prenda": "azul"}], ["boina", {"lleva": "boina", "prenda": "negro"}],
	["chupalla", {"lleva": "sombrero", "prenda": "paja"}], ["sombrero de paja", {"lleva": "sombrero", "prenda": "paja"}], ["sombrero", {"lleva": "sombrero", "prenda": "cuero"}],
	["casco", {"lleva": "casco"}], ["trarilonco de plata", {"lleva": "trarilonco"}], ["trarilonco", {"lleva": "trarilonco_tejido", "prenda": "negro"}], ["lentes de sol", {"lleva": "lentes_sol"}], ["cadena", {"lleva": "cadena"}],
	["anteojos", {"lentes": "medialuna"}], ["audífonos al cuello", {"lleva": "audifono_cuello"}], ["audífonos", {"lleva": "audifono"}], ["lápiz", {"lleva": "lapiz"}],
	["poncho", {"lleva": "poncho", "prenda": "cuero"}], ["manta", {"lleva": "poncho", "prenda": "negro"}], ["aguayo", {"lleva": "aguayo", "prenda": "rojo"}],
	["chal de colores", {"lleva": "aguayo", "prenda": "morado"}], ["quinchamalí", {"lleva": "chal", "prenda": "negro"}], ["chal tejido", {"lleva": "chal", "prenda": "rojo"}], ["chal ", {"lleva": "chal", "prenda": "lana"}], ["bufanda", {"lleva": "bufanda_lana", "prenda": "rojo"}], ["pañuelo", {"lleva": "panuelo", "prenda": "rojo"}],
	["collar", {"extra": "collar"}], ["aros", {"extra": "aros"}], ["alzacuello", {"ropa": "sueter", "tono": "negro", "lleva": "alzacuello"}],
	["toga doblada", {"lleva": "carpeta", "prenda": "negro"}], ["toga", {"ropa": "traje", "tono": "negro"}],
	["reflectante", {"ropa": "chaleco", "tono": "naranjo", "lleva": "reflectante"}], ["observador", {"ropa": "chaleco", "tono": "azul", "lleva": "reflectante"}],
	["chaleco", {"ropa": "chaleco"}], ["polerón", {"ropa": "poleron", "tono": "azul"}], ["impermeable", {"ropa": "parka", "tono": "amarillo"}],
	["parka", {"ropa": "parka", "tono": "azul"}], ["montaña", {"ropa": "parka", "tono": "naranjo"}], ["surf", {"ropa": "parka", "tono": "celeste"}],
	["camiseta", {"ropa": "camiseta"}], ["equipo", {"ropa": "camiseta"}], ["uniforme", {"ropa": "uniforme"}], ["delantal", {"lleva": "delantal"}],
	["mochila", {"lleva": "mochila", "prenda": "azul"}], ["bolsón", {"lleva": "bolso", "prenda": "cuero"}], ["bolso ", {"lleva": "bolso", "prenda": "cuero"}],
	["credencial", {"lleva": "credencial"}], ["calculadora", {"lleva": "calculadora"}], ["micrófono antiguo", {"lleva": "microfono_mano"}], ["megáfono", {"lleva": "megafono", "prenda": "rojo"}], ["micrófono", {"lleva": "microfono"}],
	["mezclilla", {"ropa": "traje", "tono": "mezclilla", "lleva": "sin_corbata"}], ["chaqueta de cuero", {"ropa": "traje", "tono": "cuero", "lleva": "sin_corbata"}],
	["cotelé", {"ropa": "traje", "tono": "cafe", "lleva": "sin_corbata"}], ["tweed", {"ropa": "traje", "tono": "cafe"}], ["brillante", {"ropa": "traje", "tono": "amarillo", "lleva": "sin_corbata"}],
	["prendedor", {"lleva": "piocha"}], ["piocha", {"lleva": "piocha"}], ["insignia", {"lleva": "piocha"}], ["broche", {"lleva": "flor"}], ["pines", {"lleva": "chapita"}], ["parches", {"lleva": "chapita"}],
	["sin corbata", {"lleva": "sin_corbata"}], ["corbata", {"lleva": "corbata"}], ["camisa", {"ropa": "camisa", "tono": "claro"}],
	["de campo", {"ropa": "traje", "tono": "cafe", "lleva": "sin_corbata"}], ["faena", {"ropa": "traje", "tono": "naranjo", "lleva": "sin_corbata"}],
	["trabajo", {"ropa": "traje", "tono": "azul", "lleva": "sin_corbata"}], ["terreno", {"ropa": "traje", "tono": "cafe", "lleva": "sin_corbata"}],
	["ingeniera", {"ropa": "traje", "tono": "azul"}], ["chaqueta de lana", {"ropa": "traje", "tono": "lana"}], ["abrigo", {"ropa": "traje", "tono": "gris"}],
	["terno", {"ropa": "traje"}], ["traje", {"ropa": "traje"}], ["blazer", {"ropa": "traje"}], ["chaqueta", {"ropa": "traje"}],
	["planos", {"lleva": "planos"}], ["lienzo", {"lleva": "planos"}], ["tablet", {"lleva": "carpeta", "prenda": "negro"}], ["notebook", {"lleva": "carpeta", "prenda": "negro"}],
	["carpeta", {"lleva": "carpeta", "prenda": "paja"}], ["expedientes", {"lleva": "carpeta", "prenda": "paja"}], ["código", {"lleva": "carpeta", "prenda": "rojo"}],
	["libreta", {"lleva": "carpeta", "prenda": "amarillo"}], ["agenda", {"lleva": "carpeta", "prenda": "cuero"}], ["maletín", {"lleva": "carpeta", "prenda": "cuero"}],
	["teléfono", {"lleva": "celular"}], ["celular", {"lleva": "celular"}],
]
const COLORES := [["roj", "rojo"], ["verde", "verde"], ["azul", "azul"], ["celeste", "celeste"], ["amarill", "amarillo"], ["naranja", "naranjo"], ["morad", "morado"],
	["gris", "gris"], ["blanc", "claro"], ["clar", "claro"], ["cobre", "cobre"]]


static func leer(texto: String) -> Dictionary:
	## {ropa, lleva: [objetos], extras: [aros, collar], lentes, tonos: {ropa, prenda, casco, corbata, metal}} de un `rasgo_visual`; {} si nada se puede dibujar.
	var r := {"lleva": [], "extras": [], "tonos": {}}
	for parte in texto.to_lower().replace(" con ", " y ").replace(" sobre un ", " y ").replace(" bajo la ", " y ").split(" y "):
		var p := String(parte) + " "
		for par: Array in PRENDAS:
			if not p.contains(String(par[0])):
				continue
			var d: Dictionary = par[1]
			var cual := String(d.get("lleva", ""))
			var mano := EN_LA_MANO.any(func(x: String) -> bool: return p.contains(x))
			if mano and cual in ["casco", "sombrero"]:
				cual += "_mano"
			if cual != "":
				(r["lleva"] as Array).append(cual)
			if d.has("extra"):
				(r["extras"] as Array).append(d["extra"])
			for k: String in ["ropa", "lentes"]:
				if d.has(k) and not (r.has(k) and d.size() == 1):  # «camiseta bajo la chaqueta»: una chaqueta sin más señas no la tapa
					r[k] = d[k]
			var tono := ""
			for c: Array in COLORES:
				if p.contains(String(c[0])):
					tono = String(c[1])
					break
			var en := "ropa" if d.has("ropa") else ("metal" if d.has("extra") else ("casco" if cual.begins_with("casco") else ("corbata" if cual == "corbata" else "prenda")))
			tono = tono if tono != "" else String(d.get("tono" if en == "ropa" else "prenda", ""))
			if tono != "":
				r["tonos"][en] = tono
			break
	return {} if (r["lleva"] as Array).is_empty() and (r["extras"] as Array).is_empty() and not r.has("ropa") and not r.has("lentes") else r


static func vestir(rasgos: Dictionary, texto: String) -> void:
	## Suma a los rasgos de una cara lo que lleva puesto.
	var d := leer(texto)
	if d.is_empty():
		return
	if d.has("ropa"):
		rasgos["ropa"] = d["ropa"]
	elif (d["lleva"] as Array).has("corbata"):  # sobre un suéter no se vería
		rasgos["ropa"] = "traje"
	if d.has("lentes") and String(rasgos.get("lentes", "")) != "":  # solo cambia la forma: quien no usa lentes sigue igual
		rasgos["lentes"] = d["lentes"]
	for x: String in d["extras"]:
		if not (rasgos["extras"] as Array).has(x):
			(rasgos["extras"] as Array).append(x)
	rasgos["lleva"] = d["lleva"]
	rasgos["tonos"] = d["tonos"]


static func color(tono: String) -> Color:
	## El color de un tono, siempre mezcla de la paleta congelada.
	var negro := Color.BLACK
	match tono:
		"rojo":
			return Tema.ROJO.lerp(negro, 0.15)
		"verde":
			return Tema.SUBE.lerp(negro, 0.28)
		"azul":
			return Tema.PANEL.lerp(Tema.CELESTE, 0.24)
		"celeste":
			return Tema.CELESTE.lerp(negro, 0.08)
		"amarillo":
			return Tema.ORO
		"naranjo":
			return Tema.ORO.lerp(Tema.ROJO, 0.45)
		"morado":
			return Tema.ROJO.lerp(Tema.CELESTE, 0.42).lerp(negro, 0.25)
		"gris":
			return Tema.CREMA.lerp(Tema.OCEANO, 0.52)
		"claro":
			return Tema.CREMA.lerp(Tema.OCEANO, 0.06)
		"negro":
			return Tema.OCEANO.lerp(negro, 0.35)
		"cuero":
			return Tema.BAJA.lerp(negro, 0.58)
		"cafe":
			return Tema.BAJA.lerp(Tema.ORO, 0.3).lerp(negro, 0.35)
		"cobre":
			return Tema.BAJA
		"mezclilla":
			return Tema.PANEL.lerp(Tema.CELESTE, 0.42)
		"paja":
			return Tema.ORO.lerp(Tema.CREMA, 0.45)
	return Tema.CREMA.lerp(Tema.BAJA, 0.25)  # lana cruda


static func pintar(cols: Array[Color], rasgos: Dictionary) -> void:
	## Los colores de lo que lleva puesto, sobre los de la cara.
	var tonos: Dictionary = rasgos.get("tonos", {})
	var negro := Color.BLACK
	var a := color(String(tonos.get("prenda", "")))
	cols[RostroPixel.PRENDA] = a
	cols[RostroPixel.PRENDA_SOMBRA] = a.lerp(negro, 0.32)
	cols[RostroPixel.PRENDA_LUZ] = a.lerp(Tema.CREMA, 0.55)
	if tonos.has("ropa"):
		var c := color(String(tonos["ropa"]))
		cols[RostroPixel.ROPA] = c
		cols[RostroPixel.ROPA_SOMBRA] = c.lerp(negro, 0.3)
		cols[RostroPixel.ROPA_LUZ] = c.lerp(Color.WHITE, 0.18)
	if tonos.has("casco"):
		cols[RostroPixel.CASCO] = color(String(tonos["casco"]))
	if tonos.has("metal"):
		cols[RostroPixel.METAL] = color(String(tonos["metal"]))
	if tonos.has("corbata"):
		cols[RostroPixel.CORBATA] = color(String(tonos["corbata"]))
		cols[RostroPixel.CORBATA_SOMBRA] = cols[RostroPixel.CORBATA].lerp(negro, 0.3)


static func ropa(r: RostroPixel, tipo: String) -> void:
	## Parka, polerón y camisa: las que RostroAccesorios no traía.
	match tipo:
		"parka":
			r.caja(27, 11, 28, 20, RostroPixel.ROPA_LUZ)
			r.caja(28, 14, 28, 17, RostroPixel.ROPA_SOMBRA)
			r.caja(29, 15, RostroPixel.FILAS - 1, 15, RostroPixel.METAL)
			r.caja(29, 16, RostroPixel.FILAS - 1, 16, RostroPixel.ROPA_SOMBRA)
			for f in [31, 34]:
				r.caja(f, 8, f, 14, RostroPixel.ROPA_SOMBRA)
				r.caja(f, 17, f, 23, RostroPixel.ROPA_SOMBRA)
		"poleron":
			r.caja(28, 12, 28, 19, RostroPixel.ROPA_SOMBRA)
			for f in range(27, 30):
				r.caja(f, 9 + (f - 27), f, 11 + (f - 27), RostroPixel.ROPA_LUZ)
				r.caja(f, 20 - (f - 27), f, 22 - (f - 27), RostroPixel.ROPA_LUZ)
			for f in range(30, 34):
				r.espejo(f, 14, RostroPixel.CAMISA)
		"camisa":
			r.caja(28, 13, 28, 18, RostroPixel.PIEL)
			r.caja(29, 14, 29, 17, RostroPixel.PIEL)
			r.caja(30, 15, 30, 16, RostroPixel.PIEL_SOMBRA)
			for p in [Vector2i(28, 11), Vector2i(28, 12), Vector2i(29, 12), Vector2i(29, 13), Vector2i(30, 14)]:
				r.espejo(p.x, p.y, RostroPixel.ROPA_LUZ)
			r.caja(31, 16, RostroPixel.FILAS - 1, 16, RostroPixel.ROPA_SOMBRA)
			for f in [32, 34]:
				r.pon(f, 15, RostroPixel.METAL)


static func objeto(r: RostroPixel, cual: String) -> void:
	## Un objeto encima de la ropa y el pelo.
	if cual in ["gorro", "jockey", "sombrero", "boina", "trarilonco", "trarilonco_tejido", "lentes_sol"]:
		_cabeza(r, cual)
	elif cual in ["poncho", "aguayo", "chal", "bufanda_lana", "panuelo", "alzacuello", "delantal", "reflectante"]:
		_hombros(r, cual)
	else:
		_mano(r, cual)


static func _cabeza(r: RostroPixel, cual: String) -> void:
	var t := RostroPixel.ARRIBA
	var a := r.izq(t + 2) - 1
	var b := r.der(t + 2) + 1
	match cual:
		"gorro":
			r.caja(t - 5, 14, t - 4, 17, RostroPixel.PRENDA_LUZ)
			r.caja(t - 3, 12, t - 3, 19, RostroPixel.PRENDA)
			r.caja(t - 2, 10, t - 2, 21, RostroPixel.PRENDA)
			r.caja(t - 1, 8, t, 23, RostroPixel.PRENDA)
			for c in range(9, 23, 3):
				r.pon(t - 1, c, RostroPixel.PRENDA_SOMBRA)
			r.caja(t + 1, a - 1, t + 2, b + 1, RostroPixel.PRENDA_SOMBRA)
			r.caja(t + 1, a - 1, t + 1, b, RostroPixel.PRENDA_LUZ)
		"jockey":
			r.caja(t - 2, 11, t - 2, 20, RostroPixel.PRENDA)
			r.caja(t - 1, 9, t - 1, 22, RostroPixel.PRENDA)
			r.caja(t, 8, t + 1, 23, RostroPixel.PRENDA)
			r.caja(t - 1, 14, t, 17, RostroPixel.PRENDA_LUZ)
			r.caja(t + 2, a - 1, t + 2, b + 1, RostroPixel.PRENDA_SOMBRA)
			r.caja(t + 3, 9, t + 3, 22, RostroPixel.PRENDA_SOMBRA)
		"sombrero":
			r.caja(t - 5, 11, t - 5, 20, RostroPixel.PRENDA)
			r.caja(t - 4, 10, t - 1, 21, RostroPixel.PRENDA)
			r.caja(t - 4, 10, t - 2, 10, RostroPixel.PRENDA_LUZ)
			r.caja(t, 9, t, 22, RostroPixel.PRENDA_SOMBRA)
			r.caja(t + 1, 3, t + 1, 28, RostroPixel.PRENDA)
			r.caja(t + 2, a - 1, t + 2, b + 1, RostroPixel.PRENDA_SOMBRA)
		"boina":
			r.caja(t - 4, 15, t - 4, 16, RostroPixel.PRENDA_SOMBRA)
			r.caja(t - 3, 11, t - 3, 21, RostroPixel.PRENDA)
			r.caja(t - 2, 8, t - 1, 24, RostroPixel.PRENDA)
			r.caja(t, 8, t, 24, RostroPixel.PRENDA)
			r.caja(t + 1, a, t + 1, b, RostroPixel.PRENDA_SOMBRA)
			r.caja(t - 2, 10, t - 2, 13, RostroPixel.PRENDA_LUZ)
		"trarilonco":
			r.caja(t + 3, a, t + 3, b, RostroPixel.LENTE_BRILLO)
			for c in range(a + 1, b, 3):
				r.pon(t + 4, c, RostroPixel.LENTE_BRILLO)
		"trarilonco_tejido":
			r.caja(t + 3, a, t + 3, b, RostroPixel.PRENDA)
			for c in range(a + 1, b, 2):
				r.pon(t + 3, c, RostroPixel.PRENDA_LUZ)
		"lentes_sol":
			for f in [t, t + 1]:
				r.caja(f, 10, f, 14, RostroPixel.OJO)
				r.caja(f, 17, f, 21, RostroPixel.OJO)
			r.caja(t, 15, t, 16, RostroPixel.OJO)
			r.pon(t, 11, RostroPixel.LENTE_BRILLO)
			r.pon(t, 18, RostroPixel.LENTE_BRILLO)


static func _hombros(r: RostroPixel, cual: String) -> void:
	var fin := RostroPixel.FILAS - 1
	match cual:
		"poncho", "aguayo", "chal":
			for f in range(28, fin + 1):
				var m := RostroAccesorios._medio(f)
				var hueco := 2 + (f - 28) if cual != "poncho" else maxi(0, 4 - (f - 28) * 2)  # el chal se abre adelante; el poncho cierra
				var cod := RostroPixel.PRENDA
				if cual != "chal" and f % 4 == 2:
					cod = RostroPixel.PRENDA_LUZ
				elif f % 4 == 0:
					cod = RostroPixel.PRENDA_SOMBRA
				r.caja(f, 16 - m, f, 15 - hueco, cod)
				r.caja(f, 16 + hueco, f, 15 + m, cod)
				if cual == "aguayo" and f % 4 == 3:
					for c in range(16 - m, 16 - hueco, 2):
						r.espejo(f, c, RostroPixel.METAL)
				if cual != "poncho":
					r.espejo(f, 15 - hueco, RostroPixel.PRENDA_LUZ)
		"bufanda_lana":
			r.caja(r.mento + 1, 11, 28, 20, RostroPixel.PRENDA)
			r.caja(r.mento + 2, 11, r.mento + 2, 20, RostroPixel.PRENDA_SOMBRA)
			r.caja(29, 17, 34, 19, RostroPixel.PRENDA)
			for f in [31, 33]:
				r.caja(f, 17, f, 19, RostroPixel.PRENDA_LUZ)
			r.caja(fin, 17, fin, 19, RostroPixel.PRENDA_SOMBRA)
		"panuelo":
			for f in range(27, 32):
				r.caja(f, 11 + (f - 27), f, 20 - (f - 27), RostroPixel.PRENDA)
			r.caja(27, 11, 27, 20, RostroPixel.PRENDA_SOMBRA)
			for p in [Vector2i(28, 14), Vector2i(29, 17), Vector2i(30, 15)]:
				r.pon(p.x, p.y, RostroPixel.PRENDA_LUZ)
		"alzacuello":
			r.caja(28, 12, 28, 19, RostroPixel.ROPA_SOMBRA)
			r.caja(28, 14, 29, 17, RostroPixel.DIENTE)
		"delantal":
			for f in [28, 29, 30]:
				r.espejo(f, 11, RostroPixel.DIENTE)
			r.caja(31, 10, fin, 21, RostroPixel.DIENTE)
			r.caja(33, 13, 33, 18, RostroPixel.CAMISA_SOMBRA)
		"reflectante":
			r.caja(32, 6, 32, 25, RostroPixel.DIENTE)
			for f in range(29, fin + 1):
				r.espejo(f, 9, RostroPixel.DIENTE)


static func _mano(r: RostroPixel, cual: String) -> void:
	var fin := RostroPixel.FILAS - 1
	match cual:
		"casco_mano", "sombrero_mano":
			var c1 := RostroPixel.CASCO if cual == "casco_mano" else RostroPixel.PRENDA
			var c2 := RostroPixel.METAL if cual == "casco_mano" else RostroPixel.PRENDA_SOMBRA
			r.caja(30, 22, 30, 26, c1)
			r.caja(31, 21, 32, 27, c1)
			r.caja(33, 19 if cual == "casco_mano" else 17, 33, 29 if cual == "casco_mano" else 31, c2)
			r.pon(31, 22, RostroPixel.BRILLO)
			r.caja(34, 21, fin, 23, RostroPixel.PIEL)
		"carpeta":
			r.caja(30, 20, fin, 28, RostroPixel.PRENDA)
			r.caja(30, 20, fin, 20, RostroPixel.PRENDA_SOMBRA)
			r.caja(31, 22, 31, 26, RostroPixel.PRENDA_LUZ)
			r.caja(33, 18, fin, 20, RostroPixel.PIEL)
		"planos":
			for i in 7:
				r.caja(fin - i, 19 + i, fin - i, 22 + i, RostroPixel.DIENTE)
				r.pon(fin - i, 22 + i, RostroPixel.CAMISA_SOMBRA)
			r.caja(33, 20, 34, 22, RostroPixel.PIEL)
		"celular":
			r.caja(28, 23, 33, 26, RostroPixel.OJO)
			r.caja(29, 24, 32, 25, RostroPixel.LENTE_BRILLO)
			r.caja(32, 21, fin, 23, RostroPixel.PIEL)
		"mochila":
			r.caja(29, 8, fin, 9, RostroPixel.PRENDA)
			r.caja(29, 22, fin, 23, RostroPixel.PRENDA)
			r.espejo(32, 8, RostroPixel.METAL)
		"bolso":
			for f in range(28, fin + 1):
				r.caja(f, 21 - (f - 28) * 2, f, 22 - (f - 28) * 2, RostroPixel.PRENDA)
		"microfono_mano":
			r.caja(27, 22, 30, 25, RostroPixel.METAL)
			r.caja(28, 22, 28, 25, RostroPixel.OJO)
			r.caja(31, 23, fin, 24, RostroPixel.OJO)
			r.caja(33, 21, fin, 23, RostroPixel.PIEL)
		"megafono":
			for i in 6:
				r.caja(31 - i / 2, 21 + i, 32 + i / 2, 21 + i, RostroPixel.DIENTE if i < 4 else RostroPixel.PRENDA)
			r.caja(33, 20, fin, 22, RostroPixel.PIEL)
		"credencial", "cadena", "calculadora":
			for i in 4:
				r.espejo(28 + i, 12 + i / 2, RostroPixel.METAL)
			if cual == "cadena":
				r.caja(32, 13, 32, 18, RostroPixel.LENTE)
				r.caja(33, 13, 33, 14, RostroPixel.LENTE_BRILLO)
				r.caja(33, 17, 33, 18, RostroPixel.LENTE_BRILLO)
			elif cual == "calculadora":
				r.caja(32, 14, fin, 17, RostroPixel.OJO)
				r.caja(33, 15, 33, 16, RostroPixel.LENTE_BRILLO)
			else:
				r.caja(32, 14, fin, 17, RostroPixel.DIENTE)
				r.caja(33, 15, 33, 16, RostroPixel.CAMISA_SOMBRA)
		"flor":
			r.caja(30, 8, 32, 10, RostroPixel.ACC_C)
			r.pon(31, 9, RostroPixel.METAL)
		"lapiz":
			r.caja(12, r.der(13) + 1, 14, r.der(13) + 1, RostroPixel.METAL)
		"audifono_cuello":
			r.caja(28, 9, 30, 11, RostroPixel.OJO)
			r.caja(28, 20, 30, 22, RostroPixel.OJO)
			r.espejo(29, 10, RostroPixel.LENTE_BRILLO)
