extends SceneTree
## Estilo visual parejo (punto 6 de los cambios para postular al Fondo Audiovisual, docs/ESTILO_VISUAL.md): las piezas comunes no
## vuelven a escribirse a mano. Revisa el código de game/: el panel hundido sale de FilasUI.HONDO, las capas completas usan el fondo
## océano, los títulos de capa usan FilasUI.TAM_TITULO_PANTALLA y lo que sube o baja en las pantallas nuevas pasa por Tema.bien()/mal().

const NUEVOS := ["componentes/seccion_bancadas.gd", "componentes/seccion_plebiscito.gd", "componentes/sala_crisis_ui.gd",
	"componentes/reloj_crisis.gd", "componentes/tarjeta_tendencia.gd", "componentes/panel_exterior.gd", "pantallas/pantalla_desafio.gd",
	"componentes/ranking_desafio.gd", "componentes/reporte_fallo.gd", "componentes/imagen_final.gd", "componentes/pantalla_reparto.gd",
	"componentes/panel_encuestas.gd", "componentes/jefes_estado_ui.gd", "componentes/charla_dialogo.gd"]
const CON_TITULO := ["pantallas/pantalla_desafio.gd", "pantallas/pantalla_ajustes.gd", "componentes/galeria_finales.gd",
	"componentes/pantalla_reparto.gd", "pantallas/hojas_gestion.gd", "pantallas/pantalla_empresas.gd", "pantallas/pantalla_informe.gd"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _archivos(dir: String) -> Array[String]:
	var res: Array[String] = []
	for sub in DirAccess.get_directories_at(dir):
		res.append_array(_archivos(dir + "/" + sub))
	for a in DirAccess.get_files_at(dir):
		if a.ends_with(".gd"):
			res.append(dir + "/" + a)
	return res


func _correr() -> void:
	var vistos := 0
	for ruta in _archivos("res://game"):
		var s := FileAccess.get_file_as_string(ruta)
		vistos += 1
		if not ruta.ends_with("/tema.gd") and not ruta.ends_with("/filas_ui.gd"):
			_check(not s.contains("Color(\"#0F3150\")"), "%s escribe a mano el panel hundido: usa FilasUI.HONDO" % ruta)
		_check(not s.contains(".color = Color(0.03, 0.09, 0.15, 1.0)"), "%s pinta un fondo opaco casi océano escrito a mano: usa Tema.OCEANO" % ruta)
	for r in NUEVOS:
		var s := FileAccess.get_file_as_string("res://game/" + r)
		_check(s != "", "existe game/%s" % r)
		_check(not RegEx.create_from_string("Tema\\.(SUBE|BAJA)\\b").search(s), "game/%s: lo que sube o baja va con Tema.bien()/Tema.mal() (daltonismo)" % r)
	for r in CON_TITULO:
		_check(FileAccess.get_file_as_string("res://game/" + r).contains("FilasUI.TAM_TITULO_PANTALLA"), "game/%s: el título de la capa usa FilasUI.TAM_TITULO_PANTALLA" % r)
	_check(FilasUI.HONDO.is_equal_approx(Color("#0F3150")) and FilasUI.TAM_TITULO_PANTALLA == 22, "tokens comunes con su valor")
	_check(vistos > 150, "revisa todo game/ (%d archivos)" % vistos)
	Ajustes.daltonico = true
	_check(PanelExterior.color_nivel("calma") == Tema.bien() and PanelExterior.color_nivel("tension") == Tema.mal(), "la tensión exterior sigue el modo daltónico")
	Ajustes.daltonico = false
	_check(PanelExterior.color_nivel("calma") == Tema.SUBE and PanelExterior.color_nivel("crisis") == Tema.ROJO, "colores de nivel sin daltonismo")
	if _fallos == 0:
		print("ESTILO PAREJO OK (%d archivos)" % vistos)
	quit(1 if _fallos > 0 else 0)
