extends SceneTree
## Limpieza del contenido viejo (evaluación del 24-dic, mejora 3): biografías sin claves de código, sin formas dobles como
## «la canciller o el canciller» ni el rótulo «Ingenio:», eventos que merecen una decisión ahora la tienen (los que quedan sin
## decisión son avisos a propósito, con su razón abajo) y los títulos de la mano ya no se cortan con «…» hasta cuatro líneas.

## Eventos que siguen sin decisión y por qué (docs/DECISIONES.md › «Limpieza de contenido viejo»).
const AVISOS := {
	# votaciones: la decisión es del Congreso y se ve en el hemiciclo
	"evt_senado_energia_d36": "votación", "evt_vota_presupuesto_a1": "votación", "evt_vota_presupuesto_a2": "votación",
	"evt_vota_presupuesto_a3": "votación", "evt_vota_presupuesto_a4": "votación", "evt_salario_minimo_a1": "votación",
	"evt_salario_minimo_a2": "votación", "evt_salario_minimo_a3": "votación", "evt_salario_minimo_a4": "votación",
	"evt_acusacion_interior": "votación",
	# calendario con su decisión en otra pantalla: la cadena nacional de la Cuenta Pública y el reparto del presupuesto
	"evt_cuenta_publica_a1": "calendario", "evt_cuenta_publica_a2": "calendario", "evt_cuenta_publica_a3": "calendario",
	"evt_cuenta_publica_a4": "calendario", "evt_presupuesto_a1": "calendario", "evt_presupuesto_a2": "calendario",
	"evt_presupuesto_a3": "calendario", "evt_presupuesto_a4": "calendario",
	# campaña: la campaña decide con su propio mazo (§R13); estos son el ambiente
	"evt_franja": "campaña", "evt_debate": "campaña", "evt_polemica_rival": "campaña", "evt_gaffe": "campaña",
	"evt_encuesta_camp": "campaña", "evt_apoyo_gremio": "campaña", "evt_cadena_falsa": "campaña",
	# noticias que no piden una respuesta del gobierno (buenas noticias, clima de temporada, vecinos que se acercan)
	"evt_inflacion_baja": "noticia", "evt_inversion_privada": "noticia", "evt_cumbre": "noticia", "evt_ext_alza_litio": "noticia",
	"evt_ola_calor": "noticia", "evt_marejadas": "noticia", "evt_lluvias": "noticia", "evt_vecino_arg_acuerdo": "noticia",
	"evt_vecino_per_elecciones": "noticia", "evt_vecino_bra_comercio": "noticia", "evt_vecino_col_pacifico": "noticia",
	"evt_vecino_ury_mercosur": "noticia",
}
const CON_DECISION := ["evt_terremoto", "evt_sequia_norte", "evt_paro_transporte", "evt_protesta_estudiantil", "evt_paro_salud",
	"evt_huelga_mineria", "evt_alza_cobre", "evt_dolar_alto", "evt_acusacion", "evt_vecino_ven_migracion", "evt_vecino_bol_gas",
	"evt_vecino_arg_crisis"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	await process_frame  # las fuentes se miden con el árbol en marcha (al salir sin esperar, Godot aborta)
	var datos := Datos.cargar_todo()
	# biografías de quienes presiden los partidos de la coalición
	var bios := {}
	var fe: Variant = Datos.leer_json("res://data/figuras_entorno.json")
	for p in fe["personajes"]:
		var bio := String(p.get("bio", ""))
		_check(not bio.contains("vigila las cartas de"), "%s: la biografía nombra áreas con claves de código" % p["id"])
		if String(p["id"]).begins_with("coalicion:"):
			_check(not bios.has(bio), "%s repite la biografía de %s" % [p["id"], bios.get(bio, "")])
			bios[bio] = p["id"]
	# formas dobles y rótulos
	var eventos := {}
	for e in datos["eventos"]:
		eventos[String(e["id"])] = e
		for o in e.get("opciones", []) if e.get("opciones") is Array else []:
			var t := String(o["texto"])
			_check(not t.contains("o el canciller") and not t.begins_with("Ingenio:"), "%s: opción con forma doble o rótulo: %s" % [e["id"], t])
	# eventos sin decisión: solo los avisos listados
	var sin := 0
	for id in eventos:
		var ops: Variant = eventos[id].get("opciones")
		if ops == null or (ops as Array).is_empty():
			sin += 1
			_check(AVISOS.has(id), "%s no tiene decisión y no está en la lista de avisos" % id)
	for id in CON_DECISION:
		_check(eventos.has(id) and (eventos[id].get("opciones", []) as Array).size() >= 2, "%s debería tener al menos dos opciones" % id)
	# una decisión de las nuevas se puede tomar y deja efectos (el terremoto, en gobierno)
	var m := AyudaV2.gobierno(datos, 5)
	var res := m.eventos.aplicar_evento(eventos["evt_terremoto"])
	_check(res.has("opciones") and (res["efectos"] as Array).is_empty(), "el terremoto espera tu decisión antes de aplicar efectos")
	var ap := float(m.estado.indicadores["aprobacion"])
	var d := m.eventos.decidir("evt_terremoto", 0)
	_check(bool(d.get("ok", false)) and float(m.estado.indicadores["aprobacion"]) < ap, "decidir el terremoto aplica sus efectos: %s" % [d])
	# títulos de la mano: hasta cuatro líneas, sin «…»; y el título no pisa los chips
	var f := Tema.fuente_titulo()
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var cortados := 0
		var vistos := 0
		for c in datos["cartas"]:
			var t := Idioma.t(String(c["titulo"]))
			var lin := clampi(CartaUI._lineas(f, t, 90.0, 10), 2, 4)
			var r: Array = CartaUI._titulo_ajustado(t, 90.0, 11, lin)
			vistos += 1
			if CartaUI._lineas(f, t, 90.0, 10) <= 4 and String(r[0]) != t:
				cortados += 1
			var arte_h := 85.0 - (f.get_height(10) + 2.0) * float(lin - 2)
			var fondo := 10.0 + arte_h + float(r[1]) - f.get_ascent(int(r[1])) + f.get_multiline_string_size(String(r[0]), HORIZONTAL_ALIGNMENT_LEFT, 90.0, int(r[1])).y
			_check(fondo <= 130.0, "%s (%s): el título baja hasta %.0f y pisa los chips" % [c["id"], idioma, fondo])
		_check(cortados == 0, "%s: %d títulos que caben en cuatro líneas salen cortados" % [idioma, cortados])
	Idioma.aplicar("en")
	var ej := "Update trade agreements with Asia"
	_check(String(CartaUI._titulo_ajustado(ej, 90.0, 11, clampi(CartaUI._lineas(f, ej, 90.0, 10), 2, 4))[0]) == ej, "el ejemplo de la evaluación sale entero")
	Idioma.aplicar("es")
	print("contenido limpio: %d biografías de la coalición · %d eventos sin decisión (todos avisos) · %d con decisión nueva" % [bios.size(), sin, CON_DECISION.size()])
	print("CONTENIDO LIMPIO ", "OK" if _fallos == 0 else "CON %d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)
