class_name FichaEscenario
extends RefCounted
## Ficha de un escenario para compartir (docs/ESCENARIOS.md «Galería», §FD): la tarjeta que el dueño pone en la galería del devlog de
## itch.io y que un jugador manda junto al texto del escenario. Botón «Copiar ficha» de las tarjetas «Míos» e «Importados».
## Es el mismo texto que imprime tools/ficha_escenario.py (tests/test_ficha_escenario.gd las compara con tests/datos/fichas/): si cambia
## una, cambia la otra. Solo presentación: lee el escenario y los datos del juego, no toca la partida.

const PREFIJO_EPOCA := "ep_"  # Epoca.PREFIJO
const CAMPOS := {"nombre": "nombre", "sigla": "sigla", "alias_bloque": "bloque", "color": "color", "ideologia": "ideología",
	"region_fuerte": "región fuerte", "lider_nombre": "jefe de bancada", "escanos_senado": "senadores", "escanos_camara": "diputados"}
const COMO_JUGAR := "Cómo jugarlo: Nueva partida → Escenarios → Importar. Pega el texto del escenario (o el contenido del archivo .json) y juégalo desde «Importados»."


static func _t(s: String) -> String:
	return Idioma.t(s)


static func texto(esc: Dictionary, datos: Dictionary) -> String:
	## La ficha en Markdown sencillo (se lee bien como texto plano); "" si el escenario tiene algo por corregir (no se presenta un borrador).
	if not Escenario.errores(esc, datos).is_empty():
		return ""
	var orig := {}
	for p in datos.get("coalicion", []):
		orig[String(p["id"])] = p
	var ps: Dictionary = esc.get("partidos", {})
	var quitar: Array = ps.get("quitar", [])
	var cambiar: Dictionary = ps.get("cambiar", {})
	var agregar: Array = ps.get("agregar", [])
	var autor := str(esc.get("autor", ""))
	var l: Array[String] = ["## " + str(esc["titulo"]), _t("Autor: %s") % (autor if autor != "" else _t("sin firma"))]
	var desc := str(esc.get("descripcion", ""))
	if not Escenario.en_blanco(desc):  # la misma regla de blancos que tools/ficha_escenario.py
		l.append(desc.strip_edges())
	l.append("")
	var tipo := "sin indicar"
	if str(esc.get("id", "")).begins_with(PREFIJO_EPOCA):
		tipo = "época histórica de Chile"
	elif esc.has("ficcion"):
		tipo = "ficción" if bool(esc["ficcion"]) else "hechos reales"
	l.append(_t("- Tipo: %s") % _t(tipo))
	var gobierno := InicioEscenario.es_gobierno(esc)
	l.append(_t("- Empieza: en el gobierno, semana 1 (se puede elegir la campaña)") if gobierno else _t("- Empieza: en la campaña (se puede elegir el gobierno)"))
	l.append(DificultadEscenario.linea_dificultad(esc, datos))  # R2-editor: dificultad (medida o estimada) y duración
	l.append(DificultadEscenario.linea_duracion(esc, datos))
	l.append_array(_modos(esc, orig, cambiar, agregar))
	l.append(_t("- Partidos: %d") % (orig.size() - quitar.size() + agregar.size()))
	if not cambiar.is_empty():
		var items: Array[String] = []
		for pid in cambiar.keys():
			var c: Dictionary = cambiar[pid]
			var campos: Array[String] = []
			for k in c.keys():
				campos.append(_t(String(CAMPOS[String(k)])))
			items.append("%s (%s)" % [str(c.get("nombre", orig[String(pid)]["nombre"])), ", ".join(campos)])
		l.append(_t("- Cambiados (%d): %s") % [cambiar.size(), "; ".join(items)])
	if not agregar.is_empty():
		var items: Array[String] = []
		for a in agregar:
			items.append(_t("%s (%s, basado en %s)") % [str(a["nombre"]), str(a["sigla"]), str(orig[String(a["basado_en"])]["nombre"])])
		l.append(_t("- Nuevos (%d): %s") % [agregar.size(), "; ".join(items)])
	if not quitar.is_empty():
		if quitar.size() == orig.size():
			l.append(_t("- Quitados: los %d partidos del juego") % orig.size())
		else:
			l.append(_t("- Quitados (%d): %s") % [quitar.size(), "; ".join(quitar.map(func(q: Variant) -> String: return str(orig[String(q)]["nombre"])))])
	l.append_array(_congreso(esc, orig, quitar, cambiar, agregar, gobierno))
	var g: Variant = esc.get("gabinete_sugerido", {})
	l.append(_t("- Gabinete sugerido: %d ministerios") % (g as Dictionary).size() if g is Dictionary and not (g as Dictionary).is_empty() else _t("- Gabinete sugerido: ninguno (relleno automático)"))
	if esc.get("ministros") is Dictionary and not (esc["ministros"] as Dictionary).is_empty():
		l.append(_t("- Ministros con cambios: %d") % (esc["ministros"] as Dictionary).size())
	if esc.get("eventos") is Array and not (esc["eventos"] as Array).is_empty():
		l.append(_t("- Eventos propios: %d") % (esc["eventos"] as Array).size())
	if esc.get("quitar_eventos_reales") == true:
		l.append(_t("- Sin los eventos reales de 2025-2026"))
	if esc.get(EscenarioEventos.QUITAR) is Array and not (esc[EscenarioEventos.QUITAR] as Array).is_empty():
		l.append(_t("- Eventos del juego que quita: %d") % (esc[EscenarioEventos.QUITAR] as Array).size())
	if esc.get(EscenarioEventos.MOVER) is Dictionary and not (esc[EscenarioEventos.MOVER] as Dictionary).is_empty():
		l.append(_t("- Eventos del juego en fechas de la época: %d") % (esc[EscenarioEventos.MOVER] as Dictionary).size())
	if esc.get(EscenarioCartas.CAMPO) is Array and not (esc[EscenarioCartas.CAMPO] as Array).is_empty():
		l.append(_t("- Cartas del juego que quita: %d") % (esc[EscenarioCartas.CAMPO] as Array).size())
	elif esc.get(EscenarioCartas.CONSERVAR) is Array:  # lista blanca (las épocas antiguas): las únicas cartas del juego que entran
		l.append(_t("- Cartas del juego que conserva: %d") % (esc[EscenarioCartas.CONSERVAR] as Array).size())
	if EscenarioCartasPropias.hay(esc):  # cartas escritas para el escenario (las épocas: tools/epocas_cartas_propias.json)
		l.append(_t("- Cartas propias: %d") % (esc[EscenarioCartasPropias.CAMPO] as Array).size())
	if EscenarioCalendario.hay(esc):
		l.append(_t("- Calendario de la época: el mandato empieza el %s") % str(esc[EscenarioCalendario.CAMPO].get("inicio_mandato", "")))
	var eco: Variant = esc.get(EscenarioEconomia.CAMPO)  # economía de la época (sim/escenario_economia.gd)
	if eco is Dictionary and eco.get("indicadores") is Dictionary and not (eco["indicadores"] as Dictionary).is_empty():
		l.append(_t("- Indicadores económicos de la época: %d") % (eco["indicadores"] as Dictionary).size())
	if eco is Dictionary and eco.get("informe") == false:
		l.append(_t("- Sin informe económico trimestral"))
	var leg := EscenarioLegitimidad.de(esc)  # R1-dictadura: se mide por legitimidad, con presiones documentadas
	if not leg.is_empty():
		l.append(_t("- Se mide por legitimidad, no por aprobación: %d presiones con fecha y fuente") % (leg.get("presiones", []) as Array).size())
	l.append(_t("- Tamaño: %s") % (("%.1f" % (float(bytes_texto(esc)) / 1024.0)).replace(".", ",") + " KB"))
	l.append("")
	l.append(_t(COMO_JUGAR))
	return "\n".join(l) + "\n"


static func vista_previa(esc: Dictionary, datos: Dictionary) -> String:
	## Resumen corto para la pestaña General del editor (R2-editor): sale aunque el escenario tenga algo por corregir.
	var ps: Dictionary = esc.get("partidos", {}) if esc.get("partidos") is Dictionary else {}
	var n := (datos.get("coalicion", []) as Array).size() - (ps.get("quitar", []) as Array).size() + (ps.get("agregar", []) as Array).size()
	var autor := str(esc.get("autor", ""))
	var l: Array[String] = [str(esc.get("titulo", "")) + ((" · " + _t("de %s") % autor) if not Escenario.en_blanco(autor) else "")]
	var cong := _t("sin Congreso") if EscenarioCamaras.es_sin(esc) else (_t("Congreso por región") if EscenarioCongreso.hay(esc) else _t("Congreso fijo"))
	l.append((_t("Empieza en el gobierno") if InicioEscenario.es_gobierno(esc) else _t("Empieza en la campaña")) + " · " + _t("%d partidos") % n + " · " + cong)
	var dif := DificultadEscenario.nivel(esc, datos)
	l.append((_t("Dificultad: %s") if bool(dif["medida"]) else _t("Dificultad estimada: %s")) % _t(String(DificultadEscenario.NIVELES[dif["nivel"]]))
			+ " · " + _t("%d semanas de gobierno") % int(DificultadEscenario.semanas(esc, datos)["gobierno"]))
	var extra: Array[String] = []
	if esc.get("eventos") is Array and not (esc["eventos"] as Array).is_empty():
		extra.append(_t("%d eventos propios") % (esc["eventos"] as Array).size())
	if EscenarioCartasPropias.hay(esc):
		extra.append(_t("%d cartas propias") % (esc[EscenarioCartasPropias.CAMPO] as Array).size())
	if EscenarioBloques.hay(Escenario.catalogo_partidos(datos, esc)) if Escenario.errores(esc, datos, false).is_empty() else false:
		extra.append(_t("bloques que votan unidos"))
	if not extra.is_empty():
		l.append(" · ".join(extra))
	return "\n".join(l)


static func _modos(esc: Dictionary, orig: Dictionary, cambiar: Dictionary, agregar: Array) -> Array[String]:
	## Modos de época (EscenarioModos): a quién encarnas, a quién enfrentas y lo que vino después en la historia real.
	var out: Array[String] = []
	var j := EscenarioModos.jugador(esc)
	if not j.is_empty():
		var nom := EscenarioModos.nombre_en(esc)
		out.append(_t("- Juegas como: %s, en %s") % [nom if nom != "" else _t("quien gobernaba en esa época"), _partido(str(j["partido"]), orig, cambiar, agregar)])
	var rv := EscenarioModos.rival(esc)
	if not rv.is_empty():
		var rn := TextosEpoca.nombre(str(rv["nombre"]))  # el rival genérico se traduce; un nombre queda igual
		out.append(_t("- Rival: %s (%s)") % [rn, _partido(str(rv["partido"]), orig, cambiar, agregar)] if rv.has("partido") else _t("- Rival: %s") % rn)
	if EscenarioModos.historia(esc) != "":
		out.append(_t("- Historia real después: %s") % TextosEpoca.historia(EscenarioModos.historia(esc)))
	return out


static func _partido(pid: String, orig: Dictionary, cambiar: Dictionary, agregar: Array) -> String:
	for a in agregar:
		if str(a["id"]) == pid:
			return str(a["nombre"])
	return str((cambiar.get(pid, {}) as Dictionary).get("nombre", orig.get(pid, {}).get("nombre", pid)))


static func _congreso(esc: Dictionary, orig: Dictionary, quitar: Array, cambiar: Dictionary, agregar: Array, gobierno: bool) -> Array[String]:
	## Líneas del Congreso: escaños fijos (suma de los partidos del escenario) o elegido por región, y la bancada propia si empieza en el gobierno.
	var out: Array[String] = []
	if EscenarioCamaras.es_sin(esc):  # Congreso de la época (EscenarioCamaras): sin Congreso o con cámaras propias
		out.append(_t("- Sin Congreso en esta época: se gobierna por decreto"))
	elif esc.get(EscenarioCamaras.CAMPO) is Dictionary:
		out.append(_t("- Cámaras de la época: %d senadores y %d diputados") % [int(esc[EscenarioCamaras.CAMPO]["senadores"]), int(esc[EscenarioCamaras.CAMPO]["diputados"])])
	var fz: Variant = esc.get(EscenarioCongreso.CAMPO)
	if fz is Dictionary and not (fz as Dictionary).is_empty():
		out.append(_t("- Congreso: elegido por región con D'Hondt (fuerza de los partidos en %d regiones)") % (fz as Dictionary).size())
	else:
		var sen := 0
		var cam := 0
		for pid in orig.keys():
			if pid in quitar:
				continue
			var c: Dictionary = cambiar.get(pid, {})
			sen += int(c.get("escanos_senado", orig[pid].get("escanos_senado", 0)))
			cam += int(c.get("escanos_camara", orig[pid].get("escanos_camara", 0)))
		for a in agregar:
			sen += int(a.get("escanos_senado", 0))
			cam += int(a.get("escanos_camara", 0))
		out.append(_t("- Congreso: escaños fijos, %d senadores y %d diputados entre los partidos") % [sen, cam])
	if gobierno:
		var b: Variant = esc.get("bancada_propia")
		out.append(_t("- Tu bancada: %d senadores y %d diputados") % [int(b["senadores"]), int(b["diputados"])] if b is Dictionary
				else _t("- Tu bancada: sale de la elección parlamentaria"))
	return out


static func bytes_texto(esc: Dictionary) -> int:
	## Bytes del texto que comparte «Copiar texto» (AlmacenEscenarios.texto).
	return AlmacenEscenarios.texto(esc).to_utf8_buffer().size()


static func copiar(esc: Dictionary, datos: Dictionary) -> bool:
	## Copia la ficha al portapapeles; false si el escenario tiene algo por corregir.
	var t := texto(esc, datos)
	if t != "":
		DisplayServer.clipboard_set(t)
	return t != ""
