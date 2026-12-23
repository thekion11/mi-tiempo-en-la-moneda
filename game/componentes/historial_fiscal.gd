class_name HistorialFiscal
extends RefCounted
## R2-interfaz (23-dic-2026): puntos semanales de la caja fiscal, la deuda pública y la recaudación permanente para el gráfico de Hacienda (GraficoHacienda). Los
## toma la interfaz al cerrar cada semana de gobierno (Main.guardar) y los guarda aparte (user://historial_fiscal_<ranura>.json), con la
## semilla y el periodo de la partida: otra partida o un periodo nuevo empiezan de cero. Nada de esto entra al guardado, al replay
## ni a la huella; si el archivo falta, el gráfico se dibuja desde la semana en curso.

const MAXIMO := 60  # puntos que se conservan (el gráfico muestra 26)
static var _cache: Dictionary = {}  # ruta -> {semilla, ciclo, puntos}


static func ruta() -> String:
	return "user://historial_fiscal_%d.json" % Ajustes.ranura


static func _leer() -> Dictionary:
	var r := ruta()
	if _cache.has(r):
		return _cache[r]
	var d: Variant = Datos.leer_json(r) if FileAccess.file_exists(r) else null
	_cache[r] = d if d is Dictionary else {}
	return _cache[r]


static func anotar(motor: MotorTurno) -> void:
	## Punto de la semana en curso (reemplaza el de la misma semana). Solo en gobierno.
	if motor == null or motor.estado.etapa != "gobierno":
		return
	var est := motor.estado
	var d := _leer()
	if int(d.get("semilla", -1)) != est.semilla or int(d.get("ciclo", -1)) != est.ciclo:
		d.clear()
		d["semilla"] = est.semilla
		d["ciclo"] = est.ciclo
		d["puntos"] = []
	var pts: Array = d["puntos"]
	var punto := [est.turno_actual, snappedf(est.ind("fiscal"), 0.01), snappedf(motor.economia.valor("deuda"), 0.01), snappedf(motor.economia.recaudacion_semanal(), 0.01)]
	while not pts.is_empty() and int(pts.back()[0]) >= est.turno_actual:
		pts.pop_back()  # misma semana (o una partida que retrocedió): se rehace
	pts.append(punto)
	while pts.size() > MAXIMO:
		pts.pop_front()
	var f := FileAccess.open(ruta(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


static func ultimos(motor: MotorTurno, n: int) -> Array:
	## Los últimos `n` puntos de esta partida y periodo ([turno, caja, deuda, recaudación]; los guardados antes de R2 no traen la cuarta).
	var d := _leer()
	if motor == null or int(d.get("semilla", -1)) != motor.estado.semilla or int(d.get("ciclo", -1)) != motor.estado.ciclo:
		return []
	var pts: Array = d.get("puntos", [])
	return pts.slice(maxi(0, pts.size() - n))


static func reiniciar_cache() -> void:
	_cache.clear()
