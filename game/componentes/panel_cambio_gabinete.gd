class_name PanelCambioGabinete
extends RefCounted
## Pestaña «Cambio» de Gestión: crisis y cambio de gabinete con entrevistas (dueño, 14-dic-2026: «Gabinete en crisis: cambios de gabinete
## con entrevistas a candidatos, cada uno con fortalezas y riesgos»). Sin cambio abierto: aviso de la crisis (si hay) y la lista de
## ministerios con la cara, el ánimo y la lealtad de su ministro para marcar cuáles cambiar. Con el cambio abierto: por ministerio, la
## terna de candidatos con su cara; a cada uno se le hacen hasta dos preguntas y lo que responde deja ver fortalezas y riesgos; arriba,
## lo que costaría confirmar. En el teléfono las tarjetas van una bajo otra; en el escritorio, las tres de la terna lado a lado.
## Solo presentación: todo lo decide CrisisGabinete (cada toque es una entrada del guardado).

const ETIQUETAS := {"prioridades": "Prioridades", "lealtad": "Lealtad", "experiencia": "Experiencia", "polemicas": "Polémicas"}
const ESTILOS := {"tecnico": "Técnico", "politico": "Político", "comunicador": "Comunicador", "negociador": "Negociador"}
const MOTIVOS := {"aprobacion": "por la aprobación baja", "escandalos": "por escándalos y salidas seguidas", "intermedias": "por la derrota de mitad de mandato"}
const ANCHO_FILA := 320.0  # mínimo de la fila de un ministro: una por línea en el teléfono, tres en el escritorio
const ANCHO_TARJETA := 250.0  # mínimo de una tarjeta de candidato: en 390 px cabe una por fila; a 1280 px, las tres de la terna
static var marcados: Array[String] = []  # ministerios marcados antes de abrir el cambio (solo interfaz)


static func crear(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var col := FilasUI.col(10)
	col.name = "PanelCambioGabinete"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cg := motor.mod.crisis_gab
	var hecho := func(r: Dictionary, ok_txt: String) -> void:
		if not bool(r["ok"]):
			avisar.call(Razones.texto(r))
			return
		if ok_txt != "":
			avisar.call(ok_txt)
		cambio.call()
	if cg.cfg().is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("El cambio de gabinete no está disponible en esta partida.")))
		return FilasUI.scroll(col)
	_aviso_crisis(col, motor)
	if cg.cambio().is_empty():
		_elegir_carteras(col, motor, hecho)
	else:
		_entrevistas(col, motor, hecho)
	col.add_child(FilasUI.nota("Personajes ficticios. Cifras ilustrativas."))
	for b in col.find_children("*", "Button", true, false):  # textos largos crecen hacia abajo, no hacia el lado (390 px)
		(b as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return FilasUI.scroll(col)


static func _aviso_crisis(col: VBoxContainer, motor: MotorTurno) -> void:
	var cg := motor.mod.crisis_gab
	var cr := cg.crisis()
	if cr.is_empty():
		return
	var v := FilasUI.col(4)
	v.add_child(Tema.etiqueta("CRISIS DE GABINETE", 11, Tema.ORO, true))
	var n := maxi(1, cg.semanas_restantes())
	var t := Tema.etiqueta(Idioma.t("Te piden caras nuevas %s. Tienes %s para hacer un cambio; si no, la coalición te pasará la cuenta. Con crisis, el cambio sube la aprobación.") % [
		Idioma.t(String(MOTIVOS.get(String(cr["motivo"]), ""))), Tema.cuantos(n, "semana", "semanas")], 12, Tema.TEXTO)
	v.add_child(t)
	col.add_child(FilasUI.tarjeta(v, Tema.PANEL, Tema.ROJO))


static func _elegir_carteras(col: VBoxContainer, motor: MotorTurno, hecho: Callable) -> void:
	var cg := motor.mod.crisis_gab
	var tope := int(cg.cfg()["max_carteras"])
	col.add_child(Tema.etiqueta("CAMBIO DE GABINETE", 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Marca hasta %d ministerios. Para cada uno verás una terna de candidatos y podrás entrevistarlos antes de elegir.") % tope, 12, Tema.TEXTO_SUAVE))
	var validos: Array[String] = []
	for mid in motor.estado.gabinete:
		validos.append(motor.gabinete.slot_de(mid))
	marcados.assign(marcados.filter(func(s: String) -> bool: return validos.has(s)))
	var abrir := Tema.boton(Idioma.t("Entrevistar candidatos (%d)") % marcados.size(), Tema.ORO, Tema.TINTA, 14, 48)
	abrir.name = "AbrirCambio"
	abrir.disabled = marcados.is_empty()
	abrir.pressed.connect(func() -> void:
		var sel := marcados.duplicate()
		var r := cg.abrir(sel)
		if bool(r["ok"]):
			marcados.clear()
		hecho.call(r, ""))
	col.add_child(abrir)
	var orden: Array = motor.estado.gabinete.duplicate()
	var prof := motor.mod.profundidad
	orden.sort_custom(func(a: String, b: String) -> bool:  # primero los menos leales: los que más piden cambio
		var la := float(prof.estado_de(a).get("lealtad", 50.0))
		var lb := float(prof.estado_de(b).get("lealtad", 50.0))
		return la < lb or (is_equal_approx(la, lb) and a < b))
	var flujo := HFlowContainer.new()  # teléfono: una fila bajo otra; escritorio: tres columnas
	flujo.name = "Ministerios"
	flujo.add_theme_constant_override("h_separation", 8)
	flujo.add_theme_constant_override("v_separation", 8)
	flujo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for mid in orden:
		flujo.add_child(_fila_ministro(motor, String(mid), tope, abrir))
	col.add_child(flujo)


static func _fila_ministro(motor: MotorTurno, mid: String, tope: int, abrir: Button) -> Control:
	var mi: Dictionary = motor.catalogo_ministros.get(mid, {})
	var slot := motor.gabinete.slot_de(mid)
	var f := motor.mod.profundidad.ficha(mid)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(FichaPersonaje.cara(mid, String(mi.get("alias", "")), "ministro", 2, "cara"))
	var v := FilasUI.col(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta(TableroGabinete.corto(slot, String(mi.get("cartera", "")), String(mi.get("corto", ""))), 11, Tema.TEXTO_SUAVE))
	v.add_child(Tema.etiqueta(String(mi.get("alias", mid)), 13, Tema.TEXTO, false, 600))
	if not f.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Lealtad %d · %s") % [roundi(float(f["lealtad"])), String(f.get("animo", "neutral"))], 11, Tema.TEXTO_SUAVE))
	h.add_child(v)
	var marcado := marcados.has(slot)
	var b := Tema.boton(Idioma.t("Quitar") if marcado else Idioma.t("Cambiar"), Tema.ORO if marcado else Tema.PANEL.lightened(0.1), Tema.TINTA if marcado else Tema.TEXTO, 12, 44)
	Ajustes.fijar_ancho(b, 92.0)
	b.name = "Marcar_" + slot
	b.pressed.connect(func() -> void:
		if marcados.has(slot):
			marcados.erase(slot)
		elif marcados.size() < tope:
			marcados.append(slot)
		var sigue := marcados.has(slot)
		b.text = Idioma.t("Quitar") if sigue else Idioma.t("Cambiar")
		Tema.colorear(b, Tema.ORO if sigue else Tema.PANEL.lightened(0.1), Tema.TINTA if sigue else Tema.TEXTO, 18)
		abrir.text = Idioma.t("Entrevistar candidatos (%d)") % marcados.size()
		abrir.disabled = marcados.is_empty())
	h.add_child(b)
	var t := FilasUI.tarjeta(h)
	t.custom_minimum_size.x = ANCHO_FILA
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return t


static func _entrevistas(col: VBoxContainer, motor: MotorTurno, hecho: Callable) -> void:
	var cg := motor.mod.crisis_gab
	var cb := cg.cambio()
	var pv := cg.previa()
	var cab := FilasUI.col(6)
	cab.add_child(Tema.etiqueta(Idioma.t("CAMBIO DE GABINETE · %s") % Tema.cuantos((cb["slots"] as Array).size(), Idioma.t("MINISTERIO"), Idioma.t("MINISTERIOS")), 11, Tema.ORO, true))
	var ef := Idioma.t("Elige a un candidato por ministerio. Al confirmar: capital %s · aprobación %s · cohesión %s.") % [
		_num(float(pv["capital"])), _num(float(pv["aprobacion"])), _num(float(pv["cohesion"]))] if int(pv["n"]) > 0 \
		else Idioma.t("Aún no eliges a nadie. Pregunta, compara y elige a un candidato por ministerio.")
	cab.add_child(Tema.etiqueta(ef, 12, Tema.TEXTO))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var ok := Tema.boton("Confirmar cambio", Tema.ORO, Tema.TINTA, 14, 48)
	ok.name = "ConfirmarCambio"
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.disabled = int(pv["n"]) == 0
	ok.pressed.connect(func() -> void:
		var r := cg.confirmar()
		hecho.call(r, _texto_confirmado(motor, r) if bool(r["ok"]) else ""))
	var no := Tema.boton_secundario("Cancelar", Tema.CREMA, 48)
	no.name = "CancelarCambio"
	Ajustes.fijar_ancho(no, 110.0)
	no.pressed.connect(func() -> void: hecho.call(cg.cancelar(), Idioma.t("Cambio cancelado: el gabinete sigue igual.")))
	fila.add_child(ok)
	fila.add_child(no)
	cab.add_child(fila)
	col.add_child(FilasUI.tarjeta(cab, Tema.PANEL, Tema.ORO))
	for slot in cb["slots"]:
		_ministerio(col, motor, String(slot), hecho)


static func _ministerio(col: VBoxContainer, motor: MotorTurno, slot: String, hecho: Callable) -> void:
	var cg := motor.mod.crisis_gab
	var sale := motor.gabinete.de_ministerio(slot)
	var mi: Dictionary = motor.catalogo_ministros.get(sale, {})
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	if sale != "":
		h.add_child(FichaPersonaje.cara(sale, String(mi.get("alias", "")), "ministro", 2, "cara"))
	var v := FilasUI.col(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta(String(motor.catalogo_ministros.get(slot, {}).get("cartera", slot)).to_upper(), 12, Tema.ORO, true))
	v.add_child(Tema.etiqueta(Idioma.t("Sale: %s") % String(mi.get("alias", "nadie")), 12, Tema.TEXTO_SUAVE))
	h.add_child(v)
	col.add_child(h)
	var flujo := HFlowContainer.new()
	flujo.name = "Terna_" + slot
	flujo.add_theme_constant_override("h_separation", 8)
	flujo.add_theme_constant_override("v_separation", 8)
	flujo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var elegido := String(cg.cambio()["elegidos"].get(slot, ""))
	for cand in cg.cambio()["ternas"].get(slot, []):
		flujo.add_child(_candidato(motor, slot, String(cand), elegido == String(cand), hecho))
	col.add_child(flujo)


static func _candidato(motor: MotorTurno, slot: String, id: String, elegido: bool, hecho: Callable) -> Control:
	var cg := motor.mod.crisis_gab
	var d := EntrevistasGabinete.datos(motor, slot, id)
	var v := FilasUI.col(6)
	var cabeza := HBoxContainer.new()
	cabeza.add_theme_constant_override("separation", 8)
	var cara := FichaPersonaje.cara(id, String(d["nombre"]), "ministro", 3, "medio")
	cabeza.add_child(cara)
	var dv := FilasUI.col(2)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_child(Tema.etiqueta(Idioma.t(String(d["nombre"])), 13, Tema.TEXTO, true))
	var origen := Idioma.t("Figura conocida") if bool(d["elenco"]) else Idioma.t(String(ESTILOS.get(String(d["estilo"]), Idioma.t("Candidato"))))
	dv.add_child(Tema.etiqueta(origen, 11, Tema.ORO, false, 600))
	dv.add_child(Tema.etiqueta(String(d["publico"]), 11, Tema.TEXTO_SUAVE))
	cabeza.add_child(dv)
	v.add_child(cabeza)
	var respuestas := cg.entrevista(slot, id)
	var hubo_riesgo := false
	for r in respuestas:
		v.add_child(_respuesta(r))
		hubo_riesgo = hubo_riesgo or String(r["riesgo"]) != ""
	if not respuestas.is_empty():
		cara.emocion("preocupado" if hubo_riesgo else "contento")
		var res := TextosSim.resumen_entrevista(respuestas)  # en inglés, con «but» y «and» (las piezas ya vienen traducidas)
		if res != "":
			v.add_child(Tema.etiqueta(res, 12, Tema.CREMA, false, 600))
	var quedan := cg.quedan_preguntas(id)
	if quedan > 0:
		v.add_child(Tema.etiqueta(Idioma.t("Puedes hacerle %s:") % Tema.cuantos(quedan, Idioma.t("pregunta más"), Idioma.t("preguntas más")) if not respuestas.is_empty() else Idioma.t("Hazle hasta dos preguntas:"), 11, Tema.TEXTO_SUAVE))
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		var hechas := respuestas.map(func(x: Dictionary) -> String: return String(x["pregunta"]))
		for p in EntrevistasGabinete.PREGUNTAS:
			if hechas.has(p):
				continue
			var bp := Tema.boton_secundario(Idioma.t(String(ETIQUETAS[p])), Tema.CREMA, 44)
			bp.name = "Preguntar_%s_%s" % [id, p]
			bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bp.custom_minimum_size.x = 0.0
			var pp := String(p)
			bp.pressed.connect(func() -> void: hecho.call(cg.preguntar(slot, id, pp), ""))
			g.add_child(bp)
		v.add_child(g)
	var be := Tema.boton(Idioma.t("Elegido") if elegido else Idioma.t("Elegir"), Tema.ORO if elegido else Tema.PANEL.lightened(0.12), Tema.TINTA if elegido else Tema.TEXTO, 13, 44)
	be.name = "Elegir_%s" % id
	be.pressed.connect(func() -> void: hecho.call(cg.elegir(slot, "" if elegido else id), ""))
	v.add_child(be)
	var t := FilasUI.tarjeta(v, Tema.PANEL, Tema.ORO if elegido else Color("#2A6290"))
	t.custom_minimum_size.x = ANCHO_TARJETA
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return t


static func _respuesta(r: Dictionary) -> Control:
	var v := FilasUI.col(2)
	v.add_child(Tema.etiqueta(Idioma.t(String(r["texto_pregunta"])), 11, Tema.TEXTO_SUAVE))
	v.add_child(Tema.etiqueta("«%s»" % Idioma.t(String(r["respuesta"])), 12, Tema.TEXTO))
	if String(r["fortaleza"]) != "":
		v.add_child(Tema.etiqueta(Idioma.t("A favor: %s") % String(r["fortaleza"]), 11, Tema.bien(), false, 600))
	if String(r["riesgo"]) != "":
		v.add_child(Tema.etiqueta(Idioma.t("Riesgo: %s") % String(r["riesgo"]), 11, FilasUI.ROJO_TEXTO, false, 600))
	if String(r["revela"]) != "":
		v.add_child(Tema.etiqueta(String(r["revela"]), 11, Tema.ORO))
	return v


static func _num(x: float) -> String:
	var t := "%+.1f" % x
	return t if Idioma.ingles() else t.replace(".", ",")  # coma decimal en español, punto en inglés


static func _texto_confirmado(motor: MotorTurno, r: Dictionary) -> String:
	var nombres: Array[String] = []
	for c in r["cambios"]:
		nombres.append(String(motor.catalogo_ministros.get(String(c["entra"]), {}).get("alias", c["entra"])))
	return Idioma.t("Cambio de gabinete: asumen %s.") % ", ".join(nombres) if not nombres.is_empty() else Idioma.t("El gabinete sigue igual.")
