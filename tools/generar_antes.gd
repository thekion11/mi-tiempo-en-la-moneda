extends SceneTree
## Escribe data/antes/N.json: lo que cambió en los datos desde la versión N del guardado, para que las partidas de entonces sigan con sus datos
## (sim/datos_antes.gd). Se corre al subir ValidarGuardado.VERSION, y otra vez si después cambian los datos:
##   git worktree add /tmp/v23 <commit de main con la versión 23>
##   godot --headless --path . -s tools/generar_antes.gd -- /tmp/v23/data/ 23

## Fuera del parche: lo que no entra en la simulación de un gobierno (la Carrera lleva sus propias reglas en su guardado).
const FUERA: Array[String] = ["indices_cartas", "fuentes", "escenario_reglas", "carrera_vida", "carrera_liceo", "grafo"]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var hoy := Datos.cargar_todo()
	var antes := Datos.cargar_todo(a[0])
	for d in [hoy, antes]:
		for k in FUERA:
			(d as Dictionary).erase(k)
		for k in Datos.SOLO_PRESENTACION:
			(d["leyes"] as Dictionary).erase(k)
	var p := DatosAntes.diferencia(hoy, antes)
	DirAccess.make_dir_recursive_absolute("res://data/antes")
	var f := FileAccess.open("res://data/antes/%s.json" % a[1], FileAccess.WRITE)
	f.store_string(JSON.stringify({"nota": "Generado por tools/generar_antes.gd: lo que cambió en los datos después de la versión %s del guardado (sim/datos_antes.gd). No editar a mano." % a[1],
		"version": int(a[1]), "parche": p}, " ", true, true) + "\n")
	f.close()
	var queda := DatosAntes.diferencia(DatosAntes.aplicar(hoy, p), antes)
	print("data/antes/%s.json: %s" % [a[1], "deshace todos los cambios" if queda.is_empty() else "QUEDA %s" % [JSON.stringify(queda).left(400)]])
	quit(0 if queda.is_empty() else 1)
