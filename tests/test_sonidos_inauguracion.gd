extends SceneTree
## Ítem 50 (semana del 29-dic-2026): las inauguraciones tienen sonidos propios. La escuela toca su campanilla; las familias de trenes y
## buses suenan al llegar cuando cae la cinta. Comprueba que cada familia nombrada existe, que cada sonido está registrado en Feedback y
## que su .wav existe, es corto (menos de 4 s) y no está vacío.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var ids := FamiliaObra.ids()
	for fid in Inauguracion.LLEGADA:
		_check(fid in ids, "familia inexistente en LLEGADA: %s" % fid)
	for n in ["campanilla", "tren", "bus"]:
		_check(n in Feedback.SONIDOS, "sonido sin registrar: %s" % n)
		var ruta := "res://game/audio/%s.wav" % n
		_check(ResourceLoader.exists(ruta), "falta %s" % ruta)
		var w := load(ruta) as AudioStreamWAV
		_check(w != null and w.get_length() > 0.5 and w.get_length() < 4.0, "largo raro: %s" % n)
	_check(Inauguracion.LLEGADA.get("metro_subterraneo") == "tren", "el Metro debe sonar a tren")
	_check(Inauguracion.LLEGADA.get("corredor_buses") == "bus", "el corredor debe sonar a bus")
	print("test_sonidos_inauguracion: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
