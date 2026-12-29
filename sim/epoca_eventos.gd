class_name EpocaEventos
extends RefCounted
## Motor de épocas, bloque 2 (docs/EPOCAS.md, §FD): los hechos de un gobierno (data/epocas/<época>.json › gobiernos[].eventos) como
## eventos programados del escenario (sim/escenario_eventos.gd), para vivir ese gobierno desde La Moneda. Sin azar ni reloj.
## - Día: el mandato del juego empieza el día 1 (MotorMandato.asumir_gobierno). El día de un hecho es 1 + los días entre `desde` del
##   gobierno y su fecha. Fechas parciales: el medio del mes o del año (indice.json › escenario.eventos); un rango «1896/1901», el medio
##   de los dos; sin fecha, el medio del gobierno. Un gobierno más largo que el mandato del juego (hemiciclo.duracion_mandato_dias; los
##   de 5, 6 u 8 años) se comprime en proporción, así sus hechos conservan el orden y el espaciado en vez de amontonarse en la última
##   semana. Lo de antes del inicio cae el día 1 y nada pasa del último día.
## - Opciones tal cual y `historia` = lo que pasó, que se muestra después de decidir. `meta.fecha_real` = la fecha de la fuente (o el
##   período del gobierno si no la tiene): como los eventos reales del juego, ocurren solo en el primer periodo y salen en la línea de
##   tiempo de la pantalla final, con su fuente.
## - Hechos sensibles (`sensible`: 17, derechos humanos y violencia política de 1973 a hoy): sin opciones ni efectos y con `memoria`. Son
##   un aviso de memoria con lo que pasó, nunca una decisión que dé o quite puntos ni algo con que las redes, el mazo, la cadena nacional, la
##   prensa o el noticiero jueguen (decisión pendiente del dueño: docs/EPOCAS.md).
## - Hechos recientes o sin resultado: quedan fuera los posteriores a indice.json › escenario.eventos.fecha_corte (al menos un año antes del
##   corte de personajes; se compara el último día posible de la fecha: «2025» = 2025-12-31; un rango, su segundo año; sin fecha, el inicio
##   del gobierno) y los marcados `resultado_sin_verificar` por tools/importar_epocas.py. La historia reciente no está asentada: lo que pasó
##   puede cambiar o no conocerse, y sus protagonistas viven.
## - Fechas fijas (fechas_fijas, revisión del 22-dic-2026): los eventos genéricos del juego anclados a una fecha civil van a esa fecha de la
##   época en vez de al día del mandato contado desde el 11 de marzo.


static func eventos(datos: Dictionary, epoca: Dictionary, g: Dictionary, cfg: Dictionary, r: Dictionary) -> Array:
	## Eventos del escenario para el gobierno `g` de `epoca`, en el formato de EscenarioEventos. `cfg` = indice.json › escenario.
	var ce: Dictionary = cfg.get("eventos", {})
	var fuentes := {}
	for f in epoca.get("fuentes", []):
		fuentes[String(f.get("id", ""))] = f
	var d0 := _dias(String(g["desde"]), ce)
	var dur_gob := maxi(_dias(String(g["hasta"]), ce) - d0, 1)
	var dur := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var periodo := String(g["desde"]).left(4) + ("" if String(g["desde"]).left(4) == String(g["hasta"]).left(4) else "/" + String(g["hasta"]).left(4))
	var usados := {}
	var out: Array = []
	var corte := String(ce.get("fecha_corte", ""))
	for ev in g.get("eventos", []):
		if fuera(ev, g, corte):
			continue
		var fecha: Variant = ev.get("fecha")
		var con_fecha: bool = fecha is String and Escenario._calza(EscenarioEventos.PATRON_FECHA, String(fecha))
		var off := (_dias(String(fecha), ce) if con_fecha else d0 + dur_gob / 2) - d0
		if dur_gob >= dur:
			off = off * (dur - 1) / dur_gob
		var e := {"id": _id(Escenario._s(ev.get("id")), usados), "tipo": "programado", "etapa": String(ce.get("etapa", "")), "dia_objetivo": clampi(off + 1, 1, dur),
			"titulo": Epoca._texto(Escenario._s(ev.get("titulo")), int(r.get("max_titulo_evento", 0)), r),
			"descripcion": Epoca._texto(Escenario._s(ev.get("descripcion")), int(r.get("max_texto_evento", 0)), r),
			"familia": Escenario._s(ev.get("categoria")), "efectos_base": [], "meta": {"fecha_real": String(fecha) if con_fecha else periodo}}
		if con_fecha and (bool(ev.get("fecha_aproximada", false)) or ev.get("precision_fecha") is String):
			e["meta"]["fecha_aproximada"] = true  # la interfaz la muestra con «hacia» (FechaHistorica; semana del 29-dic, punto 65)
		var f: Dictionary = fuentes.get(Escenario._s(ev.get("fuente")), {})
		if not f.is_empty():
			e["fuente"] = Epoca._texto(String(ce.get("fuente", "")).format({"institucion": Escenario._s(f.get("institucion")), "titulo": Escenario._s(f.get("titulo"))}), int(r.get("max_fuente_evento", 0)), r)
		var historia := Epoca._texto(Escenario._s(ev.get("lo_que_paso")), int(r.get("max_texto_evento", 0)), r)
		if historia != "":
			e["historia"] = historia
		if bool(ev.get("sensible", false)):
			e["memoria"] = true  # aviso de memoria: sin opciones ni efectos, y fuera de lo que puntúa o comenta los hechos de la semana
		else:
			var ops: Array = []
			for op in ev.get("opciones", []):
				var efs: Array = []
				for ef in op.get("efectos", []):
					efs.append({"ind": String(ef["ind"]), "delta": ef["delta"]})
				ops.append({"texto": Epoca._texto(Escenario._s(op.get("texto")), int(r.get("max_opcion_evento", 0)), r), "efectos": efs})
			if not ops.is_empty():
				e["opciones"] = ops
		out.append(e)
	return out


static func fechas_fijas(datos: Dictionary, cfg: Dictionary, inicio: String, fuera: Array) -> Array:
	## Eventos genéricos anclados a una fecha civil (indice.json › escenario.eventos_genericos.fecha_fija, copia de la clasificación curada de
	## tools/epocas_eventos_genericos.json: {dia: MM-DD, vez: k, por_anio: {AAAA: MM-DD}}) en un gobierno que empieza el `inicio` (AAAA-MM-DD).
	## Devuelve [mover, quitar]: `mover` = {id: día} con el día de la k-ésima vez que llega la fecha desde el inicio (incluido), solo si
	## cambia; `quitar` = `fuera` más los que caen después del mandato (hemiciclo.duracion_mandato_dias), en el orden del catálogo. Los de
	## `fuera` no se mueven. Ejemplo: Fiestas Patrias del año 1 en el gobierno que empieza el 24-dic-1938 cae el 18-sep-1939 (día 269).
	var fijas: Dictionary = (cfg.get("eventos_genericos", {}) as Dictionary).get("fecha_fija", {})
	var dur := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var d0 := EscenarioCalendario.dias(inicio)
	var ya := {}
	for id in fuera:
		ya[String(id)] = true
	var mover := {}
	var quitar: Array = []
	for ev in datos.get("eventos", []):
		var id := String(ev["id"])
		if ya.has(id):
			quitar.append(id)
			continue
		if not (fijas.get(id) is Dictionary):
			continue
		var dia := _fecha_fija(fijas[id], d0, int(inicio.left(4))) - d0 + 1
		if dia > dur:
			quitar.append(id)
		elif dia != int(ev["dia_objetivo"]):
			mover[id] = dia
	return [mover, quitar]


static func desde_el_fin(datos: Dictionary, dl: Dictionary, cfg: Dictionary, mover: Dictionary, quitar: Array) -> void:
	## Eventos que se cuentan desde el fin del mandato (indice.json › escenario.eventos_genericos.desde_el_fin; repaso conjunto 2, R1 · E6):
	## quedan a la misma distancia del fin real (`dl`, con el calendario de la época) que en el juego (`datos`). La elección presidencial
	## («En cuatro semanas se elige a quien te sucede») ya no cae a los 3,6 años de un mandato de 5, 6 o 10. Los de `quitar` no se mueven;
	## si no cabe en el mandato, se quita. Cambia `mover` y `quitar` (los de EpocaEventos.fechas_fijas).
	var hoy := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var dur := int(dl["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var ids: Array = (cfg.get("eventos_genericos", {}) as Dictionary).get("desde_el_fin", [])
	for ev in datos.get("eventos", []):
		var id := String(ev["id"])
		if not ids.has(id) or quitar.has(id):
			continue
		var dia := dur - (hoy - int(ev["dia_objetivo"]))
		if dia < 1:
			quitar.append(id)
		elif dia != int(ev["dia_objetivo"]):
			mover[id] = dia


static func en_curso(dl: Dictionary, cfg: Dictionary, inicio: String, mover: Dictionary, quitar: Array, otros: Array) -> void:
	## Eventos al azar «en_curso» (indice.json › escenario.eventos_genericos.en_curso; repaso conjunto 2, R1): si el gobierno empieza antes
	## de su «desde» pero sigue en funciones el 1 de enero de ese año, no se quita: va en `mover` con ese día, el primero en que puede salir
	## (EscenarioEventos.catalogo). El terremoto de hoy (desde 1965) le llega así a Frei Montalva, que asumió en noviembre de 1964. `otros`:
	## los que se quitan por otra razón (la cáscara), que siguen fuera. Cambia `mover` y `quitar`.
	var gen: Dictionary = cfg.get("eventos_genericos", {})
	var dur := int(dl["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var d0 := EscenarioCalendario.dias(inicio)
	for id in gen.get("en_curso", []):
		var anio := int((gen.get("desde", {}) as Dictionary).get(id, 0))
		var dia := DesafioSemanal.dias_civiles(anio, 1, 1) - d0 + 1
		if quitar.has(id) and not otros.has(id) and anio > int(inicio.left(4)) and dia <= dur:
			quitar.erase(id)
			mover[String(id)] = dia


static func _fecha_fija(ff: Dictionary, d0: int, anio0: int) -> int:
	## Días desde 1970 de la `vez`-ésima vez que llega la fecha desde el día `d0` (incluido). Cada año trae una sola, así que se encuentra en
	## a lo más vez + 1 años.
	var vez := maxi(int(ff.get("vez", 1)), 1)
	var n := 0
	for anio in range(anio0, anio0 + vez + 1):
		var md := String(ff.get("dia", "01-01"))
		var por: Dictionary = ff.get("por_anio", {})
		var desde := 0
		for k in por.keys():
			if int(k) <= anio and int(k) >= desde:  # la clave más reciente que no pase del año
				desde = int(k)
				md = String(por[k])
		var d := DesafioSemanal.dias_civiles(anio, int(md.left(2)), int(md.right(2)))
		if d >= d0:
			n += 1
			if n == vez:
				return d
	return d0  # no se llega: en vez + 1 años la fecha llega al menos vez veces


static func fuera(ev: Dictionary, g: Dictionary, corte: String) -> bool:
	## ¿Queda fuera de los eventos del escenario? Resultado sin verificar, o fecha (su último día posible) posterior a `corte` ("" = sin corte).
	if bool(ev.get("resultado_sin_verificar", false)):
		return true
	if corte == "":
		return false
	var f: Variant = ev.get("fecha")
	var con_fecha: bool = f is String and Escenario._calza(EscenarioEventos.PATRON_FECHA, String(f))
	return _ultimo_dia(String(f) if con_fecha else String(g["desde"])) > corte


static func _ultimo_dia(f: String) -> String:
	## Último día posible de una fecha como texto AAAA-MM-DD (se compara como texto): «1990» -> 1990-12-31, «1990-04» -> 1990-04-31 (sirve
	## para comparar aunque el mes tenga menos días), «1896/1901» -> 1901-12-31.
	if f.contains("/"):
		return _ultimo_dia(f.get_slice("/", 1))
	match f.split("-").size():
		1:
			return f + "-12-31"
		2:
			return f + "-31"
	return f


static func _dias(f: String, ce: Dictionary) -> int:
	## Días desde 1970 de una fecha AAAA-MM-DD, AAAA-MM (medio del mes), AAAA (medio del año) o AAAA/AAAA (medio de los dos).
	if f.contains("/"):
		return (_dias(f.get_slice("/", 0), ce) + _dias(f.get_slice("/", 1), ce)) / 2
	var p := f.split("-")
	if p.size() >= 3:
		return DesafioSemanal.dias_civiles(int(p[0]), int(p[1]), int(p[2]))
	if p.size() == 2:
		return DesafioSemanal.dias_civiles(int(p[0]), int(p[1]), int(ce.get("dia_mitad_mes", 1)))
	return DesafioSemanal.dias_civiles(int(p[0]), int(ce.get("mes_mitad_anio", 1)), int(ce.get("dia_mitad_anio", 1)))


static func _id(bruto: String, usados: Dictionary) -> String:
	## «esc_» + el id del hecho en minúsculas, números y «_», sin repetir dentro del gobierno.
	var limpio := ""
	for c in bruto.to_lower():
		limpio += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	var id := EscenarioEventos.PREFIJO + limpio
	var k := 2
	while usados.has(id):
		id = EscenarioEventos.PREFIJO + limpio + "_" + str(k)
		k += 1
	usados[id] = true
	return id
