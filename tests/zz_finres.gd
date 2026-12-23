extends SceneTree
## Uso: godot --headless --path REPO -s finres.gd -- politica dificultad n semilla0 → una línea JSON por partida con el resumen.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var datos := Datos.cargar_todo()
	for i in range(int(a[2])):
		var m := Bots.partida_completa(datos, int(a[3]) + i, String(a[0]), String(a[1]))
		var r := Desenlaces.resumen(m)
		var x := {}
		for k in r:
			if r[k] is float or r[k] is int or r[k] is String:
				x[k] = r[k]
		x["cartas_ejecutadas"] = (r.get("cartas_ejecutadas", {}) as Dictionary).keys()
		x["elegido"] = Desenlaces.elegir(r, m.catalogo_leyes)
		x["pol"] = String(a[0])
		print("RES ", JSON.stringify(x))
		m.cerrar()
	quit()
