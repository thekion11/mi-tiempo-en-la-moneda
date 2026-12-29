class_name ArteCampana
extends RefCounted
## Los dibujos de las cartas del balance de la campaña: uno por cada cosa que puedes hacer (el spot, la caravana, el cabildo, el debate…), con
## piezas planas como las de los días difíciles (ArteSalida). Solo presentación.

const DE_DECISION := {"entrevista": "entrevista", "alcalde": "alianza", "incidente": "caravana", "apoyos": "alianza", "partido": "cabildo", "debate": "debate", "maquinaria": "acto", "oposicion": "debate"}


static func motivo(f: Dictionary) -> String:
	## El dibujo de una fila de BalanceCampana.filas.
	match String(f["tipo"]):
		"spot":
			return "spot"
		"terreno":
			return String(f["id"])
	return String(DE_DECISION.get(String(f["tipo"]), "decision"))


static func dibujar(c: Control, t: float, que: String) -> void:
	var s := c.size
	var y := s.y - 12.0
	var m := s.x * 0.5
	var gris := ArteSalida.GRIS
	var oscuro := ArteSalida.OSCURO
	var papel := ArteSalida.PAPEL
	CartaServicio.fondo(c, false, ArteSalida.TIERRA)
	match que:
		"spot":  # la cámara grabando
			c.draw_line(Vector2(m, y - 20.0), Vector2(m - 14.0, y), oscuro, 3.0)
			c.draw_line(Vector2(m, y - 20.0), Vector2(m + 14.0, y), oscuro, 3.0)
			c.draw_line(Vector2(m, y - 20.0), Vector2(m, y), oscuro, 3.0)
			c.draw_rect(Rect2(m - 20.0, y - 44.0, 34, 24), oscuro)
			c.draw_colored_polygon(PackedVector2Array([Vector2(m + 14.0, y - 36.0), Vector2(m + 27.0, y - 43.0), Vector2(m + 27.0, y - 21.0), Vector2(m + 14.0, y - 28.0)]), gris)
			for x in [-13.0, 4.0]:
				c.draw_circle(Vector2(m + x, y - 49.0), 7.0, oscuro)
				c.draw_circle(Vector2(m + x, y - 49.0), 2.5, papel)
			c.draw_circle(Vector2(m - 13.0, y - 32.0), 3.0, Tema.mal() if fposmod(t, 1.2) < 0.8 else gris)
		"puerta":
			c.draw_rect(Rect2(m - 4.0, y - 46.0, 30, 46), papel)
			c.draw_rect(Rect2(m, y - 41.0, 22, 41), Tema.ORO.lerp(oscuro, 0.35))
			c.draw_circle(Vector2(m + 4.0, y - 20.0), 2.0, papel)
			EscenaLinea.persona(c, Vector2(m - 18.0, y), 1, 1.9)
			EscenaLinea.persona(c, Vector2(m + 13.0, y), 4, 1.7)
		"acto":
			c.draw_rect(Rect2(m - 34.0, y - 16.0, 68, 16), oscuro)
			c.draw_rect(Rect2(m - 34.0, y - 50.0, 68, 12), Tema.ORO)
			for x in [-32.0, 32.0]:
				c.draw_line(Vector2(m + x, y - 50.0), Vector2(m + x, y - 14.0), gris, 3.0)
			EscenaLinea.persona(c, Vector2(m, y - 16.0), 2, 1.5)
			for k in range(6):
				c.draw_circle(Vector2(m - 35.0 + 14.0 * float(k), y + 5.0 + 1.5 * sin(t * 3.0 + float(k))), 5.0, oscuro.lerp(gris, 0.25 * float(k % 3)))
		"radio":
			c.draw_line(Vector2(m, y), Vector2(m, y - 34.0), gris, 4.0)
			c.draw_line(Vector2(m - 12.0, y), Vector2(m, y - 28.0), gris, 3.0)
			c.draw_line(Vector2(m + 12.0, y), Vector2(m, y - 28.0), gris, 3.0)
			c.draw_circle(Vector2(m, y - 36.0), 4.0, Tema.mal())
			for k in range(3):
				var r := 11.0 + 7.0 * float(k)
				var a := 1.0 if int(t * 2.0) % 3 == k else 0.55
				c.draw_arc(Vector2(m, y - 36.0), r, -0.7, 0.7, 12, Color(papel, a), 2.4)
				c.draw_arc(Vector2(m, y - 36.0), r, PI - 0.7, PI + 0.7, 12, Color(papel, a), 2.4)
		"cabildo":
			for k in range(5):
				EscenaLinea.persona(c, Vector2(m - 30.0 + 15.0 * float(k), y - 9.0 - (6.0 if k in [1, 2, 3] else 0.0)), k, 1.35)
			c.draw_rect(Rect2(m - 27.0, y - 12.0, 54, 6), Tema.ORO.lerp(oscuro, 0.35))
			for x in [-22.0, 19.0]:
				c.draw_rect(Rect2(m + x, y - 6.0, 4, 8), oscuro)
		"alianza":
			EscenaLinea.persona(c, Vector2(m - 17.0, y), 1, 2.2)
			EscenaLinea.persona(c, Vector2(m + 17.0, y), 3, 2.2)
			c.draw_line(Vector2(m - 11.0, y - 18.0), Vector2(m + 11.0, y - 18.0 - sin(t * 3.0)), papel, 4.0)
			c.draw_circle(Vector2(m, y - 18.0), 4.0, Tema.ORO)
		"caravana":
			c.draw_rect(Rect2(m - 32.0, y - 24.0, 40, 18), Tema.ORO)
			c.draw_rect(Rect2(m + 8.0, y - 20.0, 20, 14), Tema.ORO.lerp(oscuro, 0.25))
			c.draw_rect(Rect2(m + 12.0, y - 18.0, 10, 7), papel)
			for x in [-20.0, 16.0]:
				c.draw_circle(Vector2(m + x, y - 5.0), 6.0, oscuro)
				c.draw_circle(Vector2(m + x, y - 5.0), 2.2, gris)
			for k in range(3):
				EscenaLinea.persona(c, Vector2(m - 25.0 + 12.0 * float(k), y - 24.0), k + 1, 1.1)
			var o := 2.0 * sin(t * 4.0)
			c.draw_line(Vector2(m + 6.0, y - 24.0), Vector2(m + 6.0, y - 52.0), gris, 2.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(m + 7.0, y - 52.0), Vector2(m + 28.0, y - 48.0 + o), Vector2(m + 7.0, y - 40.0)]), Tema.mal())
		"debate":
			for lado: float in [-1.0, 1.0]:
				EscenaLinea.persona(c, Vector2(m + 21.0 * lado, y - 8.0), 2 if lado < 0.0 else 5, 1.9)
				c.draw_rect(Rect2(m + 21.0 * lado - 10.0, y - 20.0, 20, 20), oscuro)
				c.draw_rect(Rect2(m + 21.0 * lado - 10.0, y - 20.0, 20, 4), Tema.ORO)
		"entrevista":
			c.draw_line(Vector2(m, y), Vector2(m, y - 22.0), gris, 6.0)
			c.draw_circle(Vector2(m, y - 36.0), 13.0, oscuro)
			for k in range(3):
				c.draw_line(Vector2(m - 10.0, y - 42.0 + 6.0 * float(k)), Vector2(m + 10.0, y - 42.0 + 6.0 * float(k)), gris, 1.4)
			c.draw_rect(Rect2(m - 9.0, y - 25.0, 18, 8), Tema.mal())
			for lado: float in [-1.0, 1.0]:
				c.draw_arc(Vector2(m, y - 36.0), 21.0 + sin(t * 4.0), -0.5 if lado > 0.0 else PI - 0.5, 0.5 if lado > 0.0 else PI + 0.5, 10, papel, 2.4)
		_:  # la carta de una decisión
			c.draw_rect(Rect2(m - 25.0, y - 42.0, 50, 36), papel)
			c.draw_polyline(PackedVector2Array([Vector2(m - 25.0, y - 42.0), Vector2(m, y - 21.0), Vector2(m + 25.0, y - 42.0)]), gris, 2.4)
			c.draw_circle(Vector2(m, y - 21.0), 6.0 + 0.6 * sin(t * 3.0), Tema.mal())
