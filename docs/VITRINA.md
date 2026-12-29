# Deporte, ciencia y cultura que se notan

Pedido del dueño (23-dic-2026): «la inversion de deporte, ciencias y cultura debe notarse, eventos de eso, campeonatos de deportes, poder ser
sede con todo lo que conlleva». Diseño: canal del juego, `disenos/deporte-ciencia-cultura.md` (24-dic-2026). Decisión: `docs/DECISIONES.md`.

Código: `sim/motor_vitrina.gd` (`motor.mod.vitrina`), `game/componentes/panel_vitrina.gd` (Gestión › «Vitrina»). Datos:
`data/leyes.json › vitrina`, cartas con `area` en `data/cartas_curadas.json` (`vit_*`), eventos con `area` en `data/eventos.json`
(`evt_vit_*`), cartas y eventos de siempre que son del área en `data/vitrina_areas.json` (entrada 4, ver abajo), índices en `data/leyes.json › indices_sociales` y `data/indicadores_reales.json`. Prueba: `tests/test_vitrina.gd`.
Medición: `godot --headless --path . -s tools/medir_vitrina.gd -- 20` (estrategias `codicioso`, `area_<área>` y `ruta_vida`; imprime
promedios y el reparto del nivel final). Capturas: `tests/captura_vitrina.gd`. Prueba de la entrada 4: `tests/test_areas_vitrina.gd`.

## Lo que vive el jugador

- **Cartas:** cuatro por área (deporte, ciencia, cultura). Cuestan caja y dejan una consecuencia meses después (20 a 60 semanas): las medallas
  del plan de alto rendimiento llegan al año; los polideportivos, el estadio, los museos, el centro antártico, las salas y el patrimonio son
  obras con su inauguración.
- **La sede:** el ministro de Deporte pide respaldar una candidatura (evento de siempre). Respaldarla abre la carpeta y, por capítulos, el
  voto, las obras, la apertura, la medalla, las cuentas y lo que queda a las 26 semanas (parque vivo, a medias o elefante blanco).
  Declinarla puede traer «la cancha con candado».
- **La carpeta del jugador** (`sim/sede_juegos.gd`, repaso del 29-dic-2026): «Construir todo nuevo» (`elefante: true`) lleva al elefante
  blanco si después los recintos pasan a los municipios (`evt_vit_sede_medias › ramas`, con `cadena: jugador`); la carpeta del ministro
  sigue mirando su propia decisión (`cadena: ministro`). Con «Recintos desmontables» no hay recintos que pasar a los municipios:
  `evt_vit_sede_medias` no llega (rama con evento vacío, `recintos: desmontables`). Con «Residencias universitarias que ya existen»
  el cobro de la primera parte no dice que la villa empieza (`textos › primera_parte_sin_villa`). En los Juegos Universales la hoja
  muestra el costo total, lo que paga tu mandato (`cobro_mandato`) y el resto como lo que falta para terminarlos, fuera de este
  mandato; el juego no lo cobra a nadie (decisión abierta del dueño, docs/DECISIONES.md).
- **Fechas reales** (solo en el primer gobierno de 2026): eclipse anular del 6-feb-2027, Juegos Mundiales de Olimpiadas Especiales
  Santiago 2027, Chile invitado de honor en Frankfurt 2027 y las primeras observaciones de prueba del ELT en 2029. Cada una con su fuente.
- **Sueltos:** la clasificación, la campeona que vende completos, la investigadora que se va, la puerta de la Antártica, el humorista,
  el teatro que se llueve y el carnaval.
- **Temporadas:** cada área rinde cada 26 semanas (más un azar propio de hasta 12 y un desfase): un campeonato, el año de los laboratorios
  o la temporada cultural. Lo notorio sale como aviso breve; todo queda en «Vitrina».

- Los cuatro hechos con fecha real salen como pantalla con decisión solo si su área está en «Se nota» o más el día que ocurren; si no, llegan como aviso breve sin efecto (`sin_inversion`; docs/DECISIONES.md, ajuste del 25-dic-2026).

## Reglas (`data/leyes.json › vitrina`)

- `nivel`: parte en 50, de 0 a 100. +2 por carta del área (`por_carta`; las leyes marcadas, la mitad: `area_peso` 0,5), +6 por obra del área
  inaugurada, +2 por decisión de un evento del área que pone plata, +0,6 por semana con presupuesto extra al ministerio del área. Baja 0,1
  por semana hasta 30. Tramos: Olvidado, Se las arregla (35),
  Se nota (55), Orgullo nacional (75). Al cruzar «Se nota» por primera vez en el mandato sale un aviso breve.
- `indices_por_area`: cada carta del área deja ese impulso en su índice (actividad física 0,35 puntos; gasto en I+D 0,008 % del PIB;
  participación cultural 0,3 puntos) por su `area_peso` (una ley marcada, la mitad, y luego × `factor_ley` como toda ley: 0,26 en
  actividad física, menos que un estadio), con el rezago y el desgaste del índice (20 y 26 semanas). No se suma dos veces con la categoría.
- `temporadas`: resultado = nivel + 10 (deporte, si se ganó la sede hace menos de 78 semanas) ± 15. Cada tramo da aprobación (de −0,5 a
  +2,5) y logros (0 a 3). Los tramos con `aviso` salen como aviso breve.
- `fichas_por_pantalla`: cada pantalla de un evento de estas áreas gasta 1 ficha del cupo compartido (sim/ritmo_eventos.gd), para no
  sumar eventos de pantalla al mandato.
- Sin azar propio: el ruido sale de la semilla (`Huella.fnv32`); la misma partida y el replay dan lo mismo. Unas pocas sumas por semana.
- Épocas: el nivel y lo invertido siguen; no hay temporadas ni índices (no se inventan hechos) y los eventos con fecha de hoy no entran.

## Entrada 4: las cartas y eventos de siempre también cuentan (29-dic-2026)

Registro de la semana del 29-dic, entrada 4: inaugurar un estadio o financiar la ciencia no movía el nivel. Dos causas:

- **Ninguna carta sin ley llegaba a la vitrina.** Desde la optimización del 24-dic (`9fa297e9`), `MotorCartas._ejecutar_carta` pasaba a
  `MotorEconomia.carta_jugada` una carta vacía salvo que fuera ley; la vitrina y el índice del área leían ahí el `area`. Ni las doce cartas
  `vit_*` contaban (en la medición, «cartas 0» y el nivel en su piso de 30). Ahora también pasa la carta si trae `area`.
- **Solo 12 cartas y 26 eventos tenían `area`.** `data/vitrina_areas.json` (lo arma `tools/marcar_areas_vitrina.py`, con reglas y la razón de
  cada una; `cartas_reales.json` no se regenera, D18) marca 40 cartas de siempre (17 de deporte, 3 de ciencia, 20 de cultura: los estadios,
  el velódromo y el polideportivo, museos, la biblioteca regional, el GAM, la ex cárcel de Pisagua, las leyes de la materia Deportes, el
  fomento del libro, del audiovisual y de la música, los sitios de memoria, `soc_deporte`, `soc_cultura` y `eco_ciencia`; quedan fuera, como
  las de drogas y tabaco, las de fiscalización o penales: apuestas, amaño, desfibriladores y penas por dañar monumentos) y 5 eventos (la
  petición de cada ministerio, la carta de la apoderada del gimnasio y la ley de transferencia tecnológica). `MotorVitrina.marcar_datos` les
  pone `area` al cargar; las cartas llevan `area_peso` (obras y programas 1, leyes 0,5) y los eventos `area_lista`: ya estaban en el sorteo de
  siempre, así que no gastan ficha del cupo.
- **Otras vías sin carta** (`vitrina › otras_vias`): el encargo propio del ministro del área sube 0,25 cartas por la escala con que rindió;
  al votarse la Ley de Presupuestos, cada punto sobre o bajo la base de la partida que financia al ministerio (Educación para Ciencia; Resto
  del Estado para Deporte y Culturas) mueve 1,7 × la parte del ministerio en esa partida (`ministerios_peso`: Ciencia, 3 % de Educación;
  Culturas, 8 %, y Deporte, 3 %, del Resto), hasta ±2 por ley (una carta): +15 puntos al Resto suben Cultura 1,95 y Deporte 0,71, y +15 a
  Educación, Ciencia 0,83 (con el 0,25 de antes eran 0,29, 0,10 y 0,12, nada al lado de los 2 de una carta; los bots de `medir_vitrina`
  votan cada partida en su base, así que su medición no cambia). El paso «El gimnasio abre
  de noche» de la Hoja de ruta (campo `vitrina`) sube una carta en deporte y otra en cultura. Lo que dejaron se ve en «Vitrina» («Encargos de su ministro, Ley de Presupuestos y
  Hoja de ruta») y en `vista()["areas"][i]["otros"]`.
- **Equilibrio:** con las cartas contando de verdad, 4 por carta dejaba las tres áreas en 96-100 al final del mandato del bot sin enfoque.
  Con 2 por carta queda como lo medido al diseñar (24-dic, antes de la optimización): sin enfoque, medianas de 59 a 71; con enfoque, 77 a 89.
  Detalle y tabla en `docs/DECISIONES.md` («Las cartas de siempre cuentan en la vitrina»).

## Contrato con el informe del legado

Los ocho ids y las firmas de `docs/INDICES_SOCIALES.md` no cambian. Hay dos índices más con el mismo formato (`actividad_fisica`,
`gasto_id`). `motor.mod.indices.efectos_carta(categoria, es_ley, area = "", area_peso = 1.0)`: con el `area` de la carta (campos `area` y
`area_peso` de la carta) incluye lo de su área, por su peso; el informe del legado los pasa. `motor.mod.indices.en_camino(id)`: impulso que todavía no llega. `motor.mod.vitrina.vista()`: por área, nivel, tramo, inicio,
cartas, decisiones, obras, caja usada, logros, índice, impulso en camino e hitos del gobierno en curso.

## Pendiente (etapa 2 del diseño)

La carpeta de candidatura como carta interactiva (recintos, villa, sedes, quién paga), los cinco tipos de sede con voto, sobrecosto, retorno
en impuestos (11 %) y legado a las 26 y 78 semanas, y partidas propias de deporte, ciencia y cultura en la Ley de Presupuestos (hoy las
mueve la partida que las contiene, entrada 4). Esperan la carta interactiva de la
reforma de reelección, que el diseño pide reutilizar.
