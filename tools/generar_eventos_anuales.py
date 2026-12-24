#!/usr/bin/env python3
"""Eventos anuales de los años 2 a 4 (D8 y ceremonias del calendario presidencial, 9-dic-2026).

Agrega a data/eventos.json, de forma idempotente, eventos programados cortos con una
decisión de efecto chico. Día 1 = 11 de marzo del año 1; cada año suma 365 días, igual
que los eventos anuales existentes (Cuenta Pública: 83, 448, 814, 1179).
Uso: python3 tools/generar_eventos_anuales.py
"""
import datetime, json, pathlib

D = pathlib.Path(__file__).resolve().parent.parent / "data"
INICIO = datetime.date(2026, 3, 11)
FIC = "fuentes.json#ficticio_2026"
ULTIMO_DIA = 1449  # la última semana del mandato (días 1450 a 1456) queda para el cierre


def dia(anio_gob, mes, d):
    # fecha real dentro del año anio_gob de gobierno (11 de marzo a 10 de marzo), día 1 = 11-mar-2026 (§EL)
    anio = 2025 + anio_gob + (0 if (mes, d) >= (3, 11) else 1)
    return (datetime.date(anio, mes, d) - INICIO).days + 1


def ef(**k):
    return [{"ind": i, "delta": v} for i, v in k.items()]


def op(texto, **k):
    return {"texto": texto, "efectos": ef(**k)}


# (clave, mes, día, hora, familia, título, descripción, opciones, años)
ANUALES = [
    ("incendios_temporada", 1, 10, "08:00", "naturaleza", "Plan de la temporada de incendios",
     "Empieza el peak de incendios forestales. CONAF y Senapred piden definir el despliegue del verano.",
     [op("Reforzar brigadas y aviones desde ahora", fiscal=-1, aprobacion=1),
      op("Plan habitual con alerta temprana", capital=1),
      op("Delegar en los gobiernos regionales", cohesion=-1, capital=2)]),
    ("receso_legislativo", 2, 2, "10:00", "politica", "Receso legislativo de febrero",
     "El Congreso entra en su semana distrital larga de febrero. La agenda se detiene hasta marzo.",
     [op("Aprovechar para recorrer regiones", capital=-1, aprobacion=1),
      op("Preparar en silencio la agenda de marzo", capital=1),
      op("Pedir a la coalición que no se vaya de vacaciones", cohesion=-1, aprobacion=0.5)]),
    ("vuelta_clases", 3, 4, "08:00", "social", "Vuelta a clases",
     "Comienza el año escolar: el Ministerio de Educación revisa transporte escolar, alimentación y matrículas.",
     [op("Inaugurar el año escolar en una escuela pública", capital=-1, aprobacion=1),
      op("Enviar a la ministra o ministro de Educación", capital=1)]),
    ("aniversario_fach", 3, 21, "11:00", "institucion", "Aniversario de la Fuerza Aérea",
     "La Fuerza Aérea celebra su aniversario con una ceremonia en su escuela.",
     [op("Asistir a la ceremonia", capital=-1, cohesion=1),
      op("Enviar a la ministra o ministro de Defensa", capital=1, cohesion=-1)]),
    ("aniversario_carabineros", 4, 27, "11:00", "institucion", "Aniversario de Carabineros",
     "Carabineros celebra un nuevo aniversario institucional y espera un discurso sobre seguridad.",
     [op("Discurso de respaldo a la institución", cohesion=1, aprobacion=0.5),
      op("Discurso de respaldo con llamado a la reforma policial", cohesion=-1, capital=1),
      op("Enviar a la ministra o ministro de Seguridad", capital=1, cohesion=-1)]),
    ("glorias_navales", 5, 21, "10:00", "institucion", "Glorias Navales",
     "21 de mayo: homenaje a los héroes de Iquique en Valparaíso, frente a la Armada.",
     [op("Discurso conciliador", cohesion=1),
      op("Discurso confrontacional contra la oposición", capital=1, cohesion=-1, aprobacion=-0.5)]),
    ("temporal_invierno", 7, 8, "06:00", "naturaleza", "Sistema frontal en la zona centro sur",
     "Lluvias y viento dejan cortes de luz y anegamientos. Los alcaldes piden apoyo.",
     [op("Visitar la zona afectada", capital=-1, aprobacion=1),
      op("Coordinar desde Senapred sin viajar", capital=1),
      op("Cadena nacional para pedir prevención", capital=-1, aprobacion=0.5, cohesion=0.5)]),
    ("te_deum_evangelico", 9, 13, "11:00", "social", "Te Deum evangélico",
     "Las iglesias evangélicas celebran su Te Deum por Fiestas Patrias e invitan al gobierno.",
     [op("Asistir con el gabinete", capital=-1, cohesion=1),
      op("Asistir y defender la agenda del gobierno", aprobacion=0.5, cohesion=-1),
      op("Enviar a una ministra o ministro", capital=1, cohesion=-1)]),
    ("asamblea_onu", 9, 22, "09:00", "externo", "Asamblea General de la ONU",
     "Nueva York: la semana de alto nivel de Naciones Unidas espera el discurso de Chile.",
     [op("Viajar y hablar de cambio climático", capital=-1, aprobacion=0.5),
      op("Viajar y hablar de comercio y litio", capital=-1, cohesion=0.5),
      op("Enviar a la Cancillería en tu representación", capital=1)]),
    ("licenciaturas", 12, 10, "11:00", "institucion", "Licenciaturas de las escuelas matrices",
     "Las escuelas matrices de las Fuerzas Armadas y de Orden gradúan a sus nuevos oficiales.",
     [op("Presidir las licenciaturas", capital=-1, cohesion=1),
      op("Presidir solo la de Carabineros", cohesion=0.5),
      op("Delegar en el ministerio de Defensa", capital=1, cohesion=-0.5)]),
    ("teleton", 12, 1, "20:00", "social", "Teletón",
     "La campaña solidaria llega a su cierre en el Estadio Nacional y el país mira la cifra final.",
     [op("Ir al cierre y aportar como persona", aprobacion=0.5),
      op("Saludar por video", capital=0.5),
      op("No participar", cohesion=-0.5, capital=1)]),
    ("anio_nuevo", 12, 31, "23:00", "politica", "Mensaje de Año Nuevo",
     "Último día del año: el país espera un saludo y un balance del gobierno.",
     [op("Mensaje conciliador por cadena nacional", cohesion=1),
      op("Mensaje de logros y metas", capital=1, aprobacion=-0.5),
      op("Saludo breve en redes", capital=0.5)]),
]

CUMBRES = {  # una cumbre principal por año (ítem 163 de MEJORAS_PRUEBA_03DIC)
    2: ("cumbre_apec", 11, 14, "Cumbre de APEC", "Los líderes de Asia Pacífico se reúnen y Chile busca acuerdos de comercio."),
    3: ("cumbre_celac", 4, 10, "Cumbre de la CELAC", "América Latina y el Caribe se reúnen y Chile debe fijar su postura regional."),
    4: ("cumbre_mercosur", 7, 2, "Cumbre del Mercosur", "Chile asiste como Estado asociado a la cumbre semestral del Mercosur."),
}


def evento(clave, anio, mes, d, hora, familia, titulo, desc, opciones):
    return {"id": f"evt_{clave}_a{anio}", "tipo": "programado", "dia_objetivo": dia(anio, mes, d),
            "hora_etiqueta": hora, "peso_sorteo": 1.0, "titulo": titulo, "descripcion": desc, "votacion": None,
            "efectos_base": [], "etapa": "gobierno", "fuente": FIC, "opciones": opciones, "familia": familia, "ceremonia": True}


def nuevos():
    out = []
    for anio in (2, 3, 4):
        for (clave, mes, d, hora, fam, tit, desc, ops) in ANUALES:
            if dia(anio, mes, d) > ULTIMO_DIA:
                continue
            out.append(evento(clave, anio, mes, d, hora, fam, tit, desc, ops))
        c, mes, d, tit, desc = CUMBRES[anio]
        out.append(evento(c, anio, mes, d, "09:00", "externo", tit, desc, [
            op("Asistir y firmar acuerdos", capital=-1, fiscal=0.5),
            op("Asistir con un discurso de integración", capital=-1, cohesion=0.5),
            op("Enviar a la Cancillería en tu representación", capital=1)]))
    m = evento("mitad_mandato", 3, 3, 11, "11:00", "politica", "Mitad del mandato",
               "Se cumplen dos años de gobierno. Los medios hacen el balance y la coalición pide un nuevo impulso.",
               [op("Cambio de gabinete simbólico", capital=-1, cohesion=1, aprobacion=0.5),
                op("Defender lo hecho y seguir igual", capital=1, cohesion=-0.5),
                op("Anunciar las prioridades de la segunda mitad", aprobacion=0.5)])
    m["dia_objetivo"] = dia(3, 3, 11)
    out.append(m)
    # ítem 164: litio a precio récord (aleatorio, sin cifras)
    out.append({"id": "evt_eco_litio_record", "tipo": "aleatorio_semilla", "dia_objetivo": None, "hora_etiqueta": "09:00",
                "peso_sorteo": 0.05, "titulo": "El litio sube a precio récord",
                "descripcion": "El precio internacional del litio se dispara y los ingresos fiscales por royalty suben (ilustrativo).",
                "votacion": None, "efectos_base": [], "etapa": "gobierno", "fuente": FIC, "familia": "economia",
                "opciones": [op("Ahorrar el excedente en el fondo de estabilización", fiscal=1),
                             op("Gastar en las regiones productoras", fiscal=-0.5, aprobacion=1),
                             op("Anunciarlo como logro del gobierno", capital=1, cohesion=-0.5)]})
    return out


CUENTA_DESC = ("1 de junio: das cuenta al Congreso Pleno del estado de la Nación (Art. 24). Después, en cadena nacional, eliges qué "
               "anuncias: lo que prometas se te recordará.")
CATASTROFE = {"texto": "Cadena nacional y visita a la zona de catástrofe",
              "efectos": ef(capital=-1, aprobacion=1.5, cohesion=0.5)}


def main():
    ruta = D / "eventos.json"
    datos = json.load(open(ruta, encoding="utf-8"))
    ids = {e["id"] for e in datos}
    for e in datos:
        if e["id"].startswith("evt_cuenta_publica_a"):
            # Ronda 13 («Súmalas todas», 16-dic-2026): la decisión de la Cuenta Pública pasa a los anuncios del discurso en cadena
            # nacional (sim/cuenta_publica.gd); el evento queda como la ceremonia ante el Congreso Pleno.
            e.pop("opciones", None)
            e["descripcion"] = CUENTA_DESC
            if e["id"] != "evt_cuenta_publica_a1":
                e["fuente"] = "fuentes.json#cpr_chile_2026"
                e["efectos_base"] = ef(capital=2, aprobacion=1)
        if e["id"] in ("evt_cuenta_publica_a2", "evt_cuenta_publica_a3", "evt_cuenta_publica_a4"):
            e["ceremonia"] = True  # no consume el cupo de decisiones aleatorias (director_eventos)
        if e["id"] in ("evt_ext_terremoto", "evt_ext_incendio") and all(o["texto"] != CATASTROFE["texto"] for o in e["opciones"]):
            e["opciones"].append(CATASTROFE)
    pos = {e["id"]: i for i, e in enumerate(datos)}
    for e in nuevos():
        if e["id"] in pos:
            datos[pos[e["id"]]] = e
        else:
            datos.append(e)
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump(datos, f, ensure_ascii=False, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()
