extends SceneTree
## Registro del 29-dic-2026, entrada 11: jugando en inglés salían en español unos 380 textos que tools/i18n_cobertura.py no medía
## (agendas del elenco, estilos, pasado y relaciones de tu personaje, crear empresas, personalizar el partido, redes, países,
## vocería, visitas, presupuesto a los ministerios) y las frases que arma sim/ (motivos de «¿Por qué pasó esto?», avisos de los
## asesores, facultades, presupuesto extra, empresas, elecciones vecinas, trazado propio, errores de escenario). Con el juego en
## inglés esta prueba:
## 1. traduce cada texto de esas partes de data/leyes.json y data/vecinos.json (con las marcas {nombre}/{pais} llenas);
## 2. juega dos partidas con bots y traduce lo que sim/ deja para la pantalla: motivos de la semana, eventos de las agendas del elenco,
##    la reserva de facultades, el presupuesto extra de cada ministerio y los avisos de los asesores;
## 3. traduce frases de sim/ llenas como las escribe sim/ (empresas, vecinos, trazado, ficha de un personaje, errores de escenario);
## y falla si queda una palabra del español (sin contar nombres propios ni lo que va entre comillas: títulos de cartas y obras).
## Además, la simulación no cambia con el idioma (misma huella en español y en inglés). Repaso 29-dic: ninguna plantilla de
## TextosSim calza con un texto de data/ (una corta como «%d retrasos» o «Tarifa %s.» se tragaba frases de los datos), las plantillas de
## varias capas se suman, el resumen de la entrevista no baja a minúscula las siglas y «Técnico» como tono de la cadena es «Technical».

## Palabras que solo el español usa (las de una letra o compartidas con el inglés, como «a» o «no», no cuentan).
const ESPANOL := ["de", "del", "la", "las", "los", "el", "que", "por", "para", "con", "una", "un", "y", "se", "su", "sus", "al", "tu", "tus",
	"sin", "más", "es", "en", "lo", "le", "ya", "pero", "muy", "está", "como", "ante", "tras", "hasta", "desde", "semanas", "semana",
	"gobierno", "ministro", "partido", "presupuesto", "facultad", "decisión", "caja", "puntos", "obra", "ley", "región"]
## Nombres propios que no se traducen (además de los de partidos, ministros, elenco y regiones de los datos).
const PROPIOS := ["La Moneda", "Los Libertadores", "Radio El Faro", "El Meridiano", "Hugo Peñaloza", "Tomás Baeza", "Abelardo Fuenzalida",
	"Carla Montecinos", "Renata Lepe", "Ana Rojas", "Los Lagos", "Los Ríos", "Viña del Mar", "Isla de Pascua", "Juan Fernández", "La Araucanía",
	"La Florida", "La Pintana", "La Granja", "La Reina", "La Cisterna", "Las Condes", "Lo Prado"]
## Claves de datos que no son texto para el jugador (no se recorren).
const SALTAR := ["grupos", "condiciones", "efectos", "riesgo", "paises_clave", "situacion"]
## Rutas de data/leyes.json que se revisan enteras (claves de texto: las de CLAVES).
const RAMAS := ["agendas_elenco.tipos", "personaje.estilos", "personaje.pasado.esqueletos", "personaje.relaciones.figuras", "personaje.etapas",
	"personalizacion_partido.bases", "personalizacion_partido.lemas", "empresas_estado.propiedad.sectores", "empresas_estado.propiedad.modelos",
	"empresas_estado.acciones.nombrar", "mundo.visita.objetivos", "mundo.tramos_relacion", "voceria.tipos", "redes.publicar", "redes.respuestas",
	"presupuesto_ministerial.desvio.eventos", "presupuesto_ministerial.niveles", "coalicion.tension.respuestas", "consultas_ministros.opciones",
	"fases_obra", "diplomacia.consejo.resoluciones", "diplomacia.ingresos.candidatos", "partido_estructura.directivas", "adp.perfiles",
	"adp.servicios"]
const CLAVES := ["titulo", "texto", "descripcion", "detalle", "nombre", "meta", "titular", "papel", "texto_exito", "texto_fracaso", "tema"]
## Motivos de «¿Por qué pasó esto?» que vienen de data/leyes.json (texto_motivo y parecidos).
const MOTIVOS := ["adp.texto_motivo", "aprobacion_sintonia.texto_motivo", "banco_central.texto_motivo", "coalicion.tension.texto_motivo",
	"consultas_ministros.texto_motivo", "empresas_estado.texto_motivo", "facciones.texto_motivo", "fondo_estabilizacion.texto_motivo",
	"giras.beneficio.texto_motivo", "luna_de_miel.texto_motivo", "personaje.texto_motivo_estilo", "piso_ideologico.texto_motivo",
	"prensa.influencia.texto_motivo", "redes.tendencia.texto_motivo", "subsidios.texto_motivo", "tc.texto_motivo", "voceria.texto_motivo"]
## Frases de sim/ llenas tal como las escribe (si sim/ cambia una, cámbiala aquí y en game/textos_sim.gd).
const FRASES_SIM := [
	"En cola: aporte de capital (2 en espera).", "Retiro de utilidades fijado en 50 %.", "Tarifa al alza: mejor resultado, menos aprobación.",
	"Dotación recortada. Los sindicatos van a huelga.", "Modernización en marcha: lista en 6 semanas.", "Nace Empresa Nacional del Litio por ley.",
	"Ley aprobada: nace Farmacia Nacional con modelo «Servicio público».", "Privatización parcial: entra la venta a la caja y se pierde su flujo.",
	"Perú: gana un gobierno distante a Chile", "Tras las elecciones legislativas, la relación con Argentina baja 4 puntos. Resultado ficticio del juego.",
	"El trazado cruza el río 2 vez(veces): encarece la obra y alarga el plazo.", "El trazado es viable con la capacidad actual.",
	"Lealtad 60 · Ambición 40 · Competencia 70 · Rasgo: ambición · con preocupación", "Alcaldía de Maipú", "Ley N° 21.900 (ficticio)",
	"Puedes volver a presentarla en 3 semanas", "tu decisión en el choque de Ana Rojas y Hugo Peñaloza", "la oposición: interpelación",
	"Te quedan 3 nombramientos directos de jefes de servicio y 8 semanas para usarlos. Hazlo en «Gabinete» › «Nombramientos».",
	"Escándalo en el partido: Ana Rojas", "Podrás usar otra en 2 semana(s).", "Ya hay 3 ministerios con presupuesto extra: más sería descontrol.",
]
## Errores de un escenario con medidor, legitimidad y ramas (ErroresEscenario los traduce en el editor).
const ERRORES := ["«medidor.tramos» n.º 2: «desde» y «hasta» van de 0 a 101, con «desde» menor.", "«medidor.tramos» n.º 1 (aviso) lleva «titulo» y «descripcion».",
	"«legitimidad.presiones» admite hasta 6.", "Evento «esc_x»: ninguna opción lo pide con «cadena», así que nunca llegaría."]

var _fallos := 0
var _vistos := 0
var _re: RegEx
var _propios: Array[String] = []


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO INGLÉS SIM: ", msg)


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


func _correr() -> void:
	_re = RegEx.create_from_string("(?i)(?<![\\p{L}])(" + "|".join(ESPANOL) + ")(?![\\p{L}])")
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	_nombres(datos)
	var huellas := [_jugar(datos, 11, 60, false)]
	Idioma.aplicar("en")
	_datos(datos)
	_repaso()
	for f in FRASES_SIM:
		_revisar(f, "frase de sim/")
	for e in ERRORES:
		_revisar(ErroresEscenario.texto(e), "error de escenario", e)
	huellas.append(_jugar(datos, 11, 60, true))
	_jugar(datos, 4242, 140, true)
	Idioma.aplicar("es")
	_check(String(huellas[0]) == String(huellas[1]), "la partida cambia con el idioma (%s / %s)" % [String(huellas[0]).left(12), String(huellas[1]).left(12)])
	_check(_vistos > 600, "se revisaron textos (%d)" % _vistos)
	print("INGLÉS DE sim/ Y DATOS: %d textos, %s" % [_vistos, "OK" if _fallos == 0 else "%d fallos" % _fallos])
	quit(1 if _fallos > 0 else 0)


func _nombres(datos: Dictionary) -> void:
	## Nombres propios de los datos: partidos, ministros, elenco, figuras y regiones (más largos primero).
	_propios.assign(PROPIOS)
	var listas := [datos.get("ministros"), (datos.get("elenco_ampliado", {}) as Dictionary).get("personajes"), datos.get("regiones"),
		datos.get("partidos"), datos.get("coalicion")]
	for l in listas:
		if not (l is Array or l is Dictionary):
			continue
		for x in (l if l is Array else (l as Dictionary).values()):
			if x is Dictionary:
				for k in ["nombre", "alias", "sigla", "nombre_corto"]:
					if (x as Dictionary).get(k) is String and String(x[k]).length() > 2:
						_propios.append(String(x[k]))
	_propios.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())


func _espanol(t: String) -> String:
	## La primera palabra del español que queda en `t` sin nombres propios ni lo citado entre comillas ("" si no hay).
	var s := t
	for p in _propios:
		s = s.replace(p, " ")
	s = RegEx.create_from_string("[“«‘\"][^”»’\"]*[”»’\"]").sub(s, " ", true)
	var m := _re.search(s)
	return "" if m == null else m.get_string(1)


func _revisar(original: String, donde: String, es: String = "") -> void:
	## `original` es el texto en español que el juego muestra con tr()/Idioma.t (o ya traducido, si se pasa `es`).
	if original.strip_edges() == "":
		return
	_vistos += 1
	var en := Idioma.t(original) if es == "" else original
	var fuente := original if es == "" else es
	var palabra := _espanol(en)
	_check(palabra == "" and en != fuente or _espanol(fuente) == "", "%s: «%s» -> «%s» (%s)" % [donde, fuente.left(90), en.left(90), palabra if palabra != "" else "sin traducir"])


func _en(raiz: Variant, ruta: String) -> Variant:
	var v: Variant = raiz
	for paso in ruta.split("."):
		v = (v as Dictionary).get(paso) if v is Dictionary else null
	return v


func _hojas(v: Variant, donde: String) -> void:
	if v is Dictionary:
		for k in v:
			if k in SALTAR:
				continue
			if v[k] is String and k in CLAVES:
				_revisar(String(v[k]).replace("{nombre}", "Ana Rojas").replace("{pais}", "Perú"), donde + "." + k)
			else:
				_hojas(v[k], donde + "." + k)
	elif v is Array:
		for i in (v as Array).size():
			if v[i] is String:
				_revisar(String(v[i]), "%s.%d" % [donde, i])
			else:
				_hojas(v[i], "%s.%d" % [donde, i])


func _datos(datos: Dictionary) -> void:
	## 1. Los textos de data/ de esas partes, como los muestra el juego.
	var leyes: Dictionary = datos["leyes"]
	for r in RAMAS:
		_check(_en(leyes, r) != null, "data/leyes.json ya no tiene «%s»" % r)
		_hojas(_en(leyes, r), r)
	for r in MOTIVOS:
		_revisar(String(_en(leyes, r)), r)
	var vecinos: Variant = Datos.leer_json("res://data/vecinos.json")
	_hojas((vecinos as Dictionary).get("paises", {}), "vecinos.paises")
	_hojas((vecinos as Dictionary).get("potencias", []), "vecinos.potencias")


func _jugar(datos: Dictionary, semilla: int, semanas: int, revisar: bool) -> String:
	## 2. Una partida con bots; con `revisar`, traduce lo que sim/ deja para la pantalla cada semana. Devuelve la huella del estado.
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][semilla % 3])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("D", "DDD", "metropolitana", resp, datos["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	if revisar:
		for evt in m.catalogo_eventos:  # agendas del elenco: títulos con el nombre, opciones y consecuencias
			if (evt as Dictionary).has("personaje"):
				_revisar(String(evt["titulo"]), "agenda " + String(evt["id"]))
				for o in evt.get("opciones", []):
					_revisar(String(o["texto"]), "agenda " + String(evt["id"]))
					if (o as Dictionary).has("diferido"):
						_revisar(String(o["diferido"]["texto"]), "agenda " + String(evt["id"]))
	var vistos := {}
	for t in range(semanas):
		if not MotorTurno.ETAPAS_JUEGO.has(m.estado.etapa):
			break
		if m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			m.resolver_eleccion_presidencial()
			m.iniciar_turno()
			continue
		Bots.jugar_turno(m, "completo", rng)
		for ev in m.ultimos_eventos:
			if ev.has("opciones"):
				m.eventos.decidir(String(ev["id"]), t % 3)
		if revisar:
			_semana(m, vistos)
		m.terminar_turno()
	return m.estado.calcular_huella()


func _semana(m: MotorTurno, vistos: Dictionary) -> void:
	var textos: Array[String] = []
	for o in m.estado.obras_en_curso:  # los nombres de las obras son nombres propios en español (§R10)
		if not _propios.has(String(o["nombre"])):
			_propios.push_front(String(o["nombre"]))
	for k in m.fx._motivos:  # motivos de la semana («¿Por qué pasó esto?»)
		textos.append(String(k).get_slice("|", 1))
	for ev in m.ultimos_eventos:
		if String(ev["id"]).begins_with("pj_"):  # pasado y relaciones de tu personaje
			textos.append_array([String(ev["titulo"]), String(ev["descripcion"])])
	for a in m.mod.avisos.pendientes():
		textos.append(String(a["texto"]))
	if m.estado.etapa == "gobierno":
		for it in m.balas.baul()["items"]:
			textos.append_array([String(it["mensaje"]), String(it["alternativa"])])
		for slot in m.estado.gabinete:
			for nivel in ["pequeno", "medio", "grande"]:
				var v := m.presupuesto._verificar(String(slot), nivel, [])
				textos.append_array([String(v.get("mensaje", "")), String(v.get("alternativa", ""))])
	for t in textos:
		if t != "" and not vistos.has(t):
			vistos[t] = true
			_revisar(t, "partida")


func _repaso() -> void:
	## Lo del repaso del 29-dic (con el juego en inglés).
	var tp := TraduccionPlantillas.new()  # solo las plantillas de TextosSim: ningún texto de data/ debe calzar con una
	TextosSim.agregar_a(tp, "en")
	var calzan: Array[String] = []
	for f in DirAccess.get_files_at("res://data"):
		if f.ends_with(".json"):
			_calzan(Datos.leer_json("res://data/" + f), tp, calzan, f)
	for sub in ["epocas", "escenarios", "curadas"]:
		for f in DirAccess.get_files_at("res://data/" + sub):
			if f.ends_with(".json"):
				_calzan(Datos.leer_json("res://data/%s/%s" % [sub, f]), tp, calzan, sub + "/" + f)
	_check(calzan.is_empty(), "%d textos de data/ calzan con una plantilla de sim/: %s" % [calzan.size(), ", ".join(calzan.slice(0, 4))])
	for par in [["3 retrasos", "3 delays"], ["Tarifa al alza: mejor resultado, menos aprobación.", "Fares up: better results, less approval."],
			["Modernización en marcha: lista en 6 semanas.", "Modernization under way: ready in 6 weeks."]]:
		_check(Idioma.t(par[0]) == par[1], "«%s» -> «%s» (esperado «%s»)" % [par[0], Idioma.t(par[0]), par[1]])
	var a := {"prefijos": {"Inaugurar: ": "Inaugurate: "}}
	IdiomaDatos.unir_plantillas(a, {"prefijos": {"Relicitar: ": "Re-tender: "}, "otras": {"x": "y"}})
	_check((a["prefijos"] as Dictionary).size() == 2 and a.has("otras"), "las plantillas de dos capas se suman (%s)" % str(a))
	var en := TextosSim.resumen_entrevista([{"fortaleza": "Solid technical skills", "riesgo": ""}, {"fortaleza": "", "riesgo": "Clashes with PRV, which holds that ministry's quota"}])
	_check(en == "Solid technical skills, but clashes with PRV, which holds that ministry's quota", "resumen en inglés con la sigla intacta: «%s»" % en)
	var es := EntrevistasGabinete.resumen([{"fortaleza": "", "riesgo": "Choca con Renovación Popular, que tiene la cuota"}, {"fortaleza": "Técnica sólida", "riesgo": ""}])
	_check(es == "Técnica sólida, pero choca con Renovación Popular, que tiene la cuota", "resumen en español con el nombre propio intacto: «%s»" % es)
	_check(Idioma.en_contexto("Técnico", "tono_cadena") == "Technical", "«Técnico» como tono de la cadena: «%s»" % Idioma.en_contexto("Técnico", "tono_cadena"))
	_check(Idioma.t("Técnico") == "Technocrat", "«Técnico» como perfil o rasgo sigue siendo «Technocrat» («%s»)" % Idioma.t("Técnico"))


func _calzan(v: Variant, tp: TraduccionPlantillas, out: Array[String], donde: String) -> void:
	if v is Dictionary:
		for k in v:
			_calzan(v[k], tp, out, donde)
	elif v is Array:
		for x in v:
			_calzan(x, tp, out, donde)
	elif v is String and String(tp._get_message(StringName(v), &"")) != "":
		out.append("%s: «%s»" % [donde, String(v).left(60)])
