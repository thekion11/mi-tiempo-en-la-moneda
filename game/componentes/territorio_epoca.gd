class_name TerritorioEpoca
extends RefCounted
## Territorio de la época en el mapa (R2-epocas_cascara, 23-dic-2026; EscenarioCascara.regiones_fuera): las regiones que no eran parte
## de Chile al empezar el gobierno se ven apagadas (MapaChile.atenuadas) y sus ciudades no llevan rótulo (Arica, Iquique y Antofagasta
## antes de 1879; Concepción antes de 1550…). Solo presentación: lee el escenario que viaja en el partido.

const REGION_CIUDAD := {"Arica": "arica", "Iquique": "tarapaca", "Antofagasta": "antofagasta", "La Serena": "coquimbo", "Valparaíso": "valparaiso",
	"Concepción": "biobio", "Pto. Montt": "loslagos", "Punta Arenas": "magallanes"}  # ciudades de data/geo/regiones_mapa.json -> región


static func aplicar(mapa: MapaChile, motor: MotorTurno) -> Array:
	## Apaga en `mapa` las regiones fuera del territorio y quita los rótulos de sus ciudades; devuelve los ids de esas regiones.
	var fuera := EscenarioCascara.regiones_fuera(motor.estado.partido.get("escenario"))
	if fuera.is_empty():
		return fuera
	for id in fuera:
		mapa.atenuadas[String(id)] = true
	mapa._ciudades = mapa._ciudades.filter(func(c: Dictionary) -> bool: return not fuera.has(String(REGION_CIUDAD.get(String(c["nombre"]), ""))))
	return fuera
