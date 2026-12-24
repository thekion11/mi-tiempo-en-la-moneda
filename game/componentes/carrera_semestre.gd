class_name CarreraSemestre
extends RefCounted
## Lo que cambió desde que cerraste el último semestre en el modo «Carrera desde cero»: foto de los indicadores justo antes de avanzar y los
## hechos de tu historia que llegaron después. Al abrir un guardado (o si la vida avanzó por otro lado) la foto se recupera reproduciendo
## las entradas hasta antes del último semestre: el cambio que se muestra es siempre el del motor. Solo lee la simulación.

const CLAVES := ["reputacion", "red", "bienestar", "apoyo_partido", "gestion", "ahorros", "deuda"]
const DE_CARGO := {"gestion": "cargo", "apoyo_partido": "partido"}  # si cambiaste de cargo o de partido parten de cero: no es una caída

var _vida: CarreraVida
var _t := -1
var _foto: Dictionary = {}
var _recien := false


static func foto(v: CarreraVida) -> Dictionary:
	var f := {"n": (v.st["historia"] as Array).size(), "cargo": String(v.st["cargo"]), "partido": String(v.st["partido"])}
	for k in CLAVES:
		f[k] = float(v.st[k])
	return f


func fijar(v: CarreraVida, antes: Dictionary) -> void:
	## Se acaba de cerrar un semestre: `antes` es la foto tomada antes de avanzar.
	_vida = v
	_t = int(v.st["t"])
	_foto = antes
	_recien = true


func recien(v: CarreraVida) -> bool:
	## Verdadero una sola vez, justo después de cerrar un semestre.
	var r := _recien and _vida == v
	_recien = false
	return r


func cambio(v: CarreraVida, clave: String) -> float:
	## Cuánto cambió el indicador desde antes de cerrar el último semestre (0 en el primero o si partió de cero con otro cargo o partido).
	_asegurar(v)
	if _foto.is_empty() or (DE_CARGO.has(clave) and String(_foto[DE_CARGO[clave]]) != String(v.st[DE_CARGO[clave]])):
		return 0.0
	return float(v.st[clave]) - float(_foto[clave])


func previo(v: CarreraVida, clave: String) -> float:
	return float(v.st[clave]) - cambio(v, clave)


func hechos(v: CarreraVida) -> Array:
	## Entradas de la historia desde que cerraste el último semestre, de la más nueva a la más antigua.
	_asegurar(v)
	if _foto.is_empty():
		return []
	var h: Array = (v.st["historia"] as Array).slice(int(_foto["n"]))
	h.reverse()
	return h


func _asegurar(v: CarreraVida) -> void:
	if _vida == v and _t == int(v.st["t"]):
		return
	fijar(v, _recuperar(v))
	_recien = false


static func _recuperar(v: CarreraVida) -> Dictionary:
	for i in range(v.entradas.size() - 1, -1, -1):
		if String(v.entradas[i]["tipo"]) != "v_semestre":
			continue
		var g := v.exportar("")
		g["entradas"] = v.entradas.slice(0, i)
		var fichas: Array = v.partidos.map(func(id: String) -> Variant: return v.info_partidos.get(id, id))
		var antes := CarreraGuardado.reproducir(v.cat, fichas, g)
		return foto(antes) if antes != null and int(antes.st["t"]) == int(v.st["t"]) - 1 else {}
	return {}
