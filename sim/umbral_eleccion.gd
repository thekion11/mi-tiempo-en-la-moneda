class_name UmbralEleccion
extends RefCounted
## Voto con que se gana la elección presidencial en cada vuelta: el único lugar donde se calcula (docs/DECISIONES.md «Tres fallas graves»).
## 1ª vuelta: hemiciclo › umbral_victoria_presidencial más el ajuste de la dificultad. 2ª vuelta: hemiciclo › umbral_victoria_balotaje, más
## de la mitad de los votos (Art. 26 CPR), igual en toda dificultad: un 50 exacto no alcanza. Lo leen la elección, la encuesta, la franja, la marca dorada y los textos.


static func de_ronda(m: MotorTurno, ronda: int = 0) -> float:
	## Umbral de la vuelta `ronda` (1 o 2); con 0, el de la vuelta que se juega ahora.
	var h: Dictionary = m.catalogo_leyes["hemiciclo"]
	var primera := float(h["umbral_victoria_presidencial"]) + float(m.mandato.nivel()["umbral_delta"])
	return float(h.get("umbral_victoria_balotaje", primera)) if (ronda if ronda > 0 else m.estado.ronda_electoral) == 2 else primera


static func gana(m: MotorTurno, voto: float, ronda: int = 0) -> bool:
	## ¿El voto `voto` gana esa vuelta (0: la que se juega ahora)? 1ª: llega al umbral del juego; 2ª: pasa del 50 %.
	var r := ronda if ronda > 0 else m.estado.ronda_electoral
	var u := de_ronda(m, r)
	return voto > u if r == 2 and ReglasGuardado.rige(m.estado, ReglasGuardado.CONTENIDO) else voto >= u


static func vuelta(m: MotorTurno) -> int:
	## La vuelta contra la que se miden la encuesta y los avisos: la que se juega; en una partida empezada antes, siempre la primera.
	return m.estado.ronda_electoral if ReglasGuardado.rige(m.estado, ReglasGuardado.CONTENIDO) else 1
