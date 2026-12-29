class_name MotorObras
extends RefCounted
## Obras públicas: 5 fases (licitación, faena, estructura, terminación, inauguración).

const FASES: Array[String] = ["licitacion", "faena", "estructura", "terminacion", "inauguracion"]

var leyes: Dictionary = {}
var rng: RandomNumberGenerator
var regiones: Regiones
var bono: Callable = Callable()  # §FB: {velocidad, calidad} de las constructoras del Estado (ConstruccionEstatal.bono_obras); se calcula del estado, no se guarda
var coop: Callable = Callable()  # {región: fracción de velocidad} por la relación con su gobernador (VozRegional.cooperacion); se lee del estado
var _calidad: float = 0.0


func configurar(p_leyes: Dictionary, p_rng: RandomNumberGenerator, p_regiones: Regiones) -> void:
	## Enlaza leyes, azar y regiones para las obras.
	leyes = p_leyes
	rng = p_rng
	regiones = p_regiones


static func fase_de(obra: Dictionary) -> int:
	## Fase de la obra (1 a 5) según sus días avanzados sobre los totales.
	var total := maxf(1.0, float(obra["dias_totales"]))
	return clampi(int(5.0 * float(obra["dias_avanzados"]) / total) + 1, 1, 5)


func iniciar(estado: EstadoSimulacion, nombre: String, dias_totales: int, region: String,
		carta_id: String, efectos_final: Array, extra: Dictionary = {}) -> Dictionary:
	## Abre una obra en curso con sus días y efectos finales; devuelve la obra creada.
	var obra := {
		"id": "obra_%d_%d" % [estado.turno_actual, estado.obras_en_curso.size() + estado.obras_terminadas.size()],
		"nombre": nombre,
		"carta_id": carta_id,
		"region": region,
		"dias_totales": maxi(dias_totales, estado.dias_por_turno),
		"dias_avanzados": 0,
		"fase": 1,
		"retrasos": 0,
		"efectos_final": efectos_final.duplicate(true),
	}
	obra.merge(extra, true)
	obra["fase"] = fase_de(obra)  # una obra heredada a medio camino (modo historia) ya va en su etapa
	estado.obras_en_curso.append(obra)
	estado.registrar_accion("obra_iniciada", {"obra": obra["id"], "nombre": nombre, "dias": obra["dias_totales"]}, true)
	return obra


func por_tramos(estado: EstadoSimulacion) -> Array:
	## Las propuestas que abren un primer tramo. Las de `desde_version` no, en una partida empezada antes de esa versión (ReglasGuardado).
	var tr: Dictionary = (leyes["obras"] as Dictionary).get("tramos", {})
	var res: Array = tr.get("propuestas", [])
	if not estado.partido.has(ReglasGuardado.MARCA):
		return res
	var desde: Dictionary = tr.get("desde_version", {})
	return res.filter(func(p: String) -> bool: return ReglasGuardado.rige(estado, int(desde.get(p, 0))))


func ajuste_gobernador(estado: EstadoSimulacion, region: String) -> float:
	## Puntos de riesgo de ejecución que el gobernador de la región suma o resta a las obras de esa región tras las elecciones de mitad de mandato del periodo en curso (V3).
	## Menos riesgo con uno del oficialismo, más con uno de la oposición; 0 antes de la elección, en otro periodo, sin región o mientras la región espera la segunda votación.
	for fila in estado.intermedias.get("regiones", []):
		if String(fila.get("id", "")) == region:
			var x := float(leyes["intermedias"]["riesgo_regional_gobernador"])
			var gob := String(fila.get("gobernador", ""))
			return -x if gob == "oficialismo" else (x if gob == "oposicion" else 0.0)
	return 0.0


func prob_retraso(estado: EstadoSimulacion, region: String) -> float:
	## Probabilidad de que una obra de esa región se retrase esta semana: riesgo nacional más el ajuste de su gobernador.
	var riesgo := float(estado.indicadores.get("riesgo_ejecucion", 0.0)) + ajuste_gobernador(estado, region)
	return clampf(riesgo * float(leyes["obras"]["prob_retraso_por_riesgo"]), 0.0, float(leyes["obras"]["tope_prob_retraso"])) * (1.0 - _calidad)


func avanzar(estado: EstadoSimulacion, dias: int, aplicar_efecto: Callable, marcar_cumplida: Callable) -> Array[Dictionary]:
	## Avanza todas las obras los días dados; devuelve las terminadas y aplica sus efectos.
	var terminadas: Array[Dictionary] = []
	var restantes: Array[Dictionary] = []
	var b: Dictionary = bono.call() if bono.is_valid() else {}
	var velocidad := float(b.get("velocidad", 0.0))
	_calidad = float(b.get("calidad", 0.0))
	var cp: Dictionary = coop.call() if coop.is_valid() else {}
	var gobernadores := {}  # = ajuste_gobernador por región (la primera fila de cada región), leído una vez por semana
	var filas: Array = estado.intermedias.get("regiones", [])
	if not filas.is_empty():
		var x := float(leyes["intermedias"]["riesgo_regional_gobernador"])
		for fila in filas:
			var rid := String(fila.get("id", ""))
			if not gobernadores.has(rid):
				var gob := String(fila.get("gobernador", ""))
				gobernadores[rid] = -x if gob == "oficialismo" else (x if gob == "oposicion" else 0.0)
	var lo: Dictionary = leyes["obras"]
	var k_retraso := float(lo["prob_retraso_por_riesgo"])
	var tope := float(lo["tope_prob_retraso"])
	var ritmo := float(lo.get("ritmo", 1.0)) + velocidad
	var ind := estado.indicadores
	var tr: Dictionary = lo.get("tramos", {})  # abrir por tramos (dueño, 24-dic-2026): solo las propuestas del Comité de la lista
	var tr_props := por_tramos(estado)
	for obra in estado.obras_en_curso:
		var reg := String(obra["region"])
		var riesgo := float(ind.get("riesgo_ejecucion", 0.0)) + float(gobernadores.get(reg, 0.0))  # = prob_retraso(estado, región), en línea
		var se_retrasa := rng.randf() < clampf(riesgo * k_retraso, 0.0, tope) * (1.0 - _calidad)
		if int(obra.get("pausa", 0)) > 0:  # detenida por un imprevisto (ImprevistosObra): no avanza ni suma retrasos por azar
			obra["pausa"] = int(obra["pausa"]) - 1
			if int(obra["pausa"]) <= 0:
				obra.erase("pausa_por")  # la marca de quién la detuvo (FalloSuprema) dura lo que dura la pausa
		elif se_retrasa:
			obra["retrasos"] = int(obra["retrasos"]) + 1
		else:
			obra["dias_avanzados"] = int(obra["dias_avanzados"]) + int(round(float(dias) * (ritmo + float(cp.get(reg, 0.0)))))  # §R7: ritmo < 1 = obras más largas
		obra["fase"] = fase_de(obra)
		if not tr_props.is_empty() and not obra.has("tramo") and tr_props.has(String(obra.get("propuesta", ""))) \
				and float(obra["dias_avanzados"]) >= float(tr["umbral"]) * float(obra["dias_totales"]) and int(obra["dias_avanzados"]) < int(obra["dias_totales"]) \
				and not obra.has("ampliacion"):  # una ampliación se entrega completa: la línea ya funciona
			_abrir_tramo(estado, obra, float(tr["fraccion"]), aplicar_efecto)
		if int(obra["dias_avanzados"]) >= int(obra["dias_totales"]):
			obra["fase"] = 5
			terminadas.append(obra)
			estado.obras_terminadas.append(obra)
			var resto := 1.0 - float(obra.get("tramo_fraccion", 0.0))  # con el primer tramo abierto llega solo lo que faltaba: la suma no cambia
			for ef in obra["efectos_final"]:
				aplicar_efecto.call(ef, resto, String(obra["region"]))
			if String(obra["carta_id"]) != "":
				marcar_cumplida.call(String(obra["carta_id"]))
			for ln in estado.lineas_jugador:  # la línea de Metro del jugador pasa a operativa al terminar su obra
				if String(obra.get("propuesta", "")) != "" and ln["prop"] == obra["propuesta"] and ln["estado"] == "en_construccion" \
						and (not ln.has("libre") or ln["id"] == obra["linea"]):  # las líneas libres comparten propuesta: cada obra abre la suya
					ln["estado"] = "operativa"
					ln["dia_apertura"] = estado.dia_actual
			if obra.has("ampliacion"):
				LineasLibres.unir_ampliacion(estado, obra)
			estado.registrar_accion("obra_terminada", {"obra": obra["id"], "nombre": obra["nombre"], "retrasos": obra["retrasos"]}, true)
		else:
			restantes.append(obra)
	estado.obras_en_curso = restantes
	_calidad = 0.0  # fuera del avance semanal (p. ej. la UI que muestra la probabilidad) no se aplica el bono
	return terminadas


func _abrir_tramo(estado: EstadoSimulacion, obra: Dictionary, fraccion: float, aplicar_efecto: Callable) -> void:
	## Primer tramo de una obra larga del Comité (leyes.json › obras › tramos): a esa altura de la obra abre la parte ya construida y llega
	## esa fracción de lo prometido; el resto llega al terminarla. Queda anotado para la ceremonia (ObrasVista.inauguradas).
	obra["tramo"] = estado.dia_actual
	obra["tramo_fraccion"] = fraccion
	for ef in obra["efectos_final"]:
		aplicar_efecto.call(ef, fraccion, String(obra["region"]))
	estado.registrar_accion("obra_tramo", {"obra": obra["id"], "nombre": obra["nombre"]}, true)
