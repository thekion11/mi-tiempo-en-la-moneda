class_name ArteSalida
extends RefCounted
## Los dibujos de las cartas de un día difícil: uno por cada salida (buses de reemplazo, la reserva, esperar…), hechos con formas planas y
## con el color de tu línea. Solo presentación.

const DE_DIA := {
	"falla_electrica": ["buses", "reserva", "espera"], "clasico": ["reserva", "buses", "normal"], "temporal": ["cerrar", "bombas", "vigia"],
	"robo_cables": ["cable", "lento", "reserva"], "paro_personal": ["acuerdo", "control", "firme"], "concierto": ["noche_abre", "boleta", "noche_cierra"],
	"concierto_noche": ["reserva_noche", "noche_abre", "apoyo_noche"], "ola_calor": ["agua", "reserva", "megafono"], "vuelta_clases": ["reserva", "relojes", "apoyo"],
	"camion_via": ["grua", "dos", "camion"],
}
const TIERRA := Color("#8B7F6C")
const OSCURO := Color("#2A3138")
const GRIS := Color("#566171")
const PAPEL := Color("#F2F2EE")


static func dibujar(c: Control, t: float, motivo: String, tono: Color, vehiculo: String) -> void:
	var s := c.size
	var y := s.y - 12.0  # el suelo
	var m := s.x * 0.5
	var bus := vehiculo == "bus"
	var noche := motivo.ends_with("_noche")
	motivo = motivo.trim_suffix("_noche")
	CartaServicio.fondo(c, noche or motivo in ["noche_abre", "noche_cierra", "vigia"], TIERRA)
	if noche:
		c.draw_circle(Vector2(s.x - 13.0, 13), 7.0, Tema.CREMA)
		c.draw_circle(Vector2(s.x - 10.0, 11), 6.0, Tema.OCEANO)
	match motivo:
		"buses":
			var vuelta := maxf(138.0, s.x + 42.0)  # en una carta ancha no desaparecen a la mitad
			for k in range(3):
				EscenaLinea.coche(c, Rect2(fposmod(float(k) * vuelta / 3.0 + t * 9.0, vuelta) - 40.0, y - 21.0, 38, 22), Tema.ORO, 0.7, true, true, true)
		"reserva":
			EscenaLinea.coche(c, Rect2(m - 44.0, y - 24.0, 36, 25), tono, 0.8, true, true, bus)
			EscenaLinea.coche(c, Rect2(m + 2.0, y - 24.0, 36, 25), tono, 0.0, true, true, bus)
			c.draw_circle(Vector2(m + 20.0, y - 38.0), 9.0, Tema.ORO)
			c.draw_rect(Rect2(m + 15.0, y - 39.3, 10, 2.6), Tema.TINTA)
			c.draw_rect(Rect2(m + 18.7, y - 43.0, 2.6, 10), Tema.TINTA)
		"normal":
			EscenaLinea.coche(c, Rect2(m - 28.0, y - 32.0, 56, 33), tono, 1.0, true, true, bus)
		"espera":
			reloj(c, Vector2(m, y - 28.0), 22.0, t * 0.5)
		"relojes":
			reloj(c, Vector2(m - 28.0, y - 22.0), 13.0, 0.0)
			reloj(c, Vector2(m, y - 32.0), 13.0, 1.0)
			reloj(c, Vector2(m + 28.0, y - 22.0), 13.0, 2.0)
		"cerrar":
			c.draw_rect(Rect2(m - 27.0, y - 46.0, 54, 46), tono)
			c.draw_rect(Rect2(m - 23.0, y - 40.0, 46, 40), GRIS)
			for k in range(6):
				c.draw_line(Vector2(m - 23.0, y - 34.0 + 6.0 * float(k)), Vector2(m + 23.0, y - 34.0 + 6.0 * float(k)), OSCURO, 1.2)
			c.draw_circle(Vector2(m, y - 21.0), 9.0, Tema.ROJO)
			c.draw_rect(Rect2(m - 5.5, y - 22.5, 11, 3), PAPEL)
			lluvia(c, t)
		"bombas":
			agua(c, y - 6.0, t)
			c.draw_rect(Rect2(m - 30.0, y - 26.0, 30, 20), Tema.ORO)
			c.draw_circle(Vector2(m - 15.0, y - 16.0), 7.0, OSCURO)
			c.draw_circle(Vector2(m - 15.0, y - 16.0), 3.0, GRIS)
			c.draw_polyline(PackedVector2Array([Vector2(m, y - 20.0), Vector2(m + 12.0, y - 34.0), Vector2(m + 26.0, y - 34.0)]), Tema.ROJO, 5.0)
			for k in range(4):
				c.draw_circle(Vector2(m + 30.0 + 3.0 * float(k), y - 32.0 + 6.0 * float(k)), 3.0, Color("#3C78A8"))
		"vigia", "apoyo":
			for x in ([-22.0, 22.0] if motivo == "apoyo" else [0.0]):
				trabajador(c, Vector2(m + float(x), y), 1.9 if motivo == "apoyo" else 2.4)
			if motivo == "vigia":
				c.draw_colored_polygon(PackedVector2Array([Vector2(m + 12.0, y - 24.0), Vector2(m + 52.0, y - 40.0), Vector2(m + 52.0, y - 8.0)]), Color(1, 0.89, 0.6, 0.45))
			else:
				flecha(c, Vector2(m - 9.0, y - 44.0), Vector2(m + 9.0, y - 44.0), Tema.ORO)
			if noche:  # y agua para quienes esperan
				for k in range(3):
					botella(c, Vector2(m - 12.0 + 9.0 * float(k), y), 0.75)
		"cable":
			c.draw_circle(Vector2(m - 8.0, y - 20.0), 20.0, Color("#6B4F3A"))
			for k in range(4):
				c.draw_arc(Vector2(m - 8.0, y - 20.0), 7.0 + 3.0 * float(k), 0, TAU, 28, Tema.ROJO if k % 2 == 0 else Tema.ORO, 2.4)
			c.draw_circle(Vector2(m - 8.0, y - 20.0), 4.0, OSCURO)
			c.draw_polyline(PackedVector2Array([Vector2(m + 9.0, y - 10.0), Vector2(m + 24.0, y - 6.0), Vector2(m + 40.0, y - 14.0)]), Tema.ROJO, 2.6)
		"lento":
			EscenaLinea.coche(c, Rect2(m - 42.0 + 3.0 * sin(t * 0.6), y - 24.0, 40, 25), tono, 0.9, true, true, bus)
			c.draw_rect(Rect2(m + 23.0, y - 26.0, 3, 26), GRIS)
			c.draw_circle(Vector2(m + 24.5, y - 34.0), 13.0, Tema.ROJO)
			c.draw_circle(Vector2(m + 24.5, y - 34.0), 9.8, PAPEL)
			c.draw_string(Tema.fuente_titulo(), Vector2(m + 14.5, y - 29.5), "20", HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Tema.TINTA)
		"acuerdo":
			mesa(c, Vector2(m, y))
			papel(c, Rect2(m - 7.0, y - 30.0, 14, 9))
		"control":
			c.draw_rect(Rect2(m - 34.0, y - 44.0, 68, 28), OSCURO)
			for k in range(3):
				c.draw_line(Vector2(m - 28.0, y - 37.0 + 7.0 * float(k)), Vector2(m + 28.0, y - 37.0 + 7.0 * float(k)), GRIS, 2.0)
				c.draw_circle(Vector2(m - 24.0 + fposmod(t * 6.0 + 17.0 * float(k), 48.0), y - 37.0 + 7.0 * float(k)), 3.0, tono)
			EscenaLinea.persona(c, Vector2(m, y + 2.0), 3, 1.3)
		"firme":
			c.draw_rect(Rect2(m - 21.0, y - 48.0, 42, 48), Color("#6B4F3A"))
			for x in [-17.0, 3.0]:
				c.draw_rect(Rect2(m + float(x), y - 43.0, 14, 17), Color("#7A4B2F"))
				c.draw_rect(Rect2(m + float(x), y - 21.0, 14, 17), Color("#7A4B2F"))
			c.draw_circle(Vector2(m + 1.0, y - 23.0), 2.4, Tema.ORO)
			papel(c, Rect2(m - 26.0, y - 5.0, 18, 6))
		"noche_abre", "noche_cierra":
			CartaServicio.dibujar_noche(c, t, motivo == "noche_abre", tono)
		"boleta":
			papel(c, Rect2(m - 32.0, y - 48.0, 34, 46))
			c.draw_string(Tema.fuente_titulo(), Vector2(m - 32.0, y - 8.0), "$", HORIZONTAL_ALIGNMENT_CENTER, 34, 17, Tema.TINTA)
			c.draw_rect(Rect2(m + 20.0, y - 30.0, 4, 30), GRIS)  # el micrófono de la productora
			c.draw_circle(Vector2(m + 22.0, y - 36.0), 8.0, OSCURO)
			c.draw_arc(Vector2(m + 22.0, y - 36.0), 5.0, PI, TAU, 10, GRIS, 1.6)
		"agua":
			for k in range(3):
				botella(c, Vector2(m - 29.0 + 14.0 * float(k), y), 1.0)
			var eje := Vector2(m + 26.0, y - 30.0)
			c.draw_line(eje, Vector2(eje.x, y), GRIS, 3.0)
			c.draw_circle(eje, 15.0, Color(PAPEL, 0.6))
			for k in range(4):
				c.draw_circle(eje + Vector2.from_angle(t * 5.0 + TAU * float(k) / 4.0) * 7.0, 5.0, Color("#3C78A8"))
			c.draw_circle(eje, 2.6, OSCURO)
		"megafono":
			megafono(c, Vector2(m - 6.0, y - 26.0), t)
		"grua":
			c.draw_rect(Rect2(m - 40.0, y - 16.0, 34, 12), Tema.ORO)
			c.draw_line(Vector2(m - 28.0, y - 14.0), Vector2(m + 24.0, y - 52.0), Tema.ORO, 5.0)
			c.draw_line(Vector2(m + 24.0, y - 52.0), Vector2(m + 24.0, y - 28.0), OSCURO, 1.6)
			c.draw_rect(Rect2(m + 10.0, y - 28.0 + 2.0 * sin(t), 30, 14), Color("#C2553D"))
			for x in [-32.0, -14.0]:
				c.draw_circle(Vector2(m + float(x), y - 2.0), 5.0, OSCURO)
		"camion":
			c.draw_rect(Rect2(m - 38.0, y - 34.0, 50, 28), Color("#C2553D"))
			c.draw_rect(Rect2(m + 14.0, y - 25.0, 20, 19), Color("#3C78A8"))
			c.draw_rect(Rect2(m + 20.0, y - 21.0, 11, 8), PAPEL)
			for x in [-26.0, 22.0]:
				c.draw_circle(Vector2(m + float(x), y - 3.0), 6.0, OSCURO)
			cono(c, Vector2(m + 43.0, y))
		"dos":
			EscenaLinea.coche(c, Rect2(-14.0 + 4.0 * sin(t), y - 22.0, 40, 23), tono, 0.8, true, false, bus)
			EscenaLinea.coche(c, Rect2(s.x - 26.0 - 4.0 * sin(t), y - 22.0, 40, 23), tono, 0.8, true, true, bus)
			for x in [-8.0, 8.0]:
				cono(c, Vector2(m + float(x), y))


# ---------------------------------------------------------------- piezas
static func reloj(c: CanvasItem, p: Vector2, r: float, a: float) -> void:
	c.draw_circle(p, r, Tema.TINTA)
	c.draw_circle(p, r * 0.86, PAPEL)
	for k in range(12):
		var d := Vector2.from_angle(TAU * float(k) / 12.0)
		c.draw_line(p + d * r * 0.68, p + d * r * 0.8, GRIS, 1.2)
	c.draw_line(p, p + Vector2.from_angle(-PI * 0.5 + a) * r * 0.62, Tema.ROJO, 1.8)
	c.draw_line(p, p + Vector2.from_angle(-PI * 0.9 + a * 0.3) * r * 0.42, Tema.TINTA, 2.4)


static func botella(c: CanvasItem, p: Vector2, e: float) -> void:
	c.draw_rect(Rect2(p + Vector2(-5, -24) * e, Vector2(10, 24) * e), Color("#3C78A8"))
	c.draw_rect(Rect2(p + Vector2(-2, -29) * e, Vector2(4, 5) * e), PAPEL)
	c.draw_rect(Rect2(p + Vector2(-5, -16) * e, Vector2(10, 7) * e), PAPEL)


static func lluvia(c: Control, t: float) -> void:
	for k in range(14):
		var x := fposmod(float(k) * 23.0 + 5.0, c.size.x)
		var y := fposmod(float(k) * 17.0 + t * 60.0, c.size.y)
		c.draw_line(Vector2(x, y), Vector2(x - 2.0, y + 7.0), Color(0.24, 0.47, 0.66, 0.8), 1.4)


static func agua(c: Control, y: float, t: float) -> void:
	c.draw_rect(Rect2(0, y, c.size.x, c.size.y - y), Color("#3C78A8"))
	for k in range(int(c.size.x / 16.0) + 1):
		c.draw_arc(Vector2(16.0 * float(k) + 4.0 * sin(t * 1.5), y + 2.0), 7.0, PI * 1.15, PI * 1.85, 8, Color("#7FB4D0"), 2.0)


static func trabajador(c: CanvasItem, p: Vector2, e: float) -> void:
	## Una persona de la obra o de la estación, con casco y chaleco con franjas.
	EscenaLinea.persona(c, p, 2, minf(e, 1.45))
	var u := minf(e, 1.45)
	c.draw_rect(Rect2(p + Vector2(-3.4, -13.0) * u, Vector2(6.8, 8.0) * u), Tema.ORO)
	c.draw_rect(Rect2(p + Vector2(-3.4, -9.6) * u, Vector2(6.8, 1.6) * u), PAPEL)
	c.draw_arc(p + Vector2(0, -17.4) * u, 3.4 * u, PI, TAU, 12, Tema.ORO, 2.4 * u)


static func flecha(c: CanvasItem, a: Vector2, b: Vector2, tono: Color) -> void:
	var d := (b - a).normalized()
	c.draw_line(a, b - d * 4.0, tono, 4.0)
	c.draw_colored_polygon(PackedVector2Array([b + d * 3.0, b - d * 7.0 + d.orthogonal() * 7.0, b - d * 7.0 - d.orthogonal() * 7.0]), tono)


static func mesa(c: CanvasItem, p: Vector2) -> void:
	## Dos personas a cada lado de una mesa.
	for x in [-30.0, -18.0, 18.0, 30.0]:
		EscenaLinea.persona(c, p + Vector2(float(x), 2.0), int(x) + 40, 1.4)
	c.draw_rect(Rect2(p.x - 16.0, p.y - 20.0, 32, 5), Color("#7A4B2F"))
	c.draw_rect(Rect2(p.x - 3.0, p.y - 15.0, 6, 15), Color("#6B4F3A"))


static func papel(c: CanvasItem, r: Rect2) -> void:
	c.draw_rect(r, PAPEL)
	var y := r.position.y + 4.0
	while y < r.end.y - 3.0:
		c.draw_line(Vector2(r.position.x + 4.0, y), Vector2(r.end.x - 4.0, y), GRIS, 1.0)
		y += 5.0


static func cono(c: CanvasItem, p: Vector2) -> void:
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(0, -16), p + Vector2(6, 0)]), Color("#C2553D"))
	c.draw_line(p + Vector2(-3, -7), p + Vector2(3, -7), PAPEL, 2.4)


static func megafono(c: CanvasItem, p: Vector2, t: float) -> void:
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-20, -6), p + Vector2(14, -20), p + Vector2(14, 18), p + Vector2(-20, 6)]), Tema.ROJO)
	c.draw_rect(Rect2(p + Vector2(-28, -6), Vector2(9, 12)), PAPEL)
	c.draw_rect(Rect2(p + Vector2(-14, 6), Vector2(6, 14)), GRIS)
	for k in range(3):
		c.draw_arc(p + Vector2(14, 0), 9.0 + 7.0 * float(k), -0.7, 0.7, 10, Color(Tema.ORO, 1.0 if fposmod(t * 1.6, 3.0) >= float(k) else 0.4), 2.6)
