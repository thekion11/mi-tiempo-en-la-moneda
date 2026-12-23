class_name EpocaLegitimidad
extends RefCounted
## Motor de épocas: legitimidad en vez de aprobación (R1-dictadura, 22-dic-2026; docs/EPOCAS.md › Legitimidad). Para un gobierno cuyo
## paquete trae `regimen.tipo` con configuración en indice.json › escenario.legitimidad.por_regimen (copia de tools/epocas_legitimidad.json;
## hoy el régimen militar: los cuatro gobiernos de 1973 a 1990 y el del plebiscito de 1988), arma el campo «legitimidad» del escenario
## (sim/escenario_legitimidad.gd). Las fechas reales de cada presión pasan a semanas del mandato con la misma regla que los hechos
## (EpocaEventos: días desde el inicio del gobierno, comprimidos si el gobierno duró más que el mandato del juego). Un gobierno más corto
## que el mandato se sigue jugando en las fechas reales que vinieron después (el calendario de la partida corre desde su inicio), así que sus
## presiones van hasta el fin del mandato con esas fechas; las que no tocan esa ventana quedan fuera. Sin azar ni reloj.


static func campo(datos: Dictionary, epoca: Dictionary, g: Dictionary, cfg: Dictionary, r: Dictionary) -> Dictionary:
	## El campo «legitimidad» para el gobierno `g` de `epoca` ({} si su régimen no se mide por legitimidad).
	var tipo := Escenario._s((epoca.get("regimen", {}) as Dictionary).get("tipo")) if epoca.get("regimen") is Dictionary else ""
	var c: Variant = ((cfg.get("legitimidad", {}) as Dictionary).get("por_regimen", {}) as Dictionary).get(tipo)
	if tipo == "" or not (c is Dictionary):
		return {}
	var ce: Dictionary = cfg.get("eventos", {})
	var d0 := EpocaEventos._dias(String(g["desde"]), ce)
	var dur := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var fin := EpocaEventos._dias(String(g["hasta"]), ce)
	var dur_gob := fin - d0
	if dur_gob < dur:
		fin = d0 + dur - 1  # gobierno más corto que el mandato: el calendario de la partida sigue en esas fechas (sin comprimir)
	var dpt := int(datos["leyes"]["hemiciclo"]["dias_por_turno"])
	var max_t := int(r.get("max_texto_presion", 0))
	var max_f := int(r.get("max_fuente_evento", 0))
	var out := {"rotulo": String(c.get("rotulo", "")), "deriva_semanal": c.get("deriva_semanal", 0.0),
		"texto_deriva": Epoca._texto(Escenario._s(c.get("texto_deriva")), max_t, r), "fuente_deriva": Epoca._texto(Escenario._s(c.get("fuente_deriva")), max_f, r),
		"epilogo": Epoca._texto(Escenario._s(c.get("epilogo")), int(r.get("max_epilogo_legitimidad", 0)), r)}
	var ps: Array = []
	for p in c.get("presiones", []):
		var a := EpocaEventos._dias(String(p["desde"]), ce)
		var b := EpocaEventos._dias(String(p["hasta"]), ce)
		if b < d0 or a > fin:
			continue  # la presión no toca este gobierno
		ps.append({"id": String(p["id"]), "desde": _semana(maxi(a, d0) - d0, dur_gob, dur, dpt), "hasta": _semana(mini(b, fin) - d0, dur_gob, dur, dpt),
			"semanal": p["semanal"], "texto": Epoca._texto(Escenario._s(p.get("texto")), max_t, r), "fuente": Epoca._texto(Escenario._s(p.get("fuente")), max_f, r)})
	if r.has("max_presiones_legitimidad"):
		ps = ps.slice(0, int(r["max_presiones_legitimidad"]))
	out["presiones"] = ps
	return out


static func _semana(off: int, dur_gob: int, dur: int, dpt: int) -> int:
	## Semana del mandato (1 = la primera) del día `off` desde el inicio del gobierno, comprimido como EpocaEventos.eventos.
	var o := off
	if maxi(dur_gob, 1) >= dur:
		o = o * (dur - 1) / maxi(dur_gob, 1)
	var dia := clampi(o + 1, 1, dur)
	return (dia - 1) / maxi(dpt, 1) + 1
