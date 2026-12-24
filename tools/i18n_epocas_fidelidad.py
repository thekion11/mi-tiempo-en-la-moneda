#!/usr/bin/env python3
"""Revisión de fidelidad de la capa inglesa de las épocas (data/i18n/en/epocas_*.json frente a data/epocas/*.json).

En cada par español/inglés compara:
- cifras: todas las secuencias de dígitos, con los separadores normalizados (1.102 = 1,102; 55,99 = 55.99): mismo multiconjunto;
- nombres propios: cada palabra con mayúscula que no abre la oración tiene que estar en el inglés tal cual, o su traducción
  conocida (GLOSARIO: Congreso -> Congress, Ejército -> Army…); si no, se lista;
- negación y duda: si el español dice que algo no está probado, en disputa o que no se sabe, el inglés tiene que decirlo.
Las excepciones justificadas van en EXCEPCIONES (archivo|ruta -> motivo).

Uso: python3 tools/i18n_epocas_fidelidad.py [--todo] [--verificar]   (--todo lista también las excepciones)
"""
import json
import re
import sys
import unicodedata

import i18n_epocas as E

NUMERO = re.compile(r"\d+(?:[.,]\d+)*")
PALABRA = re.compile(r"[A-ZÁÉÍÓÚÑÜ][A-Za-zÁÉÍÓÚÑÜáéíóúñü'\-]+")
DUDA = [(re.compile(r"no (se )?(está |fue |ha sido )?(probad|demostrad|acreditad)|no se sabe|no se conoce|en disputa|se discute|disputad"
                    r"|no hay consenso|sin pruebas|se desconoce|incierto|no está claro", re.I),
         re.compile(r"not (been )?(proven|established|known|clear)|disputed|in dispute|debated|no consensus|without (proof|evidence)"
                    r"|unknown|uncertain|unclear|not certain|debate", re.I))]
# Palabras con mayúscula en español que en inglés se escriben de otro modo (cualquiera de las variantes vale).
GLOSARIO = {
    "Congreso": ["Congress"], "Ejército": ["Army", "army"], "Estado": ["State", "state"], "Senado": ["Senate"], "Cámara": ["Chamber", "House"],
    "Presidente": ["President"], "Presidenta": ["President"], "Iglesia": ["Church"], "Armada": ["Navy"], "Ley": ["Law"], "Leyes": ["Laws"],
    "Decreto": ["Decree"], "Corte": ["Court"], "Suprema": ["Supreme"], "Constitución": ["Constitution"], "Fuerzas": ["Forces"],
    "Armadas": ["Armed"], "Ministerio": ["Ministry"], "Banco": ["Bank"], "Central": ["Central"], "Mundial": ["World"], "Rey": ["King"],
    "Corona": ["Crown"], "Virreinato": ["Viceroyalty"], "Virrey": ["Viceroy"], "Perú": ["Peru"], "Consejo": ["Council"], "Indias": ["Indies"],
    "Comisión": ["Commission"], "Nacional": ["National"], "Unidos": ["United"], "Estados": ["States"], "España": ["Spain"],
    "Gran": ["Great"], "Depresión": ["Depression"], "Guerra": ["War"], "Pacífico": ["Pacific"], "Junta": ["Junta"], "Militar": ["Military"],
    "Gobierno": ["Government", "government"], "Reino": ["Kingdom", "kingdom"], "Colonia": ["Colony", "colonial", "Colonia"],
    "Unión": ["Union"], "Europea": ["European"], "Sur": ["South", "south"], "Norte": ["North", "north", "Norte"], "Chico": ["Chico"],
    "Asamblea": ["Assembly"], "General": ["General"], "Naciones": ["Nations"], "Unidas": ["United"], "Secretaría": ["Secretariat"],
    "Subsecretaría": ["Undersecretariat"], "Interior": ["Interior"], "Hacienda": ["Finance", "Treasury", "Hacienda"], "Real": ["Royal", "Real"],
    "Escuadra": ["Fleet", "Squadron", "squadron"], "Fuerza": ["Force"], "Aérea": ["Air"], "Comandante": ["Commander"], "Jefe": ["Chief"],
    "Partido": ["Party", "Partido"], "Partidos": ["Parties", "Partidos"], "Frente": ["Front", "Frente"], "Patriótico": ["Patriotic"],
    "Plan": ["Plan"], "Laboral": ["Labor"], "Programa": ["Program", "Programa"], "Empleo": ["Employment"], "Mínimo": ["Minimum"],
    "Código": ["Code"], "Aguas": ["Water"], "Minería": ["Mining"], "Tribunal": ["Tribunal", "Court"], "Calificador": ["Calificador"],
    "Biblioteca": ["Library"], "Vicaría": ["Vicaría", "Vicariate"], "Solidaridad": ["Solidaridad", "Solidarity"], "Paz": ["Peace", "Paz"],
    "Comité": ["Committee", "Comité"], "Pro": ["Pro"], "Mesa": ["Table"], "Diálogo": ["Dialogue"], "Acuerdo": ["Agreement"],
    "Transición": ["Transition"], "Plena": ["Full"], "Democracia": ["Democracy"], "Agencia": ["Agency"], "Calidad": ["Quality"],
    "Superintendencia": ["Superintendency"], "Educación": ["Education"], "Sistema": ["System"], "Servicio": ["Service"], "Servicios": ["Services"],
    "Locales": ["Local"], "Pública": ["Public"], "Público": ["Public"], "Alta": ["Alta", "Senior"], "Dirección": ["Dirección", "Directorate", "Management"],
    "Instituto": ["Institute", "Instituto"], "Juventud": ["Youth"], "Mujer": ["Women"], "Equidad": ["Equity"], "Género": ["Gender"],
    "Ciencia": ["Science"], "Tecnología": ["Technology"], "Conocimiento": ["Knowledge"], "Innovación": ["Innovation"], "Deporte": ["Sport"],
    "Desarrollo": ["Development"], "Social": ["Social"], "Planificación": ["Planning"], "Cooperación": ["Cooperation"],
    "Defensoría": ["Ombudsman", "Defensoría"], "Derechos": ["Rights"], "Niñez": ["Children", "Niñez"], "Migración": ["Migration"],
    "Extranjería": ["Foreigners"], "Migraciones": ["Migration"], "Fondo": ["Fund"], "Reconstrucción": ["Reconstruction"],
    "Ingreso": ["Income"], "Familiar": ["Family"], "Emergencia": ["Emergency"], "Ético": ["Ethical"], "Prevención": ["Prevention"],
    "Respuesta": ["Response"], "Desastres": ["Disaster"], "Reforma": ["Reform"], "Agraria": ["Agrarian"], "Administrativa": ["Administrative"],
    "Corporación": ["Corporation"], "Reparación": ["Reparation"], "Reconciliación": ["Reconciliation"], "Indígena": ["Indigenous"],
    "Cobre": ["Copper"], "Profesionales": ["Professionals"], "Estatuto": ["Statute"], "Procesal": ["Procedure"], "Penal": ["Criminal"],
    "Compras": ["Procurement"], "Contratación": ["Contracting"], "Transparencia": ["Transparency"], "Solidaria": ["Solidarity"],
    "Legión": ["Legion"], "Mérito": ["Merit"], "Academia": ["Academy"], "Expedición": ["Expedition"], "Libertadora": ["Liberating"],
    "Director": ["Director"], "Supremo": ["Supreme"], "Reglamento": ["Regulation"], "Constitucional": ["Constitutional"], "Provisorio": ["Provisional"],
    "Casa": ["House"], "Huérfanos": ["Orphans"], "Camino": ["Camino", "road"], "Audiencia": ["Audiencia"], "Reconquista": ["Reconquest"],
    "Vindicación": ["Vindication"], "Patria": ["Patria"], "Vieja": ["Vieja"], "Biblioteca Nacional": ["National Library"],
    "Independencia": ["Independence"], "Río": ["Río"], "Plata": ["Plata"], "Nueva": ["New", "Nueva"], "Fernando": ["Ferdinand"],
    "Concertación": ["Concertación", "Coalition"], "Sí": ["Yes"], "No": ["No"], "Comando": ["Command"], "Humanista": ["Humanist"],
    "Unidad": ["Unity"], "Popular": ["Popular"], "Atlántico": ["Atlantic"], "Corea": ["Korea"], "México": ["Mexico"], "Canadá": ["Canada"],
    "Fuerzas Armadas": ["Armed Forces"], "Operación": ["Operation"], "Albania": ["Albania"], "Plaza": ["Plaza"], "Armas": ["Armas"],
    "Gremios": ["Guilds"], "Universidad": ["Universidad", "University"], "Felipe": ["Felipe"], "Liceo": ["Liceo"], "Escuela": ["School"],
    "Lo": [], "En": [], "El": [], "La": [], "Los": [], "Las": [], "Un": [], "Una": [], "Con": [], "Sin": [], "Tras": [], "Desde": [],
}
GLOSARIO.update({  # traducciones conocidas de palabras de instituciones, fuentes y nombres de reyes y papas (Carlos III = Charles III)
    "Historia": ["History", "Historia"], "Reseñas": ["biographies", "biographical", "Reseñas"], "República": ["Republic", "republic"],
    "Legislativa": ["Legislative"], "Relaciones": ["Relations", "Affairs"], "Justicia": ["Justice", "Justicia"],
    "Exteriores": ["Foreign", "Exteriores"], "Alianza": ["Alliance", "Alianza"], "PIB": ["GDP"], "Procesos": ["processes", "Procesos"],
    "Instrucción": ["Instruction", "Education"], "Caja": ["Fund", "Bank", "Caja"], "Socialista": ["Socialist", "Socialista"],
    "Públicas": ["Public"], "Obras": ["Works"], "Economía": ["Economy", "Economics"], "Trabajo": ["Labor", "Work", "Trabajo"],
    "Marina": ["Navy"], "Londres": ["London", "Londres"], "Pleno": ["Plenary", "Full"], "Defensa": ["Defense", "Defence"],
    "DC": ["Christian Democrat", "DC"], "Obrero": ["Workers", "Worker", "Obrero"], "Democrático": ["Democratic", "Democrático"],
    "Coalición": ["Coalition", "Coalición"], "Diputados": ["Deputies"], "Colonización": ["Colonization"], "Primera": ["First"],
    "Ejecutivo": ["Executive"], "Cristiana": ["Christian", "Cristiana"], "Comunista": ["Communist", "Comunista"], "Salud": ["Health"],
    "Europa": ["Europe"], "Culto": ["Worship"], "Centenario": ["Centenary", "Centennial"], "Tratado": ["Treaty"], "Tierras": ["Lands"],
    "Renovación": ["Renewal", "Renovación"], "PDC": ["PDC", "Christian Democrat"], "Higiene": ["Hygiene"],
    "Democrática": ["Democratic", "Democrática"], "Crédito": ["Credit"], "Convención": ["Convention"], "Contraloría": ["Comptroller"],
    "Artes": ["Arts"], "Seguro": ["Insurance"], "Seguridad": ["Security"], "Oficina": ["Office"], "Obrera": ["Workers", "Labor", "Obrera"],
    "Fomento": ["Development", "Fomento", "Promotion"], "Agrario": ["Agrarian", "Agrario"], "Sede": ["See"], "Santa": ["Holy", "Santa"],
    "Presidencia": ["Presidency"], "PC": ["PC", "Communist"], "Industria": ["Industry"], "Departamento": ["Department"],
    "Constituyente": ["Constituent"], "Confederación": ["Confederation"], "Comuna": ["Commune", "Municipality"],
    "Computación": ["Computer"], "Ciencias": ["Science"], "Autónoma": ["Autonomous"], "Alimentación": ["Food"], "Alemania": ["Germany"],
    "Vivienda": ["Housing"], "Verdad": ["Truth"], "Tortura": ["Torture"], "Termal": ["Spa", "Thermal"], "Sociedad": ["Society", "Company"],
    "Sociedades": ["Companies", "Societies"], "Secretario": ["Secretary"], "Salubridad": ["Health", "Salubridad"],
    "Prisión": ["Imprisonment"], "Precios": ["Price", "Prices"], "Perú-Boliviana": ["Peru-Bolivian"], "Oficios": ["Trades", "Crafts"],
    "Obreras": ["Workers"], "ONU": ["UN"], "Laborista": ["Labor", "Laborista"], "Internacional": ["International"], "Humanos": ["Human"],
    "Habitaciones": ["Housing", "Dwellings"], "Gubernativa": ["Government"], "Garantías": ["Guarantees", "Guarantee"],
    "Ferrocarril": ["Railway", "Railroad"], "Femenino": ["Women", "Female"], "EE": ["US", "United States"], "UU": ["US", "United States"],
    "Cívico": ["Civic"], "Conservador": ["Conservative", "Conservador"], "Compañía": ["Company", "Society"],
    "Barrio": ["District", "Neighborhood", "Barrio"], "Bancos": ["Banks"], "Anónimas": ["Corporations", "Companies"],
    "Ahorros": ["Savings"], "Aduana": ["Customs"], "Acta": ["Act", "Record"], "Vaticano": ["Vatican"], "Urbanismo": ["Urban"],
    "UP": ["UP", "Popular Unity"], "Transportes": ["Transport"], "Teléfonos": ["Telephone"], "Sismológico": ["Seismological"],
    "Rojo": ["Red"], "Republicana": ["Republican"], "Regencia": ["Regency"], "Previsión": ["Welfare", "Social Security", "Insurance"],
    "Plenipotenciarios": ["Plenipotentiar"], "Permanente": ["Permanent"], "Pascua": ["Easter"], "Juan": ["John", "Juan"],
    "Pablo": ["Paul", "Pablo"], "Carlos": ["Charles", "Carlos"], "PS": ["PS", "Socialist"], "Orgánico": ["Organic"], "Nación": ["Nation"],
    "Municipalidades": ["Municipalities"], "Movimiento": ["Movement"], "Mayo": ["May"], "Legislador": ["Legislator", "Lawgiver"],
    "Izquierda": ["Left", "Izquierda"], "Italia": ["Italy"], "Internacionales": ["International"], "Hornos": ["Kilns", "Hornos"],
    "Hipotecario": ["Mortgage"], "Habitación": ["Housing"], "Gaceta": ["Gazette"], "Eje": ["Axis"], "Demócrata": ["Democrat", "Demócrata"],
    "Corfo": ["Corfo", "Development Corporation"], "Cementerio": ["Cemetery"], "Bellas": ["Fine"], "Auxilio": ["Aid", "Relief"],
    "Amnistía": ["Amnesty"], "Amistad": ["Friendship"], "Agricultura": ["Agriculture"], "Abastecimiento": ["Supply"],
    "ALALC": ["LAFTA", "ALALC"], "Única": ["Single", "Sole", "Única"], "Víctimas": ["Victims"], "Vías": ["Routes", "Roads"],
    "Vacuna": ["Vaccine"], "Técnica": ["Technical"], "Turismo": ["Tourism"], "Trabajadores": ["Workers"],
    "Telecomunicaciones": ["Telecommunications"], "Tasa": ["Rate", "Tariff", "Tasa"], "Subsistencias": ["Subsistence", "Provisions"],
    "Sindical": ["Union"], "Sevilla": ["Seville"], "Segunda": ["Second"], "Sanitario": ["Health", "Sanitary"], "Salitrera": ["Nitrate"],
    "Sala": ["Chamber"], "Roma": ["Rome"], "Republicano": ["Republican", "Republicano"], "Republicanas": ["Republican"],
    "Regimiento": ["Regiment"], "Rechazo": ["Reject"], "Pueblo": ["People", "Pueblo"], "Propaganda": ["Propaganda"],
    "Promoción": ["Promotion"], "Progreso": ["Progress"], "Profesores": ["Teachers"], "Primaria": ["Primary"],
    "Preventiva": ["Preventive"], "Presupuestos": ["Budget"], "Prendario": ["Pledge", "Collateral"], "Preceptores": ["Teachers"],
    "Preceptoras": ["Teachers"], "Políticos": ["Political"], "Pedagógico": ["Pedagogical"], "Patrimonio": ["Heritage"],
    "Parlamento": ["Parliament"], "Papa": ["Pope"], "Palacio": ["Palace"], "Pactos": ["Pacts"], "Orgánica": ["Organic"],
    "Orden": ["Order"], "OEA": ["OAS"], "Nacionales": ["National"], "Muerte": ["Death"], "Moneda": ["Moneda", "Mint", "Currency"],
    "Minero": ["Mining"], "Milicias": ["Militia"], "Medio": ["Environment"], "Medicina": ["Medicine"], "Liga": ["League"],
    "Liberal-Conservadora": ["Liberal-Conservative"], "León": ["Leo", "León"], "Leche": ["Milk"], "Juntas": ["Boards", "Juntas"],
    "Jefes": ["Chiefs"], "Jardines": ["Kindergartens", "Nursery"], "Japón": ["Japan"], "Inversión": ["Investment"],
    "Inteligencia": ["Intelligence"], "Inglaterra": ["England"], "Informe": ["Report"], "Informaciones": ["Information"],
    "Infantiles": ["Kindergartens", "Children", "Nursery"], "Independiente": ["Independent", "Independiente"], "IVA": ["VAT"],
    "IPC": ["CPI"], "Hogar": ["Home"], "Habana": ["Havana"], "Garantizada": ["Guaranteed"], "Fronterizo": ["Border", "Frontier"],
    "Francia": ["France"], "Flandes": ["Flanders"], "Fiscales": ["Fiscal", "Prosecutors"], "Federación": ["Federation"],
    "Familia": ["Family"], "FMI": ["IMF"], "Experta": ["Expert"], "Estadística": ["Statistic"], "Estadio": ["Stadium"],
    "Estación": ["Station"], "Establecimientos": ["Establishments", "Works"], "Escudo": ["Coat of arms", "Shield", "Escudo", "escudo"],
    "Escolar": ["School"], "Energía": ["Energy"], "Empleados": ["Employees"], "Electrificación": ["Electrification"],
    "Ejecutados": ["Executed"], "Educacionales": ["Educational"], "Editora": ["Publishing"], "Económicas": ["Economic"],
    "Docente": ["Teach"], "Detenidos": ["Detainees", "Detained"], "Desaparecidos": ["Disappeared"], "Democráticas": ["Democratic"],
    "Culturas": ["Cultures"], "Coordinadora": ["Coordinating", "Coordinator"], "Consultiva": ["Advisory", "Consultative"],
    "Constructora": ["Construction", "Building"], "Consejos": ["Councils"], "Congresos": ["Congresses"], "Comunicación": ["Communication"],
    "Comisariato": ["Commissariat"], "Comercio": ["Trade", "Commerce"], "Colegio": ["Association", "College", "School"],
    "Civilidad": ["Civility", "Civic"], "Chilena": ["Chilean"], "Católica": ["Catholic"], "Catedral": ["Cathedral"],
    "Cambios": ["Exchange"], "Calificación": ["Qualification", "Classification"], "Bretaña": ["Britain"], "Brasil": ["Brazil"],
    "Blindado": ["Armored", "Ironclad"], "Bienes": ["Assets", "Property"], "Bienestar": ["Welfare"], "Becas": ["Scholarship"],
    "Avión": ["Plane"], "Asistencia": ["Assistance"], "Asesora": ["Advisory"], "Asalariados": ["Wage"], "Apruebo": ["Approve"],
    "Antártica": ["Antarctic"], "Ambiente": ["Environment"], "Alto": ["High", "Alto"], "Agrícola": ["Agricultural"],
    "Agrupación": ["Association", "Group"], "AUC": ["AUC"], "Estado": ["State", "state", "Estado"]
})
for _k, _v in {  # segunda vuelta de la revisión: traducciones correctas que la regla no reconocía (se suman a las de arriba)
    "Democracia": ["Democrat"], "Pleno": ["joint session", "Joint session", "full Congress"], "Hornos": ["Horn", "kilns"], "Sociedad": ["League", "Society"],
    "Agrario": ["Agricultural"], "Prendario": ["Pawn"], "Colonización": ["Settlement"], "Presupuestos": ["budget"], "Gubernativa": ["Governing"],
    "Vieja": ["Old"], "Patria": ["Homeland"], "Tribunal": ["court"], "Tasa": ["rates"], "Casa": ["Mint", "House"], "Junta": ["Board", "Junta"],
    "Establecimientos": ["School Building"], "Educacionales": ["School"], "Jardines": ["Nurser"], "Infantiles": ["Nurser"], "Editora": ["publisher"],
    "Nacional": ["national"], "Única": ["Central"], "Orden": ["police"], "Calificador": ["Qualifying"], "Pro": ["Peace"], "Jefe": ["Head"],
    "Jefes": ["Heads"], "Hogar": ["Household"], "Corfo": ["CORFO"], "Central": ["Center"], "Fiscales": ["Public"], "Estados": ["US"], "Unidos": ["US"],
    "Sociedades": ["Corporations"], "Bancos": ["Banking"], "Hacienda": ["finances"], "Inglaterra": ["Britain"], "León": ["Lion"],
    "Salitrera": ["Saltpeter"], "Propaganda": ["Promotion"], "Alto": ["Upper"], "Barrio": ["Quarter"], "AUC": ["Civil Union Agreement"],
    "Interior": ["Home Secretary"], "Legislador": ["Legislative"], "Congresos": ["congresses"], "Estado": ["coup", "Coup"], "Reino": ["Realm"], "Escuadra": ["Navy"],
}.items():
    GLOSARIO[_k] = GLOSARIO.get(_k, []) + _v
EXCEPCIONES: dict[str, str] = {}


def _plano(t: str) -> str:
    return unicodedata.normalize("NFKD", t).encode("ascii", "ignore").decode()


ROMANO = re.compile(r"\b[IVXLC]{2,}\b")
DECADA_ES = {"veinte": 20, "treinta": 30, "cuarenta": 40, "cincuenta": 50, "sesenta": 60, "setenta": 70, "ochenta": 80, "noventa": 90}
ESCALA = {"mil millones": 1e9, "mil": 1e3, "millones": 1e6, "millón": 1e6, "thousand": 1e3, "million": 1e6, "billion": 1e9}


def _romano(m: re.Match) -> str:
    v, prev = 0, 0
    for ch in reversed(m.group(0)):
        n = {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100}[ch]
        v, prev = (v - n, prev) if n < prev else (v + n, n)
    return str(v)


DECADA_EN = {"twenties": 20, "thirties": 30, "forties": 40, "fifties": 50, "sixties": 60, "seventies": 70, "eighties": 80, "nineties": 90}


def _valores(t: str, ingles: bool) -> list[set[str]]:
    ## Cada cifra del texto como el conjunto de lecturas posibles. Separadores de cada idioma (en el inglés también la lectura
    ## española: las citas conservan el título original, «Ley 18.401»), siglos en romanos, «30 mil» = «30,000», «US$6.000
    ## millones» = «US$6 billion» y décadas («los 60», «años ochenta», «the 1960s», «the eighties»).
    t = ROMANO.sub(_romano, t)
    if ingles:
        t = re.sub(r"\b(" + "|".join(DECADA_EN) + r")\b", lambda m: str(DECADA_EN[m.group(1)]), t)
    else:
        t = re.sub(r"\baños (" + "|".join(DECADA_ES) + r")\b", lambda m: str(DECADA_ES[m.group(1)]), t)
    out = []
    for m in re.finditer(r"(\d+(?:[.,]\d+)*)(s\b)?(?:\s+(mil millones|mil|millones|millón|thousand|million|billion)\b)?", t):
        n, esc = m.group(1), ESCALA.get(m.group(3) or "", 1)
        lecturas = [(",", "."), (".", ",")] if ingles else [(".", ",")]
        vals = set()
        for mil, dec in lecturas:
            try:
                vals.add(f"{float(n.replace(mil, '').replace(dec, '.')) * esc:g}")
            except ValueError:
                pass
        if m.group(2) and len(n) == 4:  # «1960s»: también vale «los 60»
            vals.add(str(int(n[2:])))
        out.append(vals or {n})
    return out


def cifras_distintas(es: str, en: str) -> tuple[list[str], list[str]]:
    ## Cifras del español sin pareja en el inglés y del inglés sin pareja en el español ([] y [] = iguales).
    faltan = [next(iter(v)) for v in _valores(es, False)]
    sobran = []
    for cand in _valores(en, True):
        hit = next((x for x in cand if x in faltan), None)
        if hit is None:
            sobran.append("/".join(sorted(cand)))
        else:
            faltan.remove(hit)
    return faltan, sobran


def nombres(t: str) -> list[str]:
    out = []
    for m in PALABRA.finditer(t):
        antes = t[: m.start()].rstrip()
        if not antes or antes[-1] in ".:;!?¿¡«(\"—" or antes.endswith("»"):
            continue
        w = m.group(0).strip("'-")
        if not ROMANO.fullmatch(w):  # los siglos en romanos se revisan como cifras
            out.append(w)
    return out


def revisar(es: str, en: str) -> list[str]:
    errores = []
    faltan, sobran = cifras_distintas(es, en)
    if faltan or sobran:
        errores.append(f"cifras: faltan {faltan}, sobran {sobran}")
    for w in nombres(es):
        variantes = GLOSARIO.get(w)
        if w in en or _plano(w) in _plano(en) or (variantes is not None and (not variantes or any(v in en for v in variantes))):
            continue
        errores.append(f"nombre «{w}»")
    for r_es, r_en in DUDA:
        if r_es.search(es) and not r_en.search(en):
            errores.append("duda o negación del español sin reflejo en el inglés")
    return errores


def main() -> int:
    total = 0
    for a in E.archivos():
        raiz = json.loads((E.EPOCAS / a).read_text(encoding="utf-8"))
        capa = E.capa(a)
        for r, es in E.textos(a).items():
            en = capa.get(r, "")
            if not en or en == es:
                continue
            errs = revisar(es, en)
            clave = f"{a}|{r}"
            if errs and (clave not in EXCEPCIONES or "--todo" in sys.argv):
                total += 0 if clave in EXCEPCIONES else 1
                print(f"{clave}: {'; '.join(errs)}\n   ES: {es}\n   EN: {en}")
        del raiz
    print(f"DISCREPANCIAS: {total} (excepciones justificadas: {len(EXCEPCIONES)})")
    return 1 if total and "--verificar" in sys.argv else 0


if __name__ == "__main__":
    sys.exit(main())
