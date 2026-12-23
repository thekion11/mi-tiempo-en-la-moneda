class_name EditorCartas
extends RefCounted
## Pestaña «Cartas» del editor de escenarios (R2-editor, 23-dic-2026): cartas propias del escenario (`cartas`,
## sim/escenario_cartas_propias.gd) sin escribir JSON. Cada carta: título, categoría (decide qué ministerio la habilita), costo en
## movimientos, efectos con el tope de EscenarioCartasPropias.cotas (la carta más fuerte del juego del mismo costo, indicador y
## alcance: la pantalla lo muestra), el texto de ambiente, el dato real y su fuente. Ids automáticos «esc_c_N». La validación es la de
## siempre (Escenario.errores, pestaña Revisar).

const PREFIJO := "esc_c_"
const NOMBRES_IND := {"aprobacion": "Aprobación", "capital": "Capital político", "cohesion": "Cohesión", "fiscal": "Caja fiscal",
	"riesgo_ejecucion": "Riesgo de ejecución", "viviendas_anio": "Viviendas al año"}
const ALCANCES := {"nacional": "nacional", "regional": "regional"}
const PASO := 0.5


static func lista(ed: PantallaEditorEscenario) -> Array:
	if not (ed.escenario.get(EscenarioCartasPropias.CAMPO) is Array):
		ed.escenario[EscenarioCartasPropias.CAMPO] = []
	return ed.escenario[EscenarioCartasPropias.CAMPO]


static func construir(ed: PantallaEditorEscenario) -> void:
	var cs := lista(ed)
	if ed.item_abierto >= 0 and ed.item_abierto < cs.size() and cs[ed.item_abierto] is Dictionary:
		_formulario(ed, cs[ed.item_abierto])
		return
	ed.item_abierto = -1
	var c := ed.cuerpo
	var r := Escenario.reglas(ed.datos)
	c.add_child(Tema.etiqueta(Idioma.t("Cartas que se suman al mazo de la partida, con un hecho real y su fuente si quieres. Hasta %d.") % int(r.get("max_cartas", 0)), 11, Tema.TEXTO_SUAVE))
	for i in cs.size():
		var ca: Variant = cs[i]
		var d: Dictionary = ca if ca is Dictionary else {}
		var b := Tema.boton("%s\n%s" % [str(d.get("titulo", "")), Idioma.t("%s · %d movimientos") % [BloqueoCarta.nombre_cat(str(d.get("categoria", ""))), int(d.get("costo_pa", 1))]], Tema.PANEL, Tema.TEXTO, 13, 60)
		b.name = "Carta_%d" % i
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Tema.estilo_tarjeta(b)
		b.pressed.connect(func() -> void:
			ed.item_abierto = i
			ed.ir("cartas"))
		c.add_child(b)
	if cs.is_empty():
		c.add_child(Tema.etiqueta("Aún no hay cartas propias.", 13, Tema.TEXTO_SUAVE))
	if cs.size() < int(r.get("max_cartas", 0)):
		var ag := Tema.boton(Idioma.t("Agregar carta"), Tema.ORO, Tema.TINTA, 14, 48)
		ag.name = "AgregarCarta"
		ag.pressed.connect(func() -> void:
			ed.item_abierto = agregar(ed)
			ed.ir("cartas"))
		c.add_child(ag)


static func agregar(ed: PantallaEditorEscenario) -> int:
	var cs := lista(ed)
	var usados := {}
	for ca in cs:
		if ca is Dictionary:
			usados[str(ca.get("id", ""))] = true
	var n := 1
	while usados.has(PREFIJO + str(n)):
		n += 1
	var costo := int(ed.datos["leyes"]["mano"]["costo_min"])
	cs.append({"id": PREFIJO + str(n), "categoria": "politica", "costo_pa": costo, "titulo": Idioma.t("Nueva carta"),
		"efectos": [{"ind": "capital", "delta": minf(1.0, tope(ed, costo, "capital"))}]})
	ed.cambio()
	return cs.size() - 1


static func tope(ed: PantallaEditorEscenario, costo: int, valor: String) -> float:
	## El mayor |delta| que acepta la seguridad para ese costo e indicador («ind» o «ind|alcance»).
	var p := valor.split("|")
	var cc := EscenarioCartasPropias.cotas(ed.datos)
	return float((cc["delta"] as Dictionary).get(EscenarioCartasPropias.clave(costo, p[0], p[1] if p.size() > 1 else ""), 0.0))


static func opciones(ed: PantallaEditorEscenario, costo: int) -> Array:
	## Indicadores (con alcance en la aprobación) que alguna carta del juego de ese costo mueve: [valor, rótulo].
	var out: Array = []
	var cc := EscenarioCartasPropias.cotas(ed.datos)
	for ind in NOMBRES_IND:
		for alc in ["", "nacional", "regional"]:
			if float((cc["delta"] as Dictionary).get(EscenarioCartasPropias.clave(costo, String(ind), alc), 0.0)) > 0.0:
				var rot := Idioma.t(String(NOMBRES_IND[ind]))
				if alc != "":
					rot += " " + Idioma.t(String(ALCANCES[alc]))
				out.append([String(ind) + ("|" + alc if alc != "" else ""), rot])
	return out


static func borrar(ed: PantallaEditorEscenario, i: int) -> void:
	var cs := lista(ed)
	if i >= 0 and i < cs.size():
		cs.remove_at(i)
	if cs.is_empty():
		ed.escenario.erase(EscenarioCartasPropias.CAMPO)
	ed.cambio()


static func _formulario(ed: PantallaEditorEscenario, ca: Dictionary) -> void:
	var c := ed.cuerpo
	var r := Escenario.reglas(ed.datos)
	var mano: Dictionary = ed.datos["leyes"]["mano"]
	EditorCampos.texto(c, "Carta_titulo", "Título", str(ca.get("titulo", "")), int(r.get("max_titulo_carta", 0)), func(t: String) -> void:
		ca["titulo"] = t
		ed.cambio())
	var cats: Array = []
	var cc := EscenarioCartasPropias.cotas(ed.datos)
	var ids_cat: Array = (cc["categorias"] as Dictionary).keys()
	ids_cat.sort()
	for k in ids_cat:
		cats.append([String(k), BloqueoCarta.nombre_cat(String(k))])
	EditorCampos.selector(c, "Carta_categoria", "Categoría (decide qué ministerio la habilita)", cats, str(ca.get("categoria", "")), func(v: Variant) -> void:
		ca["categoria"] = String(v)
		ed.cambio())
	EditorCampos.numero(c, "Carta_costo", "Movimientos", float(ca.get("costo_pa", 1)), float(mano["costo_min"]), float(mano["costo_max"]), 1.0, func(x: float) -> void:
		ca["costo_pa"] = int(x)
		for ef in ca.get("efectos", []):  # con otro costo cambian los topes: cada efecto se ajusta al nuevo
			var t := tope(ed, int(x), EditorEfectos.valor_de(ef))
			ef["delta"] = clampf(float(ef.get("delta", 0.0)), -t, t)
		ed.cambio()
		ed.ir("cartas"))
	c.add_child(Tema.etiqueta("Cada efecto llega hasta lo que hace la carta más fuerte del juego con el mismo costo.", 11, Tema.TEXTO_SUAVE))
	var costo := int(ca.get("costo_pa", 1))
	EditorEfectos.filas(ed, c, ca, "efectos", opciones(ed, costo), func(v: String) -> float: return tope(ed, costo, v), PASO, int(r.get("max_efectos_carta", 0)), "cartas")
	for par in [["sabor", "Texto de la carta (opcional)", "max_texto_carta"], ["dato_real", "Dato real (opcional)", "max_texto_carta"]]:
		var k := String(par[0])
		EditorCampos.parrafo(c, "Carta_" + k, String(par[1]), str(ca.get(k, "")), int(r.get(par[2], 0)), func(t: String) -> void:
			EditorCampos.poner(ca, k, t)
			ed.cambio())
	EditorCampos.texto(c, "Carta_fuente", "Fuente (opcional: institución y título, sin enlaces)", str(ca.get("fuente", "")), int(r.get("max_fuente_evento", 0)), func(t: String) -> void:
		EditorCampos.poner(ca, "fuente", t)
		ed.cambio())
	var listo := Tema.boton(Idioma.t("Listo"), Tema.ORO, Tema.TINTA, 14, 48)
	listo.name = "ListoCarta"
	listo.pressed.connect(ed.volver)
	c.add_child(listo)
	var bo := Tema.boton_secundario(Idioma.t("Borrar esta carta"), Tema.BAJA, 46)
	bo.name = "BorrarCarta"
	bo.pressed.connect(func() -> void:
		borrar(ed, ed.item_abierto)
		ed.item_abierto = -1
		ed.ir("cartas"))
	c.add_child(bo)
