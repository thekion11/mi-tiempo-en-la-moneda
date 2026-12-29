class_name PresentarLinea
extends RefCounted
## El paso entre trazar una línea y aprobarla: las decisiones que pide ese trazado, de a una y como cartas. Cada elección cambia el estudio de
## verdad y se puede deshacer con «volver»; las cartas elegidas se juntan arriba del mapa. Al terminar queda la carta final.

var pasos: Array = []
var paso := 0
var mazo: Array = []  # las cartas ya elegidas, en orden
var _antes: Array = []  # [dec, ritmo, si puso una estación] antes de cada elección
var _p: WeakRef


func _init(p: PantallaLinea) -> void:
	_p = weakref(p)


func empezar() -> void:
	var p: PantallaLinea = _p.get_ref()
	limpiar()
	pasos = DecisionesLinea.que_tocan(p.l, p.estudio, p.motor.estado.lineas_jugador.size())
	pasos.append(CartasDeLinea.decision_ritmo(p.l))
	mostrar()


func limpiar() -> void:
	## Vuelve todo a como estaba al trazar, con la estación que pidió la alcaldía incluida.
	while not _antes.is_empty():
		_deshacer()
	pasos = []
	paso = 0
	mazo = []
	var p: PantallaLinea = _p.get_ref()
	p.dec = {}
	p.ritmo = "normal"
	p.mapa.resalte = {}


func mostrar() -> void:
	## La decisión que viene, con el mapa en el lugar de que habla; sin más decisiones, la carta final.
	var p: PantallaLinea = _p.get_ref()
	if paso >= pasos.size():
		p.carta_final()
		return
	var x: Dictionary = pasos[paso]["datos"]
	if x.has("costo"):
		x["costo"] = p.estudio["costo"]  # lo que ya se decidió también se paga
	p.mapa.resalte = {"p": x["p"], "quita": false} if x.has("p") else {}
	p.mesa.mano.pintar([], "")
	p._pintar()
	p.mapa.encuadrar(PackedVector2Array([x["p"]]) if x.has("p") else p.estudio["pts"])


func _carta(o: Dictionary) -> Dictionary:
	var p: PantallaLinea = _p.get_ref()
	var a := p.l.estudiar(con(String(o["id"])))
	return CartasDeLinea.opcion(p.l, pasos[paso], o, p.estudio, a if not a.is_empty() else p.estudio)


func mesa(sel: String) -> Dictionary:
	## Lo que va en la mesa (MesaLinea.mostrar) con esta decisión.
	var d: Dictionary = pasos[paso]
	var frase := CartasDeLinea.texto_decision(d, String(d["texto"]))
	var cartas: Array = []
	for o in d["opciones"]:
		cartas.append(_carta(o))
		if String(o["id"]) == sel:
			frase = CartasDeLinea.texto_decision(d, String(o["nota"]))
	return {"paso": Idioma.t("DECISIÓN %d DE %d") % [paso + 1, pasos.size()], "titulo": CartasDeLinea.texto_decision(d, String(d["titulo"])), "frase": frase, "cartas": cartas, "sel": sel,
			"grande": true, "boton": Idioma.t("Elegir esta") if sel != "" else Idioma.t("Elige una carta"), "activo": sel != ""}


func con(opcion: String) -> Dictionary:
	## El plan en pantalla con esa opción de la decisión que toca.
	var p: PantallaLinea = _p.get_ref()
	var d: Dictionary = pasos[paso]
	var pl := p.plan()
	if String(d["id"]) == "ritmo":
		pl["ritmo"] = opcion
		return pl
	pl["dec"] = p.dec.merged({d["id"]: opcion}, true)
	for o in d["opciones"]:
		if String(o["id"]) == opcion and bool(o.get("agrega", false)):
			var est: PackedVector2Array = pl["est"]
			est.insert(int(d["datos"]["tramo"]) + (1 if p.linea == "" else 0), d["datos"]["p"])
			pl["est"] = est
	return pl


func decidir(opcion: String) -> void:
	var p: PantallaLinea = _p.get_ref()
	var pl := con(opcion)
	for o in pasos[paso]["opciones"]:
		if String(o["id"]) == opcion:
			mazo.append(_carta(o).merged({"fichas": []}, true))
	var agrega: bool = pl["est"] != p.mapa.est
	_antes.append([p.dec, p.ritmo, agrega])
	p.dec = pl["dec"]
	p.ritmo = pl["ritmo"]
	if agrega:
		p.mapa.aplicar(pl["est"])
	else:
		p.analizar()
	paso += 1
	mostrar()


func atras() -> bool:
	## A la decisión anterior; false si ya era la primera.
	if _antes.is_empty():
		return false
	_deshacer()
	mazo.pop_back()
	paso -= 1
	mostrar()
	return true


func _deshacer() -> void:
	var p: PantallaLinea = _p.get_ref()
	var x: Array = _antes.pop_back()
	p.dec = x[0]
	p.ritmo = x[1]
	if bool(x[2]):
		p.mapa.deshacer()
		p.mapa.olvidar()
	else:
		p.analizar()


func decididas() -> Array:
	## Lo que se decidió distinto de lo de siempre, en pocas palabras, para la carta final.
	var p: PantallaLinea = _p.get_ref()
	var res: Array = []
	for d in DecisionesLinea.lista(p.l):
		if p.dec.has(d["id"]):
			var o := DecisionesLinea.opcion(p.l, p.dec, String(d["id"]))
			if o != d["opciones"][0]:
				res.append(Idioma.t(String(o["corto"])) + (" · " + CartasDeLinea.cuotas(p.l, p.estudio, o) if o.get("luego", {}).get("clave", "") == "cuota" else ""))
	if p.ritmo != "normal":
		res.append(Idioma.t("Ritmo rápido"))
	return res
