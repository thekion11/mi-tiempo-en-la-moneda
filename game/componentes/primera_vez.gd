class_name PrimeraVez
extends RefCounted
## Ayudas de una sola vez, guardadas como preferencias locales en user://preferencias.json (Tutorial.ruta), nunca en la partida
## (no tocan el motor, el guardado ni la huella). Mejoras de docs/MEJORAS_PRUEBA_03DIC.md:
## - #84: bienvenida al empezar la primera partida (afiliación; R1, antes tapaba el menú): la asistente saluda y dice la meta (DialogoPersonaje).
## - #81: la primera vez que abres cada panel (Congreso, Comité, Nación y sus vistas, las pestañas de Gestión, Hacienda, Partido,
##   Mundo y Empresas) el personaje que corresponde explica para qué sirve en un AvisoPersonaje que no bloquea.
## - #70: cartas «¡Nueva!»: ids de cartas que ya viste en tu mano. La cinta dura la semana en que la carta apareció por primera vez.
## Ajustes › «Repetir tutorial» (Tutorial.reiniciar) vuelve a mostrar la bienvenida y las ayudas de los paneles; las pruebas que
## saltan todas las ayudas (Tutorial.marcar_visto() sin clave) también las dan por vistas.

const PREF := "primera_vez"  # {"bienvenida": bool, "paneles": [claves], "todo": bool}
const PREF_CARTAS := "cartas_vistas"  # [ids de cartas ya vistas en la mano]
## Panel → [rol del personaje (Elenco), frase]. Frases cortas: qué se hace ahí.
const PANELES := {
	"comite": ["jefe_gabinete", "Aquí decides las obras de transporte: eliges una variante, la ajustas y la obra avanza cada semana."],
	"congreso": ["congreso", "Aquí sigues tus proyectos de ley: los presentas, eliges la urgencia y ves cómo vota cada cámara."],
	"nacion": ["asistente", "Este es el país: la aprobación de cada región. Toca una región para ver qué piensa de ti."],
	"gabinete": ["jefe_gabinete", "Aquí eliges a tus ministros. Cada uno trae cartas de su área y puede ejecutar las que le delegues."],
	"equipo": ["jefe_gabinete", "Aquí contratas asesores que te suman movimientos cada semana."],
	"coalicion": ["congreso", "Aquí negocias con los partidos aliados: sus cuotas y su apoyo en el Congreso."],
	"internos": ["jefe_gabinete", "Aquí usas los movimientos internos: buscar metas, acelerar obras o empujar una promesa."],
	"ciencia": ["asistente", "Aquí investigas tecnologías que te dan cartas permanentes."],
	"ruta": ["asistente", "Aquí eliges qué tipo de gobierno quieres ser: un camino de cinco pasos y tres ramas abiertas. Un paso a la vez."],
	"nombramientos": ["jefe_gabinete", "Aquí nombras a los jefes de servicio. Al empezar el gobierno puedes nombrarlos directo."],
	"remocion": ["jefe_gabinete", "Aquí puedes remover a un ministro o a un jefe de servicio. Ojo: tiene costo político."],
	"nacion_continente": ["mundo", "Aquí ves tu relación con los países vecinos y tus gestiones en la región."],
	"nacion_redes": ["redes", "Este es el muro de la semana. Puedes responder una publicación o publicar algo tuyo, una vez por semana."],
	"nacion_campana": ["vocera", "Aquí armas tu spot de la franja y sales a terreno por región con tu presupuesto de campaña."],
	"nacion_mundo": ["mundo", "Aquí haces visitas de Estado y postulas a organismos internacionales."],
	"hoja_hacienda": ["hacienda", "Aquí subes o bajas impuestos, repartes presupuesto a los ministerios y lees el informe económico."],
	"hoja_mundo": ["mundo", "Aquí están los países, los organismos y los acuerdos comerciales de Chile."],
	"hoja_partido": ["vocera", "Aquí ves tu partido, el legado de tu carrera y las habilidades de tu personaje."],
	"empresas": ["empresas", "Estas son las empresas del Estado: puedes mejorarlas, dejar decisiones en cola y decidir cuánta utilidad retirar."],
	# R2-interfaz: cada mecánica se explica la primera vez que se usa, no todo junto al principio.
	"mec_carta": ["asistente", "Elegiste una carta: abajo ves lo que cuesta y lo que hace. Tócala otra vez o deslízala hacia el mapa para jugarla."],
	"mec_delegar": ["jefe_gabinete", "Delegar: un ministro juega la carta por ti sin gastar tus movimientos, pero puede fallar según su lealtad."],
	"mec_ahorro": ["asistente", "Los movimientos que no usas se guardan para la semana siguiente, hasta el tope que ves en el rayo."],
	"mec_decision": ["jefe_gabinete", "Una decisión: lee el caso y elige una opción. Debajo de cada una ves lo que cambia en tus indicadores."],
	"mec_baul": ["jefe_gabinete", "Las balas de plata son jugadas fuertes y escasas: pocas por mandato, cuestan capital y pueden salir mal."],
}
const BIENVENIDA_SALUDO := "¡Hola! Soy %s, tu asistente de agenda. Te voy a acompañar desde la campaña hasta La Moneda."
const BIENVENIDA_META := "Tu meta: gana la elección y gobierna cuatro años cumpliendo tus promesas sin perder el apoyo de la gente."

static var _vistas: Dictionary = {}  # caché de PREF_CARTAS: id → true
static var callar_paneles := false  # §R9: el primer día manda el tutorial (una sola guía); las ayudas de panel esperan y salen después
static var _ruta_cache := ""  # Tutorial.ruta con que se llenó la caché (las pruebas la cambian)
static var _semana_nueva: Dictionary = {}  # id → clave de la semana en que apareció por primera vez (esta sesión)


static func _pref() -> Dictionary:
	var p: Variant = Tutorial.prefs().get(PREF, {})
	return (p as Dictionary).duplicate() if p is Dictionary else {}


static func _guardar(p: Dictionary) -> void:
	var d := Tutorial.prefs()
	d[PREF] = p
	Tutorial.escribir(d)


# --- #84 bienvenida -----------------------------------------------------------------------------------------------------

## ¿Toca la bienvenida? Solo en la primera apertura: ni vista ni con el tutorial ya hecho (jugadores de antes de esta versión).
static func debe_bienvenida() -> bool:
	var p := _pref()
	return not bool(p.get("bienvenida", false)) and not bool(p.get("todo", false)) and Tutorial.debe_mostrar("tutorial_visto")


## Las dos líneas de la bienvenida: saludo y meta en una frase.
static func lineas_bienvenida() -> Array:
	var nombre := String(Elenco.de("asistente")["nombre"])
	return [Elenco.linea("asistente", Idioma.t(BIENVENIDA_SALUDO) % nombre), Elenco.linea("asistente", Idioma.t(BIENVENIDA_META))]  # R1: se traduce antes de poner el nombre


## Abre la bienvenida sobre `capa` (el menú) si toca, y la marca como vista. `al_empezar` va en la opción «Empezar una partida».
## No se abre en pruebas headless (DisplayServer «headless»): el diálogo bloquea la pantalla.
static func bienvenida(capa: Control, al_empezar: Callable = Callable()) -> DialogoPersonaje:
	if capa == null or not debe_bienvenida() or not AvisoPersonaje.permitido():
		return null
	var p := _pref()
	p["bienvenida"] = true
	_guardar(p)
	var ops: Array = []
	if al_empezar.is_valid():
		ops.append({"texto": Idioma.t("Empezar una partida"), "detalle": Idioma.t("Fundas tu partido y sales a la campaña."), "accion": al_empezar})
		ops.append({"texto": Idioma.t("Mirar el menú primero"), "detalle": Idioma.t("Puedes empezar cuando quieras."), "accion": func() -> void: pass})
	return DialogoPersonaje.abrir(capa, lineas_bienvenida(), ops)


# --- #81 primera vez en cada panel --------------------------------------------------------------------------------------

## ¿Falta mostrar la ayuda de este panel? (false si el panel no tiene ayuda).
static func panel_pendiente(clave: String) -> bool:
	if not PANELES.has(clave):
		return false
	var p := _pref()
	return not bool(p.get("todo", false)) and not (p.get("paneles", []) as Array).has(clave)


## Línea de la ayuda del panel (vacía si no tiene). `nombre_real`: el ministro de la partida para ese cargo, si lo hay.
static func linea_panel(clave: String, nombre_real: String = "") -> Dictionary:
	if not PANELES.has(clave):
		return {}
	return Elenco.linea(String(PANELES[clave][0]), String(PANELES[clave][1]), nombre_real)


## La primera vez que se abre el panel `clave`, su personaje lo explica en un aviso que no bloquea. `desde` es el panel (o la capa):
## el aviso va a la capa de la pantalla del día si la hay. Se espera al final del cuadro porque los paneles se arman fuera del árbol.
static func panel(desde: Node, clave: String, nombre_real: String = "") -> void:
	if desde == null or callar_paneles or not panel_pendiente(clave) or not AvisoPersonaje.permitido() or not Ajustes.asistente:
		return
	_panel_ahora.call_deferred(desde, clave, nombre_real)


static func si(desde: Node, clave: String, condicion: bool) -> void:
	## R2-interfaz: ayuda de primera vez de una mecánica, solo cuando de verdad se usó (p. ej. se guardaron movimientos).
	if condicion:
		panel(desde, clave)


static func _panel_ahora(desde: Variant, clave: String, nombre_real: String) -> void:
	if not is_instance_valid(desde) or not (desde as Node).is_inside_tree() or not panel_pendiente(clave):
		return
	var host := capa_de(desde as Node)
	if host == null:
		return
	marcar_panel(clave)
	AvisoPersonaje.mostrar(host, linea_panel(clave, nombre_real))


## ¿Ya se vio (o se ocultó) esa ayuda? Para las que no son un aviso de PANELES, como la guía de la Carrera.
static func visto(clave: String) -> bool:
	var p := _pref()
	return bool(p.get("todo", false)) or (p.get("paneles", []) as Array).has(clave)


## Marca el panel como visto (su ayuda ya no vuelve a salir).
static func marcar_panel(clave: String) -> void:
	var p := _pref()
	var vistos: Array = p.get("paneles", [])
	if not vistos.has(clave):
		vistos.append(clave)
	p["paneles"] = vistos
	_guardar(p)


## Capa donde poner avisos: la de la pantalla del día si `desde` está dentro de una; si no, el Control más alto bajo la ventana.
static func capa_de(desde: Node) -> Control:
	var n: Node = desde
	var alto: Control = desde as Control
	while n != null:
		if n is PantallaDia:
			return (n as PantallaDia)._capa
		if n is Control:
			alto = n
		n = n.get_parent()
	return alto


## Tutorial.marcar_visto() sin clave (pruebas): todas las ayudas de una vez quedan vistas.
static func marcar_todo() -> void:
	var p := _pref()
	p["todo"] = true
	p["bienvenida"] = true
	_guardar(p)


# --- #70 cartas nuevas --------------------------------------------------------------------------------------------------

static func _cargar_vistas() -> void:
	if _ruta_cache == Tutorial.ruta:
		return
	_ruta_cache = Tutorial.ruta
	_vistas.clear()
	_semana_nueva.clear()
	var lista: Variant = Tutorial.prefs().get(PREF_CARTAS, [])
	if lista is Array:
		for id in lista:
			_vistas[String(id)] = true


## Olvida la caché (las pruebas cambian Tutorial.ruta o borran el archivo).
static func reiniciar_cache() -> void:
	_ruta_cache = ""
	_vistas.clear()
	_semana_nueva.clear()


static func _clave_semana(motor: MotorTurno) -> String:
	var e := motor.estado
	return "%d:%s:%d" % [e.ciclo, e.etapa, e.turno_actual]


## Cartas de la mano que llevan la cinta «¡Nueva!»: {id: true}. Las que el jugador ve por primera vez quedan guardadas como vistas
## (un solo archivo escrito por mano nueva); la cinta dura la semana en que aparecieron. Solo presentación.
static func cartas_nuevas(motor: MotorTurno) -> Dictionary:
	_cargar_vistas()
	var semana := _clave_semana(motor)
	var nuevas_ahora: Array[String] = []
	var r := {}
	for c in motor.estado.mano:
		var id := String(c.get("id", ""))
		if id == "":
			continue
		if not _vistas.has(id):
			_vistas[id] = true
			_semana_nueva[id] = semana
			nuevas_ahora.append(id)
		if String(_semana_nueva.get(id, "")) == semana:
			r[id] = true
	if not nuevas_ahora.is_empty():
		var d := Tutorial.prefs()
		var lista: Array = d.get(PREF_CARTAS, []) if d.get(PREF_CARTAS, []) is Array else []
		lista.append_array(nuevas_ahora)
		d[PREF_CARTAS] = lista
		Tutorial.escribir(d)
	return r


## ¿Ya se vio esta carta alguna vez en la mano?
static func carta_vista(id: String) -> bool:
	_cargar_vistas()
	return _vistas.has(id)
