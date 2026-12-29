class_name MotorEfectos
extends RefCounted
## Aplicación de efectos sobre indicadores y aprobación regional (rendimientos decrecientes y límites desde data/).

var estado: EstadoSimulacion
var leyes: Dictionary = {}
var regiones: Regiones
var _min: float = 0.0
var _max: float = 100.0
var _max_viv: float = 100.0
var _piso: float = 0.0
var _rend: float = 1.0
var _coh_tramo: float = 1.0  # cohesión: tramo bajo el techo donde las subidas rinden menos (leyes.json › dinamica)
var _coh_piso: float = 1.0
var _derrame: float = 0.0
var _motivos: Dictionary = {}  # «indicador|causa» -> cambio acumulado en la semana; solo salida para la UI (fuera del guardado y de la huella)
var causa_en_curso: String = ""  # quien aplica efectos de una carta o de una decisión la fija para anotarlos en los motivos (solo salida)
var motivos_activos := true  # Partida.reproducir lo apaga hasta el último cierre: los motivos se vacían en cada cierre y solo se ven los de la semana en curso (§EX)
var _inicio: Dictionary = {}  # indicadores al empezar la semana (al reiniciar los motivos): «otras causas» = cambio total − lo explicado


func configurar(p_estado: EstadoSimulacion, p_leyes: Dictionary, p_regiones: Regiones) -> void:
	## Enlaza el estado, las leyes y las regiones y fija los límites y parámetros de los efectos.
	estado = p_estado
	leyes = p_leyes
	regiones = p_regiones
	var lim: Dictionary = p_leyes["limites_indicadores"]  # límites y parámetros fijos: se leen una vez (se consultan decenas de veces por turno)
	_min = float(lim["min"])
	_max = float(lim["max"])
	_max_viv = float(lim["viviendas_anio_max"])
	var din: Dictionary = p_leyes["dinamica"]
	_piso = float(din["piso_rendimiento_decreciente"])
	_rend = float(din["rendimiento_decreciente"])
	_coh_tramo = float(din["cohesion_tramo_decreciente"])
	_coh_piso = float(din["cohesion_piso_decreciente"])
	_derrame = float(p_leyes["campana"]["derrame_regional"])


func aplicar_efecto(ef: Dictionary, escala: float, region: String) -> void:
	## Aplica un efecto de carta o evento ({ind, delta[, alcance]}) escalado a un indicador o a la aprobación. `alcance` (solo en aprobación): «nacional» ignora la región elegida; «regional» va a la elegida (o a la de mayor potencial); sin alcance decide la región elegida.
	var delta := float(ef["delta"]) * escala
	var nombre: String = ef["ind"]
	var ind: Dictionary = estado.indicadores
	var antes := float(ind.get(nombre, 0.0))  # con causa en curso se anota el cambio real del indicador nacional
	if nombre == "aprobacion":
		var alc: Variant = ef.get("alcance")
		if alc == "nacional":
			region = ""  # el mismo delta a todas las regiones, sin importar la región elegida
		elif alc == "regional" and region == "":
			region = regiones.mayor_potencial(estado, _max)  # sin región elegida cae en la región donde más rinde (mucha población y poca aprobación)
		if delta > 0.0:  # = delta_aprobacion(delta, region, true), en línea (§EX)
			delta *= maxf(_piso, 1.0 - antes / _rend)
		if regiones.pesos.is_empty():
			sumar_ind("aprobacion", delta)
		else:
			regiones.aplicar_delta(estado, delta, region, _derrame)
	else:  # = sumar_ind(nombre, delta) para un indicador que no es la aprobación y sin causa, en línea (§EX)
		if nombre == "fiscal" and antes + delta > _max:
			_desborde(antes + delta - maxf(antes, _max))
		elif nombre == "cohesion" and delta > 0.0:  # revisión 22-dic (A7): cerca del techo, las cartas y eventos suman menos cohesión
			delta *= clampf((_max - antes) / _coh_tramo, _coh_piso, 1.0)
		ind[nombre] = clampf(antes + delta, _min, _max_viv if nombre == "viviendas_anio" else _max)
	if causa_en_curso != "" and motivos_activos:
		var k := nombre + "|" + causa_en_curso
		_motivos[k] = float(_motivos.get(k, 0.0)) + float(ind.get(nombre, 0.0)) - antes


func rendimiento() -> float:
	## Parte de una subida de aprobación que de verdad se suma hoy: mientras más alta la aprobación, menos (las bajas van enteras).
	return maxf(_piso, 1.0 - float(estado.indicadores.get("aprobacion", 0.0)) / _rend)


func delta_aprobacion(delta: float, region: String, decreciente: bool = false) -> void:
	## Cambia la aprobación (nacional o de una región) con rendimientos decrecientes al subir cuando es alta.
	if decreciente and delta > 0.0:
		delta *= maxf(_piso, 1.0 - float(estado.indicadores.get("aprobacion", 0.0)) / _rend)
	if regiones.pesos.is_empty():
		sumar_ind("aprobacion", delta)
	else:
		regiones.aplicar_delta(estado, delta, region, _derrame)


func sumar_ind(nombre: String, delta: float, causa: String = "") -> void:
	## Suma al indicador respetando sus mínimos y máximos; con `causa` (frase corta para el jugador) anota el cambio real en los motivos de la semana.
	var ind: Dictionary = estado.indicadores
	var antes := float(ind.get(nombre, 0.0))
	if nombre == "aprobacion" and not regiones.pesos.is_empty():  # con regiones, la aprobación siempre se mueve por regiones: si solo cambiara la cifra nacional, el promedio regional la pisaría
		regiones.aplicar_delta(estado, delta, "", _derrame)
		if causa != "":
			anotar(nombre, causa, float(ind[nombre]) - antes)
		return
	if nombre == "fiscal" and antes + delta > _max:
		_desborde(antes + delta - maxf(antes, _max))
	ind[nombre] = clampf(antes + delta, _min, _max_viv if nombre == "viviendas_anio" else _max)
	if nombre == "aprobacion" and regiones.proveedor_pisos.is_valid():  # el piso ideológico también frena la aprobación nacional
		regiones.refrescar_pisos()
		if float(ind[nombre]) < regiones.piso_nacional:
			regiones.piso_frenado += regiones.piso_nacional - float(ind[nombre]) if delta < 0.0 else 0.0
			ind[nombre] = regiones.piso_nacional
	if causa != "" and motivos_activos:
		var k := nombre + "|" + causa
		_motivos[k] = float(_motivos.get(k, 0.0)) + float(ind[nombre]) - antes


func _desborde(x: float) -> void:
	## §FB: lo que la caja fiscal recibe por sobre su máximo se guarda para el Fondo de Estabilización (FondoEstabilizacion lo deposita al amanecer).
	if x > 0.0 and estado.etapa == "gobierno":
		estado.extra["fees_excedente"] = float(estado.extra.get("fees_excedente", 0.0)) + x


func reiniciar_motivos() -> void:
	## Vacía los motivos de la semana (se llama al cerrar el turno; el amanecer siguiente sigue sumando).
	_motivos = {}
	regiones.piso_frenado = 0.0
	_inicio = estado.indicadores.duplicate()


func anotar(nombre: String, causa: String, delta: float) -> void:
	## Anota en los motivos de la semana un cambio ya explicado (solo salida para la UI; no toca indicadores).
	if not motivos_activos:
		return
	var k := nombre + "|" + causa
	_motivos[k] = float(_motivos.get(k, 0.0)) + delta


func motivos_semana() -> Array[Dictionary]:
	## Hasta 3 cambios de la semana con causa conocida, de mayor a menor |delta|: {ind, delta, causa}. Solo salida: no entra al guardado ni a la huella.
	var filas: Array[Dictionary] = []
	for k in _motivos.keys():
		var d := float(_motivos[k])
		if absf(d) >= float(leyes["dinamica"]["motivo_delta_minimo"]):
			var partes: PackedStringArray = String(k).split("|")
			filas.append({"ind": partes[0], "delta": d, "causa": partes[1]})
	var pf: Dictionary = leyes["piso_ideologico"]
	if regiones.piso_frenado >= float(pf["motivo_minimo"]):  # el piso evitó una caída: se explica con la causa del núcleo duro
		filas.append({"ind": "aprobacion", "delta": regiones.piso_frenado, "causa": String(pf["texto_motivo"])})
	filas.sort_custom(func(a, b): return absf(a["delta"]) > absf(b["delta"]) or (absf(a["delta"]) == absf(b["delta"]) and a["ind"] + a["causa"] < b["ind"] + b["causa"]))
	return filas.slice(0, 3)


func marcar_cumplida(carta_id: String) -> void:
	## Marca como cumplida la primera promesa de campaña pendiente de esa carta.
	var pr := estado.promesas_campana
	if not is_same(pr, _prom_de) or pr.size() != _prom_n or (_prom_n > 0 and not is_same(pr[_prom_n - 1], _prom_ult)):  # índice carta -> sus promesas, en orden: las promesas solo se agregan; la última distingue una lista vaciada y vuelta a llenar (§EX)
		_prom_de = pr
		_prom_n = pr.size()
		_prom_ult = pr[_prom_n - 1] if _prom_n > 0 else {}
		_prom_idx = {}
		for p in pr:
			var k := String(p["carta_id"])
			if not _prom_idx.has(k):
				_prom_idx[k] = []
			_prom_idx[k].append(p)
	for p in _prom_idx.get(carta_id, []):
		if not bool(p["cumplida"]):
			p["cumplida"] = true
			marcadas += 1
			return


var marcadas := 0  # promesas marcadas como cumplidas por marcar_cumplida (no es estado: invalida cachés de conteo, como RivalNemesis)
var _prom_de: Array[Dictionary] = []
var _prom_n := -1
var _prom_ult: Dictionary = {}
var _prom_idx: Dictionary = {}


func motivos_de(nombre: String) -> Dictionary:
	## Panel «¿Por qué pasó esto?»: todas las causas anotadas esta semana para un indicador, de mayor a menor |delta|.
	## {filas: [{causa, delta}], total, otros, conocido}: total = cambio desde el cierre anterior; otros = lo que ninguna causa explica (conocido = false antes del primer cierre). Solo salida.
	var minimo := float(leyes["dinamica"]["motivo_delta_minimo"])
	var filas: Array[Dictionary] = []
	var explicado := 0.0
	for k in _motivos.keys():
		var partes: PackedStringArray = String(k).split("|")
		if partes[0] == nombre and absf(float(_motivos[k])) >= minimo:  # las causas muy chicas no se listan: quedan en «otros», y la tabla cuadra
			explicado += float(_motivos[k])
			filas.append({"causa": partes[1], "delta": float(_motivos[k])})
	if nombre == "aprobacion" and regiones.piso_frenado >= minimo:
		filas.append({"causa": String(leyes["piso_ideologico"]["texto_motivo"]), "delta": regiones.piso_frenado})
		explicado += regiones.piso_frenado
	filas.sort_custom(func(a, b): return absf(a["delta"]) > absf(b["delta"]) or (absf(a["delta"]) == absf(b["delta"]) and a["causa"] < b["causa"]))
	var conocido := _inicio.has(nombre)
	var total := estado.ind(nombre) - float(_inicio.get(nombre, estado.ind(nombre)))
	return {"filas": filas, "total": total, "otros": total - explicado if conocido else 0.0, "conocido": conocido}
