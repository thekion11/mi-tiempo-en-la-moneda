class_name FinEpoca
extends RefCounted
## Pantalla final de un gobierno de época (repaso 2 del 28-dic-2026, G-G2 y G-G3; tests/test_fin_epoca.gd):
## - En las épocas no hay campaña, así que no hay promesas: «Un presidente intrascendente» («no prometiste nada») no corre y el final se
##   elige entre los demás (Desenlaces.elegir), como en el modo historia.
## - Antes de `leyes.json › desenlaces › epoca_hoy_desde` (1990: desde Aylwin rigen el art. 25 de 1980 reformado, la segunda vuelta, la
##   Fiscalía Nacional de 1999 y el Senado de hoy) la pantalla no habla del Chile de hoy: sin nota del art. 25 ni sucesión presidencial,
##   sin «romper con tu sector» (ni su costo de cohesión, SucesionCarrera.rompe), sin los destinos del elenco de hoy («Qué fue de ellos») ni
##   obras, líneas de Metro o empresas con nombre de hoy en el relato; tampoco «Líneas de Metro que creaste» ni aliados y enemigos de hoy
##   en «El Chile que dejaste» (repaso del 29-dic).
## - Un final histórico (golpe, guerra civil, renuncia) termina la partida: solo su texto con la fuente, «La historia real» y «Volver al
##   inicio»; nada de oposición, expresidente ni «tu próxima campaña».
## Se decide por el id del escenario (prefijo de Epoca) y el calendario de la partida, sin leer data/epocas: el replay da lo mismo sin los
## paquetes. Solo lectura y determinista.


static func de_epoca(m: MotorTurno) -> bool:
	## ¿La partida es un gobierno de las épocas? (escenario con el id «ep_…»).
	var esc: Variant = m.estado.partido.get("escenario")
	return Escenario.hay(esc) and Escenario._s((esc as Dictionary).get("id")).begins_with(Epoca.PREFIJO)


static func antigua(m: MotorTurno) -> bool:
	## ¿Gobierno de época anterior al Chile de hoy? (empieza antes de desenlaces › epoca_hoy_desde).
	var desde := int(m.catalogo_leyes.get("desenlaces", {}).get("epoca_hoy_desde", 0))
	return de_epoca(m) and MotorIndices.anio_inicio(m) < desde


static func termina(m: MotorTurno) -> bool:
	## ¿La partida termina aquí? Un final histórico de la época (golpe, guerra civil, renuncia): no hay carrera que seguir.
	return de_epoca(m) and not EscenarioFinales.historico(m).is_empty()


static func fuera_del_elenco(m: MotorTurno) -> Dictionary:
	## Personajes del elenco ampliado que la cáscara de la época quita (su institución aún no existía): {id: true}.
	var res := {}
	for id in EscenarioCascara.de(m.estado.partido.get("escenario")).get("quitar_elenco", []):
		res[String(id)] = true
	return res
