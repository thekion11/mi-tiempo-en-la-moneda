class_name RostroRasgos
extends RefCounted
## Rasgos de la cara de cada personaje (pedido del dueño: «que cada personaje, sobre todo los ministros, tenga su propia cara
## reconocible, con expresiones»). Salen de forma determinista de la clave del personaje (id de data/ministros.json, de
## data/asesores.json, de data/elenco_ampliado.json o el rol del Elenco) y de sus pistas: el artículo del alias («La», «El»),
## `retrato` en los datos (canas, pelo, piel, lentes, barba, edad), el estilo (color del traje) y palabras del alias que dan un
## guiño de caricatura (la doctora lleva estetoscopio, el teniente pelo rapado). Son caricaturas de pixel art: nunca un retrato
## realista de una persona real (CLAUDE.md §2, decisión §BN). Para el elenco conocido se arma un registro en orden fijo y, si dos
## caras quedan muy parecidas (menos de DISTANCIA_MIN rasgos mayores distintos), la segunda prueba otra variante: ninguna cara del
## catálogo se repite. Solo presentación.

const FORMAS: Array[String] = ["ovalada", "redonda", "cuadrada", "alargada", "corazon", "mofletuda"]
const PELOS_MASC: Array[String] = ["corto", "raya", "atras", "copete", "rapado", "entradas", "coronilla", "calvo", "rizado", "despeinado"]
const PELOS_FEM: Array[String] = ["melena", "largo", "tomate", "cola", "ondulado", "pixie", "flequillo", "rizado_largo"]
const COLORES_PELO: Array[String] = ["negro", "castano_oscuro", "castano", "claro", "rubio", "colorin", "gris", "blanco"]
const CEJAS: Array[String] = ["rectas", "gruesas", "finas", "arqueadas", "pobladas"]
const OJOS: Array[String] = ["punto", "almendra", "grandes", "chicos", "cansados"]
const NARICES: Array[String] = ["boton", "recta", "ancha", "aguilena", "larga"]
const BOCAS: Array[String] = ["normal", "ancha", "fina", "gruesa"]
const LENTES: Array[String] = ["", "redondos", "rectos", "gruesos", "medialuna"]
const BARBAS: Array[String] = ["", "bigote", "barba", "candado", "sombra", "bigotazo", "patillas"]
const ROPAS: Array[String] = ["traje", "blusa", "sueter", "bata", "camiseta", "uniforme", "chaleco"]
const N_PIELES := 6
const PESO_PIEL: Array[int] = [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 4, 5]  # todos los tonos, más los medios y claros
const N_COLORES_ROPA := 8
const ROPA_POR_ESTILO := {"tecnico": 2, "politico": 1, "comunicador": 3, "negociador": 4}
const DISTANCIA_MIN := 3
## Rasgos mayores: los que se ven de un vistazo. Dos caras del catálogo difieren en al menos DISTANCIA_MIN de ellos.
const MAYORES: Array[String] = ["forma", "piel", "pelo", "color_pelo", "cejas", "ojos", "nariz", "lentes", "barba", "color_ropa"]
const ARCHIVOS: Array[String] = ["res://data/ministros.json", "res://data/asesores.json", "res://data/elenco_ampliado.json", "res://data/regiones_voz.json",
	"res://data/figuras_entorno.json"]
## Guiños de caricatura por palabra del alias: rasgo que fijan. Genéricos (profesiones), nunca rasgos físicos de una persona real.
const GUINOS := [
	["doctor", {"ropa": "bata", "accesorio": "estetoscopio"}], ["médic", {"ropa": "bata", "accesorio": "estetoscopio"}],
	["pediatra", {"ropa": "bata", "accesorio": "estetoscopio"}], ["salubrista", {"ropa": "bata"}], ["inmunólogo", {"ropa": "bata"}],
	["neurobiólogo", {"ropa": "bata"}], ["profesor", {"lentes_prob": 0.8}], ["profe ", {"ropa": "sueter"}], ["académico", {"lentes_prob": 0.8}],
	["decano", {"lentes_prob": 0.7}], ["economista", {"lentes_prob": 0.7}], ["banquero", {"lentes_prob": 0.6}], ["calculadora", {"lentes": "rectos"}],
	["de los 33", {"accesorio": "casco"}], ["cobre", {"accesorio": "casco"}], ["embalses", {"accesorio": "casco"}], ["carreteras", {"accesorio": "casco"}],
	["capitán", {"ropa": "camiseta"}], ["capitana", {"ropa": "camiseta"}], ["tenista", {"ropa": "camiseta", "accesorio": "cintillo"}],
	["teniente", {"pelo": "rapado", "ropa": "uniforme"}], ["coronel", {"pelo": "rapado", "ropa": "uniforme"}], ["cuarteles", {"ropa": "uniforme"}],
	["actriz", {"extra": "aros"}], ["festival", {"accesorio": "humita"}], ["embajador", {"accesorio": "humita"}], ["diplomático", {"accesorio": "humita"}],
	["senado", {"accesorio": "piocha"}], ["senador", {"accesorio": "piocha"}], ["alcalde", {"accesorio": "piocha"}], ["intendenta", {"accesorio": "piocha"}],
	["vocer", {"accesorio": "microfono"}], ["periodista", {"accesorio": "microfono"}], ["comunicador", {"accesorio": "microfono"}],
	["matinales", {"accesorio": "microfono"}], ["estudiantil", {"edad": 0, "ropa": "sueter"}], ["activista", {"edad": 0, "accesorio": "chapita"}],
	["veterano", {"edad": 2}], ["eterno", {"edad": 2}], ["ex presidente", {"edad": 2}], ["sindical", {"ropa": "chaleco"}],
	["delegado", {"ropa": "chaleco"}], ["empresari", {"accesorio": "corbata"}],
	["verde", {"color_ropa": 5}], ["cop", {"color_ropa": 5}], ["humedal", {"color_ropa": 5}], ["climat", {"color_ropa": 5}],
	["roja", {"color_ropa": 1}], ["colo-colo", {"color_ropa": 6}], ["hermano", {"familia": "hermanos_gabinete"}],
]
const SINONIMOS_PELO := {"calva": "calvo", "crespo": "rizado", "crespa": "rizado", "moño": "tomate", "trenza": "cola", "colita": "cola",
	"largo": "largo", "larga": "largo", "corta": "pixie", "ondulada": "ondulado"}
const SINONIMOS_COLOR := {"negro": 0, "negra": 0, "oscuro": 1, "castaño": 2, "castaña": 2, "café": 2, "claro": 3, "rubio": 4, "rubia": 4,
	"colorín": 5, "colorina": 5, "pelirrojo": 5, "pelirroja": 5, "canoso": 6, "canosa": 6, "canas": 6, "gris": 6, "blanco": 7, "cano": 7}
const SINONIMOS_PIEL := {"muy clara": 0, "clara": 1, "blanca": 1, "media": 2, "trigueña": 2, "trigueño": 2, "morena": 3, "moreno": 3,
	"oscura": 4, "oscuro": 4, "muy oscura": 5}

static var _registro := {}  # clave -> rasgos
static var _por_nombre := {}  # alias o nombre -> clave
static var _listo := false


## Rasgos de la cara de `clave`. Si la clave está en el catálogo usa su registro (caras sin repetir); si no, la calcula con `pistas`
## ({"alias" o "nombre", "rol", "estilo", "retrato": {...}, "fem"}).
static func de(clave: String, pistas: Dictionary = {}) -> Dictionary:
	_preparar()
	if _registro.has(clave):
		return (_registro[clave] as Dictionary).duplicate(true)
	return calcular(clave, pistas, 0)


## Clave del catálogo para un personaje: su id si está registrado; si no, la de su alias o nombre; si no, la del rol del Elenco
## cuando el nombre es el de la ficha por omisión. "" si no está en el catálogo (la cara sale del nombre).
static func clave_de(id: String, nombre: String, rol: String = "") -> String:
	_preparar()
	if id != "" and _registro.has(id):
		return id
	var limpio := nombre.strip_edges()
	if _por_nombre.has(limpio):
		return String(_por_nombre[limpio])
	if rol != "" and Elenco.FICHAS.has(rol) and limpio == String(Elenco.FICHAS[rol]["nombre"]):
		return "elenco:" + rol
	return ""


## Todo el registro (clave -> rasgos), para las pruebas.
static func catalogo() -> Dictionary:
	_preparar()
	return _registro.duplicate(true)


## Olvida el registro (las pruebas cambian los datos).
static func olvidar() -> void:
	_registro.clear()
	_por_nombre.clear()
	_listo = false


## Cuántos rasgos mayores distinguen dos caras.
static func distancia(a: Dictionary, b: Dictionary) -> int:
	var n := 0
	for k in MAYORES:
		if a.get(k) != b.get(k):
			n += 1
	return n


## Peinados posibles (todos), en orden fijo.
static func peinados() -> Array[String]:
	var out: Array[String] = []
	out.append_array(PELOS_MASC)
	out.append_array(PELOS_FEM)
	return out


## Femenino (1), masculino (0) o sin dato (-1) según el artículo del alias o la pista «fem». Es gramática del alias, no una
## suposición a partir del nombre de pila.
static func presentacion(pistas: Dictionary) -> int:
	var r: Dictionary = pistas.get("retrato", {}) if pistas.get("retrato") is Dictionary else {}
	if r.has("fem"):
		return 1 if bool(r["fem"]) else 0
	if pistas.has("fem"):
		return 1 if bool(pistas["fem"]) else 0
	var alias := String(pistas.get("alias", pistas.get("nombre", ""))).strip_edges()
	if alias.begins_with("La ") or alias.begins_with("Las "):
		return 1
	if alias.begins_with("El ") or alias.begins_with("Los "):
		return 0
	return -1


## Rasgos calculados (sin registro) con la variante `sal`.
static func calcular(clave: String, pistas: Dictionary, sal: int) -> Dictionary:
	var fijos := _fijos(pistas)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(("%s|rostro|%d" % [clave, sal]).hash())
	var fam := RandomNumberGenerator.new()  # rasgos de familia (hermanos): misma forma, piel, nariz y color de pelo
	fam.seed = absi(("%s|familia" % String(fijos.get("familia", clave))).hash()) if fijos.has("familia") else rng.seed
	var fem := presentacion(pistas)
	var r := {}
	r["fem"] = fem
	r["forma"] = FORMAS[fam.randi() % FORMAS.size()]
	r["piel"] = PESO_PIEL[fam.randi() % PESO_PIEL.size()]
	var cp := fam.randi() % 6  # sin canas; gris y blanco salen por la edad
	if int(r["piel"]) >= 4:  # con piel oscura, pelo oscuro (las canas siguen saliendo por la edad)
		cp = cp % 3
	elif int(r["piel"]) == 3:
		cp = cp % 4
	r["nariz"] = NARICES[fam.randi() % NARICES.size()]
	r["edad"] = [0, 0, 1, 1, 1, 2][rng.randi() % 6]
	var nombre := String(pistas.get("alias", pistas.get("nombre", ""))).strip_edges()
	var pool: Array = PELOS_FEM if fem == 1 else (PELOS_MASC if fem == 0 else peinados())
	r["pelo"] = pool[rng.randi() % pool.size()]
	r["cejas"] = CEJAS[rng.randi() % CEJAS.size()]
	r["ojos"] = OJOS[rng.randi() % OJOS.size()]
	r["boca"] = BOCAS[rng.randi() % BOCAS.size()]
	r["separacion"] = rng.randi() % 2
	var p_lentes := float(fijos.get("lentes_prob", 0.3))
	r["lentes"] = LENTES[1 + rng.randi() % (LENTES.size() - 1)] if rng.randf() < p_lentes else ""
	r["color_lentes"] = rng.randi() % 3
	var con_barba := fem != 1 and not PELOS_FEM.has(String(r["pelo"])) and not (fem == -1 and nombre.get_slice(" ", 0).to_lower().ends_with("a"))
	r["barba"] = BARBAS[1 + rng.randi() % (BARBAS.size() - 1)] if con_barba and rng.randf() < 0.45 else ""
	var extras: Array = []
	if rng.randf() < 0.18:
		extras.append("pecas")
	if rng.randf() < 0.15:
		extras.append("lunar")
	if (fem == 1 or PELOS_FEM.has(String(r["pelo"]))) and rng.randf() < 0.5:
		extras.append("aros")
	if fem == 1 and rng.randf() < 0.22:
		extras.append("collar")
	r["extras"] = extras
	var ropas_ok: Array = ["traje", "blusa", "sueter", "traje"] if fem == 1 else ["traje", "traje", "sueter", "chaleco"]
	r["ropa"] = ropas_ok[rng.randi() % ropas_ok.size()]
	r["color_ropa"] = int(ROPA_POR_ESTILO.get(String(pistas.get("estilo", "")), rng.randi() % N_COLORES_ROPA))
	r["accesorio"] = ""
	r["color_pelo"] = cp
	_aplicar(r, fijos, rng)
	return r


static func _aplicar(r: Dictionary, f: Dictionary, rng: RandomNumberGenerator) -> void:
	## Aplica lo fijado por los datos y los guiños, y deja la edad coherente con las canas.
	for k in ["forma", "pelo", "cejas", "ojos", "nariz", "boca", "lentes", "barba", "ropa", "accesorio"]:
		if f.has(k):
			r[k] = f[k]
	for k in ["piel", "color_ropa", "edad"]:
		if f.has(k):
			r[k] = int(f[k])
	if f.has("color_pelo"):
		r["color_pelo"] = int(f["color_pelo"])
	elif bool(f.get("canas", false)):
		r["color_pelo"] = 6 + rng.randi() % 2
		if not f.has("edad"):
			r["edad"] = 2
	elif int(r["edad"]) == 2 and rng.randf() < 0.6:
		r["color_pelo"] = 6
	if f.has("extra") and not (r["extras"] as Array).has(f["extra"]):
		(r["extras"] as Array).append(f["extra"])
	if int(r["fem"]) == 1:
		r["barba"] = ""


static func _fijos(pistas: Dictionary) -> Dictionary:
	## Lo que los datos fijan: guiños del alias y `retrato` (los datos mandan sobre los guiños).
	var f := {}
	var alias := String(pistas.get("alias", pistas.get("nombre", ""))).to_lower()
	for g in GUINOS:
		if alias.contains(String(g[0])):
			f.merge(g[1] as Dictionary, true)
	var ret: Variant = pistas.get("retrato", {})
	if not ret is Dictionary:
		return f
	var d: Dictionary = ret
	if bool(d.get("canas", false)):
		f["canas"] = true
	for k in ["forma", "cejas", "ojos", "nariz", "boca", "ropa", "accesorio"]:
		if d.has(k):
			f[k] = String(d[k])
	if d.has("pelo"):
		for palabra in String(d["pelo"]).to_lower().replace("_", " ").split(" ", false):
			var w := String(palabra)
			if peinados().has(w) or SINONIMOS_PELO.has(w):
				f["pelo"] = SINONIMOS_PELO.get(w, w)
			elif SINONIMOS_COLOR.has(w):
				f["color_pelo"] = SINONIMOS_COLOR[w]
				if int(f["color_pelo"]) >= 6:
					f["canas"] = true
	if d.has("piel"):
		var p: Variant = d["piel"]
		f["piel"] = clampi(int(p), 0, N_PIELES - 1) if (p is int or p is float) else int(SINONIMOS_PIEL.get(String(p).to_lower(), 2))
	if d.has("lentes"):
		var l: Variant = d["lentes"]
		f["lentes"] = (String(l) if LENTES.has(String(l)) else "rectos") if l is String else ("rectos" if bool(l) else "")
	if d.has("barba"):
		var b: Variant = d["barba"]
		f["barba"] = (String(b) if BARBAS.has(String(b)) else ("" if String(b) in ["no", "ninguna"] else "barba")) if b is String else ("barba" if bool(b) else "")  # «no»: sin barba
	if d.has("edad"):
		var e: Variant = d["edad"]
		if e is String:
			f["edad"] = {"joven": 0, "adulto": 1, "adulta": 1, "mayor": 2, "anciano": 2, "anciana": 2}.get(String(e).to_lower(), 1)
		else:
			var n := int(e)
			f["edad"] = (0 if n < 35 else (1 if n < 58 else 2)) if n > 3 else clampi(n, 0, 2)
	return f


# --- registro del catálogo ---------------------------------------------------------------------------------------------

static func _preparar() -> void:
	if _listo:
		return
	_listo = true
	var entradas: Array = []  # [clave, pistas]
	for rol in Elenco.FICHAS:
		var fi: Dictionary = Elenco.FICHAS[rol]
		entradas.append(["elenco:" + String(rol), {"nombre": fi["nombre"], "rol": rol, "retrato": fi.get("rostro", {})}])
		_por_nombre[String(fi["nombre"])] = "elenco:" + String(rol)
	for ruta in ARCHIVOS:
		for e in _leer(ruta):
			var d: Dictionary = e
			var alias := String(d.get("alias", d.get("nombre", "")))
			entradas.append([String(d["id"]), {"alias": alias, "estilo": d.get("estilo", ""), "retrato": d.get("retrato", {})}])
			if alias != "" and not _por_nombre.has(alias):
				_por_nombre[alias] = String(d["id"])
	for e in _leer("res://data/coalicion.json"):  # jefaturas de bancada de los partidos ficticios (15-dic-2026), al final: no mueven las otras caras
		var l: Dictionary = (e as Dictionary).get("lider", {})
		if l.has("id"):
			entradas.append([String(l["id"]), {"alias": String(l["nombre"]), "retrato": l.get("retrato", {})}])
			if not _por_nombre.has(String(l["nombre"])):
				_por_nombre[String(l["nombre"])] = String(l["id"])
	var puestos: Array[PackedInt32Array] = []  # firmas de las caras ya puestas (comparar enteros es mucho más rápido)
	for en in entradas:
		var clave := String(en[0])
		if _registro.has(clave):
			continue
		var mejor := {}
		var mejor_f := PackedInt32Array()
		var mejor_d := -1
		for sal in range(40):
			var r := calcular(clave, en[1], sal)
			var fr := _firma(r)
			var dmin := 99
			for otra in puestos:
				var d := 0
				for i in range(fr.size()):
					if fr[i] != otra[i]:
						d += 1
				dmin = mini(dmin, d)
				if dmin < DISTANCIA_MIN:
					break
			if dmin > mejor_d:
				mejor = r
				mejor_f = fr
				mejor_d = dmin
			if dmin >= DISTANCIA_MIN:
				break
		RostroVestuario.vestir(mejor, String(((en[1] as Dictionary).get("retrato", {}) as Dictionary).get("rasgo_visual", "")))  # después de elegir la cara: no la cambia
		_registro[clave] = mejor
		puestos.append(mejor_f)


static func _firma(r: Dictionary) -> PackedInt32Array:
	var f := PackedInt32Array()
	for k in MAYORES:
		f.append(str(r.get(k)).hash())
	return f


static func _leer(ruta: String) -> Array:
	## Lista de fichas con «id» de un JSON (lista, o diccionario con listas dentro). [] si no existe.
	if not FileAccess.file_exists(ruta):
		return []
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	var out: Array = []
	var fuentes: Array = j if j is Array else ((j as Dictionary).values() if j is Dictionary else [])
	for v in fuentes:
		if v is Dictionary and (v as Dictionary).has("id"):
			out.append(v)
		elif v is Array:
			for w in v:
				if w is Dictionary and (w as Dictionary).has("id"):
					out.append(w)
	return out
