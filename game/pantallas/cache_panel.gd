class_name CachePanel
extends RefCounted
## Mejora #236 de docs/MEJORAS_PRUEBA_03DIC.md: PantallaDia._abrir_panel liberaba y rehacía el panel entero en cada apertura,
## aunque nada hubiera cambiado (volver a tocar la misma pestaña, ir al mapa y volver). Ahora el panel armado lleva una
## huella barata de todo lo que lo define y, si al reabrirlo la huella es la misma, se reutiliza tal cual.
##
## La huella junta: qué panel y con qué opciones se abrió (vista de Nación, región elegida, carta tocada, pestaña de Gabinete),
## el formato de la pantalla y los ajustes que cambian el dibujo (letra, colores, entrada gradual), y el estado del motor que
## cualquier acción mueve: entradas del guardado, registro de acciones, semana, día, etapa, movimientos, mano e indicadores.
## Toda acción del jugador queda en `entradas` (guardado por eventos), así que tras cualquier acción el panel se rehace igual que antes.
##
## Al ir al Mapa el panel no se libera: queda oculto (lo que tiene _process se detiene solo) por si se vuelve a él. El Comité
## no se guarda así (su vista 3D es pesada); se libera como siempre.

const META := "huella_panel"
const GUARDAR_OCULTO := ["congreso", "gabinete", "nacion"]


static func huella(d: PantallaDia, cual: String) -> int:
	var e := d.motor.estado
	var sel := String(e.mano[d._sel].get("id", "")) if d._mano_tocada and d._sel < e.mano.size() else ""
	return [cual, int(d.get_meta("vista_nacion", 0)), d._region, sel, PanelGestion.pestana if cual == "gabinete" else "",
			Disposicion.activa(), d.get_viewport_rect().size, Ajustes.escala_texto(), Ajustes.dislexia, Ajustes.daltonico, Ajustes.mostrar_todo, Ajustes.modo_simple,
			e.entradas.size(), e.registro_acciones.size(), e.turno_actual, e.dia_actual, e.etapa, e.ciclo, e.pa_actual, e.mano.size(),
			e.indicadores.hash(), e.semilla].hash()


static func _vigente(d: PantallaDia) -> Control:
	## El único panel armado que sigue en la zona (o null).
	var vivos := d._zona_panel.get_children().filter(func(h: Node) -> bool: return not h.is_queued_for_deletion())
	return vivos[0] if vivos.size() == 1 and (vivos[0] as Node).has_meta(META) else null


static func reusar(d: PantallaDia, cual: String) -> bool:
	## true si el panel que hay sirve tal cual: para el Mapa, si se puede dejar oculto; para otro panel, si su huella es igual.
	## Con false, quien llama libera la zona y arma el panel de nuevo.
	var p := _vigente(d)
	if p == null:
		return false
	if cual == "mapa":
		if not GUARDAR_OCULTO.has(String(p.get_meta("panel", ""))):
			return false
		# oculto: lo que tiene _process se detiene solo (ProcesoVisible, #228); no se pausa el nodo, porque un tween de entrada
		# pausado a la mitad quedaría sin terminar (tests/test_animaciones_completas.gd)
		return true
	if String(p.get_meta("panel", "")) != cual or int(p.get_meta(META)) != huella(d, cual):
		return false
	p.modulate.a = 1.0  # por si quedó a medio fundir al irse: la entrada vuelve a partir entera
	p.scale = Vector2.ONE
	Movimiento.aparecer(p)
	return true


static func marcar(d: PantallaDia, cual: String, panel: Control) -> void:
	## El panel recién armado: su nombre y su huella.
	panel.set_meta("panel", cual)
	panel.set_meta(META, huella(d, cual))
