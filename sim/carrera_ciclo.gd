class_name CarreraCiclo
extends RefCounted
## Enlace de la fase 3 del modo «Carrera desde cero» con el semestre de CarreraVida: lo que se cierra al terminar el semestre
## (trabajo y empresa, concurso de la Alta Dirección Pública, firmas y cargo partidario) y lo que se abre al empezar el siguiente
## (gobierno de turno: oferta, respaldo, interpelación y salida; convenio de desempeño; vigencia del cargo partidario), más las
## decisiones pendientes que bloquean avanzar (oferta del gobierno, interpelación).


static func estado_inicial() -> Dictionary:
	## Claves de la fase 3 en `st` de una vida nueva.
	return {"oferta": {}, "interpelacion": "", "concurso": {}, "empleo": {"nivel": 0, "sem": 0}, "empresa": 0, "exp": 0, "ex_regula": {},
		"partido_cargo": "", "partido_cargo_hasta": -1, "militancia_t": 0, "interna_t": -1, "partido_propio": {}, "hitos": {}, "distrito": 0,
		"familia": CarreraFamilia.estado_inicial()}


static func bloqueo(v: CarreraVida) -> String:
	## Decisión de la fase 3 que impide avanzar ("" si no hay).
	if not (v.st["oferta"] as Dictionary).is_empty():
		return "oferta_pendiente"
	if String(v.st["interpelacion"]) != "":
		return "interpelacion_pendiente"
	return ""


static func al_cerrar(v: CarreraVida, foco: String) -> void:
	## Antes de pasar al semestre siguiente.
	CarreraPrivado.al_cerrar(v, foco)
	CarreraAdp.al_cerrar(v)
	CarreraPartido.al_cerrar(v, foco)
	CarreraLiceoPaes.al_cerrar_adulto(v, foco)  # §R24: «Preparar la PAES otra vez» (solo si la vida empezó en el liceo)


static func al_abrir(v: CarreraVida) -> void:
	## Al empezar el semestre nuevo (después de que terminan los cargos vencidos).
	CarreraPartido.al_iniciar_semestre(v)
	CarreraAdp.al_iniciar_semestre(v)
	CarreraGobierno.al_iniciar_semestre(v)


static func focos(v: CarreraVida, base: Dictionary) -> Dictionary:
	## Los focos del semestre: mientras fundas tu partido se suma «juntar firmas» (data › partido_propio › foco); si la vida empezó
	## en el liceo, «Preparar la PAES otra vez» (§R24, CarreraLiceoPaes.focos_adulto).
	base = CarreraLiceoPaes.focos_adulto(v, base)
	if not CarreraPartido.fundando(v):
		return base
	var out := base.duplicate()
	out["firmas"] = v.cat["partido_propio"]["foco"]
	return out
