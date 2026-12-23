class_name Accesible
extends RefCounted
## §R11 (revisión del 22-dic-2026, accesibilidad): nombres y descripciones para el lector de pantalla en lo que se dibuja sin texto
## (mapa, hemiciclos, chips de la cabecera, botones de ícono) y navegación con teclado: foco inicial en las pantallas de un paso
## (menú, afiliación, elección, fin) y, en cualquier pantalla, Tab o una flecha sin nada enfocado enfocan el primer control usable.
## Solo presentación. Los nombres de indicadores se traducen (en.po).

const NOMBRES_IND := {"aprobacion": "Aprobación", "capital": "Capital político", "cohesion": "Cohesión de la coalición", "fiscal": "Caja fiscal", "rival": "Aprobación del gobierno rival"}
const TECLAS_FOCO := [KEY_TAB, KEY_DOWN, KEY_UP, KEY_LEFT, KEY_RIGHT]


static func etiquetar_boton(b: BaseButton) -> void:
	## Botón sin texto (ícono): su nombre accesible sale de la pista (tooltip). Lo llama main.gd al agregarse cada botón.
	if b.accessibility_name != "" or b.tooltip_text == "":
		return
	var texto := String(b.get("text")) if "text" in b else ""
	if texto.strip_edges() == "":
		b.accessibility_name = Idioma.t(b.tooltip_text)
	elif b.accessibility_description == "":
		b.accessibility_description = Idioma.t(b.tooltip_text)


static func indicador(ind: String, valor: float, previo: float) -> Dictionary:
	## Nombre y descripción de un chip de la cabecera: «Aprobación: 54» y «Subió 2 desde la semana pasada.».
	var nombre := Idioma.t("%s: %d") % [Idioma.t(String(NOMBRES_IND.get(ind, ind))), roundi(valor)]
	var d := roundi(valor - previo)
	var desc := Idioma.t("Sin cambio desde la última vez.") if d == 0 else (Idioma.t("Subió %d desde la última vez.") % d if d > 0 else Idioma.t("Bajó %d desde la última vez.") % -d)
	return {"nombre": nombre, "descripcion": desc}


static func region_resumen(aprob: Dictionary, regiones: Array) -> String:
	## Lo que muestra el mapa, en palabras y de norte a sur: «Arica y Parinacota 45 %, Tarapacá 51 %…». Vacío si no hay datos.
	var partes: Array[String] = []
	for r in regiones:
		var id := String(r.get("id", ""))
		if aprob.has(id):
			partes.append("%s %s" % [Idioma.t(String(r.get("nombre", id))), Tema.pct(float(aprob[id]))])
	return "" if partes.is_empty() else Idioma.t("Aprobación por región, de norte a sur: %s.") % ", ".join(partes)


static func hemiciclo(h: Control, total: int, bloques: Array, titulo: String = "") -> void:
	## El hemiciclo es un dibujo: su nombre dice cuántos escaños y su descripción cuántos tiene cada bloque, en orden.
	var cuentas: Array[String] = []
	for b in bloques:
		cuentas.append(str(int(b[0])))
	h.accessibility_name = (titulo + ": " if titulo != "" else "") + Idioma.t("%d escaños") % total
	h.accessibility_description = Idioma.t("Bloques de izquierda a derecha: %s.") % " · ".join(cuentas)


static func primero(raiz: Node) -> Control:
	## Primer control visible, habilitado y enfocable en el orden del árbol (null si no hay).
	if raiz == null or not is_instance_valid(raiz):
		return null
	for n in raiz.find_children("*", "Control", true, false):
		var c := n as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not c.is_queued_for_deletion() and not (c is BaseButton and (c as BaseButton).disabled):
			return c
	return null


static func iniciar(raiz: Node) -> void:
	## Crea el nodo que escucha Tab y las flechas para dar el foco (TecladoFoco). Lo llama main.gd una vez.
	var n := TecladoFoco.new()
	n.name = "TecladoFoco"
	raiz.add_child(n)


static func foco_inicial(raiz: Node, activo := true) -> void:
	## En escritorio (teclado a mano), la pantalla abre con el foco en su primer control: Enter sigue, Tab recorre. `activo` falso: nada
	## (la pantalla del día, donde Enter y Espacio son atajos).
	if activo and Disposicion.escritorio and raiz != null:
		(func() -> void:
			var c := primero(raiz)
			if c != null and raiz.get_viewport() != null and raiz.get_viewport().gui_get_focus_owner() == null:
				c.grab_focus()).call_deferred()


static func foco_con_teclado(ev: InputEvent, raiz: Node) -> bool:
	## Tab o una flecha sin nada enfocado: enfoca el primer control de `raiz` (en cualquier plataforma con teclado). true si lo hizo.
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or not TECLAS_FOCO.has(k.keycode) or raiz == null or raiz.get_viewport() == null:
		return false
	if raiz.get_viewport().gui_get_focus_owner() != null:
		return false
	var c := primero(raiz)
	if c == null:
		return false
	c.grab_focus()
	return true
