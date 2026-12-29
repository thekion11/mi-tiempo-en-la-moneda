#!/usr/bin/env python3
"""Entrada 4 del registro de la semana del 29-dic-2026: las cartas y eventos de siempre que son de deporte, ciencia o cultura no
movían la vitrina (sim/motor_vitrina.gd solo leía el campo «area», que traían 12 cartas y 26 eventos nuevos). Este script arma
data/vitrina_areas.json con las que sí son de esas áreas, cada una con su razón; MotorVitrina.marcar_datos las marca al cargar los
datos (cartas_reales.json no se regenera, D18).

Reglas (en este orden):
1. Obras reales (proyecto_publico): título con estadio, polideportivo, velódromo o gimnasio → deporte; museo, biblioteca, centro
   cultural o teatro → cultura. Peso 1 (una carta de obra o programa vale lo mismo que las cartas de la vitrina).
2. Proyectos de ley reales: materia 29 del boletín (Deportes) → deporte. Peso 0,5: una ley pone reglas, no plata ni recintos.
3. Lista curada (INCLUIR): leyes de otras materias que son de lleno del área (fomento del libro, del audiovisual, sitios de memoria,
   patrimonio cultural inmaterial, institucionalidad de ciencia…), las cartas generales del área y la obra patrimonial de Pisagua.
4. EXCLUIR saca lo que las reglas atrapan sin ser del área (orden público en estadios, ruido, tabaco, homenajes a una persona…).
Eventos: solo lista curada (EVENTOS): la petición de cada ministerio, la carta de la apoderada del gimnasio y la ley de
transferencia tecnológica. Las que no entran y por qué quedan en EXCLUIR y en el informe de la entrada 4.

Uso: python3 tools/marcar_areas_vitrina.py [--verificar]   (--verificar: falla si el archivo no está al día)
"""
import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DATA = RAIZ / "data"
SALIDA = DATA / "vitrina_areas.json"

OBRA_DEPORTE = re.compile(r"estadio|polideportivo|velódromo|gimnasio", re.I)
OBRA_CULTURA = re.compile(r"museo|biblioteca|centro cultural|teatro", re.I)
MATERIA_DEPORTE = "29"
PESO_OBRA, PESO_LEY = 1.0, 0.5

INCLUIR = {  # id: (área, peso, razón)
    "soc_deporte": ("deporte", PESO_OBRA, "Infraestructura deportiva barrial: canchas y recintos."),
    "soc_cultura": ("cultura", PESO_OBRA, "Programa de cultura y patrimonio."),
    "eco_ciencia": ("ciencia", PESO_OBRA, "Fondo de ciencia e innovación."),
    "real_obra_cur_tarapaca_restauracion_ex_carcel_de_pisagua_para_el_centro_de_interpretacion_his": ("cultura", PESO_OBRA, "Restauración patrimonial para un centro de interpretación histórica."),
    "real_ley_17981_35": ("deporte", PESO_LEY, "Modifica la Ley del Deporte (discapacidad en el deporte)."),
    "real_ley_18176_35": ("deporte", PESO_LEY, "Modifica la Ley del Deporte (inclusión de personas con discapacidad)."),
    "real_ley_18325_06": ("deporte", PESO_LEY, "Régimen para nacionalizar deportistas de alto rendimiento."),
    "real_ley_18070_37": ("deporte", PESO_LEY, "Responsabilidad social de las sociedades anónimas deportivas."),
    "real_ley_16441_19": ("ciencia", PESO_LEY, "Institucionalidad de prospectiva basada en conocimiento (modifica la ley del Ministerio de Ciencia)."),
    "real_ley_17982_19": ("ciencia", PESO_LEY, "Uso ético de la IA en la investigación biomédica."),
    "real_ley_15712_10": ("cultura", PESO_LEY, "Asociación iberoamericana de bibliotecas nacionales."),
    "real_ley_16817_05": ("cultura", PESO_LEY, "Fomento a la industria audiovisual."),
    "real_ley_17752_10": ("cultura", PESO_LEY, "Acuerdo de coproducción audiovisual (Costa Rica)."),
    "real_ley_18114_10": ("cultura", PESO_LEY, "Acuerdo de coproducción audiovisual (Brasil)."),
    "real_ley_18628_10": ("cultura", PESO_LEY, "Acuerdo de coproducción audiovisual (Uruguay)."),
    "real_ley_17852_17": ("cultura", PESO_LEY, "Financiamiento de sitios de memoria (ley de Monumentos Nacionales)."),
    "real_ley_18031_24": ("cultura", PESO_LEY, "Fomento a las artes de la visualidad."),
    "real_ley_18094_24": ("cultura", PESO_LEY, "Difusión del folclore y de las expresiones artísticas autóctonas."),
    "real_ley_18267_24": ("cultura", PESO_LEY, "Modifica la ley de fomento de la música chilena (teloneros)."),
    "real_ley_18466_37": ("cultura", PESO_LEY, "Fondo del Libro: acceso a la lectura y al libro."),
    "real_ley_18622_24": ("cultura", PESO_LEY, "Reglas de los fondos públicos de cultura (elegibilidad)."),
    "real_ley_18688_24": ("cultura", PESO_LEY, "Reglas de los fondos públicos de cultura (igualdad y libertad de creación)."),
    "real_ley_18272_37": ("cultura", PESO_LEY, "Declara patrimonio cultural inmaterial (oficio de las descoladoras)."),
    "real_ley_18701_24": ("cultura", PESO_LEY, "Declara patrimonio cultural inmaterial (el caballo chileno)."),
}

EXCLUIR = {  # id: razón (lo atrapa una regla o un buscador de palabras y no es inversión en el área)
    "real_ley_16223_29": "Espectáculos de fútbol profesional: orden público en los estadios, no fomento del deporte.",
    "real_ley_17965_29": "Espectáculos de fútbol profesional: deber de orden y limpieza del público.",
    "real_ley_18375_29": "Ruido de las instalaciones deportivas: protege a los vecinos, restringe el recinto.",
    "real_ley_18347_29": "Control de drogas al personal técnico de clubes profesionales: fiscalización, no fomento.",
    "real_ley_18284_29": "Integridad deportiva y apuestas en línea no autorizadas: fiscalización de apuestas, no fomento.",
    "real_ley_14818_29": "Integridad competitiva en el deporte: sanciona el amaño, fiscalización, no fomento.",
    "real_ley_18229_11": "Desfibriladores obligatorios en el fútbol no profesional: es salud pública, como el tabaco en recintos deportivos.",
    "real_ley_18403_24": "Aumenta penas por delitos contra monumentos nacionales: ley penal, no programa cultural.",
}

NO_MARCADAS = {  # aparecen al buscar por palabras y quedan fuera (para el informe; no las toca ninguna regla)
    "real_ley_18827_11": "Tabaco en recintos deportivos: es salud pública.",
    "real_ley_18808_25": "Multas por alcohol y drogas en espacios públicos: seguridad.",
    "real_ley_18048_06": "Nacionalidad por gracia a una deportista: homenaje a una persona.",
    "real_ley_18864_03": "Rescates en turismo aventura: turismo.",
    "real_ley_16821_19": "Regula los sistemas de IA: regulación de mercado digital, no ciencia.",
    "real_ley_18191_37": "Día Nacional de la Gestión Cultural: efeméride sin programa.",
    "real_ley_18559_37": "Monumento de homenaje a una persona: símbolo, sin programa cultural.",
    "real_ley_18663_24": "Monumento de homenaje a una persona: símbolo, sin programa cultural.",
    "real_ley_18678_24": "Monumento de homenaje a una persona: símbolo, sin programa cultural.",
    "real_ley_18153_24": "Patrimonio biocultural de especies vegetales: patrimonio natural.",
    "real_ley_18177_01": "Olivo de Azapa como patrimonio regional: denominación de origen agrícola.",
    "real_ley_18128_03": "Monedas con patrimonio: es del Banco Central.",
    "real_ley_18166_24": "Visibilidad en conciertos: protección del consumidor.",
    "real_ley_18016_13": "Jornada de trabajadores del cine: ley laboral.",
    "real_ley_18468_13": "Riesgos laborales del audiovisual: ley laboral.",
    "real_ley_14832_24": "Ley de TVN: medios públicos, no cultura.",
    "real_ley_18151_24": "Ley de TVN: medios públicos, no cultura.",
    "real_ley_18356_25": "Festividades y seguridad privada: seguridad.",
    "real_obra_cur_maule_restauracion_escuela_presidente_jose_manuel_balmaceda_curico": "Restauración de una escuela en uso: es educación.",
    "real_obra_cur_maule_restauracion_y_puesta_en_valor_liceo_viejo_de_teno": "Restauración de un liceo en uso: es educación.",
    "real_obra_cur_araucania_mejoramiento_parque_historico_fuerte_puren_puren": "Parque urbano del MINVU: espacio público.",
    "plan_empresa_ia": "Empresa estatal de tecnología: automatización del Estado, no investigación.",
    "evt_fiestas_patrias_a1": "Fiestas Patrias: celebración cívica, no política cultural.",
    "evt_teleton_a2": "Teletón: campaña solidaria.",
}

EVENTOS = {  # id: (área, razón)
    "evt_min_deporte": ("deporte", "Petición del Ministerio del Deporte: apoyo a una candidatura internacional."),
    "evt_min_cultura": ("cultura", "Petición del Ministerio de las Culturas: financiar un festival nacional."),
    "evt_min_ciencia": ("ciencia", "Petición del Ministerio de Ciencia: más fondos para investigación."),
    "evt_hr_vida": ("deporte", "Hoja de ruta: los convenios del gimnasio que abre de noche."),
    "evt_real_20260917_085": ("ciencia", "Ley de transferencia de tecnología y conocimiento: fondo para universidades."),
}


def _leer(n):
    return json.loads((DATA / n).read_text(encoding="utf-8"))


def construir():
    cartas = _leer("cartas.json") + _leer("cartas_reales.json") + _leer("cartas_curadas.json")
    ids = {c["id"] for c in cartas}
    out = []
    for c in cartas:
        if "area" in c or c["id"] in EXCLUIR:
            continue
        meta = c.get("meta") or {}
        x = None
        if c["id"] in INCLUIR:
            x = INCLUIR[c["id"]]
        elif meta.get("tipo") == "proyecto_publico" and OBRA_DEPORTE.search(c["titulo"]):
            x = ("deporte", PESO_OBRA, "Obra deportiva (regla 1: estadio, polideportivo, velódromo o gimnasio).")
        elif meta.get("tipo") == "proyecto_publico" and OBRA_CULTURA.search(c["titulo"]):
            x = ("cultura", PESO_OBRA, "Obra cultural (regla 1: museo, biblioteca, centro cultural o teatro).")
        elif str(meta.get("boletin", "")).endswith("-" + MATERIA_DEPORTE):
            x = ("deporte", PESO_LEY, "Proyecto de ley de la materia Deportes (regla 2).")
        if x:
            out.append({"id": c["id"], "area": x[0], "peso": x[1], "titulo": c["titulo"], "razon": x[2]})
    faltan = [i for i in list(INCLUIR) + list(EXCLUIR) if i not in ids]
    eventos = {e["id"]: e for e in _leer("eventos.json") + _leer("juego_eventos_reales.json")}
    faltan += [i for i in EVENTOS if i not in eventos]
    if faltan:
        sys.exit("ids que ya no existen: " + ", ".join(faltan))
    evs = [{"id": i, "area": a, "titulo": eventos[i]["titulo"], "razon": r} for i, (a, r) in EVENTOS.items()]
    return {
        "nota": "Entrada 4 (29-dic-2026): cartas y eventos de siempre que son de deporte, ciencia o cultura. MotorVitrina.marcar_datos les pone "
                "«area» al cargar (y a las cartas «area_peso»: la fracción de vitrina › nivel › por_carta que suben). Generado por "
                "tools/marcar_areas_vitrina.py (reglas y razones ahí); no editar a mano. Títulos y razones son notas de desarrollo, no texto del juego.",
        "cartas": sorted(out, key=lambda x: (x["area"], x["id"])),
        "eventos": evs,
    }


def main():
    texto = json.dumps(construir(), ensure_ascii=False, indent=1) + "\n"
    if "--verificar" in sys.argv:
        if not SALIDA.exists() or SALIDA.read_text(encoding="utf-8") != texto:
            sys.exit("data/vitrina_areas.json no está al día: python3 tools/marcar_areas_vitrina.py")
        print("vitrina_areas.json al día")
        return
    SALIDA.write_text(texto, encoding="utf-8")
    d = json.loads(texto)
    for a in ("deporte", "ciencia", "cultura"):
        cs = [c for c in d["cartas"] if c["area"] == a]
        print(f"{a}: {len(cs)} cartas ({sum(1 for c in cs if c['peso'] == PESO_OBRA)} de peso 1), "
              f"{sum(1 for e in d['eventos'] if e['area'] == a)} eventos")


if __name__ == "__main__":
    main()
