class_name EpocaPropias
extends RefCounted
## Cartas y eventos genéricos escritos para las épocas (docs/EPOCAS.md › «Cartas y eventos de la época»). Las épocas antiguas quedaban con
## pocas cartas del juego (la Colonia, 13) y pocos eventos genéricos (3): el contenido curado de tools/epocas_cartas_propias.json y
## tools/epocas_eventos_propios.json, que tools/importar_epocas.py copia a indice.json › escenario.propias, se lleva al escenario de cada
## gobierno cuyo período toca su rango de años ([desde, hasta] contra los años de inicio y fin del gobierno), en el orden del archivo:
## - `cartas` (las cartas propias del escenario, EscenarioCartasPropias), hasta reglas.json › max_cartas.
## - Eventos genéricos de la época al final de `eventos` (EscenarioEventos): id «esc_g_…», programados en la etapa de gobierno, sin fecha
##   real (no son un hecho: pueden volver en otro periodo de la carrera), repartidos a lo largo del mandato (el k-ésimo de n en el día
##   1 + (2k + 1) × mandato / (2n)) y corridos una semana si caen en la semana de un hecho del gobierno; hasta reglas.json › max_eventos
##   contando los hechos.
## Determinista, sin azar ni reloj: el escenario lleva todo lo que necesita (el replay no lee data/epocas/).

const PREFIJO_EVENTO := "esc_g_"  # los hechos del gobierno son «esc_» + su id (EpocaEventos): los genéricos llevan su propio prefijo


static func _en_rango(x: Dictionary, desde: int, hasta: int) -> bool:
	## ¿El rango [desde, hasta] de la entrada toca los años del gobierno [desde, hasta]?
	return int(x.get("desde", 0)) <= hasta and int(x.get("hasta", 0)) >= desde


static func _anios(g: Dictionary, inicio: String) -> Array:
	## [año de inicio (el del calendario de la época), año de fin] del gobierno.
	return [int(inicio.left(4)), maxi(int(inicio.left(4)), int(String(g.get("hasta", inicio)).left(4)))]


static func cartas(cfg: Dictionary, g: Dictionary, inicio: String, r: Dictionary) -> Array:
	## Cartas propias para el gobierno `g` que empieza el `inicio` (AAAA-MM-DD): copias de las de indice.json › escenario.propias.cartas
	## cuyo rango toca el gobierno, en el orden del archivo y hasta max_cartas.
	var a := _anios(g, inicio)
	var out: Array = []
	for x in (cfg.get("propias", {}) as Dictionary).get("cartas", []):
		if out.size() < int(r.get("max_cartas", 0)) and _en_rango(x, int(a[0]), int(a[1])):
			out.append((x["carta"] as Dictionary).duplicate(true))
	return out


static func eventos(datos: Dictionary, cfg: Dictionary, g: Dictionary, inicio: String, hechos: Array, r: Dictionary) -> Array:
	## Eventos genéricos de la época para el gobierno `g` (ver la cabecera): copias con id, tipo, etapa y día; `hechos` son los eventos que
	## el escenario ya trae (sus días se evitan y cuentan para max_eventos).
	var a := _anios(g, inicio)
	var sel: Array = []
	for x in (cfg.get("propias", {}) as Dictionary).get("eventos", []):
		if hechos.size() + sel.size() < int(r.get("max_eventos", 0)) and _en_rango(x, int(a[0]), int(a[1])):
			sel.append(x["evento"])
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	var dur := int(h["duracion_mandato_dias"])
	var dpt := int(h["dias_por_turno"])
	var ocupados := {}
	for ev in hechos:
		ocupados[(int(ev["dia_objetivo"]) - 1) / dpt] = true
	var out: Array = []
	sel = sel.slice(0, maxi(0, dur / dpt - ocupados.size()))  # R2: un gobierno de pocas semanas (calendario.fin_mandato) no trae más de uno por semana
	var n := sel.size()
	for k in range(n):
		var dia := 1 + (2 * k + 1) * dur / (2 * n)
		while ocupados.has((dia - 1) / dpt) and dia + dpt <= dur:
			dia += dpt
		while ocupados.has((dia - 1) / dpt) and dia - dpt >= 1:  # al final del mandato no hay semana libre adelante: busca atrás
			dia -= dpt
		ocupados[(dia - 1) / dpt] = true
		var ev: Dictionary = (sel[k] as Dictionary).duplicate(true)
		ev["id"] = PREFIJO_EVENTO + String(ev["id"])
		ev["tipo"] = "programado"
		ev["etapa"] = "gobierno"
		ev["dia_objetivo"] = dia
		out.append(ev)
	return out
