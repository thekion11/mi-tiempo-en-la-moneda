class_name Huella
extends RefCounted
## Huellas SHA-256 estables entre versiones de Godot. JSON.stringify no sirve para eso: desde Godot 4.4 escribe «11.0» donde antes
## escribía «11» y, tras un ciclo JSON, los enteros vuelven como flotantes. Aquí todos los números se escriben igual (8 decimales),
## las claves van ordenadas y los textos se escapan con JSON.stringify (idéntico en todas las versiones).


static func texto(v: Variant) -> String:
	## Representación textual estable (claves ordenadas) de cualquier valor, para hashear sin depender del orden de los diccionarios.
	if v is Dictionary:
		var claves: Array = v.keys()
		claves.sort()
		var partes: PackedStringArray = []
		for k in claves:
			partes.append("%s:%s" % [JSON.stringify(str(k)), texto(v[k])])
		return "{" + ",".join(partes) + "}"
	if v is Array:
		var partes2: PackedStringArray = []
		for x in v:
			partes2.append(texto(x))
		return "[" + ",".join(partes2) + "]"
	if v is int or v is float:
		var f := roundf(float(v) * 100000000.0) / 100000000.0
		if f == 0.0:
			f = 0.0  # -0,0 y los negativos que redondean a cero se escriben igual que 0 (lo encontró el fuzzing: eje_inst -0,0 contra 0,0 tras el JSON)
		return "%.8f" % f
	if v is bool:
		return "true" if v else "false"
	if v == null:
		return "null"
	return JSON.stringify(str(v))


static func sha(v: Variant) -> String:
	## SHA-256 del texto estable de un valor.
	return texto(v).sha256_text()


static func fnv32(texto: String) -> int:
	## FNV-1a de 32 bits sobre UTF-8: valor fijo en todas las versiones de Godot (hash() no lo garantiza).
	return fnv32_mas(2166136261, texto)


static func fnv32_mas(h: int, texto: String) -> int:
	## Sigue un FNV-1a de 32 bits con los bytes de `texto`: fnv32_mas(fnv32(a), b) == fnv32(a + b) (sirve para guardar el prefijo fijo de una semilla).
	## Con la extensión nativa, el recorrido byte a byte va en C++ (NucleoPrensa.fnv32_mas, el mismo valor: tests/test_nativo.gd).
	if not _nf_visto:
		_nf_visto = true
		_nf = Nativo.crear("NucleoPrensa")
	if _nf != null:
		return _nf.fnv32_mas(h, texto)
	return fnv32_gd(h, texto)


static func fnv32_gd(h: int, texto: String) -> int:
	## = fnv32_mas en GDScript (la referencia; la única en web o sin binario).
	for b: int in texto.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


static var _nf: Object = null  # NucleoPrensa para el FNV (o null: GDScript)
static var _nf_visto := false


static func mezcla32(x: int) -> int:
	## Mezcla final de 32 bits (tipo murmur): reparte bien los bits de un FNV cuyas entradas solo difieren al final (desempates justos).
	x = ((x ^ (x >> 16)) * 0x7FEB352D) & 0xFFFFFFFF
	x = ((x ^ (x >> 15)) * 0x846CA68B) & 0xFFFFFFFF
	return x ^ (x >> 16)
