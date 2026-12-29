class_name FichaAmpliada
extends Control
## Ficha ampliada de una carta (P10 del video de prueba): al mantener el dedo sobre una carta de la mano aparece
## grande y completa (título entero, costo, todos los efectos con su nombre, impacto y exigencia legal);
## al soltar se cierra. Solo lectura: no juega ni cambia nada.

var carta: Dictionary = {}
var costo: int = 0
var leyes: Dictionary = {}
var aviso: String = ""  # §FB #112: «Puedes volver a presentarla en N semanas» si la ley fue rechazada hace poco
var version: String = ""  # reforma de reelección: qué versión elegiste o que falta elegirla (ReeleccionTextos)
var _arte: Control
var _sabor: Label
var _dato: Label  # #148: línea «Dato real» con su fuente
var _titulo: Label
var _resumen: Label

const ALTO_ARTE := 150.0
const ALTO_ARTE_MIN := 56.0  # con letra grande la ilustración cede alto antes que el texto

const NOMBRES := {"aprobacion": "Aprobación", "capital": "Capital político", "cohesion": "Cohesión", "fiscal": "Fiscal",
	"riesgo_ejecucion": "Riesgo de ejecución", "viviendas_anio": "Viviendas al año", "rival": "Rival"}


static func crear(p_carta: Dictionary, p_costo: int, p_leyes: Dictionary, p_aviso: String = "") -> FichaAmpliada:
	var f := FichaAmpliada.new()
	f.aviso = p_aviso
	f.set_meta("atras", f.queue_free)  # botón Atrás de Android
	f.carta = p_carta
	f.costo = p_costo
	f.leyes = p_leyes
	return f


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # el dedo sigue sobre la mano: soltarlo la cierra
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.72)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	var marco := Control.new()  # soporte fijo fuera de contenedores para escalar sin reacomodos
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.size = Vector2(310, 470)
	marco.position = Vector2((Tema.ANCHO - marco.size.x) * 0.5, 110.0)  # base fija sobre la mano
	marco.pivot_offset = Vector2(marco.size.x * 0.5, marco.size.y)
	add_child(marco)
	var hoja := PanelContainer.new()
	var sb := Tema.caja(Tema.CREMA, 18, Tema.ORO, 3)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	hoja.add_theme_stylebox_override("panel", sb)
	hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hoja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marco.add_child(hoja)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hoja.add_child(v)
	var propia := ArtePropio.carta(carta)  # §DX
	_arte = Tema.imagen(propia if propia != "" else String(carta.get("arte", carta.get("categoria", "politica"))), ALTO_ARTE, 12.0)
	v.add_child(_arte)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var cat := Tema.etiqueta_corta(String(CartaUI.NOMBRES_CAT.get(carta.get("categoria", ""), String(carta.get("categoria", "")).to_upper())), 11,
		CartaUI.COLORES_CATEGORIA.get(carta.get("categoria", ""), Tema.PANEL).darkened(0.25), true)
	cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(cat)
	var origen := RotuloOrigen.corto_carta(carta)  # §R10: real, con datos reales o ilustrativa, en la misma fila (no suma alto)
	if origen != "":
		cab.add_child(Tema.etiqueta_corta(origen, 10, Tema.GRIS_CLARO, true))
	if costo >= 0:  # una facultad presidencial (baúl, #24) no cuesta movimientos: sin rayo
		cab.add_child(Icono.crear("bolt", Tema.TINTA, 16.0))  # el mismo símbolo de la cabecera: movimientos que cuesta
		cab.add_child(Tema.etiqueta_corta(str(costo), 14, Tema.TINTA, true))
	v.add_child(cab)
	_titulo = Tema.etiqueta(String(carta.get("titulo", "")), 22, Tema.TINTA, true)
	v.add_child(_titulo)
	var sabor := SaboresReales.de(carta)  # texto propio de las cartas curadas o, §R10, el de su familia en las de proyectos reales
	if sabor != "":
		_sabor = Tema.etiqueta(sabor, 12, Tema.TINTA)
		v.add_child(_sabor)
	if not leyes.is_empty():
		_resumen = Tema.etiqueta(FichaCarta.linea(carta, leyes), 12, Tema.GRIS_CLARO, false, 600)
		v.add_child(_resumen)
	var marcas := FichaCarta.etiquetas(carta)  # ítems 151 y 157: alcance de la aprobación y origen de la carta; #152: etapa en que se juega
	if FichaCarta.iniciativa_exclusiva(carta, leyes):  # §FB #111: ley con gasto público (en la misma línea: no suma un renglón aparte)
		marcas = ("%s\n" % marcas if marcas != "" else "") + tr("Iniciativa exclusiva del Presidente (Art. 65)")
	if marcas != "":
		v.add_child(Tema.etiqueta(marcas, 12, Tema.GRIS_CLARO, false, 600))
	if aviso != "":  # §FB #112: ley rechazada hace poco (Art. 68 si cayó en la cámara de origen)
		v.add_child(Tema.etiqueta(aviso, 12, Tema.mal_tinta(), false, 600))
	if version != "":
		var lv := Tema.etiqueta(version, 12, Tema.TINTA, false, 700)
		lv.name = "Version"
		v.add_child(lv)
	var efectos := VBoxContainer.new()
	efectos.add_theme_constant_override("separation", 4)
	for ef in carta.get("efectos", []):
		var d := float(ef["delta"])
		var bueno := d >= 0.0 if String(ef["ind"]) != "riesgo_ejecucion" else d <= 0.0
		var txt := "%s  %s" % [tr(String(NOMBRES.get(ef["ind"], ef["ind"]))), _cifra(d)]
		efectos.add_child(Tema.etiqueta(txt, 14, Tema.bien_tinta() if bueno else Tema.mal_tinta(), false, 600))
	v.add_child(efectos)
	for extra in _lineas_extra(carta):  # efecto a futuro y riesgo: lo que la carta hará después, con cifras
		v.add_child(Tema.etiqueta(extra, 12, Tema.GRIS_CLARO, false, 600))
	var dato := FichaCarta.dato_real(carta, int(String((leyes.get("calendario", {}) as Dictionary).get("fecha_inicio_mandato", "0")).left(4)))
	if dato != "":
		_dato = Tema.etiqueta(dato, 11, Tema.GRIS_CLARO)
		_dato.name = "DatoReal"
		v.add_child(_dato)
	if FichaCarta.cifras_ilustrativas(carta):  # CLAUDE.md: cifras ilustrativas rotuladas, como nota al pie (#196, test_avisos_legales)
		var nota := FilasUI.nota("Cifras ilustrativas")
		nota.add_theme_color_override("font_color", Tema.GRIS_CLARO)  # la ficha es crema: el gris claro mantiene el contraste
		v.add_child(nota)
	v.add_child(Tema.etiqueta("Suelta para cerrar", 11, Tema.GRIS_CLARO))
	_ajustar_alto.call_deferred(marco, hoja)
	if Movimiento.activo():
		marco.scale = Vector2.ONE * (0.6 if Movimiento.intenso() else 1.0)  # «Reducir movimiento»: solo el fundido
		marco.modulate.a = 0.0
		velo.modulate.a = 0.0
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(marco, "scale", Vector2.ONE, 0.24)
		tw.tween_property(marco, "modulate:a", 1.0, 0.14)
		tw.tween_property(velo, "modulate:a", 1.0, 0.18)


func _ajustar_alto(marco: Control, hoja: Control) -> void:
	## El alto sigue al contenido (títulos de una o dos líneas, dos a cuatro efectos), con la base fija. Si con letra
	## grande no cabe bajo la muesca, primero se achica la ilustración y después la base baja sobre la mano.
	var tope := Tema.margen_superior()
	var base := marco.position.y + marco.size.y
	var necesita := hoja.get_combined_minimum_size().y
	if necesita > base - tope and _arte != null:
		_arte.custom_minimum_size.y = maxf(ALTO_ARTE_MIN, ALTO_ARTE - (necesita - (base - tope)))
		necesita = hoja.get_combined_minimum_size().y
	var piso := get_viewport_rect().size.y - 8.0  # la ficha puede bajar sobre la mano, nunca salir de la pantalla
	if necesita > piso - tope and _arte != null:  # ni así cabe (texto propio largo con letra ×1,5 en un teléfono bajo): sin ilustración
		_arte.visible = false
		necesita = hoja.get_combined_minimum_size().y
	if necesita > piso - tope and _sabor != null:  # último recurso: se va el texto de ambientación, nunca un efecto ni el riesgo
		_sabor.visible = false
		necesita = hoja.get_combined_minimum_size().y
	if necesita > piso - tope and _dato != null:  # después, la línea del dato real (#148)
		_dato.visible = false
		necesita = hoja.get_combined_minimum_size().y
	if necesita > piso - tope and _titulo != null:  # ni así: el título largo baja de tamaño (sigue sobre el mínimo de 10 pt)
		_titulo.add_theme_font_size_override("font_size", roundi(16.0 * Ajustes.escala_texto()))
		necesita = hoja.get_combined_minimum_size().y
	if necesita > piso - tope and _resumen != null:  # y al final el resumen «impacto · Congreso · riesgo»: el riesgo y el efecto a futuro siguen abajo con cifras
		_resumen.visible = false
		necesita = hoja.get_combined_minimum_size().y
	if necesita > piso - tope and hoja.get_child_count() > 0:  # y los renglones se juntan un poco
		(hoja.get_child(0) as VBoxContainer).add_theme_constant_override("separation", 4)
		necesita = hoja.get_combined_minimum_size().y
	var alto := maxf(necesita, 300.0)
	marco.position.y = minf(maxf(tope, base - alto), maxf(tope, piso - alto))
	marco.size.y = alto
	marco.pivot_offset = Vector2(marco.size.x * 0.5, alto)


static func _lineas_extra(c: Dictionary) -> Array[String]:
	## «En 8 semanas: Cohesión +2 · Aprobación +1» y «Puede salir mal (30 %): Aprobación −1», desde los datos de la carta.
	var res: Array[String] = []
	var lista := func(efs: Array) -> String: return " · ".join(efs.map(func(ef: Dictionary) -> String: return "%s %s" % [Idioma.t(String(NOMBRES.get(ef["ind"], ef["ind"]))), _cifra(float(ef["delta"]))]))
	if c.has("diferido"):
		var desde := Idioma.t(" desde que se apruebe") if c.get("requisitos", {}).get("ley", null) != null else ""  # una ley lo programa al aprobarse
		res.append(Idioma.t("En %s%s: %s") % [Tema.cuantos(int(c["diferido"]["semanas"]), "semana", "semanas"), desde, lista.call(c["diferido"]["efectos"])])
	if c.has("riesgo"):
		res.append(Idioma.t("Puede salir mal (%d %%): %s") % [roundi(float(c["riesgo"]["prob"]) * 100.0), lista.call(c["riesgo"]["efectos"])])
	if c.has("castigo"):  # §R8: carta dilema: un grupo reacciona la semana siguiente
		res.append(Idioma.t("Castigo la semana siguiente: %s") % Idioma.t(String(c["castigo"].get("texto", ""))))
	return res


static func _cifra(d: float) -> String:
	## «+8.000» / «−3»: miles con punto, como en Chile.
	return ("+" if d >= 0.0 else "−") + Tema.miles(absi(roundi(d)))
