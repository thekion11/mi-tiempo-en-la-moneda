"""Criterio de tools/i18n_cobertura.py: qué literal de GDScript es un texto que se ve en pantalla (y cuál es un id, un nombre de nodo, un trazo
SVG o el argumento de una función que no muestra nada)."""
import re

LITERAL = re.compile(r'''(&|\^)?"((?:[^"\\]|\\.)*)"''')
NO_UI = re.compile(r"\b(print|prints|printerr|push_error|push_warning|assert|set_meta|get_meta|has_meta|remove_meta|connect|disconnect|"
                   r"emit_signal|load|preload|ResourceLoader\.\w+|add_theme_\w+|get_theme_\w+|has_theme_\w+|remove_theme_\w+|find_child|"
                   r"find_children|get_node|get_node_or_null|has_node|is_in_group|add_to_group|get_setting|has_setting|is_action\w*|"
                   r"get|has|erase|begins_with|ends_with|split|get_slice|replace|contains|find|count|sonar|vibrar|etapa|set_shader_parameter|"
                   r"tween_property|play|callv|has_method|is_class|leer_json|file_exists|open|get_file_as_string|"
                   r"set|property_list|get_indexed|match|compile|search|sub|search_all|InputMap\.\w+|_s|str_campo|ArtePropio\.\w+|"
                   r"fondo_hero|Huella\.\w+|tecla|pantalla|Musica\.\w+|Voces\.\w+|Metricas\.\w+|marcar|visto|ya_visto)\(\s*[^()]*$")
CLAVE_INTERNA = re.compile(r'"(pelo|edad|forma|lentes|barba|rol|rostro|id|tipo|arte|icono|clave|categoria)"\s*:\s*$')
SOLO_ID = re.compile(r"^[a-z0-9_.%/:#\-\[\]{}|<>=+*!?,]*$")
# Lo que nunca es texto: el trazo de un SVG («M12 3.5l2.6 5.3…», solo órdenes de dibujo y números, con al menos un número), una etiqueta de
# marcado («<svg …>», «<path …») y los nombres de clase de las barras de Godot, que van solos en una lista de temas.
TRAZO_SVG = re.compile(r"[Mm]\s*-?[\d.]+[\s,-]*[\d.]+[\sMmLlHhVvCcSsQqTtAaZz\d.,-]*")
MARCADO = re.compile(r"</?(?:svg|path|circle|rect|g|line)\b[^\n]*")
CLASES_GODOT = {"HScrollBar", "VScrollBar"}
MARCAS = re.compile(r"%[-+ 0#]*\d*(?:\.\d+)?[sdifxXc%v]")
BBCODE = re.compile(r"\[/?[a-z_]+(?:=[^\]]*)?\]")


def es_texto(t: str) -> bool:
    ## Criterio de «texto de pantalla»: letras, algo de prosa (espacio, mayúscula inicial o tilde) y que no parezca un id.
    if len(t) < 2 or t.startswith(("res://", "user://", "#", "uid://", "http")) or SOLO_ID.fullmatch(t):
        return False
    if t in CLASES_GODOT or TRAZO_SVG.fullmatch(t) or MARCADO.fullmatch(t) or re.fullmatch(r"[A-Z][a-z]+_", t):  # «Cat_»: prefijo de nodo
        return False
    if not re.search(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]{2,}", t):
        return False
    if re.fullmatch(r"[A-Z][a-z0-9]+[A-Z][A-Za-z0-9]*", t):  # NombreDeNodo
        return False
    if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*\.[A-Za-z_.]+", t) or re.fullmatch(r"[a-z]+_[a-z_0-9]+", t):  # rutas de propiedades e ids
        return False
    return " " in t or bool(re.match(r"[A-ZÁÉÍÓÚÑ¿¡«]", t)) or bool(re.search(r"[áéíóúñ]", t))


def desescapar(t: str) -> str:
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t", '"': '"', "\\": "\\", "'": "'"}.get(m.group(1), "\\" + m.group(1)), t)


def sin_comentario(linea: str) -> str:
    ## Corta el comentario «# …» que no esté dentro de un literal.
    dentro = False
    i = 0
    while i < len(linea):
        c = linea[i]
        if c == "\\" and dentro:
            i += 2
            continue
        if c == '"':
            dentro = not dentro
        elif c == "#" and not dentro:
            return linea[:i]
        i += 1
    return linea
