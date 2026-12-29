class_name RostroAccesorios
extends RefCounted
## Ropa, lentes y accesorios de RostroPixel. La ropa sale de los rasgos (traje, blusa, suéter, bata, camiseta, uniforme o chaleco);
## los accesorios, del rol del Elenco (anteojos dorados de Hacienda, audífono de la vocería, teléfono de redes, casco de empresas,
## portapapeles de la asistente, banda presidencial, bufanda de la oposición, piocha del Congreso, humita de la Cancillería) o de
## los guiños del alias (estetoscopio, casco, humita, piocha, micrófono, chapita, cintillo). Solo presentación.

const POR_ROL := {"hacienda": ["lentes_oro", "corbata"], "vocera": ["audifono"], "redes": ["telefono"], "empresas": ["casco"],
	"asistente": ["portapapeles"], "presidente": ["banda"], "oposicion": ["bufanda"], "congreso": ["corbata", "piocha"],
	"mundo": ["humita"], "jefe_gabinete": ["corbata"], "ministro": ["corbata"]}
const HOMBRO := {28: 7, 29: 11, 30: 13}  # medio ancho del cuerpo por fila (desde la 31: 14)


## Colores del rol: [corbata, accesorio A, B y C].
static func colores_rol(rol: String) -> Array[Color]:
	var negro := Color.BLACK
	var corbata := Tema.ROJO.lerp(negro, 0.18)
	match rol:
		"hacienda":
			return [corbata, Tema.ORO.lerp(negro, 0.15), Tema.ROJO, Tema.CREMA]
		"vocera":
			return [corbata, Tema.OCEANO.lerp(negro, 0.3), Tema.PANEL.lightened(0.25), Tema.ROJO]
		"redes":
			return [corbata, Tema.OCEANO.lerp(negro, 0.5), Tema.SUBE.lerp(Tema.CREMA, 0.35), Tema.CREMA]
		"empresas":
			return [corbata, Tema.ORO, Tema.ORO.lerp(Tema.BAJA, 0.45), Tema.CREMA]
		"asistente":
			return [corbata, Tema.BAJA.lerp(negro, 0.42), Tema.CREMA, Tema.PANEL]
		"presidente":
			return [corbata, Tema.PANEL.lerp(Tema.CELESTE, 0.25), Tema.CREMA, Tema.ROJO]
		"oposicion":
			return [corbata, Tema.ESCALA_APROBACION[1], Tema.ESCALA_APROBACION[1].lerp(negro, 0.25), Tema.CREMA]
		"jefe_gabinete", "ministro":
			return [Tema.OCEANO.lerp(Tema.ROJO, 0.45), Tema.ORO, Tema.OCEANO.lerp(negro, 0.3), Tema.ROJO.lerp(negro, 0.1)]
	return [corbata, Tema.ORO, Tema.OCEANO.lerp(negro, 0.3), Tema.ROJO.lerp(negro, 0.1)]


## Accesorios del personaje: los de su rol y el de sus rasgos.
static func lista(r: RostroPixel) -> Array:
	var out: Array = (POR_ROL.get(r.rol, []) as Array).duplicate()
	var propio := String(r.rasgos.get("accesorio", ""))
	if propio != "" and not out.has(propio):
		out.append(propio)
	for x: String in r.rasgos.get("lleva", []):  # lo que dice su rasgo_visual (RostroVestuario)
		if not out.has(x):
			out.append(x)
	return out


static func _medio(f: int) -> int:
	return int(HOMBRO.get(f, 14))


## Ropa (antes de la cabeza: el cuello queda detrás del cuello de la camisa).
static func cuerpo(r: RostroPixel) -> void:
	for f in range(28, RostroPixel.FILAS):
		var m := _medio(f)
		r.caja(f, 16 - m, f, 15 + m, RostroPixel.ROPA)
		r.pon(f, 15 + m, RostroPixel.ROPA_SOMBRA)
		r.pon(f, 14 + m, RostroPixel.ROPA_SOMBRA)
		if f >= 30 and f <= 31:
			r.pon(f, 16 - m + 1, RostroPixel.ROPA_LUZ)
	r.caja(32, 7, RostroPixel.FILAS - 1, 7, RostroPixel.ROPA_SOMBRA)  # brazos
	r.caja(32, 24, RostroPixel.FILAS - 1, 24, RostroPixel.ROPA_SOMBRA)
	var tipo := String(r.rasgos.get("ropa", "traje"))
	var fem := int(r.rasgos.get("fem", -1)) == 1 or RostroRasgos.PELOS_FEM.has(String(r.rasgos.get("pelo", "")))
	var acc := lista(r)
	var con_corbata := acc.has("corbata") or (tipo == "traje" and not fem) or (tipo == "chaleco" and not fem)
	if acc.has("humita") or acc.has("sin_corbata") or acc.has("alzacuello"):
		con_corbata = false
	match tipo:
		"blusa":
			r.caja(28, 12, 28, 19, RostroPixel.PIEL)
			r.caja(29, 13, 29, 18, RostroPixel.PIEL)
			r.caja(30, 14, 30, 17, RostroPixel.PIEL_SOMBRA)
			for p in [Vector2i(29, 12), Vector2i(30, 13), Vector2i(31, 14), Vector2i(31, 15)]:
				r.espejo(p.x, p.y, RostroPixel.ROPA_LUZ)
		"sueter":
			r.caja(28, 12, 28, 19, RostroPixel.CAMISA)
			r.espejo(29, 12, RostroPixel.CAMISA)
			r.espejo(29, 13, RostroPixel.CAMISA_SOMBRA)
			r.caja(RostroPixel.FILAS - 1, 3, RostroPixel.FILAS - 1, 28, RostroPixel.ROPA_SOMBRA)
		"camiseta":
			r.caja(28, 12, 28, 19, RostroPixel.ROPA_LUZ)
			r.caja(31, 2, 31, 4, RostroPixel.CAMISA)
			r.caja(31, 27, 31, 29, RostroPixel.CAMISA)
			r.caja(31, 20, 32, 21, RostroPixel.METAL)
		"uniforme":
			r.caja(28, 12, 28, 19, RostroPixel.ROPA_SOMBRA)
			for f in [30, 32, 34]:
				r.pon(f, 15, RostroPixel.METAL)
			r.caja(29, 4, 29, 7, RostroPixel.METAL)
			r.caja(29, 24, 29, 27, RostroPixel.METAL)
			r.caja(31, 9, 31, 11, RostroPixel.ACC_C)
		"chaleco":
			for f in range(28, RostroPixel.FILAS):
				var m := _medio(f)
				r.caja(f, 16 - m, f, 16 - m + 3, RostroPixel.CAMISA)
				r.caja(f, 12 + m, f, 15 + m, RostroPixel.CAMISA_SOMBRA if f > 29 else RostroPixel.CAMISA)
			_escote(r, RostroPixel.CAMISA, con_corbata)
		"parka", "poleron", "camisa":
			RostroVestuario.ropa(r, tipo)
		_:  # traje y bata: solapas y escote en V
			_escote(r, RostroPixel.CAMISA, con_corbata)
			if tipo == "bata":
				r.caja(32, 8, 32, 10, RostroPixel.ROPA_SOMBRA)
				r.pon(31, 9, RostroPixel.METAL)


static func _escote(r: RostroPixel, cod: int, corbata: bool) -> void:
	r.caja(28, 13, 29, 18, cod)
	r.caja(30, 14, 30, 17, cod)
	r.caja(31, 15, 31, 16, cod)
	for p in [Vector2i(29, 12), Vector2i(30, 13), Vector2i(31, 14), Vector2i(32, 14), Vector2i(32, 15)]:
		r.espejo(p.x, p.y, RostroPixel.ROPA_SOMBRA)
	r.espejo(28, 12, RostroPixel.CAMISA_SOMBRA)
	if corbata:
		r.caja(29, 15, 29, 16, RostroPixel.CORBATA_SOMBRA)
		r.caja(30, 15, RostroPixel.FILAS - 2, 16, RostroPixel.CORBATA)
		r.pon(RostroPixel.FILAS - 1, 15, RostroPixel.CORBATA)
		r.caja(31, 16, 33, 16, RostroPixel.CORBATA_SOMBRA)


## Lentes: marco sobre los ojos, puente, patillas hasta la oreja y un brillo en el cristal.
static func lentes(r: RostroPixel) -> void:
	var tipo := String(r.rasgos.get("lentes", ""))
	var cod := RostroPixel.LENTE
	if lista(r).has("lentes_oro"):
		tipo = "rectos" if tipo == "" else tipo
		cod = RostroPixel.ACC_A
	if tipo == "":
		return
	var f0 := 13 if tipo != "medialuna" else 15
	var f1 := 16
	for x in range(-1, 4):
		var esquina := x == -1 or x == 3
		for f in [f0, f1]:
			if (tipo == "redondos" and esquina) or (tipo == "medialuna" and f == f0 and not esquina):
				continue
			r.par(f, x, cod)
	for f in range(f0 + 1, f1):
		r.par(f, -1, cod)
		r.par(f, 3, cod)
	if tipo == "gruesos":
		for x in range(-1, 4):
			r.par(f0 - 1, x, cod)
	var puente := f0 + 1 if tipo != "medialuna" else f0
	r.caja(puente, 15 - r.sep, puente, 16 + r.sep, cod)
	for c in range(r.izq(puente), 10 - r.sep):
		r.espejo(puente, c, cod)
	if r.es_piel(14, 11 - r.sep):
		r.par(14, 0, RostroPixel.LENTE_BRILLO)


## Accesorios que van encima de todo (sombreros, banda, bufanda, objetos en la mano) y aros y collar.
static func encima(r: RostroPixel) -> void:
	var t := RostroPixel.ARRIBA
	var ex: Array = r.rasgos.get("extras", [])
	if ex.has("aros"):
		for f in [17, 18]:
			r.espejo(f, r.izq(16) - 1, RostroPixel.METAL)
	if ex.has("collar"):
		for c in range(12, 20, 2):
			r.pon(28 if String(r.rasgos.get("ropa", "")) != "blusa" else 29, c, RostroPixel.METAL)
	for a in lista(r):
		match String(a):
			"casco":
				r.caja(t - 3, 12, t - 3, 19, RostroPixel.CASCO)
				r.caja(t - 2, 10, t - 2, 21, RostroPixel.CASCO)
				r.caja(t - 1, 9, t + 1, 22, RostroPixel.CASCO)
				r.caja(t + 2, r.izq(t + 2) - 2, t + 2, r.der(t + 2) + 2, RostroPixel.METAL)
				r.caja(t - 3, 15, t + 1, 16, RostroPixel.METAL)
				r.caja(t - 2, 12, t - 1, 12, RostroPixel.BRILLO)
			"cintillo":
				r.caja(t + 1, r.izq(t + 1) - 1, t + 1, r.der(t + 1) + 1, RostroPixel.ACC_C)
			"audifono":
				r.caja(t - 2, 11, t - 2, 20, RostroPixel.ACC_A)
				for f in range(t - 1, 13):
					r.espejo(f, 16 - RostroPelo._hw(r, f) - 2, RostroPixel.ACC_A)
				r.caja(13, r.izq(15) - 2, 17, r.izq(15), RostroPixel.ACC_A)
				r.caja(14, r.izq(15) - 1, 16, r.izq(15) - 1, RostroPixel.ACC_B)
				r.caja(13, r.der(15), 17, r.der(15) + 2, RostroPixel.ACC_A)
				r.caja(19, r.izq(19) - 1, 19, 11, RostroPixel.ACC_A)
				r.caja(19, 12, 20, 12, RostroPixel.ACC_C)
			"banda":
				for f in range(29, RostroPixel.FILAS):
					var c := 5 + (f - 29) * 2
					r.caja(f, c, f, c + 1, RostroPixel.ACC_A)
					r.caja(f, c + 2, f, c + 3, RostroPixel.ACC_B)
					r.caja(f, c + 4, f, c + 5, RostroPixel.ACC_C)
			"bufanda":
				r.caja(r.mento + 1, 11, 28, 20, RostroPixel.ACC_A)
				r.caja(r.mento + 2, 11, r.mento + 2, 20, RostroPixel.ACC_B)
				r.caja(29, 17, 34, 19, RostroPixel.ACC_A)
				r.caja(31, 17, 31, 19, RostroPixel.ACC_B)
				r.caja(35, 17, 35, 19, RostroPixel.ACC_B)
			"portapapeles":
				r.caja(29, 21, 35, 28, RostroPixel.ACC_A)
				r.caja(30, 22, 35, 27, RostroPixel.ACC_B)
				r.caja(29, 24, 29, 25, RostroPixel.ACC_C)
				for f in [31, 33]:
					r.caja(f, 23, f, 26, RostroPixel.ACC_C)
				r.caja(32, 19, 34, 21, RostroPixel.PIEL)
			"telefono":
				r.caja(27, 22, 33, 26, RostroPixel.ACC_A)
				r.caja(28, 23, 31, 25, RostroPixel.ACC_B)
				r.pon(32, 24, RostroPixel.ACC_C)
				r.caja(32, 20, 34, 22, RostroPixel.PIEL)
				r.caja(34, 22, 35, 26, RostroPixel.PIEL)
			"piocha":
				r.caja(31, 9, 32, 10, RostroPixel.ACC_A)
				r.pon(31, 9, RostroPixel.BRILLO)
			"humita":
				for c in [12, 13, 14]:
					r.espejo(28, c, RostroPixel.ACC_C)
				r.espejo(29, 12, RostroPixel.ACC_C)
				r.espejo(29, 13, RostroPixel.ACC_C)
				r.caja(28, 15, 29, 16, RostroPixel.CORBATA_SOMBRA)
			"estetoscopio":
				r.caja(28, 11, 31, 11, RostroPixel.ACC_B)
				r.caja(28, 20, 33, 20, RostroPixel.ACC_B)
				r.caja(33, 20, 34, 21, RostroPixel.METAL)
			"microfono":
				r.pon(30, 12, RostroPixel.ACC_B)
				r.pon(30, 13, RostroPixel.METAL)
			"chapita":
				r.caja(31, 20, 32, 21, RostroPixel.ACC_C)
				r.pon(31, 20, RostroPixel.BRILLO)
			_:
				RostroVestuario.objeto(r, String(a))
