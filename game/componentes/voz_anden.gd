class_name VozAnden
extends RefCounted
## Lo que comenta alguien que espera en el andén, según lo llena que va la estación (humor de la vida diaria, sin personas reales). La frase
## es fija para cada estación mientras no cambie cómo va. Solo presentación.

const FRASES := {
	"vacia": ["Voy con todo el espacio para mi mochila.", "Saludé al subir y me respondió el eco.", "Hay tanto espacio que me cambié tres veces de asiento."],
	"comoda": ["Hoy me senté. En la casa no me creen.", "Leí tres páginas sin que nadie me empujara el codo.", "Llegué con la ropa sin una arruga. Milagro."],
	"llena": ["Voy de pie, pero respiro. Se agradece.", "Quedaba un espacio y lo ocupó mi bolso.", "Si alguien estornuda, se mueve el pasillo entero."],
	"apretada": ["Ya sé qué almorzó quien va a mi lado.", "Me bajé una estación después: antes no pude.", "Creo que mi mochila se bajó antes que yo."],
	"saturada": ["Pasaron tres y no cupe en ninguno.", "Hice la fila para llegar a la fila.", "Voy a pedir almuerzo aquí, esto va para largo."],
}
const NOCHE := ["Salí del turno a la una y tuve cómo volver.", "A esta hora sobra espacio y nadie se queja.", "Se acabó correr para alcanzar el último."]


static func frase(clave: String, estacion: String, noche: bool) -> String:
	## Sin traducir: la etiqueta que la muestra la traduce.
	var lista: Array = NOCHE if noche and clave in ["vacia", "comoda"] else FRASES.get(clave, FRASES["comoda"])
	return String(lista[Huella.fnv32(estacion + clave) % lista.size()])
