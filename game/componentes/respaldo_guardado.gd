class_name RespaldoGuardado
extends RefCounted
## Opción manual «Restaurar respaldo» del menú (§FB, docs/MEJORAS_PRUEBA_03DIC.md #244). GuardadoPartida deja el último guardado bueno en
## guardado.bak; Main.continuar_guardado ya lo recupera solo. Aquí el menú lo ofrece a la vista cuando el guardado existe pero está dañado
## (no se lee, no es de esta versión de los datos o le falta la semilla o el historial) y el respaldo sí sirve. Restaurar deja el dañado
## aparte (user://guardado_descartado.json, como Main) y copia el respaldo en su lugar; luego el menú sigue con «Continuar».

const DESCARTADO := "user://guardado_descartado.json"


static func _leer(ruta: String) -> Variant:
	## JSON del archivo, o null si no se lee (sin dejar errores en el registro del motor).
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(ruta)) == OK else null


static func principal_sano(ruta: String, huella: String) -> bool:
	## Revisión barata del guardado principal (se hace cada vez que se arma el menú): JSON legible, de estos datos, con semilla e historial.
	var g: Variant = _leer(ruta)
	return g is Dictionary and g.has("semilla") and g.has("entradas") and str(g.get("huella_datos", "")) == huella


static func respaldo_sirve(respaldo: String, huella: String) -> bool:
	## El respaldo se valida entero (igual que Main._guardado_ok): solo se lee cuando el principal ya está dañado.
	var b: Variant = _leer(respaldo)
	return b is Dictionary and b.has("semilla") and b.has("entradas") and str(b.get("huella_datos", "")) == huella and ValidarGuardado.guardado_valido(b)


static func ofrecer(ruta: String, respaldo: String, huella: String) -> Dictionary:
	## {ruta, respaldo} si conviene ofrecer «Restaurar respaldo»; {} si el guardado está sano, falta alguno de los dos o el respaldo no sirve.
	if not FileAccess.file_exists(ruta) or not FileAccess.file_exists(respaldo) or principal_sano(ruta, huella) or not respaldo_sirve(respaldo, huella):
		return {}
	return {"ruta": ruta, "respaldo": respaldo}


static func restaurar(ofrecido: Dictionary) -> bool:
	## Aparta el guardado dañado y copia el respaldo en su lugar. true si el guardado quedó restaurado.
	var ruta := String(ofrecido.get("ruta", ""))
	var respaldo := String(ofrecido.get("respaldo", ""))
	if ruta == "" or not FileAccess.file_exists(respaldo):
		return false
	if FileAccess.file_exists(ruta):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(ruta), ProjectSettings.globalize_path(DESCARTADO))
	var e := DirAccess.copy_absolute(ProjectSettings.globalize_path(respaldo), ProjectSettings.globalize_path(ruta))
	if e != OK:
		push_warning("Respaldo: no se pudo copiar %s a %s (error %d)" % [respaldo, ruta, e])
	return e == OK
