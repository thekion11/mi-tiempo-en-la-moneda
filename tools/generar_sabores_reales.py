#!/usr/bin/env python3
"""§R10: «sabor» de las 1.685 cartas de proyectos reales (data/cartas_reales.json no se regenera, D18).

Escribe data/sabores_reales.json (solo presentación: fuera de la huella, lo lee game/componentes/sabores_reales.gd) y su
inglés en data/i18n/en/sabores_reales.json. Cada carta arma su sabor con dos piezas que salen de su propia ficha:
- proyectos de ley: una línea por tema (palabras del título oficial del boletín) o, si no calza ninguno, por categoría; y una
  línea por su estado real (urgencia, trámite, año de ingreso, mensaje o moción).
- obras: una línea por sector y otra por su modo (obra, acelerar, inaugurar) o su etapa real (diseño, licitación, perfil…).
Nada inventa datos del proyecto: las líneas son del juego y hablan del tipo de proyecto, no de cifras ni de personas.
Uso: python3 tools/generar_sabores_reales.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# (id, palabras clave en el título oficial en minúsculas, [(es, en), ...]); el primero que calza gana.
TEMAS = [
    ("nacionalidad", ["nacionalidad por gracia"], [
        ("La nacionalidad por gracia es el homenaje más escaso que concede la República.", "Honorary citizenship is the rarest tribute the Republic grants."),
        ("Un trámite breve, una ceremonia larga y un aplauso transversal.", "A short procedure, a long ceremony and applause from every bench.")]),
    ("conmemorativa", ["día nacional", "feriado", "monumento", "declara", "conmemora"], [
        ("Las fechas y los homenajes no cuestan caja, pero sí tiempo de sala.", "Dates and tributes cost no money, but they do cost floor time."),
        ("Nadie vota en contra de un homenaje; todos discuten el feriado.", "Nobody votes against a tribute; everybody argues about the day off."),
        ("Un día en el calendario puede valer más que una ley de cien artículos.", "A date on the calendar can be worth more than a hundred-article law.")]),
    ("penal", ["código penal", "delito", "pena", "penas", "sanciona", "tipifica"], [
        ("Subir penas es rápido de anunciar y lento de notar en la calle.", "Tougher sentences are quick to announce and slow to show on the street."),
        ("Cada nuevo delito necesita fiscales, jueces y cárceles que lo persigan.", "Every new offence needs prosecutors, judges and prisons to back it up."),
        ("El Código Penal es el libro que todos quieren reescribir un poco.", "The Criminal Code is the book everyone wants to rewrite a little.")]),
    ("transito", ["tránsito", "licencia de conducir", "vehículo", "conductor"], [
        ("Las leyes de tránsito se notan el lunes siguiente, en cada esquina.", "Traffic laws show up the very next Monday, at every corner."),
        ("Entre el conductor apurado y el peatón distraído, la ley pone las reglas.", "Between the hurried driver and the distracted pedestrian, the law sets the rules.")]),
    ("pensiones", ["pensi", "previsi", "3.500", "jubila"], [
        ("Todo lo que toca las pensiones se mira con lupa en cada mesa familiar.", "Anything that touches pensions is scrutinized at every family table."),
        ("En previsión no hay cambios chicos: hay cambios que se explican mal.", "There are no small changes in pensions, only badly explained ones.")]),
    ("trabajo", ["trabajo", "laboral", "trabajador", "sindica", "remuneraci"], [
        ("Sindicatos y gremios leen la misma ley y llegan a conclusiones opuestas.", "Unions and business groups read the same bill and reach opposite conclusions."),
        ("Una ley laboral se juega tanto en la Dirección del Trabajo como en el Congreso.", "A labor law is won as much at the Labor Directorate as in Congress.")]),
    ("infancia", ["niñ", "adolescen", "infancia", "menores de edad"], [
        ("Proteger a la infancia une a todas las bancadas; financiarla, no tanto.", "Protecting children unites every caucus; paying for it, not so much."),
        ("Las leyes para la niñez se juzgan años después, cuando esos niños crecen.", "Laws for children are judged years later, when those children grow up.")]),
    ("educacion", ["educa", "escol", "universi", "estudiant", "docente"], [
        ("Profesores, apoderados y sostenedores: tres lecturas para cada artículo.", "Teachers, parents and school owners: three readings of every article."),
        ("En educación, los cambios se aprueban en un año y se notan en diez.", "In education, changes pass in a year and show in ten.")]),
    ("salud", ["salud", "cáncer", "enfermedad", "médic", "hospital", "fármaco", "medicamento"], [
        ("En salud, cada promesa se mide en la fila del consultorio.", "In health care, every promise is measured in the clinic queue."),
        ("Pacientes y gremios médicos llegan a la comisión con cifras distintas.", "Patients and medical associations reach the committee with different numbers.")]),
    ("municipal", ["municipal", "alcalde", "concejal", "comuna"], [
        ("Los alcaldes la piden en voz alta y la critican en voz baja.", "Mayors ask for it loudly and criticize it quietly."),
        ("Lo que se aprueba en Valparaíso se ejecuta en cada municipio, con su caja.", "What passes in Valparaíso gets carried out by each town hall, with its own budget.")]),
    ("orden", ["fuerzas armadas", "carabineros", "policía", "gendarmería", "seguridad pública", "seguridad privada"], [
        ("Las instituciones uniformadas cambian despacio, y casi siempre por ley.", "The uniformed services change slowly, and almost always by law."),
        ("Una ley para las policías se aplaude en la sala y se negocia en los cuarteles.", "A police bill is applauded on the floor and negotiated in the barracks.")]),
    ("consumo", ["consumidor", "precio", "cobro", "bancari", "crédito", "deuda"], [
        ("Los consumidores la entienden en la boleta; las empresas, en la letra chica.", "Consumers see it on the receipt; companies, in the small print."),
        ("Cada cobro abusivo tiene su ley pendiente y su lobby al frente.", "Every unfair fee has a bill waiting and a lobby standing in its way.")]),
    ("genero", ["violencia", "mujer", "género", "acoso", "femicid"], [
        ("Las leyes contra la violencia llegan tarde por definición: siempre hubo un caso antes.", "Laws against violence always arrive late: there was always a case before."),
        ("Se aprueba por unanimidad y se juega en cada comisaría y cada tribunal.", "It passes unanimously and is tested at every police station and courtroom.")]),
    ("inclusion", ["discapacidad", "adulto mayor", "adultos mayores", "autismo", "inclusión"], [
        ("Inclusión es una palabra fácil y una rampa difícil.", "Inclusion is an easy word and a hard ramp to build."),
        ("Las familias que la empujaron llevan años esperando en las tribunas.", "The families who pushed for it have waited in the galleries for years.")]),
    ("animales", ["animal", "mascota", "fauna", "perro"], [
        ("Las mascotas no votan, pero sus dueños sí.", "Pets do not vote, but their owners do."),
        ("Los animales unen a bancadas que no se hablan en nada más.", "Animals bring together caucuses that agree on nothing else.")]),
    ("vivienda", ["vivienda", "arriendo", "arrendamiento", "copropiedad", "condominio", "allegad"], [
        ("Entre arrendatarios, propietarios y comités, nadie lee la ley igual.", "Tenants, landlords and housing committees never read the law the same way."),
        ("La vivienda se promete en metros cuadrados y se cobra en años de espera.", "Housing is promised in square meters and paid for in years of waiting.")]),
    ("migracion", ["migra", "extranjer", "frontera", "refugi"], [
        ("La migración divide a la sala y a las regiones del norte más que a ninguna.", "Migration splits the floor, and the northern regions more than any."),
        ("Cada artículo migratorio se mide en la frontera y en la Plaza de Armas.", "Every migration clause is tested at the border and in the town square.")]),
    ("tributario", ["impuesto", "tribut", "renta", "exención", "royalty"], [
        ("Todos quieren pagar menos impuestos y recibir más del Estado.", "Everyone wants to pay less tax and get more from the State."),
        ("Una exención tributaria es un gasto que no aparece en el presupuesto.", "A tax break is spending that never shows up in the budget.")]),
    ("recursos", ["agua", "energ", "ambient", "clima", "minería", "minero", "glaciar", "residuo"], [
        ("Agua, energía y suelo: los recursos que Chile discute en cada década.", "Water, energy and land: the resources Chile argues about every decade."),
        ("La industria pide certezas, las comunidades piden límites; la ley pide ambas.", "Industry wants certainty, communities want limits; the law asks for both.")]),
    ("electoral", ["elecci", "electoral", "partidos políticos", "sufragio", "votación", "candidat", "servel"], [
        ("Las reglas del juego electoral las votan los mismos que juegan.", "The rules of the electoral game are voted on by the players themselves."),
        ("Una reforma electoral se prueba en la próxima elección, no antes.", "An electoral reform is only tested at the next election.")]),
    ("probidad", ["probidad", "transparencia", "lobby", "corrupci", "conflicto de interés", "declaración de intereses"], [
        ("La probidad se legisla con entusiasmo y se fiscaliza con menos.", "Integrity laws pass with enthusiasm and get enforced with less."),
        ("Más transparencia siempre suena bien, hasta que toca la propia oficina.", "More transparency always sounds good, until it reaches your own office.")]),
]

CATEGORIAS = {
    "seguridad": [("La seguridad encabeza todas las encuestas y casi todas las mociones.", "Security tops every poll and nearly every private bill."),
                  ("Una ley de seguridad se anuncia en un día y se ejecuta en años.", "A security law is announced in a day and carried out over years.")],
    "politica": [("Un proyecto de la política para la política: la calle lo mira de reojo.", "A bill by politicians about politics: the street watches it sideways."),
                 ("Las reglas del Estado se cambian en comisión, lejos de las cámaras.", "The rules of the State change in committee, far from the cameras.")],
    "salud": [("En salud, cada promesa se mide en la fila del consultorio.", "In health care, every promise is measured in the clinic queue.")],
    "obras": [("Una obra se aprueba una vez y se inaugura varias.", "A project is approved once and inaugurated several times.")],
    "transportes": [("El transporte se juzga cada mañana, en hora punta.", "Transport is judged every morning, at rush hour.")],
    "educacion": [("En educación, los cambios se aprueban en un año y se notan en diez.", "In education, changes pass in a year and show in ten.")],
    "vivienda": [("La vivienda se promete en metros cuadrados y se cobra en años de espera.", "Housing is promised in square meters and paid for in years of waiting.")],
    "economia": [("Pymes, gremios y bancos: cada uno trae su propia versión del artículo primero.", "Small firms, trade groups and banks each bring their own version of article one."),
                 ("Una ley económica se celebra en el Congreso y se mide en el bolsillo.", "An economic law is celebrated in Congress and measured in people's pockets.")],
    "energia": [("Las cuentas de la luz son el termómetro político que nadie quiere mirar.", "Power bills are the political thermometer nobody wants to read.")],
    "social": [("Un beneficio nuevo se recuerda; uno mal pagado, también.", "A new benefit is remembered; so is one that is paid badly."),
               ("Las organizaciones sociales lo empujaron por años desde las tribunas.", "Community groups pushed for it from the galleries for years.")],
    "medioambiente": [("La naturaleza no tiene bancada, pero sí abogados.", "Nature has no caucus, but it does have lawyers.")],
    "hacienda": [("Hacienda lo leerá primero con lápiz rojo.", "The Treasury will read it first, red pencil in hand."),
                 ("Todo proyecto con gasto pasa por la oficina que dice que no.", "Every bill that spends money goes through the office that says no.")],
    "descentralizacion": [("Las regiones lo piden desde siempre; Santiago lo concede por partes.", "The regions have always asked for it; Santiago grants it piece by piece.")],
}

TIPOS = {
    "reforma_constitucional": [("Tocar la Constitución exige un quórum que pocos gobiernos reúnen solos.", "Amending the Constitution needs a majority few governments can muster alone."),
                               ("Una reforma constitucional se discute por sus artículos y se vota por sus símbolos.", "A constitutional amendment is debated on its articles and voted on its symbols.")],
    "propuesta_constitucional": [("Un texto completo para el país: se vota entero, sin tachar ni una coma.", "A complete text for the country: voted as a whole, without striking a comma.")],
}

# Estado real del proyecto de ley: la primera regla que calza. {anio} = año de ingreso.
ESTADO = [
    ("urgencia_inmediata", [("Viene con discusión inmediata: el Congreso tiene días, no meses.", "It carries immediate-discussion urgency: Congress has days, not months."),
                            ("Con discusión inmediata, cada comisión trabaja con el reloj encima.", "With immediate-discussion urgency, every committee works against the clock.")]),
    ("urgencia_suma", [("Tiene urgencia suma: el reloj legislativo ya corre.", "It has high urgency: the legislative clock is already ticking."),
                       ("La urgencia suma la puso arriba de la tabla; ahora hay que sostenerla.", "High urgency put it at the top of the agenda; now it has to stay there.")]),
    ("tribunal", [("Está en el Tribunal Constitucional: el último filtro antes de ser ley.", "It is before the Constitutional Court: the last filter before becoming law.")]),
    ("mixta", [("Cayó en comisión mixta: diputados y senadores deben ponerse de acuerdo.", "It went to a joint committee: deputies and senators must agree.")]),
    ("segundo", [("Ya pasó una cámara; ahora la revisa la otra.", "It has cleared one chamber; now the other one reviews it."),
                 ("Va en segundo trámite: la mitad del camino está hecha.", "It is in its second reading: half the road is behind it.")]),
    ("antigua", [("Espera desde {anio} en su primer trámite, sin urgencia de nadie.", "It has waited since {anio} in its first reading, with no one pushing it."),
                 ("Ingresó en {anio} y sigue en la primera comisión: nadie la ha apurado.", "It was filed in {anio} and is still in its first committee: nobody has hurried it.")]),
    ("mensaje", [("Lo firmó un gobierno anterior: usted decide si lo hace suyo.", "A previous government signed it: you decide whether to make it yours."),
                 ("Es herencia de otro gobierno: retomarlo o dejarlo dormir también es política.", "It is inherited from another government: reviving it or letting it sleep is also politics.")]),
    ("mocion", [("Nació de una moción parlamentaria y avanza al ritmo del Congreso.", "It began as a private member's bill and moves at Congress's pace."),
                ("La empujan sus autores en el Congreso; con su urgencia podría correr más.", "Its sponsors in Congress push it; with your urgency it could move faster."),
                ("Es una moción: sin el patrocinio del Ejecutivo, pocas llegan a ser ley.", "It is a private member's bill: without the executive's backing, few become law.")]),
]

SECTORES = {
    "vial": [("Una carretera se recuerda por los minutos que ahorra y los años que tardó.", "A highway is remembered for the minutes it saves and the years it took."),
             ("Cada kilómetro de ruta trae su peaje, su expropiación y su corte de cinta.", "Every kilometer of road brings its toll, its land takings and its ribbon-cutting.")],
    "salud": [("Un hospital nuevo cambia la vida de una provincia y el presupuesto de una década.", "A new hospital changes a province's life and a decade's budget."),
              ("Las camas se inauguran una vez; los turnos hay que pagarlos cada mes.", "Beds are inaugurated once; the shifts have to be paid every month.")],
    "vivienda_urbana": [("Cada vivienda entregada es una familia que deja de ser allegada.", "Every home handed over is a family that no longer lives doubled up."),
                        ("Un barrio se construye con casas, pero se sostiene con plazas y buses.", "A neighborhood is built with houses but held together by squares and buses.")],
    "educacion": [("Una escuela nueva se llena antes de que se seque la pintura.", "A new school fills up before the paint is dry."),
                  ("Las salas se construyen rápido; los profesores tardan más.", "Classrooms go up quickly; teachers take longer.")],
    "energia": [("La energía que no se ve en la cuenta se discute en cada evaluación ambiental.", "The energy you never see on the bill is argued over in every environmental review."),
                ("Una línea de transmisión cruza regiones, predios y paciencias.", "A transmission line crosses regions, farms and patience.")],
    "agua": [("En un país con sequía, cada embalse es una promesa de cosecha.", "In a country with drought, every reservoir is the promise of a harvest."),
             ("El agua se discute en litros por segundo y se vive en camiones aljibe.", "Water is debated in liters per second and lived in tanker trucks.")],
    "edificacion": [("Un edificio público dice cómo quiere el Estado que lo vean.", "A public building says how the State wants to be seen."),
                    ("Los edificios públicos se diseñan para cien años y se licitan para el próximo.", "Public buildings are designed for a century and tendered for next year.")],
    "aeropuertos": [("Un aeródromo acerca una región al resto del país en una hora.", "An airfield brings a region within an hour of the rest of the country."),
                    ("La pista importa tanto como la torre: sin ambas no aterriza nadie.", "The runway matters as much as the tower: without both, nobody lands.")],
    "seguridad": [("Un cuartel nuevo se inaugura con aplausos y se evalúa con estadísticas.", "A new police station opens to applause and is judged by the statistics."),
                  ("La seguridad también se construye con ladrillos y luminarias.", "Security is also built with bricks and streetlights.")],
    "transporte": [("El transporte público se juzga cada mañana, en hora punta.", "Public transport is judged every morning, at rush hour."),
                   ("Un bus eléctrico nuevo es silencio en la calle y ruido en el presupuesto.", "A new electric bus is quiet on the street and loud in the budget.")],
    "ferrocarriles": [("El tren vuelve a las regiones de a una estación por vez.", "The train returns to the regions one station at a time."),
                      ("Las vías se tienden en años y se recuerdan por generaciones.", "Rails take years to lay and are remembered for generations.")],
    "puertos": [("Por los puertos sale el cobre y entra casi todo lo demás.", "Copper goes out through the ports, and almost everything else comes in."),
                ("Un muelle nuevo es empleo para la ciudad y tráfico para sus calles.", "A new pier means jobs for the city and trucks on its streets.")],
    "metro": [("Una línea de metro redibuja el mapa de una ciudad entera.", "A metro line redraws the map of an entire city.")],
    "plan_nacional": [("Un plan nacional se mide en décadas y se aprueba en un gobierno.", "A national plan is measured in decades and approved in one term.")],
    "otros": [("Una obra pública chica puede ser la más esperada de su comuna.", "A small public work can be the most awaited in its town.")],
}

MODOS = {
    "acelerar": [("Ya está en obra: acelerarla cuesta, pero puede inaugurarse en su mandato.", "It is already under way: speeding it up costs money but it could open on your watch."),
                 ("Los atrasos tienen nombre y apellido: el suyo, si no la empuja.", "Delays have a name attached: yours, if you do not push it."),
                 ("Cada mes de atraso es un reclamo más en la radio local.", "Every month of delay is one more complaint on local radio."),
                 ("La faena está abierta; lo que falta es ritmo y caja.", "The worksite is open; what it needs is pace and money.")],
    "inauguracion": [("Ya está terminada: corte la cinta, pero la obra no es solo suya.", "It is finished: cut the ribbon, but the work is not yours alone."),
                     ("Inaugurar luce; agradecer a quienes la empezaron, más.", "Opening it looks good; thanking those who started it looks better."),
                     ("La foto es suya; la obra es de varios gobiernos.", "The photo is yours; the work belongs to several governments."),
                     ("Los vecinos la esperaban hace años: que no se note el apuro por la foto.", "Neighbors have waited years for it: don't let the rush for the photo show.")],
}

ETAPAS = {
    "idea": ("Todavía es una idea: el que la empieza rara vez la inaugura.", "It is still an idea: whoever starts it rarely gets to open it."),
    "perfil": ("Está en perfil: falta el estudio que dirá si se justifica.", "It is at profile stage: the study that says whether it pays off is still missing."),
    "prefactibilidad": ("Está en prefactibilidad: los números todavía pueden cambiar todo.", "It is at pre-feasibility: the numbers can still change everything."),
    "diseno": ("Está en diseño: los planos van antes que las promesas.", "It is in design: the blueprints come before the promises."),
    "licitacion": ("Está en licitación: el plazo lo ponen ahora las empresas que postulen.", "It is out to tender: the bidders now set the timeline."),
    "ejecucion": ("Ya está en ejecución: su trabajo es que no se detenga.", "It is under construction: your job is to keep it from stalling."),
    "terminado": ("Ya está terminada: falta que la gente la use.", "It is finished: now people need to use it."),
}


def main() -> None:
    capa: dict[str, str] = {}

    def lista(ruta: str, pares: list) -> list[str]:
        for i, (es, en) in enumerate(pares):
            capa[f"{ruta}.{i}"] = en
        return [es for es, _ in pares]

    datos = {
        "nota": "§R10 (22-dic-2026): sabor de las cartas de proyectos reales, por familia y por el estado real de cada carta (lo arma "
                "game/componentes/sabores_reales.gd). Solo presentación: fuera de la huella. Las líneas son del juego y no agregan datos del "
                "proyecto. Generado por tools/generar_sabores_reales.py; el inglés está en data/i18n/en/sabores_reales.json.",
        "temas": [{"id": t, "palabras": p, "lineas": lista(f"temas.{i}.lineas", ls)} for i, (t, p, ls) in enumerate(TEMAS)],
        "categorias": {k: lista(f"categorias.{k}", v) for k, v in CATEGORIAS.items()},
        "tipos": {k: lista(f"tipos.{k}", v) for k, v in TIPOS.items()},
        "estado": {},
        "sectores": {k: lista(f"sectores.{k}", v) for k, v in SECTORES.items()},
        "modos": {k: lista(f"modos.{k}", v) for k, v in MODOS.items()},
        "etapas": {},
    }
    for k, pares in ESTADO:
        datos["estado"][k] = lista(f"estado.{k}", pares)
    for k, (es, en) in ETAPAS.items():
        datos["etapas"][k] = es
        capa[f"etapas.{k}"] = en
    (ROOT / "data" / "sabores_reales.json").write_text(json.dumps(datos, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    (ROOT / "data" / "i18n" / "en" / "sabores_reales.json").write_text(
        json.dumps({"archivo": "sabores_reales.json", "lista": "", "clave": "", "textos": capa}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"sabores: {len(capa)} líneas con su inglés")


if __name__ == "__main__":
    main()
