class_name RostroPelo
extends RefCounted
## Pelo, barba y bigote de RostroPixel: 18 peinados (10 cortos o de calva, 8 largos o recogidos) y 6 tipos de vello facial.
## `atras` dibuja lo que va detrás de la cabeza (melenas largas, cola); `frente` lo que va encima (casco, chasquilla y lados), con
## sombra a la derecha, brillo arriba a la izquierda y sombra del pelo sobre la frente. Solo presentación.



static func _hw(r: RostroPixel, f: int) -> int:
	## Medio ancho de la cabeza, también sobre la coronilla (más angosto) y bajo el mentón (ancho de los hombros del pelo).
	var top := r.ancho(RostroPixel.ARRIBA)
	if f < RostroPixel.ARRIBA:
		return top - [1, 3, 6, 9, 11][clampi(RostroPixel.ARRIBA - f - 1, 0, 4)]
	return maxi(r.ancho(f), 8) if f > r.mento else r.ancho(f)


static func _casco(r: RostroPixel, f0: int, f1: int, extra: int) -> void:
	for f in range(f0, f1 + 1):
		var hw := _hw(r, f) + extra
		if hw > 0:
			r.caja(f, 16 - hw, f, 15 + hw, RostroPixel.PELO)


static func _lados(r: RostroPixel, f0: int, f1: int, fuera: int, dentro: int) -> void:
	## Mechones a ambos lados de la cara: `fuera` columnas por fuera del borde y `dentro` por dentro.
	for f in range(f0, f1 + 1):
		var a := 16 - _hw(r, f)
		for c in range(a - fuera, a + dentro):
			r.espejo(f, c, RostroPixel.PELO)


static func _trasero(r: RostroPixel, f0: int, f1: int, extra: int, ondas: bool) -> void:
	for f in range(f0, f1 + 1):
		var hw := _hw(r, f) + extra + (1 if ondas and (f / 2) % 2 == 0 else 0)
		r.caja(f, 16 - hw, f, 15 + hw, RostroPixel.PELO_SOMBRA if f > r.mento + 1 else RostroPixel.PELO)


## Capa de pelo detrás de la cabeza y los hombros (antes del cuerpo y la cabeza).
static func atras(r: RostroPixel) -> void:
	var t := RostroPixel.ARRIBA
	match String(r.rasgos.get("pelo", "corto")):
		"largo":
			_trasero(r, t + 2, 31, 2, false)
		"ondulado":
			_trasero(r, t + 2, 30, 2, true)
		"flequillo":
			_trasero(r, t + 2, 28, 2, false)
		"rizado_largo":
			_trasero(r, t, 30, 3, true)
		"melena":
			_trasero(r, t + 2, t + 16, 1, false)
		"cola":
			for f in range(t + 3, t + 21):
				var c := 15 + _hw(r, mini(f, r.mento)) + (1 if f < t + 9 else 0)
				r.caja(f, c - 1, f, c + 1 + (1 if f > t + 6 and f < t + 15 else 0), RostroPixel.PELO)


## Pelo sobre la cabeza (después de los ojos y los lentes, antes del sombrero).
static func frente(r: RostroPixel) -> void:
	var t := RostroPixel.ARRIBA
	var estilo := String(r.rasgos.get("pelo", "corto"))
	match estilo:
		"corto":
			_casco(r, t - 1, t + 2, 1)
			for c in range(r.izq(t + 3), r.der(t + 3) + 1):
				r.pon(t + 3, c, RostroPixel.PELO)
				if c % 3 == 0 and c < 15:
					r.pon(t + 4, c, RostroPixel.PELO)
			_lados(r, t + 4, t + 8, 1, 1)
		"raya":
			_casco(r, t - 1, t + 2, 1)
			for c in range(r.izq(t + 3), r.der(t + 3) + 1):
				if c >= 14:
					r.pon(t + 3, c, RostroPixel.PELO)
			for c in range(18, r.der(t + 4) + 1):
				r.pon(t + 4, c, RostroPixel.PELO)
			r.caja(t - 1, 12, t, 12, RostroPixel.PELO_SOMBRA)
			_lados(r, t + 3, t + 8, 1, 1)
		"atras":
			_casco(r, t - 1, t + 1, 1)
			for c in range(12, 21, 2):
				r.pon(t, c, RostroPixel.PELO_SOMBRA)
			_lados(r, t + 2, t + 8, 1, 1)
		"copete":
			_casco(r, t - 1, t + 2, 1)
			r.caja(t - 3, 12, t - 3, 18, RostroPixel.PELO)
			r.caja(t - 2, 10, t - 2, 20, RostroPixel.PELO)
			r.caja(t - 3, 13, t - 3, 15, RostroPixel.PELO_LUZ)
			for c in range(17, r.der(t + 3) + 1):
				r.pon(t + 3, c, RostroPixel.PELO)
			_lados(r, t + 3, t + 8, 1, 1)
		"rapado":
			_casco(r, t - 1, t + 1, 0)
			for f in range(t - 1, t + 2):
				for c in range(0, RostroPixel.COLUMNAS):
					if r.en(f, c) == RostroPixel.PELO and (f + c) % 2 == 0:
						r.pon(f, c, RostroPixel.PELO_SOMBRA)
			_lados(r, t + 2, t + 7, 0, 1)
		"entradas":
			_casco(r, t - 1, t, 1)
			_lados(r, t + 1, t + 8, 1, 2)
			r.caja(t + 1, 13, t + 1, 18, RostroPixel.PELO)
			r.caja(t + 2, 15, t + 2, 16, RostroPixel.PELO)
		"coronilla":
			_lados(r, t + 4, t + 10, 1, 1)
			r.caja(t + 1, 11, t + 2, 12, RostroPixel.PIEL_LUZ)
		"calvo":
			_lados(r, t + 7, t + 9, 1, 0)
			r.caja(t + 1, 11, t + 1, 13, RostroPixel.PIEL_LUZ)
			r.pon(t + 2, 11, RostroPixel.PIEL_LUZ)
		"rizado":
			_casco(r, t - 1, t + 2, 1)
			for c in range(16 - _hw(r, t - 2) - 2, 16 + _hw(r, t - 2) + 2):
				if c % 3 != 0:
					r.pon(t - 2, c, RostroPixel.PELO)
			for c in range(r.izq(t + 3) - 1, r.der(t + 3) + 2):
				if c % 3 != 2:
					r.pon(t + 3, c, RostroPixel.PELO)
			_lados(r, t + 3, t + 9, 2, 1)
			_textura(r, 3)
		"despeinado":
			_casco(r, t - 1, t + 2, 1)
			for c in [11, 14, 17, 20]:
				r.pon(t - 2, c, RostroPixel.PELO)
			for c in [12, 18]:
				r.pon(t - 3, c, RostroPixel.PELO)
			for c in range(r.izq(t + 3), r.der(t + 3) + 1):
				r.pon(t + 3 + (c % 2), c, RostroPixel.PELO)
			_lados(r, t + 3, t + 8, 1, 1)
		"melena":
			_casco(r, t - 1, t + 2, 1)
			for c in range(r.izq(t + 3), 17):
				r.pon(t + 3, c, RostroPixel.PELO)
			for c in range(r.izq(t + 4), 13):
				r.pon(t + 4, c, RostroPixel.PELO)
			_lados(r, t + 3, t + 15, 2, 2)
			_lados(r, t + 16, t + 16, 1, 2)
		"largo", "ondulado":
			_casco(r, t - 1, t + 1, 1)
			r.caja(t - 1, 15, t + 1, 15, RostroPixel.PELO_SOMBRA)
			for c in range(r.izq(t + 2), r.der(t + 2) + 1):
				if c <= 13 or c >= 18:
					r.pon(t + 2, c, RostroPixel.PELO)
			_lados(r, t + 3, t + 15, 1, 2 if estilo == "largo" else 1)
			_lados(r, t + 16, t + 19, 1, 0)
			if estilo == "ondulado":
				_textura(r, 4)
		"tomate":
			_casco(r, t - 1, t + 2, 0)
			r.caja(t - 5, 14, t - 5, 17, RostroPixel.PELO)
			r.caja(t - 4, 13, t - 3, 18, RostroPixel.PELO)
			r.caja(t - 2, 14, t - 2, 17, RostroPixel.PELO_SOMBRA)
			r.pon(t - 4, 14, RostroPixel.PELO_LUZ)
			_lados(r, t + 3, t + 7, 0, 1)
		"cola":
			_casco(r, t - 1, t + 2, 0)
			for c in range(r.izq(t + 3), 15):
				r.pon(t + 3, c, RostroPixel.PELO)
			_lados(r, t + 3, t + 8, 0, 1)
		"pixie":
			_casco(r, t - 1, t + 2, 1)
			for c in range(r.izq(t + 3), 18):
				r.pon(t + 3, c, RostroPixel.PELO)
			for c in range(r.izq(t + 4), 15):
				r.pon(t + 4, c, RostroPixel.PELO)
			for c in range(r.izq(t + 5), 12):
				r.pon(t + 5, c, RostroPixel.PELO)
			_lados(r, t + 4, t + 10, 1, 1)
		"flequillo":
			_casco(r, t - 1, t + 4, 1)
			for c in range(r.izq(t + 5), r.der(t + 5) + 1):
				if c % 3 == 0:
					r.pon(t + 5, c, RostroPixel.PELO)
			_lados(r, t + 5, t + 15, 1, 2)
			_lados(r, t + 16, t + 20, 1, 0)
		"rizado_largo":
			_casco(r, t - 2, t + 2, 2)
			for c in range(r.izq(t + 3) - 1, r.der(t + 3) + 2):
				if c % 3 != 2:
					r.pon(t + 3, c, RostroPixel.PELO)
			_lados(r, t + 3, t + 14, 2, 2)
			_lados(r, t + 15, t + 18, 2, 0)
			_textura(r, 3)
	_sombrear(r)


static func _textura(r: RostroPixel, paso: int) -> void:
	for f in range(0, RostroPixel.FILAS):
		for c in range(0, RostroPixel.COLUMNAS):
			if r.en(f, c) == RostroPixel.PELO and (f * 2 + c) % paso == 0:
				r.pon(f, c, RostroPixel.PELO_SOMBRA)


static func _sombrear(r: RostroPixel) -> void:
	## Sombra del pelo a la derecha y en el borde de abajo, brillo arriba a la izquierda y sombra del pelo sobre la frente.
	var cambios := PackedInt32Array()  # tríos: fila, columna, código
	var pelo := RostroPixel.PELO
	var piel := RostroPixel.PIEL
	var luz := RostroPixel.PIEL_LUZ
	for f in range(RostroPixel.FILAS - 1):
		var fila: PackedInt32Array = r.rejilla[f]
		var inf: PackedInt32Array = r.rejilla[f + 1]
		for c in range(RostroPixel.COLUMNAS):
			if fila[c] != pelo:
				continue
			if c >= 19 and (c == RostroPixel.COLUMNAS - 1 or not _es_pelo(fila[c + 1])):
				cambios.append_array([f, c, RostroPixel.PELO_SOMBRA])
			elif (inf[c] == piel or inf[c] == luz) and f >= RostroPixel.ARRIBA:
				cambios.append_array([f, c, RostroPixel.PELO_SOMBRA, f + 1, c, RostroPixel.PIEL_SOMBRA])
			elif c <= 14 and c >= 10 and f < RostroPixel.ARRIBA + 2 and (f == 0 or not _es_pelo(r.rejilla[f - 1][c])):
				cambios.append_array([f, c, RostroPixel.PELO_LUZ])
	for i in range(0, cambios.size(), 3):
		r.pon(cambios[i], cambios[i + 1], cambios[i + 2])


static func _es_pelo(v: int) -> bool:
	return v in [RostroPixel.PELO, RostroPixel.PELO_SOMBRA, RostroPixel.PELO_LUZ]


## Barba, bigote, candado, sombra de barba o patillas (antes de la boca, que queda a la vista).
static func barba(r: RostroPixel) -> void:
	var tipo := String(r.rasgos.get("barba", ""))
	if tipo == "":
		return
	var pelo := RostroPixel.PELO
	match tipo:
		"barba":
			for f in range(17, r.mento + 1):
				for c in range(r.izq(f), r.der(f) + 1):
					var ventana := f <= 21 and c >= 13 and c <= 18
					if r.es_piel(f, c) and not ventana and (f >= 19 or c <= r.izq(f) + 1 or c >= r.der(f) - 1):
						r.pon(f, c, pelo if c < r.der(f) - 1 else RostroPixel.PELO_SOMBRA)
			r.caja(20, 13, 20, 18, pelo)
			_patillas(r, 13, 16)
		"bigote":
			r.caja(20, 13, 20, 18, pelo)
			r.caja(19, 14, 19, 17, pelo)
			r.pon(20, 18, RostroPixel.PELO_SOMBRA)
		"bigotazo":
			r.caja(19, 12, 20, 19, pelo)
			r.espejo(21, 12, pelo)
			r.espejo(22, 12, RostroPixel.PELO_SOMBRA)
			r.caja(19, 18, 20, 19, RostroPixel.PELO_SOMBRA)
		"candado":
			r.caja(20, 13, 20, 18, pelo)
			r.espejo(21, 13, pelo)
			r.espejo(22, 13, pelo)
			r.caja(23, 14, r.mento, 17, pelo)
			r.caja(23, 17, r.mento, 17, RostroPixel.PELO_SOMBRA)
		"sombra":
			for f in range(19, r.mento + 1):
				for c in range(r.izq(f), r.der(f) + 1):
					if r.es_piel(f, c) and (f >= 20 or c <= 12 or c >= 19):
						r.pon(f, c, RostroPixel.BARBA_SOMBRA)
		"patillas":
			_patillas(r, 13, 19)


static func _patillas(r: RostroPixel, f0: int, f1: int) -> void:
	for f in range(f0, f1 + 1):
		r.espejo(f, r.izq(f), RostroPixel.PELO)
		if f >= f1 - 2:
			r.espejo(f, r.izq(f) + 1, RostroPixel.PELO)
