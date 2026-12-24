class_name Desbloqueos
extends RefCounted
## Tutorial progresivo (dueño, 8-dic-2026, docs/DECISIONES.md §DV): en una partida nueva las pestañas y vistas avanzadas
## aparecen por semana, con un aviso breve «Nuevo: …». Solo presentación: no toca el motor, el guardado ni la huella.
## Las semanas salen de data/leyes.json › tutorial_progresivo (clave excluida de la huella, sim/datos.gd).
## Se muestra todo si el jugador lo pide en Opciones («Mostrar todo desde el inicio»), en partidas cargadas que no
## empezaron con esta función (su semilla no es la registrada) y en partidas creadas sin pasar por el menú (pruebas).

const PREF := "progresivo"  # en user://preferencias.json (Tutorial.ruta): {"semilla": int, "vistos": [claves anunciadas]}
const PISTA := "¿Prefieres verlo todo ya? Toca «Mostrar todo» en Gabinete."  # dueño, 8-dic-2026 (§DW): «poder sacarlo con un boton»
const SIMPLES := ["mundo", "empresas", "ciencia", "fondos", "instituciones"]  # §EG (dueño, 8-dic-2026, «3 a»): «Modo simple» las oculta siempre
const TEXTOS := {
	"equipo": ["Equipo", "En Gabinete › Equipo contratas asesores que suman movimientos cada semana."],
	"redes": ["Redes", "El botón Redes, sobre el mapa, abre el muro de la semana: lo que se comenta de tu gobierno y de tus rivales."],
	"coalicion": ["Coalición", "En Gabinete › Coalición negocias con los partidos aliados: sus cuotas y su apoyo en el Congreso."],
	"continente": ["Continente", "En Mapa › Continente ves tu relación con los países vecinos y tus gestiones exteriores."],
	"mundo": ["Mundo", "En Mapa › Mundo haces visitas de Estado y postulas a organismos internacionales."],
	"fondos": ["Hacienda", "En Gabinete › Hacienda subes o bajas impuestos y repartes presupuesto extra a los ministerios."],
	"nombramientos": ["Nombramientos", "En Gabinete › Nombramientos eliges a los altos directivos públicos: cada uno mejora un área."],
	"empresas": ["Empresas del Estado", "En Gabinete › Hacienda, el botón Empresas del Estado muestra cómo rinden Codelco, ENAP y las demás."],
	"ciencia": ["Ciencia", "En Gabinete › Ciencia investigas tecnologías que dan cartas permanentes."],
	"ruta": ["Hoja de ruta", "En Gabinete › Hoja de ruta eliges qué tipo de gobierno quieres ser: metas que toman semanas y cambian las reglas."],
}
const PESTANA := {"redes": "Mapa"}  # textos que no empiezan con «En <pestaña> ›» (R12: el botón Redes vive sobre el mapa)


static func _semanas(motor: MotorTurno) -> Dictionary:
	## {"campana": {clave: semana}, "gobierno": {clave: semana}}: la semana se cuenta dentro de cada etapa.
	var cfg: Variant = motor.catalogo_leyes.get("tutorial_progresivo", {})
	return (cfg as Dictionary).get("semanas", {}) if cfg is Dictionary else {}


static func _vistos() -> Array:
	var p: Variant = Tutorial.prefs().get(PREF, {})
	return (p as Dictionary).get("vistos", []) if p is Dictionary else []


static func activo(motor: MotorTurno) -> bool:
	## La entrada gradual corre solo en la partida que empezó con ella y si el jugador no pidió verlo todo.
	if motor == null or Ajustes.leer("mostrar_todo") or _semanas(motor).is_empty():
		return false
	var p: Variant = Tutorial.prefs().get(PREF, {})
	return p is Dictionary and int((p as Dictionary).get("semilla", -1)) == motor.estado.semilla


static func visible(motor: MotorTurno, clave: String) -> bool:
	## ¿Se muestra ya esta pestaña o vista? Lo ya anunciado queda a la vista (también en la campaña siguiente de la carrera);
	## lo de campaña se ve al gobernar; lo de gobierno espera su semana de gobierno. Claves sin semana se ven siempre.
	## «Modo simple» (§EG) oculta los paneles avanzados de SIMPLES siempre, también fuera del tutorial progresivo.
	if Ajustes.leer("modo_simple") and SIMPLES.has(clave):
		return false
	if motor != null and EscenarioCascara.oculto(motor.estado.partido.get("escenario"), clave):
		return false  # R2-epocas_cascara: sistema de hoy que no existía en la época del escenario (Mundo antes de 1945, Comité antes de 1968…)
	if not activo(motor) or _vistos().has(clave):
		return true
	var sem := _semanas(motor)
	var camp: Dictionary = sem.get("campana", {})
	var gob: Dictionary = sem.get("gobierno", {})
	var etapa := motor.estado.etapa
	var turno := motor.estado.turno_actual
	if etapa == "previa" and (camp.has(clave) or gob.has(clave)):
		return false  # etapa previa (§DZ): antes de la campaña, nada avanzado aún
	if camp.has(clave):
		return etapa != "campana" or turno >= int(camp[clave])
	if gob.has(clave):
		return etapa != "campana" and (etapa != "gobierno" or turno >= int(gob[clave]))
	return true


static func nueva_partida(semilla: int) -> void:
	## Partida nueva desde el menú: registra su semilla y borra los avisos ya vistos.
	var d := Tutorial.prefs()
	d[PREF] = {"semilla": semilla, "vistos": []}
	Tutorial.escribir(d)


static func pendientes(motor: MotorTurno) -> Array[String]:
	## Claves recién desbloqueadas cuyo aviso «Nuevo» aún no se mostró (en el orden de TEXTOS).
	var fuera: Array[String] = []
	if not activo(motor):
		return fuera
	var vistos := _vistos()
	for k in TEXTOS.keys():
		if not vistos.has(k) and visible(motor, String(k)):
			fuera.append(String(k))
	return fuera


static func texto_aviso(claves: Array[String]) -> String:
	## Un solo aviso por semana: «Nuevo: Redes. …» o, si llegan varias, la explicación de la primera y dónde está cada una
	## de las demás («También: Equipo, en Gabinete.»), para que el jugador nuevo sepa qué pestaña tocar.
	if claves.is_empty():
		return ""
	var nombres: Array[String] = []
	for k in claves:
		nombres.append(String(TEXTOS[k][0]))
	var otras: Array[String] = []
	for k in claves.slice(1):
		otras.append(Idioma.t("%s, en %s") % [String(TEXTOS[k][0]), donde(k)])
	var tambien := (Idioma.t(" También: %s.") % "; ".join(otras)) if not otras.is_empty() else ""
	return Idioma.t("Nuevo: %s. %s%s %s") % [", ".join(nombres), String(TEXTOS[claves[0]][1]), tambien, PISTA]


static func donde(clave: String) -> String:
	## Pestaña donde vive lo desbloqueado («Mapa», «Gabinete»), leída del propio texto «En Mapa › …» (o de PESTANA si el texto no la nombra así).
	if PESTANA.has(clave):
		return String(PESTANA[clave])
	var t := String(TEXTOS[clave][1])
	return t.substr(3, t.find(" ›") - 3) if t.begins_with("En ") and t.find(" ›") > 3 else ""


static func anunciar(motor: MotorTurno, avisar: Callable) -> void:
	## Muestra el aviso de lo desbloqueado esta semana y lo marca como visto.
	var nuevas := pendientes(motor)
	if nuevas.is_empty():
		return
	var d := Tutorial.prefs()
	var vistos := _vistos()
	vistos.append_array(nuevas)
	d[PREF]["vistos"] = vistos
	Tutorial.escribir(d)
	avisar.call(texto_aviso(nuevas))


static func quedan_ocultas(motor: MotorTurno) -> bool:
	## ¿Hay pestañas o vistas que la entrada gradual aún esconde? Si sí, Gabinete muestra el botón «Mostrar todo».
	if not activo(motor):
		return false
	for k in TEXTOS.keys():
		if not visible(motor, String(k)) and not (Ajustes.leer("modo_simple") and SIMPLES.has(k)):
			return true
	return false


static func apagar() -> void:
	## Botón «Mostrar todo» (§DW): apaga la entrada gradual al instante, igual que Opciones › «Mostrar todo desde el inicio».
	Ajustes.poner("mostrar_todo", true)
	Ajustes.guardar()
