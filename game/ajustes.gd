class_name Ajustes
extends RefCounted
## Preferencias del jugador (sonido, vibración, animaciones). Se guardan en user://ajustes.json; todo es opcional y el juego funciona igual sin el archivo.

const RUTA := "user://ajustes.json"
const ESCALAS: Array[float] = [1.0, 1.15, 1.3, 1.5]  # factor de la letra por tamaño (normal, grande, muy grande, máxima ×1,5)
const NOMBRES_TAMANO: Array[String] = ["Normal", "Grande", "Muy grande", "Máxima"]
const FPS_AHORRO := 30  # tope de cuadros por segundo con ahorro de batería (en reposo Godot además no repinta: modo bajo consumo)
static var sonido: bool = true
static var vibracion: bool = true
static var animaciones: bool = true
static var tamano_letra: int = 0  # 0 normal, 1 grande (×1,15), 2 muy grande (×1,3): decisión 11 del 7-dic-2026
static var texto_grande: bool:  # compatibilidad: «Texto grande» de antes = tamaño 1
	get: return tamano_letra >= 1
	set(v): tamano_letra = maxi(tamano_letra, 1) if v else 0
static var dislexia: bool = false  # letra Atkinson Hyperlegible (OFL) en lugar de Inter en el texto corrido
static var ahorro: bool = false  # ahorro de batería: menos cuadros en reposo y sin animaciones decorativas
static var ranura: int = 1  # ranura de guardado activa (1 a Ranuras.CANTIDAD)
static var daltonico: bool = false  # escala de aprobación azul-naranja (Okabe-Ito) en lugar de verde-rojo
static var musica: bool = musica_por_defecto(OS.get_name())  # música ambiente por etapa (Musica); en Android parte apagada
static var avisos_largos: bool = false  # los avisos breves (Toast) duran el doble (#219)
static var rapidas: bool = false  # animaciones rápidas: el telón y el noticiero entre semanas corren al doble de velocidad (dueño, 8-dic-2026: «solo las de animaciones rapidas»)
static var votos_juntos: bool = false  # las dos cámaras de una ley en una sola página (VotacionJunta)
static var reducir: bool = false  # reducir movimiento: sin temblores, golpes de cámara, destellos ni partículas
static var reducir_elegido: bool = false  # el jugador tocó «Reducir movimiento»: desde ahí manda su elección y no la del sistema
static var mostrar_todo: bool = false  # tutorial progresivo apagado: todas las pestañas desde la semana 1 (§DV)
static var modo_simple: bool = false  # oculta para siempre Mundo, Empresas, Ciencia, Fondos e Instituciones (§EG, solo presentación)
static var asistente: bool = true  # §FB: la asistente resume cada semana al terminar los eventos
static var musica_ofrecida: bool = false  # R2-interfaz: en Android ya se ofreció encender la música (una sola vez)
static var voces: bool = true  # voces cortas de los personajes (Voces, 14-dic-2026)
static var voces_en: bool = false  # §R9: jugando en inglés, las voces (grabadas en español) parten apagadas; el mismo interruptor las enciende
static var metricas: bool = false  # métricas anónimas de prueba (§DY): APAGADAS salvo que el jugador las active
static var compartir_estadisticas: bool = false  # enviar los conteos anónimos (Estadisticas): APAGADO; se enciende solo con consentimiento explícito
static var idioma: String = ""  # "es" o "en" (Idioma); vacío = aún sin elegir: se toma del sistema
static var escala_prueba: float = 0.0  # solo pruebas: fuerza la escala de la letra (1,3 o 1,5, como la letra grande de Android)


static func escala_texto() -> float:
	## Factor de la letra en las etiquetas con ajuste de línea: «Grande» +15 %, «Muy grande» +30 % y «Máxima» +50 %
	## (la misma escala ×1,5 con la que ya se prueban todas las pantallas: tests/fuzz_ui_total.gd, test_fichas_largas.gd).
	if escala_prueba > 0.0:
		return escala_prueba
	return ESCALAS[clampi(tamano_letra, 0, ESCALAS.size() - 1)]


static func escala_boton() -> float:
	## R1-pantallas (22-dic-2026): los botones crecen con la letra, pero a la mitad del aumento de las etiquetas (×1,5 → ×1,25):
	## viven en filas de ancho fijo de 390 px y no se parten en líneas.
	return 1.0 + (escala_texto() - 1.0) * 0.5


static func fijar_ancho(c: Control, ancho: float) -> void:
	## R2-interfaz: ancho fijo de un botón que crece con la letra grande (como la letra, a la mitad del aumento). Con letra normal
	## es exactamente el ancho de antes; con letra grande nunca queda más angosto que su palabra más larga (Tema.ancho_palabras).
	var e := escala_boton()
	c.custom_minimum_size.x = ancho if e <= 1.0 else maxf(c.custom_minimum_size.x, ancho * e)


static func ofrecer_musica(so: String = OS.get_name()) -> bool:
	## R2-interfaz: en Android la música parte apagada (#211); la primera vez el menú pregunta si encenderla, en vez de dejarla
	## apagada en silencio. Una sola vez: después manda Ajustes.
	return so == "Android" and not musica and not musica_ofrecida


static func musica_por_defecto(so: String) -> bool:
	## Dueño, 7-dic-2026 (#211, «2 si»): en Android la música parte apagada en el primer arranque (respeta el modo silencio
	## del teléfono); el jugador la enciende en Ajustes. En Windows sigue encendida.
	return so != "Android"


static func reducir_del_sistema() -> bool:
	## El teléfono o el PC pide menos animaciones («Quitar animaciones» en Android, «Efectos de animación» en Windows).
	## Devuelve −1 si el sistema no lo informa: se toma como «no».
	return DisplayServer.get_name() != "headless" and DisplayServer.accessibility_should_reduce_animation() == 1


static func lector_activo() -> bool:
	return DisplayServer.get_name() != "headless" and DisplayServer.accessibility_screen_reader_active() == 1


static func cargar() -> void:
	reducir = reducir_del_sistema()
	if not FileAccess.file_exists(RUTA):
		_aplicar_idioma()
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
	if d is Dictionary:
		sonido = bool(d.get("sonido", true))
		vibracion = bool(d.get("vibracion", true))
		animaciones = bool(d.get("animaciones", true))
		tamano_letra = clampi(int(d.get("tamano_letra", 1 if bool(d.get("texto_grande", false)) else 0)), 0, ESCALAS.size() - 1)
		dislexia = bool(d.get("dislexia", false))
		ahorro = bool(d.get("ahorro", false))
		ranura = clampi(int(d.get("ranura", 1)), 1, Ranuras.CANTIDAD)
		daltonico = bool(d.get("daltonico", false))
		musica = bool(d.get("musica", musica_por_defecto(OS.get_name())))
		reducir_elegido = bool(d.get("reducir_elegido", false))
		reducir = bool(d.get("reducir", false)) or (not reducir_elegido and reducir_del_sistema())
		avisos_largos = bool(d.get("avisos_largos", false))
		rapidas = bool(d.get("rapidas", false))
		votos_juntos = bool(d.get("votos_juntos", false))
		mostrar_todo = bool(d.get("mostrar_todo", false))
		modo_simple = bool(d.get("modo_simple", false))
		metricas = bool(d.get("metricas", false))
		compartir_estadisticas = bool(d.get("compartir_estadisticas", false))
		asistente = bool(d.get("asistente", true))
		voces = bool(d.get("voces", true))
		musica_ofrecida = bool(d.get("musica_ofrecida", false))
		voces_en = bool(d.get("voces_en", false))
		idioma = str(d.get("idioma", ""))
	_aplicar_idioma()
	aplicar_ahorro()
	if dislexia:
		Tema.reiniciar_fuentes()  # el tema raíz usa la letra para dislexia desde el primer cuadro


static func aplicar_ahorro() -> void:
	## Ahorro de batería: tope de cuadros y modo de bajo consumo (Godot solo repinta cuando algo cambia). En headless no se toca.
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = RitmoCuadros.tope_actual()  # FPS_AHORRO con ahorro; si no, el tope de la pantalla (#232)
	OS.low_processor_usage_mode = ahorro


static func guardar() -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"sonido": sonido, "vibracion": vibracion, "animaciones": animaciones, "texto_grande": texto_grande, "daltonico": daltonico, "musica": musica, "reducir": reducir, "reducir_elegido": reducir_elegido, "avisos_largos": avisos_largos, "rapidas": rapidas, "votos_juntos": votos_juntos, "mostrar_todo": mostrar_todo, "modo_simple": modo_simple, "metricas": metricas, "compartir_estadisticas": compartir_estadisticas, "asistente": asistente, "voces": voces, "musica_ofrecida": musica_ofrecida, "voces_en": voces_en,
			"tamano_letra": tamano_letra, "dislexia": dislexia, "ahorro": ahorro, "ranura": ranura, "idioma": idioma}))


static func _aplicar_idioma() -> void:
	## Sin idioma guardado se usa el del sistema (Idioma.por_defecto); las pruebas headless parten en español.
	if not idioma in Idioma.CODIGOS:
		idioma = Idioma.por_defecto(OS.get_locale_language(), DisplayServer.get_name() == "headless")
	Idioma.aplicar(idioma)


static func leer(clave: String) -> bool:
	match clave:
		"sonido": return sonido
		"vibracion": return vibracion
		"texto_grande": return texto_grande
		"daltonico": return daltonico
		"musica": return musica
		"reducir": return reducir
		"avisos_largos": return avisos_largos
		"rapidas": return rapidas
		"votos_juntos": return votos_juntos
		"mostrar_todo": return mostrar_todo
		"modo_simple": return modo_simple
		"metricas": return metricas
		"compartir_estadisticas": return compartir_estadisticas
		"asistente": return asistente
		"voces": return voces_en if Idioma.ingles() else voces  # §R9: cada idioma con su interruptor
		"dislexia": return dislexia
		"ahorro": return ahorro
		_: return animaciones


static func poner(clave: String, valor: bool) -> void:
	match clave:
		"sonido":
			sonido = valor
			if not valor:
				Voces.callar()
		"vibracion": vibracion = valor
		"texto_grande": texto_grande = valor
		"daltonico": daltonico = valor
		"musica":
			musica = valor
			Musica.al_cambiar_ajuste()
		"reducir":
			reducir = valor
			reducir_elegido = true
		"avisos_largos": avisos_largos = valor
		"rapidas": rapidas = valor
		"votos_juntos": votos_juntos = valor
		"mostrar_todo": mostrar_todo = valor
		"modo_simple": modo_simple = valor
		"metricas": metricas = valor
		"compartir_estadisticas": compartir_estadisticas = valor
		"asistente": asistente = valor
		"voces":
			if Idioma.ingles():
				voces_en = valor
			else:
				voces = valor
			if not valor:
				Voces.callar()
		"dislexia":
			dislexia = valor
			Tema.reiniciar_fuentes()
		"ahorro":
			ahorro = valor
			aplicar_ahorro()
		_: animaciones = valor


static func ritmo() -> float:
	## Velocidad del telón y del noticiero entre semanas: 2 con «Animaciones rápidas», 1 si no.
	return 2.0 if rapidas else 1.0
