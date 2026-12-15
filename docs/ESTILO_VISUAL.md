# Estilo visual parejo (15-dic-2026)

Punto 6 de `/mnt/project-files/fondo-audiovisual/06-cambios-al-juego-para-postular.md` («revisar que todas las pantallas usen la misma paleta, tipografía e ilustración vectorial; anotar las que desentonan»), pedido por el dueño para postular al Fondo de Fomento Audiovisual: «cuando las revises, comparas y pues haces las mejoras necesarias». Registro en `docs/DECISIONES.md` §FC. La paleta congelada de `game/tema.gd` no se tocó y nada de esto cambia la simulación ni la huella: es solo presentación.

Reglas de referencia: CLAUDE.md §5 y `docs/GUIA_ESTILO.md` (tokens, escala de letra, componentes).

## 1. Cómo se revisó

- **Capturas** de 45 vistas a 390×844 y a 1280×720 (horizontal de escritorio), antes y después, con un recorrido propio que abre cada pantalla y panel con una partida de gobierno en la semana 7 (`AyudaV2.gobierno`, semilla 38) y monta las piezas nuevas sueltas sobre fondo océano. Comando: `xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s <recorrido> -- <carpeta> [escritorio]` (el recorrido vive fuera del repositorio; `tests/recorrido_ui.gd` y `tests/captura_horizontal_pantallas.gd` cubren lo mismo para el CI).
- **Código:** búsqueda en `game/` de colores escritos a mano (`Color("#…")`, `Color(r, g, b)`), tamaños de letra por pantalla (`Tema.etiqueta(…, tam, …)`, `font_size`, `draw_string`), `StyleBoxFlat.new()` y `Label.new()` fuera de `Tema`, y fuentes que no sean las del juego. Foco en los archivos nuevos de las rondas 5 a 8.
- **Prueba de paleta** (`tests/test_paleta.gd`): ya pasaba (407 colores, todos mezclas de la paleta con ΔE ≤ 8). El problema no era salirse de la paleta, sino repetir a mano los mismos tonos y saltarse los tokens.

## 2. Pantallas revisadas

| Pantalla o panel | 390×844 | 1280×720 | Resultado |
|---|---|---|---|
| Menú, afiliación, test del partido | sí | sí | Parejo |
| Pantalla del día (mapa, mano, Corrector) | sí | sí | Parejo |
| Nación: Chile, Continente, Redes (Muro), Campaña, Mundo | sí | sí | Parejo; tendencia del día con colores corregidos |
| Prensa y Encuestas (Nación › Redes) | sí (Encuestas suelta) | sí | Parejo; panel hundido como token |
| Congreso (hemiciclos, agenda, bancadas, jefes del Estado, instituciones) | sí | sí | Jefes del Estado pasaron a tarjetas |
| Bancadas y charla de negociación | sí | sí | Parejo (ver §4, botones rojos en filas) |
| Plebiscito | sí | sí | Parejo |
| Gabinete: Gabinete, Equipo, Coalición, Internos, Ciencia, Nombramientos, Remover, Cambio | sí | sí | Parejo |
| Comité y SECTRA | sí | sí | Parejo |
| Hojas de gestión: Hacienda (presupuesto), Mundo, Partido y personaje | sí | sí | Título con token común |
| Empresas del Estado | sí | sí | Título con token común; utilidad o déficit con `Tema.bien()/mal()` |
| Ley de Presupuestos (reparto) | sí (cabecera) | sí (cabecera) | Título 21 → 22; colores de sube/baja con `Tema.bien()/mal()` |
| Sala de crisis y reloj | sí | sí | Parejo |
| Despacho, charla con un ministro, evento con decisión | sí | sí | Parejo |
| Pausa y Ajustes | sí | sí | Ajustes: fondo océano y título 24 → 22 |
| Exterior (vecinos, cumbres, tratados) | sí | sí | Colores de calma y tensión siguen el modo daltónico |
| Logros (Internos) y galería «Finales y logros» | sí | sí | Galería: título 20 → 22 |
| Desafío de la semana y ranking | sí | sí | Fondo océano, título 24 → 22, «Cerrar» secundario |
| Fin del mandato | sí | sí | Parejo |
| Imagen para compartir (1080×1350) | sí | sí | Pie que se pisaba en inglés y bajada repetida, corregidos |

## 3. Lo que se corrigió

1. **Panel hundido como token.** El tono `#0F3150` (mezcla de panel y océano) estaba escrito a mano 33 veces en 25 archivos, en botones de opción y tarjetas secundarias. Ahora es `FilasUI.HONDO` en todos ellos (el valor no cambia; solo `tema.gd` lo conserva dentro de un degradado propio).
2. **Fondos de capa completa.** Ajustes, Desafío de la semana y la consola de trucos usaban un fondo `Color(0.03, 0.09, 0.15)`, más oscuro que el océano del resto (galería, informes, gestión, reparto, empresas). Ahora usan `Tema.OCEANO`.
3. **Títulos de capa completa.** Variaban entre 20, 21, 22 y 24 pt. Las capas con «Volver» o «Cerrar» (hojas de gestión, empresas, reparto, galería, desafío, ajustes, informe) usan `FilasUI.TAM_TITULO_PANTALLA` = 22, el tamaño que ya usaban la mayoría.
4. **Un solo botón rojo en el Desafío.** Tenía dos (Jugar y Cerrar). «Cerrar» pasa a `Tema.boton_secundario`, como pide la regla 1 de la guía (una acción principal por pantalla).
5. **Daltonismo en las pantallas nuevas.** La tendencia del día, el panel exterior, el reparto del presupuesto, el resultado de las empresas y la fortaleza en el cambio de gabinete pintaban lo que sube o baja con `Tema.SUBE`/`Tema.BAJA` fijos; ahora usan `Tema.bien()`/`Tema.mal()`, que pasan a azul y naranja con Ajustes › «Colores para daltonismo» (regla 2 de la guía). `PanelExterior.color_nivel` reemplaza la tabla constante.
6. **Jefes de institución en tarjetas.** La lista de «Quién encabeza cada institución» era la única lista de personas sin tarjeta, justo encima de las instituciones, que sí la tienen. Cada jefe va ahora en `FilasUI.tarjeta(…, FilasUI.HONDO)`.
7. **Imagen para compartir.** El aviso de ficción del pie ocupaba dos líneas en inglés y pisaba el enlace a itch.io; ahora el pie está anclado abajo y crece hacia arriba, con letra 16 (una línea en ambos idiomas). Si el epílogo se llama igual que el final, la bajada ya no lo repite («Fin de partida: Fin de partida»).
8. **Prueba nueva** `tests/test_estilo_parejo.gd`: falla si vuelve el panel hundido escrito a mano, un fondo opaco casi océano, un `Tema.SUBE/BAJA` fijo en los archivos nuevos de las rondas 5 a 8 o un título de capa sin el token.

## 4. Lo que queda, y por qué

- **Tres tipos de ilustración conviven.** El arte de cartas y fondos (menú, test del partido, eventos) es pintado y rasterizado; los personajes son pixel art (`PersonajePixel`, ronda de rostros); íconos, mapas, hemiciclos y gráficos son vectoriales. Es lo que más se nota en la evaluación de una propuesta creativa, pero unificarlo es una decisión de dirección de arte del dueño (él dijo que haría ilustraciones con Gemini), no un arreglo de código. Propuesta para decidir: mantener pixel art para personas y vectorial para la interfaz, y tratar el arte pintado siempre igual (marco redondeado y oscurecido de `Tema.imagen`, como ya hacen cartas y eventos).
- **Botones rojos en filas de listas** (Negociar en bancadas, Contratar en Equipo, Unirse en Coalición). La guía pide un solo rojo por pantalla, pero Equipo y Coalición lo hacen así desde antes y bancadas los imitó: cambiar uno solo los haría desentonar entre sí. Propuesta: acciones de fila en oro o secundario, todas a la vez, con aprobación del dueño porque cambia cómo se ve medio juego.
- **Otros tonos escritos a mano** (`#2A6290`, `#274A66`, `#4C84AE`…: 226 literales en 43 archivos fuera de `tema.gd`). Todos son mezclas válidas de la paleta (`test_paleta` en verde) y la mayoría vive en degradados y estados de botón de `Barras`, `main.gd` y `pantalla_partido.gd`. Volverlos tokens tocaría archivos que otras ramas de esta ronda también cambian, sin diferencia visible; se dejan para después de juntar las ramas.
- **Valores exactos de la paleta escritos como hex** (por ejemplo `Color("#0B2236")` en degradados de `main.gd`, `overlays_dia.gd`, `fondo_hero.gd`, `urbano_mapa.gd`): mismo color que el token, sin efecto visible; misma razón.
- **Títulos de pantallas de flujo** (partido 18, intermedias 18, gabinete inicial 24, desarrollo del partido 24, elección 22). No son capas con «Volver», cada una tiene su jerarquía aprobada con la maqueta; no se tocaron.
- **Letra 16–17** como subtítulo dentro de tarjetas (fin, hito, partido, prensa, desafío, comité…): no está en la escala escrita de la guía (15 → 18) pero se usa en 14 lugares de forma coherente. Se añadió a la guía como el escalón de «subtítulo en tarjeta» en vez de cambiar 14 pantallas.
- **Fondo de la noche de elección** (`#274A66`, más claro): intencional, es el escenario del recuento.
- **Barra inferior distinta en Nación** (Cartas, Comité, Avanzar, Congreso, Gabinete): decisión anterior del diseño de Nación, no un descuido.
- **Ley de Presupuestos**: con la partida de prueba en la semana 7 solo se ve la cabecera (el proyecto llega en septiembre); el cuerpo se revisó en el código (sin colores a mano tras el cambio) y en las capturas de la ronda 8.
- **Consola de trucos**: solo pruebas, oculta en la versión publicada; solo se le cambió el fondo.
