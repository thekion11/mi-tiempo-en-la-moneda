class_name FrasesSim
extends Translation
## Frases que sim/ arma en español con cifras y nombres adentro y guarda en el estado (avisos del plebiscito, hitos del mandato) o
## devuelve al jugar (el Corrector de la caja fiscal y el de realismo de una carta). sim/ sigue puro y en español: el estado, el
## guardado y la huella no cambian con el idioma. Aquí cada frase se reconoce por su plantilla (ErroresEscenario.traducir), la plantilla se traduce con game/i18n/en.po y se
## vuelve a llenar: los nombres con su traducción (el título de la carta, el tipo de plebiscito, la obra), las cifras con el formato del
## idioma («52,3» -> «52.3»). También la cola que la mecánica de época agrega a una opción de evento («… (Polarización −1,5)», sim/
## epoca_mecanica.gd): la opción y el rótulo se traducen por separado. Se registra como una Translation más, después de la exacta y antes
## de las plantillas de datos (IdiomaDatos.cargar), que con «Llamar a {x}» leerían mal una opción con cola: toda etiqueta, tr() e
## Idioma.t() la usan sin cambios. Solo presentación.
## Si sim/ cambia una de estas frases, hay que cambiarla aquí y en en.po (tests/test_textos_ingles_pantalla.gd las juega y las revisa).

## Frases con marcas, tal como las escribe sim/ (sim/plebiscito.gd › eventos_semana, sim/motor_legal.gd › _presupuesto,
## sim/motor_mandato.gd › hitos). «Faltan 1 semanas…» es lo que sim/ escribe a una semana del voto: en español queda así (sim/ no cambia)
## y en inglés sale en singular (calza antes que la de %d: tiene más texto fijo).
const PLANTILLAS: Array[String] = [
	"Gana el Sí: %s",
	"Gana el No: %s",
	"%s: el Sí obtiene %s %%. %s",
	"Plebiscito: el Sí marca %s %% en las encuestas",
	"Faltan %d semanas para votar %s. Puedes hacer una acción de campaña por semana en el Congreso.",
	"Faltan 1 semanas para votar %s. Puedes hacer una acción de campaña por semana en el Congreso.",
	"La caja fiscal tiene %s puntos y esta acción pide %s.",
	"La caja fiscal tiene %s puntos y esta acción pide %s. Te propongo una versión viable: el %d %% de la carta, lo que la caja alcanza a pagar.",
	"Ganaste la elección con %s %% de apoyo.",
	"Pasaste a segunda vuelta con %s %%.",
	"Perdiste la elección con %s %% de apoyo.",
	"Se inauguró: %s.",
	# avisos de la coalición y de las bancadas (sim/coalicion_tension.gd › eventos_semana, sim/bancadas.gd › eventos_semana)
	"%s deja tu coalición: pierdes sus votos en el Congreso y su rencor pesará en las votaciones. Podrás reconciliarte más adelante en la Coalición.",
	"%s te da %d semanas para responder en la Coalición: ceder, negociar o no ceder. Si no se calman, se van.",
	"%s te da 1 semanas para responder en la Coalición: ceder, negociar o no ceder. Si no se calman, se van.",
	"La obra en %s partió y la bancada lo agradece.",
	"La caja no alcanzó para la obra en %s. La bancada no lo olvidará en la próxima votación.",
	"Cumplió con %s. Así se puede conversar.",
	"Nos prometió una obra en %s y no cumplió. Lo vamos a recordar.",
]
## Títulos de esos avisos con la sigla del partido (una palabra: «PS», «Evópoli»). Aparte de PLANTILLAS porque la marca no lleva espacios:
## así «Un socio amenaza con irse» (un texto de la interfaz) no calza con «%s amenaza con irse».
const SIGLAS: Array[String] = ["%s rompe con tu gobierno", "%s amenaza con irse", "Cumpliste la obra prometida a %s", "%s recuerda una promesa rota"]
## El título de una consecuencia diferida (sim/ecos_memoria.gd › titulo): la marca es el título de la carta o del evento, quizá cortado con
## «…» (largo_titulo_consecuencia); se traduce entero y se vuelve a cortar en inglés.
const CONSECUENCIA := "Consecuencia: «%s»"
## Frases fijas de los mismos lugares: se traducen enteras con en.po (aquí para que tools/i18n_cobertura.py las cuente).
const FIJAS: Array[String] = [
	"Se promulga como reforma constitucional.",
	"La ley vuelve al Congreso con el impulso de las urnas.",
	"La medida se retira y tu capital político lo resiente.",
	"Juega antes cartas sin costo fiscal o que recauden, o espera a que la caja se recupere.",
	"Primera ley aprobada en el Congreso.",
	"Un partido aliado rompió con tu gobierno.",
	"Escándalo ministerial.",
	"Cumpliste una meta interna.",
	"Espera a tener más capital político y cohesión: el apoyo del Congreso sube con ambos.",
	"Consecuencia de tu decisión",
	"Nos vamos. Nadie nos escuchó en este gobierno.",
	"El gobierno se aleja de lo que prometimos juntos. Así no podemos seguir.",
	"Le pedimos cargos en el gabinete y en las regiones y no llegan. Esto tiene plazo.",
	"Nuestra gente está molesta. Si no hay gestos, nos vamos.",
]
## El Corrector de realismo de una carta (sim/motor_legal.gd › corregir: las dos variantes). Sus marcas son cifras con unidad que arma
## MotorLegal.fmt_cifra («75 mil viviendas/año», «1900 US$ M», «12 mil»): se traducen con CIFRAS y la unidad con en.po.
const CORRECTOR: Array[String] = [
	"La meta pide %s y la capacidad actual es ~%s. Te ofrezco construirla por tramos: el primero cubre el %d %%.",
	"La meta pide %s y la capacidad actual es ~%s. Te propongo una versión viable (%d %% de la meta).",
]
## Piezas del Corrector: la cifra de fmt_cifra con o sin «mil» y con o sin unidad («%d mil» ya está en en.po). En inglés el entero
## lleva coma de miles («~7500» -> «~7,500», «~9000» -> «~9,000»; sim/ lo escribe sin separador y en español queda así). Una unidad sin
## traducción (p. ej. «US$ M», igual en inglés) queda tal cual.
const CIFRAS: Array[String] = ["%d mil %s", "%d mil", "%d %s", "%d"]
## El Corrector de la agenda legislativa (sim/motor_agenda.gd › corrector_de: otra urgencia). La marca es el nombre de la urgencia en minúscula
## («suma», «discusión inmediata»): se traduce con el nombre de datos (data/leyes.json › agenda.urgencias, «Suma» -> «Urgent»).
const AGENDA: Array[String] = ["Prueba con urgencia %s (%d %% de aprobación estimada)."]
## Unidades de los correctores de las cartas (data/cartas.json › corrector.unidad) que cambian en inglés.
const UNIDADES: Array[String] = ["viviendas/año"]
const _SIN_PIEZAS: Array[String] = []

static var _dentro := false  # al traducir las piezas se vuelve a consultar el servidor de traducciones: esta no se llama a sí misma
static var _fijos: Array[String] = []  # el trozo fijo más largo de cada plantilla de PLANTILLAS: filtro rápido antes de probar las expresiones
static var _fijos_corrector: Array[String] = []  # lo mismo para CORRECTOR
static var _fijos_agenda: Array[String] = []  # y para AGENDA
static var _fijos_siglas: Array[String] = []  # y para SIGLAS
static var _enteros: Dictionary = {}  # caché: idioma + título cortado -> su corte en el idioma (el mismo título si no se halla)
## Palabras que no cierran un corte en inglés (como TextoEs._DEBILES en español): «Restores one person's Chilean nationality…», no «… of…».
const _DEBILES_EN: Array[String] = ["a", "an", "the", "of", "to", "in", "on", "at", "by", "for", "from", "with", "and", "or", "as", "into", "its", "their"]
static var _letra := RegEx.create_from_string("^[\\p{L}\\p{N}'’]")  # sigue la palabra (no un espacio ni un signo)
static var _cola := RegEx.create_from_string("^(.+) \\(([^()]+) ([+−])(\\d+(?:,\\d+)?)\\)$")  # «texto (Rótulo −1,5)»


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if _dentro or s.length() < 8 or s.contains("%s") or s.contains("%d") or s.contains("%%"):
		return &""  # la plantilla misma la traduce en.po
	_dentro = true
	var r := _frase(s)
	_dentro = false
	return StringName(r) if r != "" and r != s else &""


static func _frase(s: String) -> String:
	if _fijos.is_empty():
		_fijos = _trozos(PLANTILLAS)
		_fijos_corrector = _trozos(CORRECTOR)
		_fijos_agenda = _trozos(AGENDA)
		_fijos_siglas = _trozos(SIGLAS)
	if s.begins_with("Consecuencia: «") and s.ends_with("»"):
		var marco := Idioma.t(CONSECUENCIA)
		var titulo := _titulo(s.substr(15, s.length() - 16))
		if marco.contains("“"):  # comillas dentro de comillas: las del título pasan a simples (Consequence: “‘I want…’”)
			titulo = titulo.replace("“", "‘").replace("”", "’")
		return marco % titulo
	if _contiene(s, _fijos_siglas):
		for c in ErroresEscenario._lista(SIGLAS):
			var m := (c[0] as RegEx).search(s)
			if m != null and not m.get_string(1).contains(" "):
				return Idioma.t(String(c[1])) % Idioma.t(m.get_string(1))
	if _contiene(s, _fijos):
		var r := ErroresEscenario.traducir(s, PLANTILLAS, _SIN_PIEZAS, true)
		if r != s:
			return r
	if _contiene(s, _fijos_corrector):
		var r := _llenar(s, CORRECTOR, _cifra)
		if r != "":
			return r
	if _contiene(s, _fijos_agenda):
		var r := _llenar(s, AGENDA, _urgencia)
		if r != "":
			return r
	return _opcion_epoca(s)


static func _llenar(s: String, plantillas: Array[String], pieza: Callable) -> String:
	## La primera plantilla que calza (ErroresEscenario._lista: la de más texto fijo primero), traducida con en.po y llena: cada %d tal cual,
	## cada %s con `pieza`. "" si ninguna calza.
	for c in ErroresEscenario._lista(plantillas):
		var m := (c[0] as RegEx).search(s)
		if m == null:
			continue
		var args: Array = []
		for i in (c[2] as Array).size():
			args.append(int(m.get_string(i + 1)) if String(c[2][i]) == "d" else pieza.call(m.get_string(i + 1)))
		return Idioma.t(String(c[1])) % args
	return ""


static func _titulo(t: String) -> String:
	## El título de una carta o evento en el idioma actual. Si sim/ lo cortó («…»), se buscan los enteros entre los textos de datos (los que
	## TextoEs.recortar deja así), se traducen y se cortan igual en inglés. Varios títulos comparten el mismo corte («Rehabilita la
	## nacionalidad chilena…» es el de 18 leyes (I), (II)…) y get_message_list() no tiene orden: si todos dan el mismo corte en inglés, ese;
	## si no, el comienzo que comparten sus traducciones, con «…»; si no comparten nada o no se halla, queda tal cual (repaso del 29-dic-2026).
	## Un título cortado no pasa por las plantillas de datos: con la mitad de la frase, «Mejora la calidad del aire…» salía «calidad del
	## aire… improves».
	if not t.ends_with("…"):
		return Idioma.t(t)
	var exacta := IdiomaDatos.exacta(t)  # un texto de datos que ya termina en «…»
	if exacta != "" and exacta != t:
		return exacta
	var n := int(IdiomaDatos._datos.get("leyes", {}).get("director_eventos", {}).get("largo_titulo_consecuencia", 0))
	var tr: Translation = IdiomaDatos._cargados.get(Idioma.actual)
	if n <= 0 or tr == null:
		return t
	var clave := Idioma.actual + "|" + t
	if not _enteros.has(clave):
		var inicio := t.trim_suffix("…")
		var traducidos: Array[String] = []
		for id in tr.get_message_list():
			if id.length() > n and id.begins_with(inicio) and TextoEs.recortar(id, n) == t:
				traducidos.append(IdiomaDatos.exacta(id))
		var corte := _corte_comun(traducidos, n) if not traducidos.is_empty() else ""
		_enteros[clave] = corte if corte != "" else t
	return String(_enteros[clave])


static func _corte_comun(traducidos: Array[String], n: int) -> String:
	## El corte en el idioma de unos títulos que en español se cortan igual: el de todos si coincide; si no, lo que comparten sus
	## traducciones hasta el fin de una palabra (sin preposición, artículo ni puntuación al final) con «…»; "" si no comparten nada.
	var cortes := {}
	var comun := traducidos[0]
	for x in traducidos:
		cortes[TextoEs.recortar(x, n)] = true
		while not x.begins_with(comun):
			comun = comun.left(comun.length() - 1)
	if cortes.size() == 1:
		return String(cortes.keys()[0])
	if traducidos.any(func(x: String) -> bool: return x.length() > comun.length() and _letra.search(x[comun.length()]) != null):
		comun = comun.left(maxi(0, comun.rfind(" ")))  # la última palabra quedó a medias en alguna
	var palabras := comun.strip_edges().split(" ", false)
	while not palabras.is_empty():
		var ultima := palabras[palabras.size() - 1].rstrip(",;:(-–—")
		var largo := " ".join(palabras).length() - palabras[palabras.size() - 1].length() + ultima.length()  # con «…», a lo más n
		if ultima != "" and not _DEBILES_EN.has(ultima.to_lower()) and largo < n:
			palabras[palabras.size() - 1] = ultima
			break
		palabras.remove_at(palabras.size() - 1)  # palabra débil, signo suelto o más largo que el corte
	return "" if palabras.is_empty() else " ".join(palabras) + "…"


static func _cifra(v: String) -> String:
	## «75 mil viviendas/año» -> «75 thousand homes/year», «1900 US$ M» -> «1,900 US$ M»: la forma de CIFRAS en inglés con el entero con
	## coma de miles y la unidad traducida (o tal cual).
	for c in ErroresEscenario._lista(CIFRAS):
		var m := (c[0] as RegEx).search(v)
		if m == null:
			continue
		var args: Array = []
		for i in (c[2] as Array).size():
			var x := m.get_string(i + 1)
			args.append(Tema.miles(int(x)) if String(c[2][i]) == "d" else Idioma.t(x))
		return Idioma.t(String(c[1])).replace("%d", "%s") % args
	return Idioma.t(v)


static func _urgencia(v: String) -> String:
	## «discusión inmediata» -> «immediate discussion»: Idioma.ref prueba el nombre tal cual y con mayúscula inicial, y devuelve en minúscula.
	return Idioma.ref(v)


static func _contiene(s: String, fijos: Array[String]) -> bool:
	for f in fijos:  # un bucle y no any() con un lambda: esto corre en cada tr() que no calza tal cual
		if s.contains(f):
			return true
	return false


static func _trozos(plantillas: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for p in plantillas:
		var mejor := ""
		for trozo in p.replace("%d", "%s").split("%s"):
			if trozo.replace("%%", "%").length() > mejor.length():
				mejor = trozo.replace("%%", "%")
		out.append(mejor)
	return out


static func _opcion_epoca(s: String) -> String:
	## «Firmar el Estatuto de Garantías (Polarización −8)» -> «Sign the Statute of Guarantees (Polarization −8)». La opción es un texto de
	## datos y se busca tal cual (IdiomaDatos.exacta: las 173 opciones con cola de las épocas lo están). Si no está (p. ej. una cortada con «…»
	## por max_opcion_evento), queda en español pero con el rótulo y la cifra en inglés: así nunca pasa a las plantillas de datos, que la
	## leerían a medias («Call trabajadores… (Polarización +10)»). Sin rótulo traducido tampoco, nada.
	if not s.ends_with(")"):
		return ""
	var m := _cola.search(s)
	if m == null:
		return ""
	var opcion := IdiomaDatos.exacta(m.get_string(1))
	var rotulo := Idioma.t(m.get_string(2))
	if opcion == "" and rotulo == m.get_string(2):
		return ""
	return "%s (%s %s%s)" % [m.get_string(1) if opcion == "" else opcion, rotulo, m.get_string(3), Idioma.cifras_ingles(m.get_string(4))]
