class_name UmbralEleccion
extends RefCounted
## Voto con que se gana la elección presidencial en cada vuelta: el único lugar donde se calcula (docs/DECISIONES.md «Tres fallas graves»).
## 1ª vuelta: hemiciclo › umbral_victoria_presidencial más el ajuste de la dificultad. 2ª vuelta: hemiciclo › umbral_victoria_balotaje, la
## mayoría simple entre dos, igual en toda dificultad. Lo leen la elección, la encuesta, la franja, la marca dorada y los textos.


static func de(m: MotorTurno, ronda: int = 0) -> float:
	## Umbral de la vuelta `ronda` (1 o 2); con 0, el de la vuelta que se juega ahora.
	var h: Dictionary = m.catalogo_leyes["hemiciclo"]
	var primera := float(h["umbral_victoria_presidencial"]) + float(m.mandato.nivel()["umbral_delta"])
	return float(h.get("umbral_victoria_balotaje", primera)) if (ronda if ronda > 0 else m.estado.ronda_electoral) == 2 else primera
