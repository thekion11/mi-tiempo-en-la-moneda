class_name UmbralEleccion
extends RefCounted
## Una sola regla para «cuánto se necesita para ganar» la elección presidencial y si un voto gana (repaso conjunto 2, I-G2).
## Antes, el aviso tras la primera vuelta, la encuesta y el consejo del spot de la segunda vuelta, el chip de aprobación y la
## pantalla final repetían el umbral de la primera vuelta (47, 52 o 54 % según la dificultad), mientras la segunda se decidía con 50.
##
## - 1.ª vuelta: hemiciclo.umbral_victoria_presidencial + umbral_delta de la dificultad. Es margen de juego, no cifra legal (la
##   aprobación no es lo mismo que el voto válido; PantallaEleccion.nota_umbral lo explica). Gana con voto >= umbral, como siempre.
## - 2.ª vuelta: hemiciclo.umbral_victoria_balotaje (50). Es la regla real entre dos candidatos: más de la mitad de los votos
##   válidamente emitidos (Art. 26 CPR). La dificultad no la mueve. Gana con voto > 50 (estricto: un empate exacto no es mayoría).


static func de_ronda(m: MotorTurno, ronda: int = 0) -> float:
	## Umbral de victoria de la vuelta `ronda` (1 o 2; 0 = la que está en juego, estado.ronda_electoral). Ver la regla arriba.
	var h: Dictionary = m.catalogo_leyes["hemiciclo"]
	if (m.estado.ronda_electoral if ronda == 0 else ronda) == 2:
		return float(h["umbral_victoria_balotaje"])
	return float(h["umbral_victoria_presidencial"]) + float(m.mandato.nivel()["umbral_delta"])


static func gana(m: MotorTurno, voto: float, ronda: int = 0) -> bool:
	## ¿El voto `voto` gana la vuelta `ronda` (0 = la que está en juego)? 1.ª: voto >= umbral del juego; 2.ª: más del 50 %.
	var r := m.estado.ronda_electoral if ronda == 0 else ronda
	var u := de_ronda(m, r)
	return voto > u if r == 2 else voto >= u
