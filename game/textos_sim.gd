class_name TextosSim
extends RefCounted
## Frases que sim/ arma en español con nombres y cifras adentro y que llegan a la pantalla tal cual: motivos de «¿Por qué pasó esto?»
## («tu decisión en «%s»»), avisos de los asesores, la cola y las decisiones de las empresas del Estado, los «no» de las facultades y
## del presupuesto extra a los ministerios, las fichas de los personajes. sim/ sigue puro y en español (el estado, el guardado y la
## huella no cambian con el idioma): aquí cada plantilla, con su traducción de game/i18n/en.po, se suma a TraduccionPlantillas, que
## reconoce la frase llena, traduce lo que va en cada marca y llena la plantilla del idioma. Una marca %d solo calza con una cifra
## (pasa tal cual); tests/test_ingles_sim.gd comprueba que ninguna plantilla de aquí calce con un texto de data/. Lo mide tools/i18n_cobertura.py (frases de sim/ en pantalla): una frase de sim/ con marcas solo se traduce si su
## plantilla está aquí (o en ErroresEscenario o FrasesSim) y en en.po. Si sim/ cambia una de estas frases, hay que cambiarla aquí y en
## en.po (tests/test_ingles_sim.gd juega en inglés y las revisa).

const PLANTILLAS: Array[String] = [
	# motivos de «¿Por qué pasó esto?» que llevan un nombre (sim/ fx.causa_en_curso y sumar_ind)
	"tu decisión sobre %s", "tu decisión en el choque de %s y %s", "%s se pasa a la oposición", "el debate sobre «%s»", "acuerdo con %s",
	"facultad: %s", "promesa «%s»", "carta «%s»", "%s exige sus cargos", "tu decisión en «%s»", "movilización de %s",
	"tu respuesta a la movilización de %s", "la oposición: %s", "Pretensión de %s", "Escándalo en el partido: %s",
	"tu decisión en la sala de crisis (%s)", "tu respuesta a %s",
	# arcos de los personajes (sim/arcos_personajes.gd arma «%s de %s» con el nombre del arco en español: una plantilla por arco)
	"la renuncia de %s", "el escándalo de %s", "la filtración de %s", "la reconciliación de %s", "el ascenso de %s",
	# avisos de los asesores (sim/avisos_asesores.gd)
	"%s lleva %s y va en la fase %d de 5. Acelérala con un movimiento interno («Acelerar»).", "%d retrasos",
	"%s sigue en %s por %d días más. Si lo necesitas antes, súbele la urgencia en la pestaña «Congreso».",
	"Te quedan %d nombramientos directos de jefes de servicio y %d semanas para usarlos. Hazlo en «Gabinete» › «Nombramientos».",
	# empresas del Estado: cola, decisiones y ley de propiedad (sim/cola_empresas.gd, motor_empresas.gd, empresas_propiedad.gd)
	"En cola: %s (%d en espera).", "%s: se descartó «%s», esperó más de %d semanas sin poder hacerse.", "retiro de utilidades al %s %%",
	"Retiro de utilidades fijado en %s %%.", "Modernización en marcha: lista en %d semanas.",
	"Dotación %s. Los sindicatos van a huelga.", "Dotación %s.",  # la larga antes: la corta también la calzaría
	"Nuevo gerente general: %s.", "Ley aprobada: nace %s con modelo «%s».",
	"Privatización %s: entra la venta a la caja y se pierde su flujo.", "Nuevo modelo de gestión: %s.", "%s ya existía: la ley la capitaliza.",
	"Nace %s por ley.",
	# elecciones en los países vecinos (sim/elecciones_vecinas.gd)
	"%s: gana un gobierno %s a Chile", "Tras %s, la relación con %s %s %d puntos. %s",
	# trazado propio de una línea (sim/grafo_trazado.gd)
	"El costo (US$%d M) supera la capacidad fiscal (US$%d M): propongo una versión que alcance a pagarse, el %d %% de la obra.",
	"%d expropiaciones casi aseguran judicialización: puedo bajar el riesgo si aceptas ceder plazo o mover una estación.",
	"El trazado cruza el río %d vez(veces): encarece la obra y alarga el plazo.",
	# ficha de un personaje, alcaldes y la consola de trucos (sim/lineas_personajes.gd, fichas_personajes.gd, motor_trucos.gd)
	"Lealtad %d · Ambición %d · Competencia %d · Rasgo: %s · %s", "Alcaldía de %s", "Satisfacción %s", "Capacidad %s",
	# lo que se agrega a la descripción de un evento (sim/motor_eventos.gd)
	"%s Con tu bancada y tus aliados, tu postura prospera con un %d %% de probabilidad.",
	"%s Cuenta regresiva: %d semanas para resolverla antes de que escale. Si la resuelves esta semana, rinde más.",
	"%s Ventana de oportunidad: %d semanas.",
	# los «no» de las facultades y del presupuesto extra (sim/motor_balas.gd, motor_presupuesto.gd) y la agenda (registro_leyes.gd)
	"En el año %d se habilita el resto de la reserva.", "Podrás usar otra en %d semanas.", "Te faltan %d puntos de capital político.",
	"Recupera capital (cumple promesas, negocia) hasta tener al menos %d.", "Te faltan %d puntos de capital: no alcanza para la versión completa.",
	"Puedes usar una versión reducida al %d %% de sus efectos.", "Podrás darle otro en %d semanas.",
	"Ya hay %d ministerios con presupuesto extra: más sería descontrol.", "Solo puedes priorizar hasta %d proyectos de ese sector.",
	"La regla fiscal limita los extras a %d puntos de fiscal por año y ya llevas %d.", "Con un nivel «%s» sí alcanza.",
	"Las arcas no resisten: el fiscal quedaría bajo %d.", "Te faltan %d puntos de capital político para negociar el extra.",
	"Ley N° %s (ficticio)", "Puedes volver a presentarla en %d %s",
]


static func agregar_a(huecos: TraduccionPlantillas, idioma: String) -> void:
	## Suma las plantillas, con su traducción de en.po, a las de los datos (IdiomaDatos.cargar; antes que las de data/, que son más
	## generales). Sin catálogo del idioma, nada.
	var po := TranslationServer.get_translation_object(idioma)
	if po == null:
		return
	for es in PLANTILLAS:
		var en := String(po.get_message(es))
		if en != "":
			huecos.agregar(_marcas(es), _marcas(en))


static func _marcas(t: String) -> String:
	## Como lo escribe sim/ al llenarla: «%%» es un «%». «%d» queda: TraduccionPlantillas lo toma como una marca que solo calza con
	## una cifra (una plantilla corta como «%d retrasos» no calza con una frase de los datos que termine en «retrasos»).
	return t.replace("%%", "%")


static func resumen_entrevista(respuestas: Array) -> String:
	## EntrevistasGabinete.resumen en el idioma: las piezas ya vienen en inglés (banco de líneas traducido), solo cambian las uniones.
	if not Idioma.ingles():
		return EntrevistasGabinete.resumen(respuestas)
	var f: Array[String] = []
	var r: Array[String] = []
	for x in respuestas:
		if String(x["fortaleza"]) != "":
			f.append(EntrevistasGabinete.minuscula_inicial(String(x["fortaleza"])))  # siglas y nombres propios quedan como vienen
		if String(x["riesgo"]) != "":
			r.append(EntrevistasGabinete.minuscula_inicial(String(x["riesgo"])))
	var s := ", ".join(f)
	if not r.is_empty():
		s = ("%s, but %s" % [s, " and ".join(r)]) if s != "" else " and ".join(r)  # i18n: no (ya en inglés)
	return s.left(1).to_upper() + s.substr(1)
