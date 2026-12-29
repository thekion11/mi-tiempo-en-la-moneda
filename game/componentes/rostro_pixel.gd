class_name RostroPixel
extends RefCounted
## Arma la cuadrícula de pixel art de un personaje (COLUMNAS × FILAS códigos de color) a partir de sus rasgos (RostroRasgos), su rol
## (accesorio del Elenco) y su expresión: neutral, contento, molesto o preocupado (cejas, ojos, boca, rubor, sudor y vena de enojo),
## más el parpadeo y la boca abierta al hablar. Luz desde arriba a la izquierda: borde claro a la izquierda, sombra a la derecha y
## bajo el pelo y el mentón; contorno oscuro en la silueta. Los colores son mezclas de la paleta congelada (tests/test_paleta.gd).
## El pelo y la barba están en RostroPelo; los lentes, la ropa y los accesorios en RostroAccesorios. Solo presentación.

const COLUMNAS := 32
const FILAS := 36
const ARRIBA := 6  # primera fila de la cabeza
const EXPRESIONES: Array[String] = ["neutral", "contento", "molesto", "preocupado"]
const ALIAS_EXPRESION := {"feliz": "contento", "alegre": "contento", "enojado": "molesto", "enojada": "molesto", "triste": "preocupado",
	"preocupada": "preocupado", "contenta": "contento", "molesta": "molesto"}
## Medio ancho de la cabeza por fila, desde ARRIBA hasta el mentón.
const PERFILES := {
	"ovalada": [5, 7, 8, 8, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 8, 8, 7, 6, 5, 4],
	"redonda": [5, 7, 8, 9, 9, 10, 10, 10, 10, 10, 10, 10, 10, 9, 9, 8, 7, 6, 5, 3],
	"cuadrada": [6, 8, 8, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 8, 8, 7, 6],
	"alargada": [5, 6, 7, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 7, 7, 6, 5, 4, 3],
	"corazon": [6, 8, 9, 9, 9, 9, 9, 9, 9, 9, 9, 8, 8, 7, 7, 6, 5, 4, 3, 2],
	"mofletuda": [4, 6, 7, 8, 8, 8, 8, 9, 9, 9, 10, 10, 10, 10, 9, 9, 8, 7, 6, 4],
}
enum { VACIO, PIEL, PIEL_SOMBRA, PIEL_LUZ, ARRUGA, PELO, PELO_SOMBRA, PELO_LUZ, CEJA, OJO, OJO_BLANCO, BRILLO, MEJILLA, RUBOR, BOCA,
	LENGUA, DIENTE, BARBA_SOMBRA, ROPA, ROPA_SOMBRA, ROPA_LUZ, CAMISA, CAMISA_SOMBRA, CORBATA, CORBATA_SOMBRA, LENTE, LENTE_BRILLO,
	METAL, ACC_A, ACC_B, ACC_C, CASCO, SUDOR, VENA, PRENDA, PRENDA_SOMBRA, PRENDA_LUZ, CONTORNO }

const MEMORIA_MAX := 400

static var _memoria := {}  # clave de la cara y su estado -> cuadrícula

var rejilla: Array[PackedInt32Array] = []
var rasgos: Dictionary = {}
var rol := ""
var emocion := "neutral"
var perfil: Array = []
var mento := 25  # fila del mentón
var sep := 0  # 1: ojos más separados


## Nombre canónico de una expresión (acepta «feliz», «enojado», «triste»…); lo desconocido es «neutral».
static func expresion(e: String) -> String:
	var k := String(ALIAS_EXPRESION.get(e, e))
	return k if EXPRESIONES.has(k) else "neutral"


## Cuadrícula completa del personaje (filas compartidas desde la memoria: no se modifican). Las mismas caras se repiten en
## listas, diálogos y avisos, así que se guardan las últimas MEMORIA_MAX.
static func cuadricula(p_rasgos: Dictionary, p_rol: String, p_emocion: String, parpado: bool, boca_abierta: bool) -> Array[PackedInt32Array]:
	var k := "%d|%s|%s|%d|%d" % [p_rasgos.hash(), p_rol, p_emocion, int(parpado), int(boca_abierta)]
	if _memoria.has(k):
		return _memoria[k]
	if _memoria.size() >= MEMORIA_MAX:
		_memoria.clear()
	var g := construir(p_rasgos, p_rol, p_emocion, parpado, boca_abierta).rejilla
	_memoria[k] = g
	return g


## Cuadrícula completa del personaje, armada de nuevo.
static func construir(p_rasgos: Dictionary, p_rol: String, p_emocion: String, parpado: bool, boca_abierta: bool) -> RostroPixel:
	var r := RostroPixel.new()
	r.rasgos = p_rasgos
	r.rol = p_rol
	r.emocion = expresion(p_emocion)
	r.perfil = PERFILES.get(String(p_rasgos.get("forma", "ovalada")), PERFILES["ovalada"])
	r.mento = ARRIBA + r.perfil.size() - 1
	r.sep = int(p_rasgos.get("separacion", 0))
	for f in range(FILAS):
		var fila := PackedInt32Array()
		fila.resize(COLUMNAS)
		fila.fill(VACIO)
		r.rejilla.append(fila)
	RostroPelo.atras(r)
	RostroAccesorios.cuerpo(r)
	r._cabeza()
	RostroPelo.barba(r)
	r._nariz()
	r._boca(boca_abierta)
	r._ojos(parpado)
	r._cejas()
	r._marcas()
	RostroAccesorios.lentes(r)
	RostroPelo.frente(r)
	RostroAccesorios.encima(r)
	r._efectos()
	r._contorno()
	return r


# --- primitivas ----------------------------------------------------------------------------------------------------------

## Pone `cod` en (fila, columna) si cae en la cuadrícula.
func pon(f: int, c: int, cod: int) -> void:
	if f >= 0 and f < FILAS and c >= 0 and c < COLUMNAS:
		rejilla[f][c] = cod


## Código en (fila, columna); VACIO fuera de la cuadrícula.
func en(f: int, c: int) -> int:
	return rejilla[f][c] if f >= 0 and f < FILAS and c >= 0 and c < COLUMNAS else VACIO


## Rectángulo de `cod` entre (f0, c0) y (f1, c1), incluidos.
func caja(f0: int, c0: int, f1: int, c1: int, cod: int) -> void:
	var a := maxi(c0, 0)
	var b := mini(c1, COLUMNAS - 1)
	if a > b:
		return
	for f in range(maxi(f0, 0), mini(f1, FILAS - 1) + 1):
		var fila: PackedInt32Array = rejilla[f]
		for c in range(a, b + 1):
			fila[c] = cod
		rejilla[f] = fila


## Lo mismo a ambos lados del eje (columnas 15 y 16): `x` cuenta desde el borde exterior del ojo izquierdo (columna 11 - sep).
func par(f: int, x: int, cod: int) -> void:
	pon(f, 11 - sep + x, cod)
	pon(f, 20 + sep - x, cod)


## Simétrico respecto del eje de la cara: columna `c` (izquierda) y su espejo.
func espejo(f: int, c: int, cod: int) -> void:
	pon(f, c, cod)
	pon(f, COLUMNAS - 1 - c, cod)


## Medio ancho de la cabeza en la fila `f` (0 fuera de la cabeza).
func ancho(f: int) -> int:
	var i := f - ARRIBA
	return int(perfil[i]) if i >= 0 and i < perfil.size() else 0


## Columna izquierda y derecha de la cabeza en la fila `f`.
func izq(f: int) -> int:
	return 16 - ancho(f)


func der(f: int) -> int:
	return 15 + ancho(f)


## ¿La celda es piel de la cara (sin rasgos encima)?
func es_piel(f: int, c: int) -> bool:
	return en(f, c) in [PIEL, PIEL_SOMBRA, PIEL_LUZ]


# --- cabeza y cara -------------------------------------------------------------------------------------------------------

func _cabeza() -> void:
	for f in range(mento + 1, 30):  # cuello (detrás de la ropa, delante del pelo largo), con sombra bajo el mentón y a la derecha
		for c in range(13, 19):
			if en(f, c) in [VACIO, PELO, PELO_SOMBRA, PELO_LUZ]:
				pon(f, c, PIEL_SOMBRA if f <= mento + 1 or c == 18 else PIEL)
	for f in range(ARRIBA, mento + 1):
		var a := izq(f)
		var b := der(f)
		caja(f, a, f, b, PIEL)
		pon(f, b, PIEL_SOMBRA)
		if f >= ARRIBA + 12:
			pon(f, b - 1, PIEL_SOMBRA)
		if f > ARRIBA + 1 and f < ARRIBA + 14:
			pon(f, a, PIEL_LUZ)
	caja(mento, izq(mento), mento, der(mento), PIEL_SOMBRA)
	for f in [14, 15, 16]:  # orejas
		var a := izq(f) - 1
		var b := der(f) + 1
		pon(f, a, PIEL if f != 15 else PIEL_SOMBRA)
		pon(f, b, PIEL_SOMBRA)
	if int(rasgos.get("edad", 0)) == 0 or int(rasgos.get("fem", -1)) == 1 or emocion == "contento":
		for x in [-1, 0]:
			par(19, x, MEJILLA)


func _nariz() -> void:
	match String(rasgos.get("nariz", "boton")):
		"recta":
			caja(16, 16, 18, 16, PIEL_SOMBRA)
			pon(16, 15, PIEL_LUZ)
			caja(18, 15, 18, 16, PIEL_SOMBRA)
		"ancha":
			pon(17, 16, PIEL_SOMBRA)
			caja(18, 14, 18, 17, PIEL_SOMBRA)
			pon(18, 14, ARRUGA)
			pon(18, 17, ARRUGA)
		"aguilena":
			caja(15, 16, 18, 16, PIEL_SOMBRA)
			pon(17, 17, PIEL_SOMBRA)
			pon(15, 15, PIEL_LUZ)
			caja(18, 15, 18, 16, ARRUGA)
		"larga":
			caja(15, 16, 19, 16, PIEL_SOMBRA)
			pon(16, 15, PIEL_LUZ)
			caja(19, 15, 19, 16, ARRUGA)
		_:
			pon(17, 16, PIEL_SOMBRA)
			caja(18, 15, 18, 16, PIEL_SOMBRA)
			pon(17, 15, PIEL_LUZ)


func _boca(abierta: bool) -> void:
	var forma := String(rasgos.get("boca", "normal"))
	var c0 := 13
	var c1 := 18
	if forma == "ancha":
		c0 = 12
		c1 = 19
	elif forma == "fina":
		c0 = 14
		c1 = 17
	if abierta:
		caja(21, c0 + 1, 21, c1 - 1, BOCA)
		caja(22, c0 + 1, 22, c1 - 1, BOCA)
		caja(22, c0 + 2, 22, c1 - 2, LENGUA)
		if emocion == "contento":
			caja(21, c0 + 2, 21, c1 - 2, DIENTE)
			pon(20, c0, BOCA)
			pon(20, c1, BOCA)
		else:
			caja(23, c0 + 2, 23, c1 - 2, BOCA)
		return
	match emocion:
		"contento":
			pon(20, c0, BOCA)
			pon(20, c1, BOCA)
			caja(21, c0 + 1, 21, c1 - 1, BOCA)
			caja(21, c0 + 2, 21, c1 - 2, DIENTE)
			caja(22, c0 + 2, 22, c1 - 2, BOCA)
		"molesto":
			caja(21, c0 + 1, 21, c1 - 1, BOCA)
			pon(22, c0, BOCA)
			pon(22, c1, BOCA)
		"preocupado":
			for c in range(c0 + 1, c1):
				pon(21 + ((c - c0) / 2) % 2, c, BOCA)
		_:
			caja(21, c0 + 1, 21, c1 - 1, BOCA)
	if forma == "gruesa" and emocion != "contento":
		caja(22, c0 + 2, 22, c1 - 2, MEJILLA)


func _ojos(parpado: bool) -> void:
	var tipo := String(rasgos.get("ojos", "punto"))
	if emocion == "contento":  # ojos cerrados de risa: arco hacia arriba
		for x in [0, 2]:
			par(15, x, OJO)
		par(14, 1, OJO)
		return
	if parpado:
		for x in range(3):
			par(15, x, OJO)
		return
	match tipo:
		"almendra":
			for x in range(3):
				par(14, x, OJO)
			par(15, 0, OJO_BLANCO)
			par(15, 1, OJO)
			par(15, 2, OJO)
			par(14, 2, BRILLO)
		"grandes":
			for x in range(3):
				par(13, x, OJO)
			par(14, 0, OJO_BLANCO)
			par(15, 0, OJO_BLANCO)
			for f in [14, 15]:
				for x in [1, 2]:
					par(f, x, OJO)
			par(14, 1, BRILLO)
		"chicos":
			par(15, 1, OJO)
			par(15, 2, OJO)
		_:
			for f in [14, 15]:
				for x in [1, 2]:
					par(f, x, OJO)
			par(14, 1, BRILLO)
			if int(rasgos.get("piel", 0)) >= 4:  # en piel oscura el blanco del ojo marca la mirada
				par(15, 0, OJO_BLANCO)
	if tipo == "cansados":
		par(16, 0, ARRUGA)
		par(16, 1, ARRUGA)
	match emocion:
		"molesto":  # párpado bajo: mirada dura
			for x in range(3):
				par(14 if tipo != "grandes" else 13, x, CEJA)
		"preocupado":  # ojos abiertos con la pupila chica
			for f in [14, 15]:
				par(f, 0, OJO_BLANCO)
				par(f, 1, OJO)
				par(f, 2, OJO_BLANCO)
			par(14, 1, BRILLO)
			par(15, 1, OJO)


func _cejas() -> void:
	var tipo := String(rasgos.get("cejas", "rectas"))
	var grosor := 2 if tipo in ["gruesas", "pobladas"] else 1
	var xs := [0, 1, 2] if tipo != "finas" else [0, 1]
	if tipo == "pobladas":
		xs = [-1, 0, 1, 2]
	var base := 12 if String(rasgos.get("lentes", "")) == "" and not rol in ["hacienda"] else 11
	for x in xs:
		var f := base
		match emocion:
			"contento":
				f = base - 1 - (1 if x == 1 else 0)
			"molesto":
				f = base - 1 + clampi(x, 0, 2)
			"preocupado":
				f = base + 1 - clampi(x, 0, 2)
			_:
				if tipo == "arqueadas" and x == 1:
					f = base - 1
		for g in range(grosor):
			par(f - g, x, CEJA)


func _marcas() -> void:
	## Edad, pecas y lunar.
	var edad := int(rasgos.get("edad", 0))
	if edad >= 1:
		espejo(19, 12, ARRUGA)
	if edad >= 2:
		for c in [13, 14, 15]:
			if es_piel(ARRIBA + 4, c):
				espejo(ARRIBA + 4, c, ARRUGA)
		par(14, -1, ARRUGA)
		par(16, -1, ARRUGA)
		par(16, 0, ARRUGA)
		par(16, 1, ARRUGA)
	var ex: Array = rasgos.get("extras", [])
	if ex.has("pecas"):
		for p in [Vector2i(17, 0), Vector2i(18, 1), Vector2i(18, -1)]:
			if es_piel(p.x, 11 - sep + p.y):
				par(p.x, p.y, PIEL_SOMBRA)
	if ex.has("lunar"):
		pon(20, 20 + sep, CEJA)


func _efectos() -> void:
	## Marcas de la expresión: rubor y vena de enojo; gota de sudor de preocupación.
	match emocion:
		"molesto":
			for x in [-1, 0, 1]:
				if es_piel(18, 11 - sep + x):
					par(18, x, RUBOR)
				if es_piel(19, 11 - sep + x):
					par(19, x, RUBOR)
			var c := der(ARRIBA + 3) + 2
			for p in [Vector2i(0, 0), Vector2i(0, 2), Vector2i(1, 1), Vector2i(2, 0), Vector2i(2, 2)]:
				pon(ARRIBA + 1 + p.x, mini(c + p.y, COLUMNAS - 2), VENA)
		"preocupado":
			var c := der(ARRIBA + 6) + 2
			pon(ARRIBA + 4, c, SUDOR)
			caja(ARRIBA + 5, c, ARRIBA + 6, c + 1, SUDOR)
			caja(ARRIBA + 7, c, ARRIBA + 7, c + 1, SUDOR)
			pon(ARRIBA + 5, c, BRILLO)


func _contorno() -> void:
	## Borde oscuro en las celdas vacías que tocan la silueta (acceso directo a las filas: es el paso más caro).
	var marcas := PackedInt32Array()
	for f in range(FILAS):
		var fila: PackedInt32Array = rejilla[f]
		var sup: PackedInt32Array = rejilla[f - 1] if f > 0 else PackedInt32Array()
		var inf: PackedInt32Array = rejilla[f + 1] if f < FILAS - 1 else PackedInt32Array()
		for c in range(COLUMNAS):
			if fila[c] != VACIO:
				continue
			if (c > 0 and fila[c - 1] != VACIO) or (c < COLUMNAS - 1 and fila[c + 1] != VACIO) \
					or (f > 0 and sup[c] != VACIO) or (f < FILAS - 1 and inf[c] != VACIO):
				marcas.append(f * COLUMNAS + c)
	for m in marcas:
		rejilla[m / COLUMNAS][m % COLUMNAS] = CONTORNO


# --- colores -------------------------------------------------------------------------------------------------------------

## Colores por código (índice = código), todos mezclas de la paleta congelada.
static func colores(p_rasgos: Dictionary, p_rol: String) -> Array[Color]:
	var negro := Color.BLACK
	var pieles: Array[Color] = [Tema.CREMA.lerp(Tema.BAJA, 0.16), Tema.CREMA.lerp(Tema.BAJA, 0.3), Tema.CREMA.lerp(Tema.BAJA, 0.46).lerp(Tema.ORO, 0.08),
		Tema.ORO.lerp(Tema.BAJA, 0.6).lerp(negro, 0.18), Tema.BAJA.lerp(negro, 0.38).lerp(Tema.ORO, 0.1), Tema.BAJA.lerp(negro, 0.56)]
	var pelos: Array[Color] = [Tema.OCEANO.lerp(negro, 0.55), Tema.BAJA.lerp(negro, 0.66), Tema.BAJA.lerp(negro, 0.45),
		Tema.ORO.lerp(Tema.BAJA, 0.5).lerp(negro, 0.22), Tema.ORO.lerp(Tema.CREMA, 0.12), Tema.ROJO.lerp(Tema.BAJA, 0.45),
		Tema.CREMA.lerp(Tema.OCEANO, 0.38), Tema.CREMA.lerp(Tema.OCEANO, 0.12)]
	var ropas: Array[Color] = [Tema.PANEL.lightened(0.08), Tema.ROJO.lerp(negro, 0.28), Tema.SUBE.lerp(Tema.OCEANO, 0.45),
		Tema.PANEL.lerp(Tema.CELESTE, 0.38), Tema.ORO.lerp(Tema.BAJA, 0.3).lerp(negro, 0.3), Tema.SUBE.lerp(negro, 0.22),
		Tema.CREMA.lerp(Tema.OCEANO, 0.06), Tema.OCEANO.lerp(Tema.CREMA, 0.28)]
	var piel: Color = pieles[clampi(int(p_rasgos.get("piel", 1)), 0, pieles.size() - 1)]
	var pelo: Color = pelos[clampi(int(p_rasgos.get("color_pelo", 0)), 0, pelos.size() - 1)]
	var ropa: Color = ropas[clampi(int(p_rasgos.get("color_ropa", 0)), 0, ropas.size() - 1)]
	var tipo_ropa := String(p_rasgos.get("ropa", "traje"))
	if tipo_ropa == "uniforme":
		ropa = Tema.SUBE.lerp(negro, 0.5).lerp(Tema.ORO, 0.22)
	elif tipo_ropa == "bata":
		ropa = Tema.CREMA.lerp(Tema.CELESTE, 0.08)
	var honda := int(p_rasgos.get("piel", 1)) >= 5  # en la piel más oscura, nariz, cejas y boca con más contraste
	var sombra := Tema.BAJA.lerp(negro, 0.92 if honda else 0.5)
	var cl := int(p_rasgos.get("color_lentes", 0))
	var lente: Color = [Tema.OCEANO.lerp(negro, 0.5), Tema.ORO.lerp(negro, 0.2), Tema.BAJA.lerp(negro, 0.55)][cl % 3]
	if String(p_rasgos.get("lentes", "")) == "gruesos":
		lente = Tema.OCEANO.lerp(negro, 0.7)
	var acc := RostroAccesorios.colores_rol(p_rol)
	var cols: Array[Color] = []
	cols.resize(CONTORNO + 1)
	cols[VACIO] = Color(Tema.OCEANO, 0.0)
	cols[PIEL] = piel
	cols[PIEL_SOMBRA] = piel.lerp(sombra, 0.45 if honda else 0.26)
	cols[PIEL_LUZ] = piel.lerp(Color.WHITE, 0.16)
	cols[ARRUGA] = piel.lerp(sombra, 0.45)
	cols[PELO] = pelo
	cols[PELO_SOMBRA] = pelo.lerp(negro, 0.32)
	cols[PELO_LUZ] = pelo.lerp(Color.WHITE, 0.24)
	cols[CEJA] = pelo.lerp(negro, 0.8 if honda else 0.45) if int(p_rasgos.get("color_pelo", 0)) < 6 else pelo.lerp(Tema.OCEANO, 0.5)
	cols[OJO] = Tema.OCEANO.lerp(negro, 0.65)
	cols[OJO_BLANCO] = Tema.CREMA
	cols[BRILLO] = Color.WHITE
	cols[MEJILLA] = piel.lerp(Tema.BAJA, 0.42)
	cols[RUBOR] = piel.lerp(Tema.ROJO, 0.55)
	cols[BOCA] = Tema.ROJO.lerp(Tema.BAJA, 0.35).lerp(negro, 0.12) if honda else Tema.ROJO.lerp(negro, 0.55)
	cols[LENGUA] = Tema.BAJA.lerp(Tema.ROJO, 0.4)
	cols[DIENTE] = Tema.CREMA
	cols[BARBA_SOMBRA] = piel.lerp(pelo, 0.38)
	cols[ROPA] = ropa
	cols[ROPA_SOMBRA] = ropa.lerp(negro, 0.3)
	cols[ROPA_LUZ] = ropa.lerp(Color.WHITE, 0.18)
	cols[CAMISA] = Tema.CREMA if tipo_ropa != "bata" else Tema.PANEL.lerp(Tema.CELESTE, 0.3)
	cols[CAMISA_SOMBRA] = cols[CAMISA].lerp(Tema.OCEANO, 0.22)
	cols[CORBATA] = acc[0]
	cols[CORBATA_SOMBRA] = acc[0].lerp(negro, 0.3)
	cols[LENTE] = lente
	cols[LENTE_BRILLO] = Tema.CREMA.lerp(Tema.CELESTE, 0.35)
	cols[METAL] = Tema.ORO.lerp(negro, 0.12)
	cols[ACC_A] = acc[1]
	cols[ACC_B] = acc[2]
	cols[ACC_C] = acc[3]
	cols[CASCO] = Tema.ESCALA_APROBACION[1].lerp(Tema.ORO, 0.35)
	cols[SUDOR] = Tema.CELESTE.lerp(Tema.CREMA, 0.35)
	cols[VENA] = Tema.ROJO
	cols[CONTORNO] = Tema.OCEANO.lerp(negro, 0.5)
	RostroVestuario.pintar(cols, p_rasgos)
	return cols
