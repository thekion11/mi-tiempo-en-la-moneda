class_name ErroresEscenario
extends RefCounted
## Traduce los errores de un escenario (§FD) que arma sim/ en español con formato (Escenario.errores, EscenarioCongreso,
## InicioEscenario, EscenarioEventos, EscenarioCalendario, EscenarioModos, EscenarioCartas, EscenarioCartasPropias, EscenarioCamaras, EscenarioRuta y EscenarioApoyo). sim/ sigue puro y en español: aquí cada mensaje se reconoce por su plantilla, la plantilla
## se traduce con tr() (game/i18n/en.po) y se vuelve a llenar. Las marcas que van justo después de «« » o de «.» son ids o campos del
## JSON y quedan tal cual; las demás (motivo de un texto, «título», «senadores», «Partido «x»»…) se traducen como PIEZAS.
## tests/test_escenario_pulido.gd revisa que cada mensaje de sim/ tenga plantilla aquí y traducción en en.po.

const PLANTILLAS: Array[String] = [
	"El escenario no es un objeto JSON.", "El escenario pesa más de %d bytes.", "No es un escenario de Mis Años en La Moneda (campo «formato»).",
	"Versión de escenario desconocida (se espera la %d).", "Campo desconocido: «%s».",
	"El id debe ir en minúsculas, sin espacios ni tildes (3 a 31 caracteres).", "El %s %s.", "«ficcion» debe ser verdadero o falso.",
	"%s: debe ser un objeto.", "%s: campo desconocido «%s».", "%s: «%s» lleva ids del juego sin repetir.", "%s: «%s» %s.", "%s: la sigla va en mayúsculas, de 2 a %d letras o números.",
	"%s: el color va como #RRGGBB.", "%s: región desconocida.", "%s: la ideología lleva «eco» e «inst».",
	"%s: la ideología va entre -1 y 1 en «eco» e «inst».", "%s: «%s» va de 0 a %d.", "«partidos» debe ser un objeto.",
	"«partidos»: sección desconocida «%s».", "«partidos.quitar» debe ser una lista de ids.", "No se puede quitar «%s»: no existe o está repetido.",
	"«partidos.cambiar» debe ser un objeto.", "No se puede cambiar «%s»: no existe o se quitó.", "«partidos.agregar» debe ser una lista.",
	"Cada partido agregado debe ser un objeto.", "Partido agregado con id no válido o repetido: «%s».",
	"El partido «%s» debe basarse en un partido existente («basado_en»).", "El partido «%s» necesita nombre y sigla.",
	"El escenario debe tener entre %d y %d partidos (tiene %d).", "La sigla «%s» está repetida.", "El nombre «%s» está repetido.",
	"Los partidos suman %d senadores y el Senado tiene %d.", "Los partidos suman %d diputados y la Cámara tiene %d.",
	"«ministros» debe ser un objeto.", "Ministro desconocido: «%s».", "Ministro «%s»: campo desconocido «%s».", "Ministro «%s»: el alias %s.",
	"Ministro «%s»: el partido «%s» no está en el escenario.", "«fuerza_regional» debe ser un objeto con una entrada por región.",
	"«fuerza_regional»: región desconocida «%s».", "«fuerza_regional» en «%s»: el partido «%s» no está en el escenario.",
	"«fuerza_regional» en «%s»: la fuerza de «%s» va de 0 a 100.", "«fuerza_regional» en «%s»: algún partido debe tener fuerza.",
	"«inicio» va como «campana» o «gobierno».", "«bancada_propia» solo sirve si el escenario empieza en el gobierno.",
	"«bancada_propia» lleva «senadores» y «diputados».", "«bancada_propia»: campo desconocido «%s».", "«bancada_propia.%s» va de 0 a %d.",
	"Tu bancada (%d %s) y los partidos (%d) pasan de %d.", "«gabinete_sugerido» va como {ministerio: ministro}.",
	"Gabinete sugerido: «%s» no es un candidato a «%s».", "«quitar_eventos_reales» debe ser verdadero o falso.", "«eventos» debe ser una lista.",
	"El escenario trae %d eventos y el máximo es %d.",
	"%s: el id debe empezar con «%s», en minúsculas, sin repetirse ni chocar con un evento del juego.", "%s: el tipo debe ser «programado».",
	"%s: etapa desconocida.", "%s: «dia_objetivo» va de 1 a %d.", "%s: «memoria» debe ser verdadero o falso.",
	"%s: un aviso de memoria no lleva opciones ni efectos.",
	"%s: lleva «efectos_base» u «opciones», no los dos (con opciones, los efectos base no se aplican).", "%s: la hora va como HH:MM.",
	"%s: un evento de escenario no lleva votación.", "%s: «meta» solo lleva «fecha_real» (AAAA-MM-DD, AAAA-MM, AAAA o AAAA/AAAA).",
	"%s: familia desconocida.", "%s: «opciones» debe ser una lista con al menos una opción.", "%s: más de %d opciones.",
	"%s: cada opción lleva solo «texto» y «efectos».", "%s: el texto de una opción %s.", "%s: los efectos van en una lista.",
	"%s: más de %d efectos en una lista.", "%s: cada efecto va como {ind, delta} con un indicador del juego y un delta de -%s a %s.",
	"«quitar_eventos» debe ser una lista de ids de eventos del juego.", "«quitar_eventos» trae %d eventos y el juego tiene %d.",
	"No se puede quitar el evento «%s»: no es un evento del juego o está repetido.",
	"«mover_eventos» debe ser un objeto {id de un evento del juego: día}.", "«mover_eventos» trae %d eventos y el juego tiene %d.",
	"No se puede mover el evento «%s»: no es un evento programado o al azar de gobierno del juego, o se quita.", "«mover_eventos»: el día del evento «%s» va de 1 a %d.", "«calendario» debe ser un objeto.",
	"«calendario»: campo desconocido «%s».",
	"«calendario.inicio_mandato» va como AAAA-MM-DD: una fecha que exista, desde el año %d y no después del %s.",
	"«%s» debe ser un objeto.", "«%s»: campo desconocido «%s».", "«%s.partido» debe ser un partido del escenario.", "«%s.nombre» %s.",
	"«rival.estilo» %s.", "«rival.cargo» %s.", "«historia_siguiente» %s.", "«jugador.%s» %s.",
	"«quitar_cartas» debe ser una lista de ids de cartas del juego.", "«quitar_cartas» trae %d cartas y el juego tiene %d.",
	"No se puede quitar la carta «%s»: no es una carta del juego o está repetida.",
	"«quitar_cartas» deja %d cartas siempre disponibles para el año %d del mandato y la mano necesita %d.",
	"«quitar_cartas» deja %d cartas para la oposición y la mano necesita %d.",
	"«conservar_cartas» debe ser una lista de ids de cartas del juego.", "«conservar_cartas» trae %d cartas y el juego tiene %d.",
	"No se puede conservar la carta «%s»: no es una carta del juego o está repetida.",
	"«conservar_cartas» deja %d cartas siempre disponibles para el año %d del mandato y la mano necesita %d.",
	"«conservar_cartas» deja %d cartas para la oposición y la mano necesita %d.",
	"«quitar_cartas» y «conservar_cartas» no pueden ir juntos: usa uno solo.",
	"«sin_congreso» debe ser verdadero o falso.", "«congreso» y «sin_congreso» no van juntos.", "«congreso» lleva «senadores» y «diputados».",
	"«congreso»: campo desconocido «%s».", "«congreso.%s» va de 1 a %d.",
	"«economia.informe» debe ser verdadero o falso.", "«economia.contexto» %s.", "«economia.indicadores»: indicador desconocido «%s».",
	"«economia.indicadores.%s» lleva «inicial» o «media», números de %s a %s.",
	"«cartas» debe ser una lista de cartas.",
	"El escenario trae %d cartas propias y el máximo es %d.",
	"Carta «%s»: debe ser un objeto.",
	"Carta «%s»: campo desconocido «%s».",
	"Carta «%s»: el id debe empezar con «%s», en minúsculas, sin repetirse ni chocar con una carta del juego.",
	"Carta «%s»: categoría desconocida.",
	"Carta «%s»: «costo_pa» va de %d a %d.",
	"Carta «%s»: «%s» %s.",
	"Carta «%s»: «efectos» debe ser una lista con al menos un efecto.",
	"Carta «%s»: «requisitos» va como {ley, quorum} con el mismo tipo de ley del juego (o null).",
	"Carta «%s»: «diferido» va como {semanas, texto, efectos}, de 1 a %d semanas.",
	"Carta «%s»: «riesgo» va como {prob, efectos}, con una probabilidad mayor que 0 y hasta %s.",
	"Carta «%s»: «vigencia» va como [primer día, último día] del mandato, enteros desde 1 y en orden.",
	"Carta «%s»: más de %d efectos en una lista.",
	"Carta «%s»: cada efecto va como {ind, delta} con un indicador de las cartas del juego y un delta no mayor que el de la carta más fuerte (alcance y campana solo en la aprobación).",
	# medidor de la época, legitimidad y ramas de eventos (sim/escenario_medidor.gd, escenario_legitimidad.gd, escenario_ramas.gd; 29-dic-2026)
	"«medidor» debe ser un objeto.", "«medidor»: campo desconocido «%s».", "«medidor»: falta el id.", "«medidor.%s» %s.",
	"«medidor.inicial» va de 0 a %d.", "«medidor.semanal» va de -%s a %s.", "«medidor.rebote» va de 0 a %d.",
	"«medidor»: «desde» y «hasta» son semanas del mandato, de 1 a %d.",
	"«medidor.sigue» lleva {ind, peso}: un indicador del juego y un peso de -%s a %s.", "«medidor.tramos» es una lista de hasta %d tramos.",
	"«medidor.votacion» lleva {semana, umbral, si, no}: una semana del mandato y un umbral de 0 a %d.",
	"«medidor.lectura» lleva {cada, titulo, descripcion, normal}: «cada» va de 1 a %d semanas.", "«medidor.lectura.%s» %s.",
	"«medidor.decisiones» es una lista de eventos del escenario con opciones.",
	"«medidor.decisiones»: «%s» debe ser un evento del escenario con opciones, sin repetir, con un delta de -%s a %s por opción.",
	"«medidor.carteras» es una lista de ministerios del juego.", "%s: «desde» y «hasta» van de 0 a %d, con «desde» menor.", "%s: «texto» %s.",
	"%s: «censura» debe ser verdadero o falso.", "%s: «economia» es un objeto {indicador económico: empuje semanal}.",
	"%s lleva «titulo» y «descripcion»%s.", "%s lleva «titulo» y «descripcion».",
	"%s: los efectos van como {ind, delta} con un indicador del juego y un delta de -%s a %s.", "«legitimidad»: campo desconocido «%s».",
	"«legitimidad.rotulo» debe ser uno de: %s.", "«legitimidad.deriva_semanal» va de 0 a %s.", "«legitimidad.%s» %s.",
	"«legitimidad.presiones» debe ser una lista.", "«legitimidad.presiones» admite hasta %d.", "%s: falta el id.",
	"%s: «desde» y «hasta» son semanas del mandato, de 1 a %d, y «desde» no pasa de «hasta».", "%s: «semanal» va de 0 a %s.",
	"Evento «%s»: un evento «cadena» no lleva «dia_objetivo» (llega por una opción).",
	"Evento «%s»: «cadena» lleva {evento, semanas} con un evento «cadena» del escenario y de 1 a %d semanas.",
	"Evento «%s»: ninguna opción lo pide con «cadena», así que nunca llegaría.",
	# R2-epocas_cascara: calendario.fin_mandato, cascara y finales
	"«calendario.fin_mandato» va como AAAA-MM-DD: una fecha que exista y posterior al inicio del mandato.",
	"«calendario.fin_mandato»: el mandato dura a lo más %d días.",
	"«cascara» debe ser un objeto.",
	"«cascara»: campo desconocido «%s».",
	"«cascara.%s» debe ser una lista.",
	"«cascara.%s»: «%s» no existe o está repetido.",
	"«cascara.absorbe» debe ser un objeto.",
	"«cascara.absorbe»: «%s» existe en la época y no se absorbe.",
	"«cascara.absorbe»: el cargo ausente «%s» necesita un cargo de la época que lleve sus cartas.",
	"«cascara.absorbe»: cargo desconocido «%s».",
	"«cascara.regiones_fuera» debe dejar al menos una región.",
	"«gabinete_sugerido»: el cargo «%s» no existe en la época del escenario.",
	"«cascara.ministerios» debe ser una lista con al menos un cargo.",
	"%s debe ser un objeto.",
	"%s: el cargo «%s» no existe o está repetido.",
	"«cascara.ministerios» debe incluir «%s».",
	"%s: «cartera» y «corto» van juntos (sin los dos, el nombre de hoy).",
	"«finales» debe ser una lista.",
	"«finales» admite hasta %d.",
	"%s: falta el id o está repetido.",
	"%s: «semana» va de 1 a %d.",
	"%s: «si» lleva al menos una condición.",
	"%s: cada condición es {ind, bajo} con un indicador del juego y un umbral entre %s y %s.",
	"%s: «%s» es true o false.",
	"%s: «al_elegir» es una lista de {evento, opcion} con un evento del escenario que trae esa opción.",
	# Semana del 29-dic, ítem 69: camino inicial de la Hoja de ruta (EscenarioRuta)
	"«camino_ruta» va como uno de los caminos de la Hoja de ruta («%s»).",
	"«camino_ruta» no sirve en una época (con «calendario» o id «ep_»): la Hoja de ruta está apagada.",
	# Semana del 29-dic, ítem 32: senadores designados y vitalicios (EscenarioCamaras)
	"«congreso.institucionales» lleva «senadores» (menos que el Senado) y «partidos» (ids distintos).",
	# Semana del 29-dic, ítem 64: apoyo inicial de los bandos al entrar a tu coalición (EscenarioApoyo)
	"«%s»: «%s» no es un partido del escenario.", "«%s» de «%s» va de %d a %d.",
]
## Trozos que sim/ pone dentro de una plantilla: motivo de un texto (Escenario._texto_ok), campo de la raíz, cámara y quién falla.
const PIEZAS: Array[String] = ["debe ser texto", "no puede quedar vacío", "tiene más de %d caracteres", "no puede llevar «%s»",
	"tiene un carácter no permitido", "título", "autor", "descripción", "senadores", "diputados", "Partido «%s»", "Evento %d", "Evento «%s»"]

static var _CIFRA := RegEx.create_from_string("^[-−+]?\\d[\\d.,]*$")  # una cifra sola, como la escribe sim/ («52,3», «1.234»)
static var _compiladas: Dictionary = {}  # id de la lista -> [[RegEx, plantilla, tipos de marca, se traduce cada marca]]


static func texto(msg: String) -> String:
	## El mensaje en el idioma de la interfaz (en español, tal cual).
	return _traducir(msg, PLANTILLAS, PIEZAS + PIEZAS_MEDIDOR)


static func lista(errs: Array) -> Array[String]:
	var out: Array[String] = []
	for e in errs:
		out.append(texto(String(e)))
	return out


static func traducir(msg: String, plantillas: Array[String], piezas: Array[String], cifras: bool = false) -> String:
	## El mismo mecanismo con otra lista de plantillas y piezas (TextosEpoca: lo que vino después en la historia real). Con `cifras`, una
	## marca que es solo una cifra escrita en español («52,3») sale con el formato del idioma (FrasesSim: textos de sim/ con cifras).
	return _traducir(msg, plantillas, piezas, cifras)


static func _traducir(msg: String, plantillas: Array[String], piezas: Array[String] = PIEZAS, cifras: bool = false) -> String:
	if Idioma.actual == "es":
		return msg
	var exacto := Idioma.t(msg)
	if exacto != msg:
		return exacto
	for c in _lista(plantillas):
		var m := (c[0] as RegEx).search(msg)
		if m == null:
			continue
		var destino := Idioma.t(String(c[1]))  # «%s: «%s» %s.» se traduce igual: igual se llenan sus piezas traducidas
		var args: Array = []
		for i in (c[2] as Array).size():
			var v := m.get_string(i + 1)
			if String(c[2][i]) == "d":
				args.append(int(v))
			elif cifras and _CIFRA.search(v) != null:
				args.append(Idioma.cifras_ingles(v))
			else:
				args.append(_traducir(v, piezas, piezas) if bool(c[3][i]) else v)
		return destino % args
	return msg


static func _lista(plantillas: Array[String]) -> Array:
	## Plantillas compiladas, de la de más texto fijo a la de menos (la más precisa calza primero; a igual largo, por la plantilla, para que el orden no dependa del ordenamiento).
	var clave := plantillas.hash()  # una entrada por lista (las de aquí y las de TextosEpoca)
	if _compiladas.has(clave):
		return _compiladas[clave]
	var marca := RegEx.create_from_string("%[sd]")
	var res: Array = []
	for p in plantillas:
		var patron := "^"
		var tipos: Array = []
		var traducir: Array = []
		var desde := 0
		for m in marca.search_all(p):
			patron += _escapar(p.substr(desde, m.get_start() - desde))
			var tipo := m.get_string().substr(1)
			patron += "(-?\\d+)" if tipo == "d" else "(.+?)"
			tipos.append(tipo)
			var antes := p.substr(maxi(0, m.get_start() - 1), 1) if m.get_start() > 0 else ""
			traducir.append(tipo == "s" and antes != "«" and antes != ".")
			desde = m.get_end()
		patron += _escapar(p.substr(desde)) + "$"
		patron = patron.replace("%%", "%")  # «%s %%» en la plantilla es un «%» en el texto que arma sim/
		res.append([RegEx.create_from_string(patron), p, tipos, traducir, marca.sub(p, "", true).length()])
	res.sort_custom(func(a: Array, b: Array) -> bool: return int(a[4]) > int(b[4]) or (int(a[4]) == int(b[4]) and String(a[1]) < String(b[1])))  # sort_custom no es estable: la plantilla desempata
	_compiladas[clave] = res
	return res


static func _escapar(t: String) -> String:
	var out := ""
	for ch in t:
		out += ("\\" + ch) if ch in ".^$*+?()[]{}|\\/" else ch
	return out


## Más trozos de «quién falla» (sim/escenario_medidor.gd, escenario_legitimidad.gd, escenario_cascara.gd y escenario_finales.gd).
const PIEZAS_MEDIDOR: Array[String] = ["«cascara.ministerios» n.º %d", "«finales» n.º %d", "«legitimidad.presiones» n.º %d", "«medidor.tramos» n.º %d", "«medidor.votacion.%s»", "%s (aviso)"]
