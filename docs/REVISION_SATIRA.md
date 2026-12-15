# Revisión de la sátira (15-dic-2026)

Punto 8 de `/mnt/project-files/fondo-audiovisual/06-cambios-al-juego-para-postular.md` (ronda 9, postulación al Fondo de Fomento Audiovisual): «que ningún texto invente delitos o dichos de personas reales, que todos los nombres reales estén parodiados y que haya equilibrio entre sectores políticos; un aviso de ficción en la pantalla de inicio». Pedido del dueño (15-dic-2026): «cuando las revises, comparas y pues haces las mejoras necesarias».

Herramienta: `python3 tools/revisar_satira.py` (informe completo) y `python3 tools/revisar_satira.py --verificar` (sale con 1 si aparece algo sin revisar). Continúa la auditoría de nombres de `docs/AUDITORIA_CONTENIDO.md` (30-nov-2026) y §AH de `docs/DECISIONES.md`.

## Alcance

Lo que viaja con el juego: los 50 archivos `data/*.json` que exporta `export_presets.cfg` (más la capa `data/i18n/en/`), todos los literales de `game/**/*.gd` y las traducciones de `game/i18n/en.po`. No se revisan, porque no viajan con el juego (están en `exclude_filter`): `data/eventos_reales.json`, `data/partidos/`, `data/bcn/`, `data/proyectos/`, `data/metro_*.json`. Esos archivos sí tienen nombres reales: son material de investigación y fuente de los generadores de `tools/`.

## Método

1. **Nombres reales.** Lista de trabajo de 105 nombres completos (presidentes desde 1990 y algunos históricos, candidatos presidenciales 2017-2025, ministros y subsecretarios de los últimos gobiernos, parlamentarios, alcaldes y convencionales conocidos) y 51 apellidos que por sí solos identifican a alguien (Bachelet, Piñera, Boric, Kast, Matthei, Kaiser, Parisi, Jadue, Tohá…). Los apellidos que son palabras o muy comunes (Lagos, Frei, Jara, Ríos, Montes, Toro…) solo cuentan con su nombre de pila. Lo que va precedido de «Avenida», «Plaza», «Villa», «Estación», «CESFAM», «Escuela», etc. se informa aparte como topónimo.
2. **Cruce con el Congreso real.** Los 920 nombres de personajes ficticios (campos `nombre` de lo exportado) se comparan con los 261 parlamentarios autores de mociones de `data/bcn/proyectos_ley.json` (nombre de pila y primer apellido).
3. **Dichos y delitos.** Se busca cualquier texto que junte el alias de uno de los 100 ministros (`data/ministros.json`, los guiños a figuras reales) con palabras de delito o escándalo (corrupción, cohecho, fraude, imputado, formalizado, condenado, colusión, acoso…) o con un verbo de cita seguido de comillas («dijo», «declaró», «según»…). Aparte, se buscó en todo lo exportado cualquier cita atribuida («dijo», «declaró», «afirmó», «sostuvo») y los nombres de casos judiciales reales (Convenios, Audios, Hermosilla, Penta, SQM, Caval, Corpesca, Democracia Viva…).
4. **Equilibrio.** El sector de cada ministro sale del eje económico de su partido ficticio (`data/coalicion.json`; los independientes, de su propio perfil): izquierda bajo −0,15, derecha sobre 0,15, centro en medio. Se cuentan los guiños (alias), las pullas (rasgo con un defecto: «…, poco flexible», «…, choca con la prensa») y las burlas explícitas (palabras de mofa de un sector, como «zurdo», «facho», «tibio», «octubrista», «momio», en los campos de sabor, frases, muletillas, titulares y redes).
5. **Lectura a mano** de los 100 ministros (alias, rasgo, frase, biografía y muletillas) y de cada coincidencia.

## Resultados

| Revisión | Resultado |
|---|---|
| Nombres reales en lo exportado | 56 coincidencias: 27 topónimos detectados solos y 29 marcadas, todas revisadas (ver abajo). **2 corregidas**, 0 pendientes. |
| Personajes ficticios con nombre y apellido de un parlamentario real | 0 |
| Citas o delitos junto al alias de un ministro | 6, todas biografías de cartera (Seguridad: «enfrenta el crimen organizado»; Justicia: «cuenta las plazas de cada cárcel»). No imputan nada a nadie. 0 pendientes. |
| Citas atribuidas a personas reales en todo lo exportado | 0 (la única coincidencia es un título de capítulo de un libro ficticio en `desenlaces.json`). |
| Casos judiciales o escándalos reales | 0 (las coincidencias son «convenios de pago», «Fundaciones y asociaciones» como título de proyecto de ley y la empresa NovaAndino Codelco–SQM con su fuente). |

### Corregido

- **«Renata Ossandón», tu rival en la carrera** (`data/leyes.json › personaje › relaciones › figuras › rival` y `data/figuras_entorno.json`). Es una diputada ficticia que, si se vuelve enemiga, «entrega a la prensa minutas de tu equipo». Compartía apellido y cargo con una diputada real de ese apellido (y con un senador): podía leerse como una acusación inventada. Pasa a **Renata Lepe**.
- **«Valentina Ossandón Ríos», presidenta de Convergencia Progresista Cívica** (`data/coalicion.json`). Mismo apellido político poco común. Pasa a **Valentina Aravena Ríos**.

Efecto: cambia la huella de datos (los guardados de prueba anteriores se descartan, como con cualquier cambio en `leyes.json` o `coalicion.json`); las pruebas de oro (30 días, 4 semanas, completa) y `test_determinismo` dan el mismo resultado, porque el nombre no entra en la simulación.

### Revisado, sin cambios

- **Topónimos de fuentes oficiales.** «Avenida Salvador Allende», «Avenida Pedro Aguirre Cerda», «Avenida Ricardo Lagos», «Av. Eduardo Frei», «Calle Carlos Ibáñez del Campo», «Presidente Jorge Alessandri», «Av. Detective José Cubillos» (SECTRA); estación «Pedro Aguirre Cerda» (EFE); comuna «Pedro Aguirre Cerda» (distritos electorales); «Región de Aysén del General Carlos Ibáñez del Campo», «Aeropuerto Carlos Ibáñez», «Escuela Salvador Allende», «CESFAM Eduardo Frei Montalva» y «Consultorio Ossandón» (cartas de obras reales). Son nombres oficiales de lugares, copiados de su fuente.
- **«Desbordes»** en un evento («Desbordes y cortes de camino en el sur»): la palabra, no el apellido.
- **Los 100 ministros.** Ninguno lleva nombre ni apellido real (decisión BN: alias con guiño). Sus rasgos, frases y muletillas son caracterizaciones del cargo («Duerme con el teléfono en la almohada», «Le traigo el dato, no la opinión»), no dichos de la persona aludida, y ninguno menciona un caso, un delito ni una polémica real. Dentro de la partida, un ministro puede tener un escándalo o renunciar: son sucesos de la simulación sobre un personaje de ficción, como en cualquier juego de gestión, y el aviso de ficción lo dice expresamente («los nombres parodiados no representan dichos ni hechos reales de nadie»).
- **Gobernadores, alcaldes, dirigentes y figuras del entorno.** Todos ficticios (`data/regiones_voz.json` lo declara en su nota) y sin choque con parlamentarios reales.
- **Retratos.** Son caricaturas de píxeles dibujadas por código (`PersonajePixel`), sin fotos.

## Equilibrio entre sectores

| Sector | Ministros (guiños) | Con pulla en su rasgo | Proporción | Burlas explícitas |
|---|---|---|---|---|
| Izquierda | 40 | 19 | 48 % | 0 |
| Centro | 27 | 13 | 48 % | 0 |
| Derecha | 33 | 14 | 42 % | 0 |

Conclusión: **sin sesgo marcado.** La proporción de pullas por sector es casi la misma (42 a 48 %), y en lo exportado no hay ninguna palabra de mofa contra un sector. Hay algo más de guiños a la izquierda (40 contra 33), que se explica porque el gabinete de referencia más reciente (2022-2026) era de ese sector; la diferencia es chica y las pullas se reparten parejo, así que no se tocaron textos. El humor del juego apunta a las instituciones (la burocracia, el Congreso, la prensa, las encuestas) más que a una ideología: las palabras «izquierda» y «derecha» casi no aparecen en los textos (9 y 3 veces, en descripciones neutras).

Límite de la medida: el sector sale del partido ficticio del ministro, no de la persona real a la que alude el alias; y una pulla es un rasgo con un defecto, no una medición de tono. Para afinar, el dueño puede leer la tabla de alias de `data/ministros.json` y marcar a mano el sector de la persona aludida.

## Aviso de ficción

- **Pantalla de inicio, siempre visible y pequeño** (letra 10, bajo los botones; `PantallaMenu.AVISO_FICCION`): «Obra de ficción satírica: los nombres parodiados no representan dichos ni hechos reales de nadie; los demás personajes son ficticios y las cifras, ilustrativas.» En inglés (`game/i18n/en.po`): «A work of satirical fiction: parodied names do not represent anyone's real statements or actions; the other characters are fictional and the figures, illustrative.»
- **Créditos** (menú y Ajustes; `Creditos.AVISO`): el aviso completo, que suma que los retratos son caricaturas y nunca fotos, que ministros, asesores y partidos son ficticios, y que las cifras son ilustrativas salvo que citen su fuente.
- Prueba: `tests/test_creditos.gd` (aviso visible, pequeño, con sus cuatro ideas y con traducción) y `tests/test_avisos_legales.gd`.

## Pendiente para el dueño

- Leer los 100 alias de ministros con ojo de abogado: algunos aluden a una sola persona real reconocible (por ejemplo, por cargo y trayectoria). Están permitidos como guiño, pero si alguno le parece demasiado directo, se puede volver más genérico sin tocar la mecánica.
- Volver a correr `python3 tools/revisar_satira.py --verificar` cada vez que entren textos nuevos (cartas, eventos, personajes). Si aparece un nombre real nuevo, se parodia o, si es un topónimo, se agrega a `REVISADOS` en el script con su motivo.
