class_name AlcaldiasTexto
extends RefCounted
## Alcaldías visibles en la ficha de la región (issue #111; docs/MEJORAS_PRUEBA_03DIC.md crítica 8): antes las alcaldías
## existían solo como conteo dentro de MotorIntermedias. Sin sistema nuevo: lee data/leyes.json › intermedias › alcaldias
## (comunas por región, Servel) y, después de las municipales de la partida, el resultado guardado en estado.intermedias.


static func linea(motor: MotorTurno, region_id: String) -> String:
	## «Alcaldías: 12 de 30 afines» tras las municipales; antes, «30 comunas · municipales en N semanas» (o solo las comunas).
	var cfg: Dictionary = motor.catalogo_leyes.get("intermedias", {})
	var total := int(cfg.get("alcaldias", {}).get(region_id, 0))
	if total <= 0:
		return ""
	var res: Dictionary = motor.intermedias.resultado()
	for f in res.get("regiones", []):
		if String(f.get("id", "")) == region_id and f.has("alcaldias_oficialismo"):
			var afines := int(f["alcaldias_oficialismo"])
			return Idioma.t("Alcaldías: %d de %d %s") % [afines, int(f.get("alcaldias_total", total)), Idioma.t("afín") if afines == 1 else Idioma.t("afines")]
	var prox: Dictionary = motor.intermedias.proxima()
	var comunas := Tema.cuantos(total, "comuna", "comunas")
	if motor.estado.etapa == "gobierno" and prox.has("semanas_restantes") and int(prox["semanas_restantes"]) > 0:
		return Idioma.t("%s · municipales en %s") % [comunas, Tema.cuantos(int(prox["semanas_restantes"]), "semana", "semanas")]
	return comunas



static func gobernador(motor: MotorTurno, region_id: String) -> String:
	## Mejora #137: «Gobernación regional: oficialismo» (u «oposición», o «en segunda vuelta») tras las regionales de la
	## partida; vacío antes. Lee el resultado guardado en estado.intermedias, sin sistema nuevo.
	var res: Dictionary = motor.intermedias.resultado()
	for f in res.get("regiones", []):
		if String(f.get("id", "")) == region_id and f.has("gobernador"):
			var g := String(f["gobernador"])
			var txt := {"oficialismo": Idioma.t("la gana el oficialismo"), "oposicion": Idioma.t("la gana la oposición"), "segunda_vuelta": Idioma.t("se define en segunda vuelta")}
			return Idioma.t("Gobernación regional: ") + String(txt.get(g, g))
	return ""

## Lista de bots #8: alcaldes visibles sin pantalla nueva. Dos comunas reales por región (la capital regional y otra grande)
## con alcaldes de NOMBRE FICTICIO (personajes de pantalla, CLAUDE.md §2); se rotula «ilustrativo». Son los mismos de data/regiones_voz.json (voces
## regionales, 14-dic-2026; cinco son del elenco ampliado): tests/test_regiones_voz.gd revisa que coincidan.
const ALCALDES := {
	"arica": [["Arica", "Marta Quispe"], ["Putre", "Óscar Mamani"]],
	"tarapaca": [["Iquique", "Renato Ugarte"], ["Alto Hospicio", "Gloria Cayo"]],
	"antofagasta": [["Antofagasta", "Karina Gajardo"], ["Calama", "Hernán Tapia"]],
	"atacama": [["Copiapó", "Sergio Callejas"], ["Vallenar", "Inés Araya"]],
	"coquimbo": [["La Serena", "Paula Rojo"], ["Coquimbo", "Julio Pizarro"]],
	"valparaiso": [["Valparaíso", "Leonardo Rivas"], ["Viña del Mar", "Tomás Lagarrigue"]],
	"metropolitana": [["Santiago", "Elena Valdivieso"], ["Puente Alto", "Claudio Bahamondes"]],
	"ohiggins": [["Rancagua", "Andrés Moraga"], ["San Fernando", "Teresa Lizana"]],
	"maule": [["Talca", "Rodrigo Vergara"], ["Curicó", "Ana Mella"]],
	"nuble": [["Chillán", "Patricia Fuentealba"], ["San Carlos", "Luis Venegas"]],
	"biobio": [["Concepción", "Ricardo Sepúlveda"], ["Los Ángeles", "Carmen Jofré"]],
	"araucania": [["Temuco", "Ana María Catrileo"], ["Villarrica", "Diego Henríquez"]],
	"losrios": [["Valdivia", "Isabel Klein"], ["La Unión", "Pedro Asenjo"]],
	"loslagos": [["Puerto Montt", "Jorge Oyarzo"], ["Osorno", "Verónica Schulz"]],
	"aysen": [["Coyhaique", "Daniela Millar"], ["Aysén", "Raúl Cárcamo"]],
	"magallanes": [["Punta Arenas", "Claudio Ivelic"], ["Puerto Natales", "Sofía Vukasovic"]],
}


static func alcaldes(region_id: String) -> String:
	## «Alcaldes: Temuco, Ana María Catrileo · Villarrica, Diego Henríquez»; vacío si la región no está. Los nombres son ficticios:
	## quien lo muestra agrega la nota al pie (FilasUI.nota, #196).
	var partes: PackedStringArray = []
	for par in ALCALDES.get(region_id, []):
		partes.append("%s, %s" % [par[0], par[1]])
	return "" if partes.is_empty() else Idioma.t("Alcaldes: ") + " · ".join(partes)
