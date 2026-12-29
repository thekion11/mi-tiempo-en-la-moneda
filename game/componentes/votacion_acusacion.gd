class_name VotacionAcusacion
extends RefCounted
## §FB #110: la acusación constitucional en la pantalla de evento, con el mismo hemiciclo de las votaciones. La Cámara vota si ha lugar
## (mayoría de presentes, Art. 52 n.º 2); solo si lo declara pasa al Senado, que resuelve como jurado (mayoría en ejercicio, Art. 53 n.º 1).
## Aquí se cuentan los votos que ACUSAN (en rojo, desde la izquierda); el anillo dorado marca los asientos del oficialismo (a la derecha).


static func es(v: Variant) -> bool:
	## true si la votación del evento es una acusación constitucional.
	return v is Dictionary and String((v as Dictionary).get("modo", "")) == "acusacion"


static func sigue(v: Dictionary) -> bool:
	## Hay segunda página (el Senado) solo si la Cámara declaró que ha lugar.
	return bool(v["voto"].get("ha_lugar", false))


static func pagina(col: VBoxContainer, camara: String, v: Dictionary, nombres: Dictionary, descripcion: String) -> float:
	## Devuelve cuándo termina la cuenta: hasta entonces nada dice cómo salió.
	var voto: Dictionary = v["voto"]
	var es_cam := camara == "camara"
	var total := int(voto["total_" + camara])
	var acusan := int(voto[camara])
	var abst := int(voto["abst_" + camara])
	var defienden := int(voto["contra_" + camara])
	var minimo := int(voto["min_" + camara])
	if es_cam and descripcion != "":  # la votación no muestra la descripción del evento: aquí va el porqué y las reglas
		col.add_child(_centrada(descripcion, 12, Tema.TEXTO_SUAVE))
	col.add_child(_centrada(Idioma.t("%s · %d MIEMBROS") % [Idioma.t(String(nombres[camara])).to_upper(), total], 11, Tema.ORO, true))
	var req := _centrada(Idioma.t("Para %s se requieren %d votos (%s)") % [Idioma.t("declarar que ha lugar") if es_cam else Idioma.t("declarar la culpabilidad"), minimo,
			Idioma.t("mayoría de presentes") if es_cam else Idioma.t("mayoría en ejercicio")], 13, Tema.TEXTO_SUAVE)
	col.add_child(req)
	var h := Hemiciclo.new()
	h.custom_minimum_size = Vector2(0, 230.0 if Disposicion.activa() else (clampf(170.0 - (693.0 - Tema.alto_util()), 90.0, 170.0) if Tema.pantalla_baja() else 205.0))
	h.configurar_bloques(total, [[acusan, Tema.mal()], [abst, Tema.TEXTO_SUAVE], [defienden, Tema.bien()]], acusan, Idioma.t("votos que acusan"))
	h.cruce_malo = true
	h.oficialismo = mini(total, int(v.get("oficialismo", {}).get(camara, 0)))  # §FB #65
	h.oficialismo_derecha = true
	col.add_child(h)
	var dur := h.animar_votacion(minimo, acusan)
	h.rematar(dur + 0.1)  # junto con el veredicto
	VotacionJunta.al_final(req, req.text + (Idioma.t(" · faltaron %d") % (minimo - acusan) if acusan < minimo else Idioma.t(" · los alcanzan")), Tema.bien() if acusan < minimo else Tema.mal(), dur)
	h.accessibility_name = Idioma.t("Votación: %d acusan, %d se abstiene y %d están con el gobierno, de %d" if abst == 1 else "Votación: %d acusan, %d se abstienen y %d están con el gobierno, de %d") % [acusan, abst, defienden, total]
	h.accessibility_description = ""
	VotacionJunta.callar(h, dur)
	var desde := col.get_child_count()
	var leyenda := HBoxContainer.new()
	leyenda.alignment = BoxContainer.ALIGNMENT_CENTER
	leyenda.add_theme_constant_override("separation", 12)
	for par in [[Tema.mal(), Idioma.t("Acusan %d") % acusan], [Tema.TEXTO_SUAVE, Idioma.t("Abstención %d") % abst], [Tema.bien(), Idioma.t("Con el gobierno %d") % defienden]]:
		leyenda.add_child(Icono.crear("dot", par[0], 12.0))
		leyenda.add_child(Tema.etiqueta_corta(par[1], 11, Tema.TEXTO_SUAVE))
	col.add_child(leyenda)
	if h.oficialismo > 0:
		col.add_child(_centrada(Idioma.t("Anillo dorado: los %d asientos del oficialismo") % h.oficialismo, 11, Tema.TEXTO_SUAVE))
	var veredicto := (Idioma.t("HA LUGAR") if acusan >= minimo else Idioma.t("NO HA LUGAR")) if es_cam else (Idioma.t("CULPABLE") if acusan >= minimo else Idioma.t("ACUSACIÓN DESESTIMADA"))
	var et := _centrada(veredicto, 20, Tema.mal() if acusan >= minimo else Tema.bien(), true)
	col.add_child(et)
	VotacionJunta.despues_desde(col, desde, dur)  # cuando terminan de caer los votos
	return dur


static func texto_consecuencia(v: Dictionary) -> String:
	## Qué pasó, en una frase, sin fijar el género de quien encabeza la cartera.
	var voto: Dictionary = v["voto"]
	if not bool(voto.get("ha_lugar", false)):
		return Idioma.t("La Cámara declaró que no ha lugar la acusación: la cartera sigue con su titular y el gobierno cierra filas.")
	if not bool(voto.get("culpable", false)):
		return Idioma.t("La Cámara declaró que ha lugar y suspendió a la autoridad acusada, pero el Senado, como jurado, desestimó la acusación: vuelve a sus funciones.")
	var d: Dictionary = voto.get("destituido", {})
	if d.is_empty():
		return Idioma.t("El Senado declaró la culpabilidad: la destitución es inmediata (Art. 53 n.º 1) y pierdes capital político.")
	return Idioma.t("El Senado declaró la culpabilidad: la destitución es inmediata (Art. 53 n.º 1). %s deja el gabinete y asume %s. Pierdes capital político.") % [String(d["ministro"]), String(d["nuevo"])]


static func consecuencias(col: VBoxContainer, ev: Dictionary, v: Dictionary, demora: float = 0.0) -> void:
	var cv := FilasUI.col(8)
	cv.add_child(Tema.etiqueta("Consecuencias", 14, Tema.TEXTO, true))
	var efectos: Array = ev.get("efectos", [])
	if bool(v.get("aprobada", false)) and not efectos.is_empty():
		cv.add_child(OverlaysDia._fila_efectos(efectos))
	cv.add_child(Tema.etiqueta(texto_consecuencia(v), 12, Tema.TEXTO))
	col.add_child(FilasUI.tarjeta(cv, Tema.PANEL))
	VotacionJunta.despues_desde(col, col.get_child_count() - 1, demora)


static func _centrada(texto: String, tam: int, color: Color, titulo: bool = false) -> Label:
	var l := Tema.etiqueta(texto, tam, color, titulo)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
