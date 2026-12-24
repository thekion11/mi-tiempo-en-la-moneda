class_name ArtePropio
extends RefCounted
## Ilustraciones propias del dueño (dueño, 8-dic-2026, docs/DECISIONES.md §DX: «2 si»). Si hay una imagen con el nombre
## acordado en res://game/arte/<carpeta>/, se muestra; si no, queda el diseño actual (arte por categoría o dibujo por código).
## Carpetas y nombres: docs/GUIA_ARTE_GEMINI.md § «Dónde dejar las imágenes». Carga perezosa: solo se mira si el archivo
## existe (resultado en caché) y la textura se carga la primera vez que se dibuja (Tema.textura_arte). Solo presentación.

const EXTENSIONES := ["png", "jpg", "webp"]
static var base := "res://game/arte/"  # las pruebas la apuntan a una carpeta con imágenes de muestra
const VARIANTES := {"social": ["social", "social_familia", "social_pensiones"]}  # eventos/<familia> alterna con cartas/<n>
static var _rutas := {}  # "carpeta/nombre" -> ruta encontrada o "" (no existe)
## Altura (0 = arriba, 1 = abajo) del sujeto de cada ilustración, para la franja delgada del formato horizontal:
## sin esto la franja muestra el centro de la imagen y en las de Claude el sujeto queda arriba (tools/arte/svg/README.md).
## Eventos insignia que comparten una ilustración (parte del id -> eventos/<nombre>): se busca después de la del id y antes
## de la familia, para no copiar la misma imagen con varios nombres (acusaciones, interpelaciones, incendios, cuentas públicas…).
const TEMAS := [["acusacion", "acusacion"], ["interpelacion", "interpelacion"], ["terremoto", "terremoto"], ["incendio", "incendio"],
	["cuenta_publica", "cuenta_publica"], ["evt_elecciones_", "eleccion"], ["evt_cad_inc_", "incendio"], ["evt_cad_rec_", "terremoto"]]
const FOCO := {"eventos/": 0.36, "pantallas/cambio_mando": 0.3, "pantallas/fin_mandato": 0.4, "pantallas/derrota": 0.4}


static func ruta(carpeta: String, nombre: String) -> String:
	## Primera imagen que exista como <base><carpeta>/<nombre>.png|jpg|webp, o "" si no hay ninguna.
	if nombre == "":
		return ""
	var clave := "%s%s/%s" % [base, carpeta, nombre]
	if not _rutas.has(clave):
		_rutas[clave] = ""
		for ext in EXTENSIONES:
			var r := "%s.%s" % [clave, ext]
			if ResourceLoader.exists(r):
				_rutas[clave] = r
				break
	return String(_rutas[clave])


static func olvidar() -> void:
	## Vacía la caché de rutas (pruebas, o tras cambiar `base`).
	_rutas.clear()


static func carta(c: Dictionary) -> String:
	## Ilustración propia de una carta: cartas_id/<id de la carta>.
	return ruta("cartas_id", String(c.get("id", "")))


static func evento(ev: Dictionary) -> String:
	## Fondo de un evento: eventos/<id del evento>; si no hay, el de su tema insignia (TEMAS); y si no, eventos/<familia>.
	var id := String(ev.get("id", ""))
	var r := ruta("eventos", id)
	if r != "":
		return r
	for par: Array in TEMAS:
		if id.contains(String(par[0])):
			r = ruta("eventos", String(par[1]))
			if r != "":
				return r
	var fam := String(ev.get("familia", ""))
	r = ruta("eventos", fam)
	if r == "" or not VARIANTES.has(fam):
		return r
	# §EQ (dueño, 8-dic-2026): la ilustración de la familia rota con las de siempre de su categoría; elección fija por id
	# (hash del texto: sin RNG de la simulación, sin costo por semana).
	var opciones: Array[String] = [r]
	for n in VARIANTES[fam]:
		var v := ruta("cartas", String(n))
		if v != "":
			opciones.append(v)
	return opciones[posmod(String(ev.get("id", "")).hash(), opciones.size())]


static func retrato(id: String) -> String:
	## Retrato de un ministro o candidato: retratos/<id de data/ministros.json>.
	return ruta("retratos", id)


static func pantalla(nombre: String, defecto: String = "") -> String:
	## Fondo de una pantalla: pantallas/<nombre> (menu, fin_mandato, derrota, cambio_mando); si falta, `defecto`.
	var r := ruta("pantallas", nombre)
	return r if r != "" else defecto


static func textura(r: String) -> Texture2D:
	return Tema.textura_arte(r) if r != "" else null


static func hero(r: String, fraccion: float, oscurecer: float) -> TextureRect:
	## Ilustración de arriba de Tema.fondo_hero: cubre el ancho y llega hasta `fraccion` del alto. En el formato horizontal la franja
	## es baja y ancha; si la imagen tiene foco (FOCO), se recorta alrededor del sujeto en vez de por el centro (pedido del dueño, 14-dic-2026).
	var h := TextureRect.new()
	h.texture = Tema.textura_arte(r)
	h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.anchor_bottom = fraccion
	h.modulate = Color(1.0 - oscurecer, 1.0 - oscurecer, 1.0 - oscurecer)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var foco := foco_de(r)
	if foco >= 0.0 and h.texture != null and Disposicion.activa():
		var at := AtlasTexture.new()
		at.atlas = h.texture
		at.region = Rect2(Vector2.ZERO, h.texture.get_size())
		h.texture = at
		h.resized.connect(func() -> void: at.region = region_foco(at.atlas.get_size(), h.size, foco))
	return h


static func foco_de(r: String) -> float:
	## Foco vertical de una ilustración según su carpeta o nombre (FOCO), o -1 si se recorta por el centro.
	for k: String in FOCO:
		if r.contains("/arte/" + k):
			return float(FOCO[k])
	return -1.0


static func region_foco(tex: Vector2, area: Vector2, foco: float) -> Rect2:
	## Filas de la imagen (ancho completo) que llenan `area` con el sujeto a la altura `foco`; si el área es más alta que la imagen, toda.
	if area.x <= 0.0 or area.y <= 0.0:
		return Rect2(Vector2.ZERO, tex)
	var alto := minf(tex.y, tex.x * area.y / area.x)
	return Rect2(0.0, clampf(tex.y * foco - alto * 0.5, 0.0, tex.y - alto), tex.x, alto)
