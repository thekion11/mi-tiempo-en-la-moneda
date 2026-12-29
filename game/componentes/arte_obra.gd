class_name ArteObra
extends RefCounted
## Los dibujos de las cartas de un imprevisto en la obra: uno por cada salida (la vitrina, las bombas, la mesa con el barrio…), con las mismas
## piezas planas que ArteSalida. Solo presentación.

const DE_CASO := {
	"vasijas": ["vitrina", "pincel", "retro"], "muro": ["muro", "mover", "foto"], "napa": ["bombas", "sello", "tunel"],
	"ruido": ["dia", "paneles", "noche"], "casa": ["oferta", "casa", "martillo"], "arboles": ["trasplante", "arbol", "brotes"],
	"comercio": ["fondo", "media", "letrero"], "viaducto": ["acuerdo", "plaza", "plano"], "matriz": ["aljibe", "lupa", "llave"],
	"feria": ["feria", "calendario", "mudanza"], "desvio": ["semaforo", "pista", "senal"], "colegio": ["calendario", "ventana", "megafono"],
	"mural": ["mural", "piezas", "retro"], "cables": ["zanja", "lupa", "tijera"],
}
const TIERRA := Color("#6B4F3A")
const LADRILLO := Color("#C2553D")
const VERDE := Color("#5C8A5C")
const AZUL := Color("#3C78A8")


static func dibujar(c: Control, t: float, motivo: String, tono: Color, vehiculo: String) -> void:
	if motivo in ["bombas", "acuerdo", "megafono"]:  # los mismos que en un día difícil
		ArteSalida.dibujar(c, t, motivo, tono, vehiculo)
		return
	var s := c.size
	var y := s.y - 12.0
	var m := s.x * 0.5
	var gris := ArteSalida.GRIS
	var oscuro := ArteSalida.OSCURO
	var papel := ArteSalida.PAPEL
	CartaServicio.fondo(c, motivo == "noche", ArteSalida.TIERRA)
	if motivo in ["pincel", "sello", "tunel", "zanja", "muro", "mover"]:  # bajo tierra
		c.draw_rect(Rect2(Vector2.ZERO, s), TIERRA)
		for k in range(16):
			c.draw_circle(Vector2(fposmod(float(k) * 37.0, s.x), fposmod(float(k) * 23.0, s.y)), 1.6, TIERRA.lerp(ArteSalida.TIERRA, 0.6))
	match motivo:
		"vitrina":
			c.draw_rect(Rect2(m - 28.0, y - 12.0, 56, 12), Color("#7A4B2F"))
			c.draw_rect(Rect2(m - 25.0, y - 48.0, 50, 36), Color("#E4EFF0"))
			vasija(c, Vector2(m - 9.0, y - 12.0), 1.0)
			vasija(c, Vector2(m + 12.0, y - 12.0), 0.7)
			c.draw_rect(Rect2(m - 25.0, y - 48.0, 50, 36), Tema.ORO, false, 2.4)
			c.draw_line(Vector2(m - 19.0, y - 30.0), Vector2(m - 8.0, y - 43.0), Color(1, 1, 1, 0.8), 2.0)
		"pincel":
			for k in range(5):
				c.draw_line(Vector2(m - 36.0 + 18.0 * float(k), 6), Vector2(m - 36.0 + 18.0 * float(k), s.y - 6.0), papel, 1.0)
			for k in range(3):
				c.draw_line(Vector2(m - 36.0, 14.0 + 20.0 * float(k)), Vector2(m + 36.0, 14.0 + 20.0 * float(k)), papel, 1.0)
			vasija(c, Vector2(m - 8.0, s.y - 12.0), 1.1)
			var x := m + 16.0 + 4.0 * sin(t * 3.0)
			c.draw_line(Vector2(x, s.y - 30.0), Vector2(x + 14.0, s.y - 54.0), Tema.ORO, 5.0)
			c.draw_line(Vector2(x - 3.0, s.y - 24.0), Vector2(x, s.y - 30.0), papel, 7.0)
		"retro":
			c.draw_rect(Rect2(m - 36.0, y - 22.0, 30, 16), Tema.ORO)
			c.draw_rect(Rect2(m - 28.0, y - 36.0, 18, 15), Color("#E4EFF0"))
			c.draw_rect(Rect2(m - 28.0, y - 36.0, 18, 15), Tema.ORO, false, 2.4)
			c.draw_rect(Rect2(m - 40.0, y - 7.0, 40, 8), oscuro)
			c.draw_polyline(PackedVector2Array([Vector2(m - 6.0, y - 18.0), Vector2(m + 10.0, y - 44.0), Vector2(m + 27.0, y - 30.0 + 3.0 * sin(t))]), Tema.ORO, 5.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(m + 20.0, y - 30.0), Vector2(m + 36.0, y - 30.0), Vector2(m + 33.0, y - 16.0), Vector2(m + 21.0, y - 18.0)]), gris)
		"muro", "mover":
			var x0 := m - 40.0
			for f in range(5):
				for k in range(4):
					c.draw_rect(Rect2(x0 + 11.0 * float(k) + (5.0 if f % 2 else 0.0), 10.0 + 8.0 * float(f), 10, 7), LADRILLO if (k + f) % 3 else Color("#C4706A"))
			c.draw_rect(Rect2(0, s.y - 12.0, s.x, 12), gris)
			c.draw_rect(Rect2(0, s.y - 14.0, s.x, 3), Tema.ORO)
			if motivo == "muro":
				c.draw_rect(Rect2(x0 - 3.0, 7.0, 56, 45), Tema.ORO, false, 2.6)
				for k in range(2):
					EscenaLinea.persona(c, Vector2(m + 22.0 + 12.0 * float(k), s.y - 14.0), k + 2, 1.3)
			else:
				ArteSalida.flecha(c, Vector2(m + 10.0, s.y * 0.5), Vector2(m + 38.0 + 2.0 * sin(t * 2.0), s.y * 0.5), Tema.ORO)
		"plano":
			c.draw_rect(Rect2(m - 36.0, y - 48.0, 72, 48), AZUL)
			c.draw_rect(Rect2(m - 32.0, y - 44.0, 64, 40), papel, false, 1.4)
			c.draw_line(Vector2(m - 28.0, y - 16.0), Vector2(m + 28.0, y - 16.0), papel, 2.0)
			for x in [-18.0, 0.0, 18.0]:
				c.draw_line(Vector2(m + float(x), y - 16.0), Vector2(m + float(x), y - 7.0), papel, 2.0)
			EscenaLinea.coche(c, Rect2(m - 14.0, y - 33.0, 28, 17), tono, 0.0, true, true, vehiculo == "bus")
		"sello":  # el túnel detenido y el terreno que se rellena alrededor
			c.draw_arc(Vector2(m, s.y - 30.0), 30.0, 0, TAU, 32, Color("#D9D4C5"), 9.0)
			tubo(c, Vector2(m, s.y - 30.0), 20.0, tono)
			for x in [-6.0, 2.0]:  # en pausa
				c.draw_rect(Rect2(m + float(x), s.y - 38.0, 5, 16), Tema.ORO)
			for lado in [-1.0, 1.0]:
				c.draw_line(Vector2(m + 44.0 * float(lado), 2), Vector2(m + 27.0 * float(lado), s.y - 50.0), gris, 6.0)
				c.draw_circle(Vector2(m + 27.0 * float(lado), s.y - 47.0 + fposmod(t * 6.0, 8.0)), 3.0, papel)
		"tunel":
			tubo(c, Vector2(m, s.y - 32.0), 25.0, tono)
			for k in range(6):
				c.draw_line(Vector2(m, s.y - 32.0), Vector2(m, s.y - 32.0) + Vector2.from_angle(t * 0.7 + TAU * float(k) / 6.0) * 21.0, Tema.ORO, 3.0)
			c.draw_circle(Vector2(m, s.y - 32.0), 5.0, papel)
			ArteSalida.agua(c, s.y - 9.0, t)
		"dia", "noche":
			if motivo == "dia":
				c.draw_circle(Vector2(m + 26.0, 17), 9.0, Tema.ORO)
			else:
				c.draw_circle(Vector2(m + 32.0, 13), 7.0, Tema.CREMA)
				c.draw_rect(Rect2(m - 36.0, y - 46.0, 3, 46), gris)
				c.draw_rect(Rect2(m - 42.0, y - 52.0, 15, 9), papel)
				c.draw_colored_polygon(PackedVector2Array([Vector2(m - 28.0, y - 48.0), Vector2(m + 30.0, y - 14.0), Vector2(m + 6.0, y), Vector2(m - 28.0, y - 42.0)]), Color(1, 0.89, 0.6, 0.35))
			ArteSalida.trabajador(c, Vector2(m - 8.0, y), 1.6)
			c.draw_line(Vector2(m + 8.0, y - 24.0 + 2.0 * sin(t * 12.0)), Vector2(m + 8.0, y - 3.0 + 2.0 * sin(t * 12.0)), oscuro, 5.0)
			c.draw_line(Vector2(m + 1.0, y - 22.0), Vector2(m + 15.0, y - 22.0), oscuro, 3.0)
		"paneles":
			for k in range(4):
				c.draw_rect(Rect2(m - 8.0 + 11.0 * float(k), y - 40.0, 10, 40), AZUL if k % 2 else Color("#7FB4D0"))
			for k in range(3):
				c.draw_arc(Vector2(m - 42.0, y - 20.0), 11.0 + 8.0 * float(k), -0.8, 0.8, 12, Color(Tema.ROJO, 1.0 if fposmod(t * 1.5, 3.0) >= float(k) else 0.4), 3.0)
		"oferta", "casa":
			casa(c, Vector2(m if motivo == "casa" else m - 14.0, y), 1.2 if motivo == "casa" else 1.0)
			if motivo == "oferta":
				monedas(c, Vector2(m + 26.0, y), 4)
				monedas(c, Vector2(m + 38.0, y), 2)
			else:
				for x in [-34.0, 34.0]:
					arbol(c, Vector2(m + float(x), y), 0.6)
		"martillo":  # el mazo del tribunal, en alto sobre su base
			c.draw_rect(Rect2(0, y - 6.0, s.x, 18), Color("#7A4B2F"))
			c.draw_rect(Rect2(m - 32.0, y - 14.0, 38, 8), Tema.ORO)
			c.draw_set_transform(Vector2(m + 40.0, y - 14.0), 0.34 + 0.08 * sin(t * 1.5))
			c.draw_rect(Rect2(-54.0, -3.5, 54, 7), Color("#C4706A"))
			c.draw_rect(Rect2(-68.0, -15.0, 22, 30), Color("#C2553D"))
			for yy in [-15.0, 10.0]:
				c.draw_rect(Rect2(-70.0, float(yy), 26, 5), Tema.ORO)
			c.draw_set_transform(Vector2.ZERO)
		"foto":  # se fotografía y se anota antes de sacarlo
			for k in range(6):
				c.draw_rect(Rect2(m - 42.0 + 14.0 * float(k % 3) + (6.0 if k > 2 else 0.0), y - 12.0 - 10.0 * float(k / 3), 13, 9), LADRILLO if k % 2 else Color("#C4706A"))
			c.draw_style_box(CajasCompartidas.caja(oscuro, 4), Rect2(m - 14.0, y - 48.0, 40, 26))
			c.draw_rect(Rect2(m - 6.0, y - 53.0, 14, 6), oscuro)
			c.draw_circle(Vector2(m + 6.0, y - 35.0), 9.5, papel)
			c.draw_circle(Vector2(m + 6.0, y - 35.0), 6.5, AZUL)
			c.draw_circle(Vector2(m + 21.0, y - 43.0), 2.6, Tema.ORO)
			ArteSalida.papel(c, Rect2(m + 24.0, y - 20.0, 20, 20))
		"trasplante":
			c.draw_rect(Rect2(m - 38.0, y - 14.0, 54, 8), gris)
			c.draw_rect(Rect2(m + 16.0, y - 26.0, 18, 20), AZUL)
			c.draw_rect(Rect2(m + 21.0, y - 22.0, 10, 8), papel)
			for x in [-26.0, -6.0, 24.0]:
				c.draw_circle(Vector2(m + float(x), y - 3.0), 5.0, oscuro)
			arbol(c, Vector2(m - 13.0, y - 14.0), 0.8)
		"arbol":
			arbol(c, Vector2(m, y), 1.35)
			c.draw_rect(Rect2(m - 5.0, y - 17.0, 10, 4), Tema.ROJO)
		"brotes":
			for k in range(5):
				var p := Vector2(m - 36.0 + 18.0 * float(k), y)
				c.draw_line(p, p - Vector2(0, 14), VERDE, 2.0)
				c.draw_circle(p + Vector2(-3.4, -14), 3.8, VERDE)
				c.draw_circle(p + Vector2(3.4, -17), 3.8, VERDE.lightened(0.15))
				c.draw_line(p + Vector2(5, 0), p + Vector2(5, -18), Color("#7A4B2F"), 1.4)
		"fondo", "letrero":
			local(c, Vector2(m - (12.0 if motivo == "fondo" else 0.0), y), LADRILLO)
			if motivo == "fondo":
				monedas(c, Vector2(m + 24.0, y), 5)
				monedas(c, Vector2(m + 36.0, y), 3)
			else:
				c.draw_rect(Rect2(m - 34.0, y - 58.0 + 1.5 * sin(t * 2.0), 68, 13), Tema.ORO)
				for k in range(4):
					c.draw_rect(Rect2(m - 28.0 + 15.0 * float(k), y - 53.0 + 1.5 * sin(t * 2.0), 11, 3), Tema.TINTA)
		"media":
			local(c, Vector2(m + 18.0, y), VERDE)
			for k in range(3):
				c.draw_rect(Rect2(m - 42.0 + 12.0 * float(k), y - 24.0, 10, 22), Tema.ORO if k % 2 == 0 else papel)
			c.draw_line(Vector2(m - 44.0, y - 14.0), Vector2(m - 6.0, y - 14.0), oscuro, 2.0)
		"plaza":
			c.draw_rect(Rect2(0, 19, s.x, 6), gris)
			EscenaLinea.coche(c, Rect2(m - 20.0 + 10.0 * sin(t * 0.5), 3, 36, 16), tono, 0.6, true, true, vehiculo == "bus")
			for x in [-34.0, 34.0]:
				c.draw_rect(Rect2(m + float(x) - 4.0, 25, 8, y - 25.0), gris)
			c.draw_rect(Rect2(m - 14.0, y - 10.0, 24, 3), Color("#7A4B2F"))
			c.draw_rect(Rect2(m + 16.0, y - 21.0, 2, 21), oscuro)
			c.draw_circle(Vector2(m + 17.0, y - 23.0), 9.0, Color(1, 0.89, 0.6, 0.5))
			c.draw_circle(Vector2(m + 17.0, y - 23.0), 4.0, Color("#FFE39A"))
			EscenaLinea.persona(c, Vector2(m - 2.0, y), 4, 1.2)
		"aljibe":
			c.draw_style_box(CajasCompartidas.caja(AZUL, 10), Rect2(m - 40.0, y - 32.0, 50, 25))
			c.draw_rect(Rect2(m + 12.0, y - 25.0, 20, 19), papel)
			c.draw_rect(Rect2(m + 18.0, y - 21.0, 11, 8), Color("#7FB4D0"))
			gota(c, Vector2(m - 15.0, y - 18.0), 7.0, papel)
			for x in [-28.0, -10.0, 22.0]:
				c.draw_circle(Vector2(m + float(x), y - 3.0), 5.5, oscuro)
		"lupa":
			for k in range(3):
				c.draw_line(Vector2(0, 16.0 + 14.0 * float(k)), Vector2(s.x, 16.0 + 14.0 * float(k) + (8.0 if k == 1 else 0.0)), [gris, LADRILLO, oscuro][k], 5.0)
			var p := Vector2(m + 12.0 * sin(t * 0.7), y - 28.0)
			c.draw_line(p + Vector2(11, 11), p + Vector2(26, 26), Color("#7A4B2F"), 6.0)
			c.draw_circle(p, 16.0, Tema.TINTA)
			c.draw_circle(p, 13.0, Color("#E4EFF0"))
			c.draw_line(p + Vector2(-12, 0), p + Vector2(12, 3), LADRILLO, 6.0)
		"llave":  # la cañería rota y la llave inglesa sobre la tuerca
			c.draw_rect(Rect2(0, y - 20.0, s.x, 14), AZUL)
			c.draw_rect(Rect2(0, y - 20.0, s.x, 4), Color("#7FB4D0"))
			c.draw_rect(Rect2(m - 14.0, y - 24.0, 20, 22), gris)
			c.draw_line(Vector2(m + 2.0, y - 22.0), Vector2(m + 30.0, y - 50.0), Tema.ORO, 8.0)
			c.draw_arc(Vector2(m - 4.0, y - 13.0), 13.0, -PI * 0.75, PI * 0.25, 16, Tema.ORO, 7.0)
			c.draw_circle(Vector2(m + 31.0, y - 51.0), 6.0, Tema.ORO)
			for k in range(3):
				gota(c, Vector2(m - 34.0 + 8.0 * float(k), y - 26.0 - fposmod(t * 14.0 + 6.0 * float(k), 18.0)), 2.8, AZUL)
		"feria", "mudanza":
			for k in range(3 if motivo == "feria" else 2):
				var x := m - 40.0 + 28.0 * float(k)
				var tela: Color = [Tema.ROJO, VERDE, AZUL][k]
				for f in range(4):
					c.draw_rect(Rect2(x + 6.0 * float(f), y - 32.0, 6, 9), tela if f % 2 == 0 else papel)
				c.draw_rect(Rect2(x + 1.0, y - 12.0, 22, 10), Color("#7A4B2F"))
				c.draw_line(Vector2(x + 1.0, y - 24.0), Vector2(x + 1.0, y), oscuro, 1.6)
				c.draw_line(Vector2(x + 23.0, y - 24.0), Vector2(x + 23.0, y), oscuro, 1.6)
				for f in range(3):
					c.draw_circle(Vector2(x + 6.0 + 6.0 * float(f), y - 13.0), 3.2, [Tema.ORO, VERDE, Tema.ROJO][f])
			if motivo == "mudanza":
				ArteSalida.flecha(c, Vector2(m + 18.0, y - 20.0), Vector2(m + 40.0 + 2.0 * sin(t * 3.0), y - 20.0), Tema.ORO)
			else:
				c.draw_circle(Vector2(m, 9), 3.0, Color("#FFE39A"))
		"calendario":
			c.draw_rect(Rect2(m - 26.0, y - 48.0, 52, 48), papel)
			c.draw_rect(Rect2(m - 26.0, y - 48.0, 52, 11), Tema.ROJO)
			for f in range(3):
				for k in range(5):
					c.draw_rect(Rect2(m - 21.0 + 9.0 * float(k), y - 32.0 + 10.0 * float(f), 6, 6), Tema.ORO if (k + f) % 3 == 0 else Color("#D9D4C5"))
		"semaforo":
			c.draw_rect(Rect2(m - 14.0, y - 20.0, 4, 20), gris)
			c.draw_style_box(CajasCompartidas.caja(oscuro, 5), Rect2(m - 21.0, y - 54.0, 18, 38))
			for k in range(3):
				c.draw_circle(Vector2(m - 12.0, y - 47.0 + 11.5 * float(k)), 4.4, ([Tema.ROJO, Tema.ORO, Tema.SUBE][k] as Color).darkened(0.0 if int(fposmod(t * 0.5, 3.0)) == k else 0.55))
			ArteSalida.trabajador(c, Vector2(m + 18.0, y), 1.6)
		"pista":
			c.draw_rect(Rect2(0, y - 30.0, s.x, 32), gris)
			for k in range(4):
				c.draw_rect(Rect2(6.0 + 27.0 * float(k), y - 16.0, 14, 2.6), papel)
			auto(c, Vector2(fposmod(t * 16.0, s.x + 30.0) - 30.0, y - 1.0), AZUL)
			for x in [-26.0, 0.0, 26.0]:
				ArteSalida.cono(c, Vector2(m + float(x), y - 19.0))
		"senal":
			c.draw_rect(Rect2(m - 2.0, y - 50.0, 4, 50), Color("#7A4B2F"))
			for k in range(3):
				var d := -1.0 if k == 1 else 1.0
				var yy := y - 46.0 + 13.0 * float(k)
				c.draw_colored_polygon(PackedVector2Array([Vector2(m - 14.0 * d, yy), Vector2(m + 18.0 * d, yy), Vector2(m + 25.0 * d, yy + 5.0), Vector2(m + 18.0 * d, yy + 10.0), Vector2(m - 14.0 * d, yy + 10.0)]), [Tema.ORO, AZUL, VERDE][k])
			auto(c, Vector2(m - 46.0, y), LADRILLO)
		"ventana":
			c.draw_rect(Rect2(m - 27.0, y - 50.0, 54, 46), papel)
			for x in [-23.0, 2.0]:
				c.draw_rect(Rect2(m + float(x), y - 46.0, 21, 38), Color("#7FB4D0"))
				c.draw_rect(Rect2(m + float(x) + 3.0, y - 43.0, 15, 32), Color("#E4EFF0"))
				EscenaLinea.persona(c, Vector2(m + float(x) + 10.5, y - 11.0), int(x) + 30, 1.1)
		"mural", "piezas":
			for k in range(4):
				var x := m - 42.0 + 21.0 * float(k) + (3.0 * sin(t * 1.5) if motivo == "piezas" and k == 3 else 0.0)
				var yy := y - 42.0 - (8.0 if motivo == "piezas" and k == 3 else 0.0)
				c.draw_rect(Rect2(x, yy, 20, 36), [Color("#7FB4D0"), Tema.ORO, Color("#C4706A"), VERDE][k])
				c.draw_circle(Vector2(x + 10.0, yy + 13.0), 5.0, [Tema.ORO, Tema.ROJO, papel, Tema.ORO][k])
				c.draw_rect(Rect2(x + 4.0, yy + 20.0, 12, 12), [VERDE, AZUL, oscuro, LADRILLO][k])
				if motivo == "piezas":
					c.draw_rect(Rect2(x, yy, 20, 36), papel, false, 1.6)
			if motivo == "mural":
				c.draw_rect(Rect2(m - 44.0, y - 44.0, 87, 40), Color("#7A4B2F"), false, 3.0)
		"zanja":
			c.draw_rect(Rect2(0, 0, s.x, 18), Color("#7FB4D0"))
			c.draw_rect(Rect2(0, 16, s.x, 4), gris)
			c.draw_rect(Rect2(m - 24.0, 18, 48, s.y - 26.0), oscuro)
			for k in range(3):
				c.draw_circle(Vector2(m - 13.0 + 13.0 * float(k), s.y - 18.0), 5.6, [Tema.ROJO, Tema.ORO, AZUL][k])
				c.draw_circle(Vector2(m - 13.0 + 13.0 * float(k), s.y - 18.0), 2.2, papel)
			ArteSalida.flecha(c, Vector2(m, 22), Vector2(m, 38.0 + 2.0 * sin(t * 2.0)), papel)
		"tijera":
			for k in range(2):
				c.draw_line(Vector2(0, 18.0 + 12.0 * float(k)), Vector2(m - 8.0, 22.0 + 12.0 * float(k)), oscuro, 3.0)
				c.draw_line(Vector2(m + 10.0, 24.0 + 12.0 * float(k)), Vector2(s.x, 18.0 + 12.0 * float(k)), oscuro, 3.0)
			var ab := 0.28 + 0.12 * sin(t * 3.0)
			for d in [-1.0, 1.0]:
				var e := Vector2(m, y - 20.0)
				c.draw_line(e, e + Vector2.from_angle(-PI * 0.5 + ab * float(d)) * 30.0, papel, 4.0)
				c.draw_line(e, e + Vector2.from_angle(PI * 0.5 + ab * 1.6 * float(d)) * 12.0, Tema.ROJO, 4.0)
				c.draw_arc(e + Vector2.from_angle(PI * 0.5 + ab * 1.6 * float(d)) * 18.0, 5.0, 0, TAU, 14, Tema.ROJO, 3.0)


# ---------------------------------------------------------------- piezas
static func vasija(c: CanvasItem, p: Vector2, e: float) -> void:
	c.draw_circle(p + Vector2(0, -9) * e, 9.0 * e, Color("#C2553D"))
	c.draw_rect(Rect2(p + Vector2(-4, -23) * e, Vector2(8, 8) * e), Color("#C2553D"))
	c.draw_rect(Rect2(p + Vector2(-6, -25) * e, Vector2(12, 3) * e), Color("#7A4B2F"))
	c.draw_line(p + Vector2(-8, -10) * e, p + Vector2(8, -10) * e, Tema.CREMA, 2.0 * e)


static func casa(c: CanvasItem, p: Vector2, e: float) -> void:
	c.draw_rect(Rect2(p + Vector2(-20, -24) * e, Vector2(40, 24) * e), Color("#C4706A"))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-25, -23) * e, p + Vector2(0, -40) * e, p + Vector2(25, -23) * e]), Color("#7A4B2F"))
	c.draw_rect(Rect2(p + Vector2(-5, -15) * e, Vector2(10, 15) * e), Color("#6B4F3A"))
	for x in [-16.0, 8.0]:
		c.draw_rect(Rect2(p + Vector2(float(x), -18) * e, Vector2(8, 8) * e), Color("#FFE39A"))


static func arbol(c: CanvasItem, p: Vector2, e: float) -> void:
	c.draw_rect(Rect2(p + Vector2(-3, -18) * e, Vector2(6, 18) * e), Color("#6B4F3A"))
	for q in [Vector2(-9, -24), Vector2(9, -24), Vector2(0, -33)]:
		c.draw_circle(p + (q as Vector2) * e, 11.0 * e, VERDE if (q as Vector2).x != 0.0 else VERDE.lightened(0.12))


static func monedas(c: CanvasItem, p: Vector2, n: int) -> void:
	for k in range(n):
		c.draw_style_box(CajasCompartidas.caja(Tema.ORO, 3, Color("#B8851A"), 1), Rect2(p.x - 6.0, p.y - 5.0 * float(k + 1), 12, 5))


static func local(c: CanvasItem, p: Vector2, tono: Color) -> void:
	c.draw_rect(Rect2(p.x - 22.0, p.y - 36.0, 44, 36), Color("#D9D4C5"))
	for k in range(6):
		c.draw_rect(Rect2(p.x - 24.0 + 8.0 * float(k), p.y - 36.0, 8, 10), tono if k % 2 == 0 else ArteSalida.PAPEL)
	c.draw_rect(Rect2(p.x - 18.0, p.y - 22.0, 20, 14), Color("#FFE39A"))
	c.draw_rect(Rect2(p.x + 6.0, p.y - 22.0, 11, 22), Color("#7A4B2F"))


static func tubo(c: CanvasItem, p: Vector2, r: float, tono: Color) -> void:
	c.draw_circle(p, r + 3.0, ArteSalida.GRIS)
	c.draw_circle(p, r, ArteSalida.OSCURO)
	c.draw_arc(p, r + 1.0, 0, TAU, 30, tono, 2.0)


static func gota(c: CanvasItem, p: Vector2, r: float, tono: Color) -> void:
	c.draw_circle(p, r, tono)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.86, -r * 0.5), p + Vector2(0, -r * 2.0), p + Vector2(r * 0.86, -r * 0.5)]), tono)


static func auto(c: CanvasItem, p: Vector2, tono: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(0, -9), Vector2(28, 7)), tono)
	c.draw_rect(Rect2(p + Vector2(6, -15), Vector2(15, 7)), tono)
	c.draw_rect(Rect2(p + Vector2(8, -13), Vector2(11, 5)), Color("#E4EFF0"))
	for x in [6.0, 22.0]:
		c.draw_circle(p + Vector2(float(x), -2), 3.4, ArteSalida.OSCURO)
