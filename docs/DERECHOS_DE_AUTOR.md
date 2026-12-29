# Inventario de recursos de terceros — «Mis Años en La Moneda»

Para la autorización de derechos de autor de la postulación al Fondo de Fomento Audiovisual (línea de videojuegos). Punto 12 de `06-cambios-al-juego-para-postular.md`. Corte: 15-dic-2026, versión 0.9.5 del juego.

Cómo leerlo: cada fila es un recurso que no es obra propia del proyecto, con su licencia y su fuente. Al final van los recursos propios (para que el jurado vea qué no necesita autorización) y lo que falta resolver antes de postular. El detalle técnico sigue en `docs/LICENCIAS.md` y `docs/DATOS.md`; las fuentes de cada dato, en `data/fuentes.json`. En el juego, Inicio › Créditos y Ajustes › Créditos muestran un resumen.

## 1. Motor y librerías (viajan con el juego)

| Recurso | Licencia | Fuente | Qué hacer |
|---|---|---|---|
| Godot Engine 4.7.2 (motor y plantillas de exportación para Android y Windows) | MIT | godotengine.org | Hecho: Créditos muestra el texto MIT de Godot y la lista de los componentes de terceros que trae el motor (FreeType, HarfBuzz, ICU, libogg/libvorbis, libpng, zlib, mbedTLS y otros), tomados del propio motor. |
| Ninguna otra librería ni complemento (no hay carpeta `addons/` ni GDExtension) | — | — | — |

Herramientas que se usan para construir pero **no viajan** con el juego: Inno Setup 6 (instalador de Windows; licencia propia gratuita que permite uso comercial), rcedit (MIT), y librerías de Python para preparar datos (osmium: BSD-2; numpy: BSD-3; Pillow: licencia HPND/MIT-CMU; gdtoolkit: MIT). No requieren autorización.

## 2. Tipografías

| Tipografía | Autor | Licencia | Archivo de licencia |
|---|---|---|---|
| Space Grotesk (títulos) | The Space Grotesk Project Authors (Florian Karsten) | SIL Open Font License 1.1 | `game/fuentes/OFL-SpaceGrotesk.txt` |
| Inter (texto) | The Inter Project Authors (Rasmus Andersson) | SIL Open Font License 1.1 | `game/fuentes/OFL-Inter.txt` |
| Atkinson Hyperlegible (opción «Letra para dislexia») | Braille Institute of America | SIL Open Font License 1.1 | `game/fuentes/OFL-AtkinsonHyperlegible.txt` |

La OFL permite uso comercial e incrustar la fuente en el juego; pide incluir el texto de la licencia (ya está) y no vender la fuente sola.

## 3. Imágenes

| Recurso | Origen | Licencia o términos | Estado |
|---|---|---|---|
| Ilustraciones de cartas por categoría (`game/arte/cartas/`, 38 imágenes) | Generadas con herramientas de IA de imágenes (Figma AI, Gemini y Canva) a partir de prompts propios (`docs/ARTE_PROMPTS.md`) | Términos de uso de cada servicio | **Revisar términos de uso comercial** de cada servicio con la cuenta con que se generaron. |
| Portada vertical (`game/arte/marca/portada.jpg`), portada del menú (`game/arte/pantallas/menu.jpg`), fondo de eventos sociales (`game/arte/eventos/social.jpg`) y emblema (`game/arte/marca/emblema.png`) | Arte aportado por el dueño, hecho con herramientas de IA (Gemini y Canva) | Términos de uso de cada servicio | **Revisar términos de uso comercial.** Confirmar con qué herramienta se hizo cada una. |
| Fondos de eventos (`game/arte/eventos/`, salvo `social.jpg`), pantallas de cambio de mando, fin y derrota, ilustraciones de cartas del plan (`game/arte/cartas_id/`) y de las líneas propias (`game/arte/lineas/`), icono, pantalla de carga e `icon.svg` | Obra propia: vector escrito en código (`tools/arte/*.py`) | Propia | Sin trámite. |
| Retratos de personajes | Obra propia: caricaturas de píxeles dibujadas por código (`PersonajePixel`), nunca fotos | Propia | Sin trámite. |

## 4. Mapas y datos geográficos

| Recurso | Licencia | Fuente | Atribución exigida |
|---|---|---|---|
| Calles, Metro, río, parques y 83.574 edificios de Gran Santiago (`data/geo/urbano_real.json`, `grafo_urbano.json`, `edificios_santiago.bin`) | Open Database License (ODbL) 1.0 | OpenStreetMap, extracto de BBBike | «© colaboradores de OpenStreetMap» (está en Créditos). Por ser una base derivada que se distribuye, hay que ofrecerla bajo ODbL: falta el archivo `data/geo/LICENCIA.md`. |
| Trazado de las líneas 7, 8 y 9 del Metro (`data/geo/metro_futuro.json`) | ODbL (trazado); colores tomados de es.wikipedia y Wikidata (dato factual) | OpenStreetMap; Wikipedia (CC BY-SA 4.0) y Wikidata (CC0) | Igual que la fila anterior; colores sin confirmar por Metro S.A. |
| Estaciones del Metro en operación | Datos abiertos del Estado | GTFS de la Red Metropolitana de Movilidad (DTPM) | Citado en Créditos. |
| Relieve (`data/geo/relieve.png`, `relieve_santiago.png`, `relieve_sudamerica.png`, `elevacion_santiago.bin`, `game/arte/relieve_2x.png`) | Datos abiertos con atribución por fuente | AWS Terrain Tiles (formato Terrarium), que combina SRTM, GMTED2010 y ETOPO1/GEBCO, entre otras | «Teselas públicas de elevación (Terrarium)» en Créditos. **Confirmar la lista de atribuciones** en la página oficial de Terrain Tiles. |
| Mapa de Sudamérica y contornos de Rapa Nui y Juan Fernández (`data/geo/sudamerica.json`) | Dominio público | Natural Earth (Admin 0, 1:50m) | No exige atribución (se da igual). |
| Límites regionales de Chile (`data/geo/regiones_mapa.json`) | **No declarada** por el autor | GeoJSON público de regiones de Chile (repositorio en GitHub), simplificado | **Pendiente:** pedir permiso al autor o reemplazar por la cartografía oficial de la BCN o la IDE Chile, que tienen licencia clara. |

## 5. Sonido, música y voces

| Recurso | Origen | Licencia | Estado |
|---|---|---|---|
| Música (12 pistas `.ogg`) y efectos de sonido (14 `.wav`, en `game/audio/`) | Obra propia: sintetizados por código (`tools/audio/generar_musica.py`, `generar_musica_2.py`, `generar_sonidos.py`), sin muestras de terceros | Propia | Sin trámite. Son provisorias hasta tener compositor (rol «Música y sonido» del equipo). |
| Voces de 19 personajes (95 clips `.ogg` en `game/audio/voces/`) | Voces sintéticas generadas con un servicio de texto a voz; guion propio en `tools/audio/voces_guion.json`. Personajes ficticios: ninguna voz imita a una persona real | Términos del servicio | **Revisar términos de uso comercial** del servicio (algunos planes exigen atribución o no permiten uso comercial). Son provisorias hasta tener locutores (rol «Voces» del equipo). |

## 6. Datos públicos y documentos citados

El juego usa datos reales con su fuente y fecha de corte (`data/fuentes.json`, 292 entradas). Son hechos y cifras de información pública, no obras protegidas; se citan igual.

| Grupo | Entradas | Licencia o condición |
|---|---|---|
| Organismos del Estado de Chile: BCN y Ley Chile, Dipres, Servel, Tricel, MOP y sus direcciones, SECTRA, MTT, MINVU, MINSAL, INE, Banco Central, SII, Cámara y Senado, gobiernos regionales, EFE, Metro, Codelco, ENAP y otros | 183 | Información pública (Ley 20.285). Las cifras que el juego cambia van rotuladas como ilustrativas. **SECTRA** no cita una licencia de reutilización: conviene pedirle autorización (452 proyectos). |
| Wikipedia en español (resultados electorales, estaciones, colores) | 19 | CC BY-SA 4.0. Solo se toman datos factuales (no texto). Marcadas como no verificadas: contrastar con Servel. |
| Organismos internacionales (ONU y sus agencias, OMC, Banco Mundial, CAF, OEA, ALADI, OIEA y otros) | ≈ 30 | Información pública de cada organismo; el Banco Mundial publica sus datos bajo CC BY 4.0. |
| Prensa chilena (≈ 25 medios: BioBioChile, La Tercera, Emol, El Mostrador, Cooperativa, Diario Financiero y otros) | ≈ 30 | Solo hechos y cifras citados, sin copiar texto ni imágenes. |
| Nombres oficiales de países en español | 1 | Proyecto iso-codes (Debian), LGPL 2.1 o posterior, vía pycountry. |
| Documentos de autores externos usados para diseñar cartas: «Plan Mejores Obras para Chile 2050» (versión diagramada del PNIM 2020-2050; autor indicado: Felipe Livert) y «Política Nacional Ferroviaria de Chile 2050» (presentación; autor indicado: Fabián Figueroa) | 2 | **Sin licencia conocida.** Se usan solo como fuente de ideas y datos (no se copia el documento). Conviene pedir autorización o citarlos solo como referencia. |
| Documentos del dueño (plan estratégico, informe «Políticas de Estado 2026», mapa esquemático del Metro) | 3 | Propios. |

## 7. Lo que es propio (no requiere autorización de terceros)

Código del juego y de las herramientas, diseño, textos, personajes ficticios (partidos, ministros con alias, alcaldes, gobernadores, figuras), traducción al inglés, retratos de píxeles, fondos vectoriales, iconos, música y efectos sintetizados.

## 8. Pendiente antes de postular

1. Revisar los términos de uso comercial de las herramientas de IA de imágenes (Figma AI, Gemini, Canva) para las ilustraciones de cartas y portadas, y guardar copia de esos términos a la fecha de generación.
2. Revisar los términos de uso comercial del servicio de texto a voz de las voces, según el plan con que se generaron.
3. Límites regionales: permiso del autor del GeoJSON o reemplazo por cartografía oficial (BCN o IDE Chile).
4. Agregar `data/geo/LICENCIA.md` con el aviso ODbL de la base derivada de OpenStreetMap.
5. Confirmar las atribuciones de AWS Terrain Tiles (Terrarium).
6. Pedir autorización a SECTRA para reutilizar sus fichas de proyectos, o citarlas solo como referencia.
7. Pedir autorización (o citar solo como referencia) los dos documentos de autores externos de la sección 6.
8. Hecho: Créditos muestra el texto MIT de Godot y la lista de sus componentes de terceros (`Engine.get_license_text`, `Engine.get_copyright_info`).
