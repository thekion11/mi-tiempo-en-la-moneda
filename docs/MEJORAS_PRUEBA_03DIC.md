# Mis Años en La Moneda — ~300 mejoras simples y de bajo costo

Lista de mejoras pequeñas (horas, no semanas) para llegar a la Beta: pulido, comodidad, contenido, precisión cívica, accesibilidad, rendimiento y bugs. Se revisó el código del repositorio (`game/`, `sim/`, `data/`, `tools/`, `tests/`, `docs/`) y se citan los archivos donde se haría cada cambio.

**Convención:**
- **[V]** = verificado leyendo el código o los datos.
- **[S]** = suposición razonable; hay que confirmarla jugando o leyendo más a fondo.

No se proponen sistemas nuevos grandes. Donde una crítica de la prueba pide algo más grande, se propone la versión mínima viable. Se respeta el «alcance congelado» de `CLAUDE.md`: cada punto que agregue pantalla o mecánica debe registrarse como ampliación autorizada en `docs/PROPUESTAS.md`.

---

## 0. Críticas de la prueba (del dueño)

1. **[V] El mapa del Metro cuesta mucho encontrarlo.** Hoy `PantallaUrbano` solo se abre desde el detalle de la Región Metropolitana en el riel (`game/pantallas/cuerpo_dia.gd`, señal `_riel.detalle` → `d._abrir_urbano()`) o desde la ficha de una obra (`pantalla_dia.gd::_abrir_hito`). Arreglo mínimo: un botón fijo «Transporte público» en la barra de navegación o en `panel_nacion_completo.gd` (en la fila Chile/Continente/Redes/Mundo) que llame a `_abrir_urbano()`. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
2. **[S] Ampliar esa vista a «Transporte público de Chile».** Agregar a `data/metro_oficial.json` (o a un `data/trenes_efe.json` hermano) los servicios de EFE como líneas de solo lectura: Tren Nos (Alameda–Nos), Metrotren Rancagua, Santiago–Chillán, Merval (Limache–Puerto), Biotren y el Corto Laja, más los teleféricos (Teleférico Bicentenario de Santiago y los ascensores de Valparaíso). Se dibujan con el mismo `urbano_trazo.gd` y la leyenda de `leyenda_metro.gd`, con una pestaña por ciudad (Santiago, Valparaíso, Concepción). Para validar, copiar `tools/validar_metro.py`. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
3. **[V] Las obras de Metro no quedan como proyectos de la Región Metropolitana.** Causa encontrada: `pantalla_dia.gd::_aprobar()` llama a `motor.aprobar_propuesta(pid, variante, _region, …)` con **la región que esté seleccionada en ese momento**, y `sim/motor_cartas.gd::aprobar_propuesta` usa `region_id` antes que `prop.region`. Si tienes el Biobío seleccionado y apruebas la propuesta «prop_metro_suroriente», la obra queda en el Biobío. Arreglo: en `aprobar_propuesta`, dar prioridad a `prop["region"]` (los 5 registros de `data/propuestas.json` traen región) y mostrar la etiqueta «RM» en la ficha. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
4. **[V] Una pantalla de ley interrumpe el tutorial.** En `pantalla_dia.gd::_ready` (aprox. líneas 70–87) se llama a `_siguiente_evento()` **antes** de crear el `Tutorial`, así que los overlays de evento o votación (`OverlaysDia.evento`) y el tutorial se apilan en `_capa` al mismo tiempo. Arreglo: si `Tutorial.debe_mostrar()`, guardar la cola y llamar a `_siguiente_evento()` desde la señal de cierre del tutorial (`tutorial.gd::_cerrar`). Lo mismo con `PASOS_GOBIERNO`. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
5. **[V] Firma presidencial con animación, o veto.** Hoy el texto de `overlays_dia.gd::_consecuencias` dice «se promulga» y no hay veto presidencial en `sim/motor_legal.gd`. Versión mínima: al aprobarse una ley, mostrar una tarjeta «Firmar / Vetar». La firma reutiliza el estilo de `sello_voto.gd` (un trazo de pluma animado con un tween y el sonido `exito.wav`). El veto se modela como «la ley vuelve al Congreso, que necesita 2/3 para insistir» (Art. 73 CPR), con un costo de capital fijo en `data/leyes.json`. Si el veto se deja para después, implementar ahora solo la firma. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
6. **[V] Falta acceso directo al mapa de otros países.** `MapaContinente` existe, pero queda escondido detrás de «Nación → Continente» (`game/componentes/panel_nacion_completo.gd`, botón `b_cont`). Arreglo: un acceso directo «Mundo» en la navegación principal, y que en campaña el botón Mundo no desaparezca (hoy `b_mundo.visible = not b_camp.visible`). **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
7. **[V] Los escaños de un partido nuevo no son realistas.** `data/ideologia.json › escanos` da al partido fundado entre **6 y 22 senadores** (base 18) y `congreso.escanos_propios_defecto` = 16 (`sim/generador_partido.gd::escanos_para`). Un partido recién fundado en Chile parte con 0 parlamentarios. Arreglo: `propio` → 0 en ambas cámaras. Los votos vienen de la coalición (`sim/motor_coalicion.gd`, líneas ~200) y de independientes afines; los parlamentarios electos llegan con la elección parlamentaria (noviembre de 2025, la misma jornada que la presidencial). Revisar también los aliados iniciales en `data/coalicion.json`. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
8. **[V] No hay alcaldes visibles.** Las alcaldías existen solo como conteo (`alcaldias_oficialismo` y `alcaldias_total` en `sim/motor_intermedias.gd`). Versión mínima: una ficha regional con «Alcaldías: X de Y afines» y 2 o 3 cartas o eventos de alcaldes (petición de fondos, crítica pública). Sin sistema nuevo. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
9. **[V] El zoom del mapa es corto.** `game/componentes/mapa_zoom.gd` tiene `const MAX := 4.0`. Arreglo rápido: subir a 8–10 en regiones grandes y ajustar los límites de `pan`. El paso a comunas necesita geometría comunal en `data/geo/` (simplificada, solo para la RM y las capitales regionales al principio) y un umbral de zoom que muestre los rótulos de comuna (`urbano_rotulos.gd` sirve de referencia). **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
10. **[S] Visitas presidenciales a regiones.** Versión mínima sin sistema nuevo: una carta «Gira a {región}» de costo 1 en `data/cartas.json` que, jugada sobre una región, da aprobación regional y un evento local. Con una sola carta genérica que use `region_id` basta. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
11. **[V] Falta la Ley de Presupuestos anual.** `sim/motor_presupuesto.gd` solo maneja «presupuesto extra» por ministerio. Versión mínima: un evento fijo cada año (el proyecto ingresa el 30 de septiembre y debe despacharse antes del 1 de diciembre, Art. 67 CPR) que reutilice la votación existente de `overlays_dia.gd` y dé 3 opciones: expansivo, neutro o austero (efectos sobre `fiscal` y aprobación). **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**
12. **[V/S] Animaciones del mapa vivo.** Ya hay barcos en `game/componentes/mapa_decor.gd::_barco` y pulsos en `mapa_vivo.gd`. Agregar sobre esa misma capa: un barco que sale de los puertos con cobre, fruta o celulosa cuando sube la economía; banderitas o fuegos (reusar `fuegos_mapa.gd`) el 18 de septiembre; luces la semana de Navidad; un camión o bus eléctrico que «llega» a una región cuando termina una obra de transporte. Todo debe ir condicionado a `Movimiento.activo()`. **YA RESUELTO (ver el Top 20 al final; marcado el 8-dic-2026).**

---

## 1. Interfaz y navegación

13. [V] Botón «Transporte» fijo junto a Mapa/Congreso/Comité en `pantalla_dia.gd::_poner_nav`. **YA RESUELTO (3df8838, issue #99: botón «BotonTransporte» en el mapa).**
14. [V] Al volver de `PantallaUrbano`, regresar a la pestaña anterior y no al mapa (`pantalla_dia.gd::_abrir_urbano`, callback vacío `func() -> void: pass`). **YA RESUELTO (dd85d28: al volver de Transporte se reabre la pestaña anterior).**
15. [V] Los callbacks vacíos `func() -> void: pass` de `_abrir_hito` y `_abrir_urbano` deberían refrescar la cabecera al cerrar. **YA RESUELTO (9cfef29: Hito y Urbano refrescan cabecera y mano al cerrar).**
16. [S] Gesto de «volver» de Android (botón atrás) que cierre el overlay superior en vez de abrir la pausa. **YA RESUELTO (66badf5: `Main.atras` cierra el overlay superior).**
17. [S] Breadcrumb simple («Nación › Continente › Perú») en los paneles anidados. **PENDIENTE: los paneles anidados no comparten contenedor; exige tocar varios paneles y `pantalla_dia.gd` (tope de líneas).** **HECHO (13-dic-2026, §FB): migas «Nación › Continente › …» en los paneles anidados (`Migas`).**
18. [V] En el riel de regiones, que el detalle de regiones que no son la RM abra la ficha de esa región y no el panel Nación genérico (`cuerpo_dia.gd`, `_riel.detalle`). **YA RESUELTO (0033354: `FichaRegion` desde el riel).**
19. [S] Ordenar el riel por aprobación o por nombre con un toque en su cabecera (`riel_regiones.gd`). **DECISIÓN DEL DUEÑO: cambia la lectura norte-sur del riel, que imita la geografía.** **HECHO (9-dic-2026, dueño, §EU): la cabecera del riel alterna norte a sur (por defecto), aprobación y nombre.**
20. [S] Recordar el último panel abierto entre sesiones (en `user://preferencias.json`). **PENDIENTE: reabrir el panel vive en `pantalla_dia.gd`/`main.gd`, fuera del alcance de esta rama.** **HECHO (13-dic-2026, §FB): se recuerda y reabre el último panel al continuar (`UltimoPanel`).**
21. [S] Íconos con texto debajo en la barra de navegación inferior (no solo el ícono). **DECISIÓN DEL DUEÑO: texto bajo los íconos cambia la maqueta de la barra inferior (hoy llevan `tooltip_text`, 66badf5).** **HECHO (9-dic-2026, §EU): la barra ya lleva el nombre bajo cada ícono; `tests/test_interfaz_mejoras.gd` lo fija.**
22. [S] Distintivo numérico en «Congreso» cuando hay proyectos esperando una decisión. **YA RESUELTO (`DistintivosNav`: número sobre «Congreso»).**
23. [S] Distintivo en «Comité» cuando hay una propuesta nueva (el texto ya existe en `paneles_dia.gd` línea ~155). **YA RESUELTO (`DistintivosNav`: número sobre «Comité»).**
24. [S] Pulsación larga sobre una carta = ficha ampliada (`ficha_ampliada.gd`) en todos los contextos, no solo en la mano. **PENDIENTE: hay que revisar cada contexto que muestra cartas (baúl, ficha, agenda); no es pequeño.** **HECHO (13-dic-2026, §FB): pulsación larga abre la ficha en el baúl, la agenda, el buscador y las listas (`PulsacionLarga`).**
25. [S] Confirmar con un toque doble antes de «Terminar semana» si quedan movimientos sin usar. **YA RESUELTO (cbcbf3b y PR-02: «Terminar semana» pide confirmar si sobran movimientos).**
26. [S] Mostrar en el botón de avanzar cuántos movimientos quedan («Avanzar · 2 sin usar»). **YA RESUELTO (cbcbf3b: «Avanzar · N sin usar»).**
27. [S] Deslizar a izquierda o derecha entre pestañas en el teléfono. **DECISIÓN DEL DUEÑO: el deslizamiento lateral choca con el arrastre de cartas y del mapa.** **HECHO (9-dic-2026, dueño, §EU): solo si el gesto empieza sobre la barra de pestañas o la cabecera (`DeslizarPestanas`), nunca sobre el mapa ni la mano; con prueba.**
28. [S] En horizontal (Windows), atajos 1–6 para las pestañas (ya existe `atajos_escritorio.gd`: revisar cuáles faltan). **DECISIÓN DEL DUEÑO: las teclas 1–5 ya eligen carta (`atajos_dia.gd`); para pestañas hay que elegir otras teclas.** **HECHO (9-dic-2026, dueño, §EU): F1 a F6 o Ctrl+1 a Ctrl+6 (`AtajosPestanas`).**
29. [S] Tooltip con el atajo de teclado al pasar el mouse por cada botón en Windows. **PENDIENTE: depende de #28.** **HECHO (9-dic-2026, §EU): la pista de cada pestaña dice su atajo.**
30. [S] Cerrar overlays con un toque fuera de la tarjeta (con confirmación si se pierde una decisión). **DECISIÓN DEL DUEÑO: cerrar al tocar fuera puede perder decisiones; hoy se cierra con botón o con Atrás (66badf5).** **HECHO (9-dic-2026, dueño, §EU): pausa y hoja de delegar (`CerrarFuera`); en delegar, con un ministro elegido, pide un segundo toque.**
31. [S] Filtro «solo mi región» en la cartera de obras (`pantalla_cartera.gd`, ya tiene chips de región: dejar la región seleccionada marcada por defecto). **HECHO (65d7e70: la cartera abre filtrada por la región elegida en el mapa; «Todas» la quita).**
32. [S] Buscador de cartas por texto en el baúl o la mano. **DECISIÓN DEL DUEÑO: buscador = componente nuevo.** **HECHO (9-dic-2026, dueño, §EU): lupa en el mapa, `BuscadorCartas` (solo lectura).**
33. [S] Botón «Ir a la región» en cada evento regional. **PENDIENTE: la pantalla de evento y el salto al mapa tocan la cola de eventos de `pantalla_dia.gd`.** **HECHO (12-dic-2026, §FB): botón «Ir a la región» en los eventos que nombran una región (`EventoDia`).**
34. [S] Que el toast (`toast.gd`) se pueda tocar para abrir el panel relacionado. **HECHO (681e99d: `Toast.mostrar(txt, destino)`; el aviso fiscal crítico abre Gabinete al tocarlo; zona de 44 px).**
35. [S] Historial de toasts de la semana (los últimos 10) en la pausa. **DECISIÓN DEL DUEÑO: lista nueva en la pausa.** **HECHO (9-dic-2026, dueño, §EU): «Avisos de la semana» en la pausa (`HistorialAvisos`).**
36. [S] Fecha real en la cabecera («lun 16-mar-2026») junto a «Sem. X». **YA RESUELTO (la cabecera ya muestra la fecha real bajo la semana: `Barras.fecha_texto`).**
37. [S] Contador «faltan N semanas para…» del próximo hito (intermedias, cuenta pública del 1 de junio, presupuesto). **PENDIENTE: necesita cálculo de próximos hitos en `sim/` y espacio en la cabecera.** **HECHO (12-dic-2026, §FB): `Hitos`: próximo hito en la hoja de Hacienda y en la asistente de la semana.**
38. [S] Cerrar la ficha de obra con deslizamiento hacia abajo. **PENDIENTE: gesto nuevo que choca con el desplazamiento de la ficha.**
39. [S] Pantalla de pausa con «Reanudar» como primera opción y la más grande (`main.gd` línea ~393, `PanelPausa`). **YA RESUELTO (66badf5: `panel_pausa.gd` pone «Continuar» primero; botones de 50 px).**
40. [S] Unificar los tamaños mínimos de botón en 48 px (hay botones de 44 en `panel_nacion_completo.gd`). **YA RESUELTO (41db9e1: fila del panel Nación a 48 px; `test_tactil` exige ≥ 44 px en todo).**
41. [V] Los botones de la fila Chile/Continente/Redes/Campaña/Mundo tienen 44 px de alto: subir a 48 para Android. **YA RESUELTO (41db9e1).**
42. [S] Mensaje de vacío amable en los paneles sin contenido («Aún no hay proyectos en trámite: juega una carta de ley»). **YA RESUELTO (66badf5: la agenda dice «Aún no presentas proyectos propios…»).**
43. [S] Volver al menú desde la pantalla de fin sin pasar por la pausa. **YA RESUELTO (`pantalla_fin.gd` ya tiene «Volver al inicio» sin pasar por la pausa).**
44. [S] Opción «Ver resumen del mandato» desde la pantalla de fin (`pantalla_fin.gd`) con el gráfico de `grafico_mandato.gd`. **YA RESUELTO (66badf5: `pantalla_fin.gd` muestra `GraficoMandato`).**

## 2. Feedback y «juice»

45. [V] Animación de firma de ley (ver crítica 5) reutilizando `sello_voto.gd`. **YA RESUELTO (3df8838: `game/componentes/firma_ley.gd`).**
46. [S] Pequeño temblor de cámara (`movimiento.gd`) al caer una ley en el TC. **HECHO (c49d0a9: la tarjeta de consecuencias tiembla cuando la ley cae en el TC; se apaga con «Reducir movimiento»).**
47. [S] Contador animado de aprobación al cerrar la semana (si `telon_semana.gd` no lo hace ya, verificar). **YA RESUELTO (`telon_semana.gd` ya cuenta cada indicador con `Movimiento.contar`).**
48. [S] Partículas doradas (`particulas.gd`) al cumplir una meta de legado. **HECHO (3897c1c: confeti dorado al cumplir una meta en «Buscar metas»).**
49. [S] Vibración háptica corta en Android al jugar una carta (`Input.vibrate_handheld(30)`), apagable en Ajustes. **YA RESUELTO (66badf5: `Feedback.vibrar` con `Input.vibrate_handheld`, apagable en Ajustes).**
50. [S] Sonido distinto para «ley aprobada» y para «ley rechazada» (hoy solo están `exito.wav` y `error.wav`). **DECISIÓN DEL DUEÑO: sonidos nuevos = assets de audio.** **HECHO (9-dic-2026, dueño autorizó; §ET): `ley_aprobada.wav` y `ley_rechazada.wav` sintetizados, suenan en el sello de la votación.**
51. [S] Que la carta jugada «vuele» hasta la región elegida en el mapa (`mano_vuelo.gd` ya existe: confirmar que tenga como destino la región). **YA RESUELTO (`ManoVuelo.lanzar` vuela a la región elegida y el mapa reacciona).**
52. [S] Número flotante «+1,2 %» sobre la región al aplicar un efecto regional. **YA RESUELTO (`Feedback.tras_jugar` hace flotar el cambio sobre la región al llegar la carta).**
53. [S] Pulso rojo en el indicador fiscal al cruzar `fiscal_critico` (el aviso de texto ya existe en `pantalla_dia.gd`). **HECHO (9ca3daa: el chip Fiscal late y destella en rojo al cruzar `fiscal_critico`).**
54. [S] Animación de banda presidencial en `cambio_mando.gd` con un sonido de fanfarria corto. **DECISIÓN DEL DUEÑO: animación y fanfarria nuevas (arte y audio).** **HECHO (9-dic-2026, §ET): `fanfarria.wav` sintetizada y destello que recorre la banda.**
55. [S] Confeti tricolor al ganar la elección (`pantalla_eleccion.gd`). **DECISIÓN DEL DUEÑO: efecto nuevo; visto bueno con la paleta congelada.** **HECHO (9-dic-2026, §ET): estilo `tricolor` de `Particulas`.**
56. [S] Silueta de La Moneda en el telón semanal (`telon_semana.gd`). **DECISIÓN DEL DUEÑO: arte nuevo.** **HECHO (9-dic-2026, §ET): `SiluetaMoneda`, dibujada por código.**
57. [S] Barra de progreso de obra que «se llena» al abrir la ficha (`pantalla_hito.gd`). **HECHO (3076589: `Movimiento.barra` llena la barra desde 0 al abrir la ficha).**
58. [S] Fuegos de obra terminada (`fuegos_mapa.gd`) también al terminar líneas de Metro. **YA RESUELTO (las líneas de Metro son obras en curso de su región: al terminar disparan los fuegos).**
59. [S] Pulso en la región al llegar un evento regional. **PENDIENTE: enlazar el evento regional con el mapa desde `pantalla_dia.gd`.** **HECHO (12-dic-2026, §FB): la región del evento pulsa y el mapa se acerca al continuar.**
60. [S] Rebote leve de la mano al reponer cartas. **YA RESUELTO (`mano_ui.gd`: las cartas repuestas entran con rebote y giro dorado).**
61. [S] Efecto de «sello» al delegar a un ministro (`panel_delegar.gd`). **HECHO (00f062f: `Feedback.sello` estampa «Delegada» o «Falló» al delegar).**
62. [S] Indicador de «racha» de semanas con aprobación al alza. **DECISIÓN DEL DUEÑO: indicador nuevo en la cabecera.** **HECHO (9-dic-2026, dueño, §EU): píldora «Racha N sem» junto a la fecha (`Racha`).**
63. [S] Titular tipo diario (`golpe_prensa.gd`) con la tipografía del periódico ficticio al aprobar una ley grande. **DECISIÓN DEL DUEÑO: tipografía de periódico = asset nuevo.** **HECHO (9-dic-2026, §ET): `TitularDiario` con estilo sobre Space Grotesk e Inter (no hay fuente de periódico OFL en el repositorio).**
64. [S] Banda sonora que sube 2 dB en la semana de la elección. **DECISIÓN DEL DUEÑO: ajuste de mezcla de audio.** **HECHO (9-dic-2026, §ET): `Musica.REALCE` en la semana de la elección.**
65. [S] Mostrar en el hemiciclo (`hemiciclo.gd`) los asientos del oficialismo destacados al votar. **PENDIENTE: `hemiciclo.gd` no recibe quién es oficialismo; hay que pasar el dato desde el motor.** **HECHO (12-dic-2026, §FB): anillo dorado en los asientos del oficialismo en cada votación.**
66. [S] Pequeña animación de «tic» verde en cada etapa del camino de la ley (`overlays_dia.gd::_camino`). **HECHO (28d9874: cada etapa cumplida aparece con un rebote escalonado; se apaga con «Reducir movimiento»).**
67. [S] Transición suave entre «Campaña» y «Gobierno» (fundido con cambio de paleta). **DECISIÓN DEL DUEÑO: transición y cambio de paleta.** **HECHO (9-dic-2026, §ET): `TransicionEtapa` al cerrar el cambio de mando.**
68. [S] Retrato del ministro que «asiente» o «niega» al delegar. **DECISIÓN DEL DUEÑO: retratos animados = arte nuevo.** **HECHO (12-dic-2026, §FB): `AvisoPersonaje`: el ministro asiente o niega al delegar.**
69. [S] Sonido de multitud lejana en las giras o visitas regionales (crítica 10). **DECISIÓN DEL DUEÑO: sonido nuevo.** **HECHO (9-dic-2026, §ET): `multitud.wav` en la gira a terreno y la visita de Estado.**
70. [S] Etiqueta «¡Nuevo!» en las cartas que entran a la mano por primera vez. **PENDIENTE: marcar las cartas ya vistas toca estado o preferencias.** **HECHO (12-dic-2026, §FB): cinta «¡Nueva!» en las cartas vistas por primera vez.**

## 3. Tutorial y onboarding

71. [V] Bloquear la cola de eventos mientras el tutorial está abierto (crítica 4, `pantalla_dia.gd` y `tutorial.gd`). **YA RESUELTO (23aec98 y dd85d28: los eventos esperan a `Tutorial.cerrado`).**
72. [V] Lo mismo en el primer día de gobierno (`PASOS_GOBIERNO`, clave `ayuda_gobierno`). **YA RESUELTO (dd85d28).**
73. [S] Botón «Saltar tutorial» visible desde el primer paso. **YA RESUELTO (91b89f9: «Saltar tutorial» desde el primer paso).**
74. [S] Opción «Repetir tutorial» en Ajustes (borrar las claves `tutorial_visto` y `ayuda_gobierno` de `user://preferencias.json`). **YA RESUELTO (ccb4415: «Repetir tutorial» en Ajustes).**
75. [S] Paso del tutorial dedicado al mapa de transporte. **HECHO (7e1c2ee: paso «Transporte» en la ayuda del primer día de gobierno).**
76. [S] Paso del tutorial dedicado al Congreso: «cámara de origen, revisora, TC». **YA RESUELTO (66badf5: el paso «Agenda legislativa» explica urgencias y trámite; el camino de la ley se ve en cada votación).**
77. [V] Los objetivos del tutorial repiten `_nav` varias veces (`tut.objetivos = [_mano, _r["pa"], _btn_deleg, _nav, _nav, _btn_jugar]`): resaltar el botón exacto de cada pestaña, no toda la barra. **YA RESUELTO (dd85d28: `Barras.boton_nav` resalta el botón exacto).**
78. [S] Indicar «Paso 3 de 6» en la tarjeta del tutorial. **YA RESUELTO (66badf5: `tutorial.gd` muestra «PASO X DE Y»).**
79. [S] Primera semana guiada: sugerir qué carta jugar (resaltada). **PENDIENTE: no existe una heurística de «mejor carta».** **HECHO (12-dic-2026, §FB): `SugerenciaCarta`: carta sugerida y marcada en verde en las primeras semanas.**
80. [S] Glosario corto (PA, capital político, cohesión, TC, quórum) accesible desde la pausa. **DECISIÓN DEL DUEÑO: pantalla nueva en la pausa.** **HECHO (12-dic-2026, §FB): glosario en la pausa, en Ajustes y en Partido (`Glosario`).**
81. [S] Tooltips de primera vez en cada panel (una sola vez por panel). **PENDIENTE: una clave por panel y un componente común; no es pequeño.** **HECHO (12-dic-2026, §FB): `PrimeraVez.panel`: una línea de su personaje la primera vez que se abre cada panel.**
82. [S] Explicar la dificultad en la pantalla de afiliación con un ejemplo concreto de escaños de partida. **HECHO (b4736ff: la descripción de cada nivel suma el umbral para ganar y la aprobación de partida desde `data/leyes.json`; los escaños de partida no cambian con la dificultad).**
83. [S] Explicar en la afiliación que fundar un partido = 0 parlamentarios (después del cambio de la crítica 7). **HECHO (3724455 y 47783ea: la franja de la fundación dice «Parte con 0 escaños propios» para propio e independiente, en vez de la proyección ideológica que el motor no usa).**
84. [S] Mensaje de bienvenida en la primera apertura con el objetivo en una frase. **PENDIENTE: la primera apertura pasa por `main.gd`.** **HECHO (12-dic-2026, §FB): bienvenida de la asistente en la primera apertura.**
85. [S] Pista contextual si el jugador no juega cartas en 2 semanas seguidas. **HECHO (e145923: `PistasDia`, una vez por racha).**
86. [S] Pista si la aprobación cae 3 semanas seguidas («prueba con cartas regionales»). **HECHO (e145923: `PistasDia`, solo en gobierno, una vez por racha).**
87. [S] Mostrar el umbral para ganar la elección en la campaña de forma visible (barra con línea de meta). **HECHO (c71a785: marca dorada del umbral en la barra del chip de aprobación durante la campaña).**
88. [V] El marco dorado del tutorial late con `sin()` en cada fotograma: está bien, pero comprobar que respete «Reducir movimiento» (sí lo hace con `Movimiento.activo()`). **YA RESUELTO (verificado: `tutorial.gd` usa `Movimiento.activo()`).**

## 4. Congreso y leyes

89. [V] Agregar la decisión Firmar/Vetar (crítica 5) en `overlays_dia.gd::_consecuencias`. **YA RESUELTO (0033354: veto presidencial, `sim/motor_veto.gd`).**
90. [S] Para el veto: insistencia con 2/3 de los miembros presentes de ambas cámaras (Art. 73 CPR) como un número en `data/leyes.json`. **YA RESUELTO (0033354: insistencia con dos tercios en `data/leyes.json › veto`).**
91. [S] Plazo de promulgación (10 días, Art. 75) mostrado en el camino de la ley. **HECHO (fff9a20: el camino de la ley dice «Promulgación (dentro de 10 días, Art. 75)»).**
92. [V] El paso 3 del camino dice «Promulgación · posible Tribunal Constitucional»: separar el control preventivo **obligatorio** del TC (LOC y leyes interpretativas, Art. 93 N° 1) del requerimiento de la oposición. **YA RESUELTO (dd85d28).**
93. [S] Mostrar el quórum requerido en números («necesitas 78 de 155») antes de presentar el proyecto. **YA RESUELTO (66badf5: la votación dice «Requiere N votos de M»; antes de presentar se ve la probabilidad).**
94. [S] Simulación de conteo: «hoy tendrías ~X votos» al elegir la urgencia. **YA RESUELTO (66badf5: cada urgencia muestra su probabilidad de aprobación).**
95. [S] Explicar cada urgencia (simple 30 días, suma 15, discusión inmediata 6) con su plazo real en `panel_agenda.gd`. **YA RESUELTO (66badf5: cada urgencia muestra sus días: simple 30, suma 15, inmediata 6).**
96. [S] Lista de «proyectos muertos» con la razón por la que cayeron. **PENDIENTE: el motor no guarda la razón de caída de cada proyecto.** **HECHO (12-dic-2026, §FB): «Proyectos que cayeron» con su razón en el panel del Congreso.**
97. [S] Etiqueta de qué ministerio patrocina cada proyecto. **HECHO (8-dic-2026, lote 1: `MotorAgenda.en_tramite` entrega la `categoria` y la lista en trámite muestra el área que patrocina cada proyecto; prueba en `tests/test_agenda_legislativa.gd`).**
98. [S] Colorear las etapas de `panel_agenda.gd::ETAPAS` según el estado (en curso, aprobada, rechazada). **YA RESUELTO (66badf5: etapas hechas en oro, actual con borde y pendientes tenues; la que avanzó late).**
99. [S] Botón «retirar proyecto» (recupera una fracción de capital). **DECISIÓN DEL DUEÑO: mecánica nueva (recuperar capital).**
100. [S] Mostrar el nombre del presidente de cada cámara (ficticio). **DECISIÓN DEL DUEÑO: nombres ficticios = contenido nuevo en `data/`.** **HECHO (12-dic-2026, §FB): presidencias ficticias de la Cámara y del Senado en el panel del Congreso.**
101. [S] Comisión mixta: texto breve de qué es y por qué ocurre. **HECHO (c26b7d9: la agenda explica la comisión mixta cuando un proyecto llega a ella).**
102. [V] **Hecho (4-dic-2026, decisión del dueño «quita»: el independiente también parte con 0 escaños; `afiliacion.opciones.independiente.escanos_fijos = 0`).** Los escaños propios dependen de la ideología (`generador_partido.gd::escanos_para`): con la crítica 7, dejarlo solo para partidos existentes.
103. [S] Mostrar los escaños como «propios + coalición + independientes» en el hemiciclo. **YA RESUELTO (verificado el 8-dic-2026: `PanelesDia._camara_bloques` dibuja tu bancada, aliados y oposición, con leyenda y cifra de cada bloque).**
104. [S] Bancadas con color por partido en `hemiciclo.gd`. **DECISIÓN DEL DUEÑO: colores por partido fuera de la paleta congelada.**
105. [S] Mostrar los votos en contra y las abstenciones (hoy `fraccion_abstencion` = 0,35 en `congreso`). **YA RESUELTO (66badf5: la votación muestra «A favor / Abstención / En contra»).**
106. [V] `asistencia_presentes` = 0,9 está rotulado como ILUSTRATIVO: mostrarlo en la UI como supuesto. **YA RESUELTO (dd85d28).**
107. [S] Que la votación muestre «el proyecto se aprueba por X votos» (margen). **HECHO (e322f44: la votación dice «margen de N» cuando pasa; «faltaron N» ya existía al caer).**
108. [S] Cuenta Pública del 1 de junio como evento fijo anual (Art. 24 CPR), reutilizando `escena_tv.gd`. **DECISIÓN DEL DUEÑO: evento fijo nuevo (mecánica).**
109. [S] Interpelación de ministros (evento simple: el ministro pierde o gana cohesión). **DECISIÓN DEL DUEÑO: evento nuevo (mecánica).** **HECHO (12-dic-2026, §FB): eventos de interpelación (Art. 52 n.º 1 letra b).**
110. [S] Acusación constitucional como evento raro con votación reutilizada. **DECISIÓN DEL DUEÑO: evento nuevo (mecánica).** **HECHO (12-dic-2026, §FB): evento raro de acusación constitucional con votación propia (Arts. 52 y 53).**
111. [S] Indicar cuando una ley es de iniciativa exclusiva del Presidente (gasto, Art. 65). **PENDIENTE: hay que marcar en `data/` qué cartas son de iniciativa exclusiva.** **HECHO (12-dic-2026, §FB): rótulo «Iniciativa exclusiva del Presidente (Art. 65)» en la ficha.**
112. [S] Al rechazarse una ley, ofrecer «reintentar en 1 año» (Art. 68: no se puede renovar antes de un año). **DECISIÓN DEL DUEÑO: regla nueva del Art. 68 en el motor.** **HECHO (12-dic-2026, §FB): Art. 68: una ley rechazada en la cámara de origen espera 52 semanas.**
113. [S] Archivar las leyes aprobadas en una lista «Mis leyes» con número ficticio (Ley N° 21.xxx). **DECISIÓN DEL DUEÑO: lista nueva con números de ley ficticios.** **HECHO (12-dic-2026, §FB): «Mis leyes» con número ficticio (Ley N° 21.858 en adelante).**

## 5. Mapa

114. [V] Subir `MapaZoom.MAX` de 4.0 a 8.0 (`game/componentes/mapa_zoom.gd`). **YA RESUELTO (a17636c: `MapaZoom.MAX` = 8).**
115. [S] Límite de zoom adaptativo por región (Aysén y Magallanes necesitan más). **PENDIENTE: límites por región en `mapa_zoom.gd`; medir con `medir_zoom.gd`.** **HECHO (12-dic-2026, §FB): zoom hasta 10× sobre Aysén y Magallanes.**
116. [S] Rótulos de capitales regionales al pasar de zoom 2x. **YA RESUELTO (verificado el 8-dic-2026: `MapaChile` rotula las capitales regionales a cualquier zoom, con halo, y los nombres de región al pasar de 1,6×).**
117. [S] Rótulos de comunas sobre zoom 5x (con datos simplificados). **DECISIÓN DEL DUEÑO: geometría comunal nueva en `data/geo/`.**
118. [S] Pellizco (pinch) suave con inercia en Android. **PENDIENTE: inercia del pellizco, a probar en Android.**
119. [S] Botón «Ver todo» siempre visible al hacer zoom (`ir_a` ya existe en `mapa_zoom.gd`). **YA RESUELTO (66badf5: `test_mapa_zoom` prueba «Ver todo»).**
120. [S] Mini-mapa de Chile completo en la esquina cuando hay zoom. **DECISIÓN DEL DUEÑO: componente nuevo.**
121. [V] Acceso directo al continente (crítica 6). **YA RESUELTO (3df8838, issue #100: «Mundo» visible también en campaña).**
122. [S] Mostrar capitales de los países vecinos en `mapa_continente.gd`. **PENDIENTE: sin verificar en `mapa_continente.gd`.** **HECHO (12-dic-2026, §FB): 12 capitales en el mapa del continente.**
123. [S] Rutas de exportación (líneas punteadas a China, EE. UU., UE) en la vista Mundo. **DECISIÓN DEL DUEÑO: capa nueva en la vista Mundo (política exterior, otro agente).**
124. [S] Islas: Rapa Nui y Juan Fernández como recuadros (verificar si `data/geo` las incluye). **PENDIENTE: verificar `data/geo`; posible cambio de datos.** **HECHO (12-dic-2026, §FB): Rapa Nui y Juan Fernández en recuadros en Nación › Chile y en horizontal; en el mapa del teléfono no caben.**
125. [S] Territorio Chileno Antártico como recuadro (verificar los datos y la nota de reclamación). **DECISIÓN DEL DUEÑO: rótulo de la reclamación antártica.**
126. [S] Leyenda de colores de aprobación accesible desde el mapa (hoy `leyenda = false` en `cuerpo_dia.gd`). **DECISIÓN DEL DUEÑO: `leyenda = false` es a propósito (el riel ya muestra porcentaje y color, `cuerpo_dia.gd`).**
127. [S] Selector de capa: aprobación, obras, alcaldías, gobernadores. **DECISIÓN DEL DUEÑO: selector de capas nuevo.** **HECHO (29-dic-2026): botón de capas en el riel del mapa, `game/componentes/selector_capas.gd`.**
128. [S] Íconos de obra según el tipo (tren, hospital, escuela). **PENDIENTE: íconos nuevos por tipo de obra.** **HECHO (12-dic-2026, §FB): íconos de obra por tipo (tren, hospital, escuela…).**
129. [V] Barcos ya en `mapa_decor.gd`: agregar puertos reales (Valparaíso, San Antonio, Antofagasta, Iquique, Talcahuano). **HECHO (lista de bots, Bloque 1: puertos reales en `mapa_decor.gd`, con fuente; verificado el 8-dic-2026).**
130. [S] Nieve en la cordillera en invierno (junio–agosto). **PENDIENTE: decoración estacional en `mapa_decor.gd`, sin verificar.** **HECHO (12-dic-2026, §FB): nieve en la cordillera de junio a agosto.**
131. [S] Feriados: banderas el 18 de septiembre, luces en Navidad, fuegos el Año Nuevo en Valparaíso. **YA RESUELTO (3df8838, issue #112: `game/componentes/feriados.gd`).**
132. [S] Indicador de incendios forestales en verano (eventos reales existentes). **PENDIENTE: enlazar los eventos de incendio con el mapa.** **HECHO (12-dic-2026, §FB): llama en la región tras un evento de incendio en verano.**
133. [S] Animación de un bus eléctrico que llega (crítica 12). **DECISIÓN DEL DUEÑO: animación nueva (crítica 12).**
134. [S] Doble toque en una región = zoom + selección (verificar el comportamiento actual). **YA RESUELTO (66badf5: doble toque acerca y vuelve en `mapa_zoom.gd`; `test_mapa_zoom`).**
135. [S] Resaltar el borde de la región seleccionada con un trazo más grueso. **YA RESUELTO (verificado el 8-dic-2026: `MapaChile._pintar_base` traza la región elegida encima, en oro y 2,5 px).**
136. [S] Nombre de la región seleccionada siempre visible arriba. **YA RESUELTO (verificado el 8-dic-2026: el riel deja la región elegida siempre a la vista con borde dorado; al acercar, su nombre se rotula primero; en horizontal, la tarjeta de región la nombra).**
137. [S] Mostrar el gobernador regional (de las intermedias) en la ficha regional. **HECHO (8-dic-2026, lote 1: `AlcaldiasTexto.gobernador` muestra en la ficha de la región quién ganó la gobernación en las regionales de la partida, o si va a segunda vuelta; prueba en `tests/test_alcaldias_gira.gd`).**

## 6. Cartas y eventos

138. [S] Carta genérica «Gira presidencial» (crítica 10). **YA RESUELTO (006f8b8: carta `pol_gira_presidencial`).**
139. [S] Cartas de alcaldes (crítica 8): «Alcalde pide fondos», «Alcalde se suma a tu coalición». **YA RESUELTO (006f8b8: cartas `des_alcalde_fondos` y `des_alcalde_coalicion`).**
140. [S] Evento anual de Fiestas Patrias (18 y 19 de septiembre) con una opción de gasto. **YA RESUELTO (66badf5: eventos `evt_fiestas_patrias_a1` a `_a4`, con opciones de gasto).**
141. [S] Evento de Navidad: aguinaldo para el sector público. **HECHO (7-dic-2026, rama feat/eventos-mejoras: evt_navidad_a1..a4 (24 de diciembre de cada año) con tres opciones de aguinaldo; fuente Leyes 21.724 y 21.806, monto ilustrativo; tests/test_eventos_mejoras.gd).**
142. [S] Evento del Te Deum (ecuménico, 18 de septiembre). **YA RESUELTO (66badf5: el Te Deum va dentro del evento de Fiestas Patrias, opción «Celebración sobria»).**
143. [S] Evento de la Parada Militar (19 de septiembre). **YA RESUELTO (66badf5: la Parada Militar va dentro del evento de Fiestas Patrias).**
144. [S] Evento del Día del Trabajador (1 de mayo) con la CUT. **HECHO (7-dic-2026, rama feat/eventos-mejoras: evt_dia_trabajador_a1..a4 (1 de mayo) con la CUT; fuente Ley 19.973; tests/test_eventos_mejoras.gd).**
145. [S] Evento del Día de los Pueblos Indígenas (en torno al 20 de junio, solsticio de invierno). **HECHO (7-dic-2026, rama feat/eventos-mejoras: evt_pueblos_indigenas_a1..a4 (21 de junio, solsticio); fuente Ley 21.357; tests/test_eventos_mejoras.gd).**
146. [S] Evento de sequía en la zona central. **YA RESUELTO (66badf5: `evt_min_agricultura` y `evt_nat_sequia_larga`, más `evt_sequia_norte`).**
147. [S] Evento de llegada de buses eléctricos para Red Movilidad. **HECHO (7-dic-2026, rama feat/eventos-mejoras: evt_buses_electricos (aleatorio, flota ilustrativa; fuente DTPM rotulada ilustrativa); tests/test_eventos_mejoras.gd).**
148. [S] Revisar que cada carta tenga una línea educativa «Dato real» con su fuente (`data/fuentes.json`). **PENDIENTE: auditoría de 1.685 cartas reales y las curadas; exige cambios masivos en `data/` (tarea de datos aparte).**
149. [S] Filtrar las cartas «muertas» detectadas por `tests/analisis_cartas_muertas.gd`. **PENDIENTE: depurar cartas muertas cambia `data/cartas*.json` y el balance; correr `tests/analisis_cartas_muertas.gd` en el PR de datos.**
150. [S] Equilibrar el costo de las cartas de 3 PA con baja utilidad (usar `tools/informe_cartas.py`). **DECISIÓN DEL DUEÑO: reequilibrar costos de 3 movimientos es balance (`tools/informe_cartas.py` da la lista).** **HECHO (§DJ-4 de docs/DECISIONES.md: `informe_cartas.py --costo3`; 8 cartas bajan a costo 2 y 2 moderan su efecto).**
151. [S] Indicar en la carta si su efecto es nacional o regional (ícono). **HECHO (8b25e8c: la ficha ampliada dice «aprobación nacional» o «aprobación regional»).**
152. [S] Mostrar en la carta la etapa en que se puede jugar (campaña, gobierno, oposición). **PENDIENTE: las cartas no declaran etapa en los datos; la ventana vive en `disponibilidad` y el filtro de la mano en `sim/`, fuera del alcance.** **HECHO (13-dic-2026, §FB): la ficha dice en qué etapa se juega la carta (`FichaCarta.etapa`).**
153. [S] Ilustraciones faltantes: listar las cartas sin arte con `tools/cartas_arte.py`. **PENDIENTE: tarea de arte (Hito 1); la lista sale de `python3 tools/cartas_arte.py`.**
154. [S] Evitar que se repita la misma carta 2 semanas seguidas en la mano. **PENDIENTE: cambia el robo de la mano en `sim/` y las huellas de las pruebas de oro; no es un cambio pequeño.** **HECHO (13-dic-2026, §FB): una carta que sale de la mano al cerrar la semana no vuelve la semana siguiente si hay otras (`mano › semanas_sin_repetir`).**
155. [S] Mostrar en el evento cuántas semanas dura su efecto. **PENDIENTE: la duración no es un campo común de los eventos; requiere revisar el esquema de `pendientes`.** **HECHO (13-dic-2026, §FB): la hoja del evento dice cuántas semanas dura o tarda su efecto (`DuracionEfecto`).**
156. [S] Eventos con imagen de televisión (`escena_tv.gd`) para los más importantes. **YA RESUELTO (66badf5: `EscenaTV` en debates, entrevistas y franja; `overlays_dia.gd::evento`).**
157. [S] Agregar a la ficha de la carta la etiqueta «Proyecto real» para las cartas de `cartas_reales.json`. **HECHO (01e437c: la ficha ampliada rotula «proyecto real» las cartas `real_*`).**
158. [S] Agrupar en la mano las cartas por color de ministerio. **DECISIÓN DEL DUEÑO: cambia el orden de la mano de la maqueta.** **HECHO (7-dic-2026, dueño «5 si»: el abanico de la mano agrupa las cartas por color de ministerio; solo el dibujo, la mano y el azar no cambian; `ManoUI.lugares_agrupados`).**
159. [S] Descartar con deslizamiento hacia abajo (si el gesto no existe). **DECISIÓN DEL DUEÑO: un gesto nuevo de descarte cambia las reglas de la mano (§4 de CLAUDE.md).** **TAL VEZ A FUTURO (dueño, 7-dic-2026: «seis dejala en un tal vez a futuro»).**
160. [S] Deshacer la última jugada (solo antes de cerrar la semana, si el motor lo permite: [S]). **DECISIÓN DEL DUEÑO: deshacer una jugada choca con el guardado por eventos y el azar con semilla; mecánica nueva.** **DESCARTADO POR EL DUEÑO (7-dic-2026: «7 noup»).**
161. [S] Evento de terremoto con una opción de reconstrucción (realista para Chile). **YA RESUELTO (66badf5: `evt_terremoto`, `evt_ext_terremoto` y la cadena `evt_cad_reconstruccion`).**
162. [S] Evento del Censo (2024: resultados), carta de datos demográficos. **HECHO (7-dic-2026, rama feat/eventos-mejoras: evt_censo_2024 (día 56 del año 1; 18.480.432 personas censadas, fuente INE); tests/test_eventos_mejoras.gd).**
163. [S] Evento de la COP o cumbre APEC. **HECHO (9-dic-2026, rama feat/contenido-anos-2-4: una cumbre por año, APEC en el año 2, CELAC en el 3 y Mercosur en el 4, más la Asamblea General de la ONU cada septiembre; DECISIONES §EW).**
164. [S] Evento «Llega el litio a precio récord». **HECHO (9-dic-2026, rama feat/contenido-anos-2-4: `evt_eco_litio_record`, aleatorio y sin cifras; DECISIONES §EW).**

## 7. Economía y presupuesto

165. [V] Ley de Presupuestos anual (crítica 11) como evento fijo. **PENDIENTE: Ley de Presupuestos (V3, otro agente).**
166. [S] Mostrar el presupuesto total en millones de dólares con la etiqueta «ilustrativo». **PENDIENTE: presupuesto y Ley de Presupuestos (V3, otro agente).** **HECHO (12-dic-2026, §FB): gasto total en US$ (ilustrativo) en el panel de presupuesto.**
167. [S] Gráfico simple de gasto por ministerio (barras) en `panel_presupuesto.gd`. **PENDIENTE: `panel_presupuesto.gd` lo trabaja el agente de la Ley de Presupuestos.** **HECHO (12-dic-2026, §FB): barras de gasto por partida en el panel de presupuesto.**
168. [S] Precio del cobre en la cabecera económica (`informe_economico.gd`). **YA RESUELTO (66badf5: indicador `cobre` del informe económico, `data/leyes.json › economia`).**
169. [S] Regla de balance estructural como texto educativo. **PENDIENTE: texto educativo del informe; queda junto al trabajo fiscal de V3 (otro agente).** **HECHO (12-dic-2026, §FB): texto plegable sobre el balance estructural (Leyes 20.128 y 21.148).**
170. [S] Indicar la deuda pública (% PIB) como indicador de solo lectura. **PENDIENTE: indicador nuevo en `data/leyes.json › economia › indicadores` (PR de datos).** **HECHO (12-dic-2026, §FB): indicador de deuda pública (y 9 indicadores más).**
171. [S] Mostrar el IPC y el desempleo de la semana en el informe. **YA RESUELTO (66badf5: inflación y desempleo en el informe trimestral, §CL).**
172. [S] Explicar «Credibilidad fiscal» en una línea dentro del indicador. — **HECHO (bbaf2d6): tooltip y toque en el chip «Fiscal» (`Barras.EXPLICA_FISCAL`)**
173. [S] Advertir antes de asignar presupuesto extra si eso baja lo fiscal por debajo del umbral crítico. **PENDIENTE: advertencia en `panel_presupuesto.gd` (agente de presupuesto).** **HECHO (12-dic-2026, §FB): confirmación si el refuerzo deja la caja cerca del umbral crítico.**
174. [V] `motor_presupuesto.gd` devuelve mensajes con alternativa: mostrar siempre la alternativa en la UI (verificar que `panel_presupuesto.gd` la pinte). **YA RESUELTO (dd85d28: `panel_presupuesto.gd` pinta siempre la alternativa, #174).**
175. [S] Reajuste del sector público como evento anual (noviembre–diciembre). **YA RESUELTO (66badf5: `evt_opo_reajuste`; además el reajuste real llega por `eventos_reales.json`).**
176. [S] Salario mínimo como evento anual con votación. **HECHO (7-dic-2026, rama feat/eventos-mejoras: evt_salario_minimo_a1..a4 (22 de abril, votación de ley simple en la Cámara; fuente Ley 21.578, reajuste ilustrativo); tests/test_eventos_mejoras.gd).**
177. [S] Fondo de Estabilización (FEES) como «colchón» visible. **PENDIENTE: subsidios y fiscal (V3, otro agente).** **HECHO (12-dic-2026, §FB): FEES visible en la hoja de Hacienda; recibe lo que pasa de 100.**
178. [S] Mostrar las exportaciones por sector (cobre, fruta, celulosa, salmón). **PENDIENTE: exportaciones por sector exigen datos nuevos con fuente (acuerdos y TLC, otro agente).** **HECHO (13-dic-2026, §FB): desglose de exportaciones por sector en el informe económico (Banco Central, 2024; ilustrativo).**
179. [S] Unificar el formato de miles con punto y decimales con coma en todo el juego (`Tema.dec`, `Tema.pct`: auditar los usos directos de `%d`). — **HECHO (10e943d): `Tema.pct_frac`, `Tema.dec_signo`; porcentajes, decimales y miles a mano pasan por `Tema`**

## 8. Precisión cívica (Constitución, quórums, feriados legales)

180. [V] **Umbral presidencial**: `hemiciclo.umbral_victoria_presidencial = 52.0`. En Chile se gana en primera vuelta con **más del 50 %** de los votos válidamente emitidos (Art. 26 CPR). Si el 52 es un ajuste de dificultad, rotularlo así en la UI. **YA RESUELTO (3df8838, issue #104: `PantallaEleccion.nota_umbral` rotula el margen como dificultad; `tests/test_umbral_rotulado.gd`).**
181. [V] Quórum de **leyes interpretativas**: en `tipos_ley` figura 4/7 en ejercicio. Verificar contra el texto vigente de la CPR (la reforma de 2022, Ley 21.481, bajó la reforma constitucional a 4/7 y las LOC a mayoría absoluta; confirmar en BCN la cifra para las leyes interpretativas) **[S]**. **YA RESUELTO (3df8838, issue #105: 4/7 en ejercicio, verificado contra el Art. 66 vigente; `nota_verificacion` en `tipos_ley`, fuente `cpr_leychile_2026`).**
182. [V] Reforma constitucional en 4/7 en ejercicio: coincide con el texto vigente tras la Ley 21.481. **YA RESUELTO (verificado: Art. 127 en `data/bcn/normas.json`, Ley 21.481).**
183. [V] LOC con mayoría absoluta en ejercicio: coincide con la reforma de 2022. **YA RESUELTO (3df8838, issue #105: Art. 66 vigente, mayoría absoluta de los en ejercicio).**
184. [S] Control preventivo obligatorio del TC para las LOC: hoy se modela como un recurso probabilístico (`prob_recurso_tc`): para las LOC debería ser siempre. **YA RESUELTO (3df8838, issue #105: `motor_legal.gd` aplica el control preventivo obligatorio, Art. 93 N° 1).**
185. [S] Decretos supremos: aclarar que van a toma de razón de la Contraloría, no al TC en primer lugar. **HECHO (7-dic-2026, rama feat/eventos-mejoras: tipos_ley › decreto_supremo: puede_ir_tc=false, control_previo=contraloria y cita Art. 98 y 99; el riesgo del DFL habla de la toma de razón; tests/test_eventos_mejoras.gd).**
186. [S] Feriados legales en el calendario: 1 de enero, Viernes y Sábado Santo, 1 de mayo, 21 de mayo, 20 de junio (Pueblos Indígenas), 29 de junio, 16 de julio, 15 de agosto, 18 y 19 de septiembre, 12 de octubre, 31 de octubre, 1 de noviembre, 8 y 25 de diciembre. Verificar los traslados del año en una fuente oficial. **PENDIENTE: `feriados.gd` solo marca las fiestas de fecha fija del mapa; el calendario completo con traslados exige fuente oficial por año.**
187. [S] Cuenta Pública el 1 de junio (Art. 24). **YA RESUELTO (66badf5: `evt_cuenta_publica_a1` a `_a4`, día 82 = 1 de junio). Desde el 9-dic-2026 la de los años 2 a 4 trae decisión de tono (DECISIONES §EW).**
188. [S] Ley de Presupuestos: ingreso a más tardar 3 meses antes del 1 de diciembre de cada año (en la práctica, 30 de septiembre); si no se despacha en 60 días, rige el proyecto del Ejecutivo (Art. 67). **PENDIENTE: Ley de Presupuestos (V3, otro agente).**
189. [S] Mandato de 4 años sin reelección inmediata (Art. 25): mencionarlo en la pantalla de fin. **HECHO (df95cfb: la pantalla de fin cita el Art. 25; si el jugador aprobó su reforma de reelección, dice que es de la partida).**
190. [S] Las elecciones parlamentarias coinciden con la presidencial (noviembre de 2025): el Congreso del juego debería salir de esa elección (crítica 7). **DECISIÓN DEL DUEÑO: elegir el Congreso con la elección es una mecánica nueva.** **HECHO etapa 1 (rama feat/congreso-eleccion, 7-dic-2026): la 1ª vuelta elige 155 diputados y la mitad del Senado con D'Hondt por región (`sim/eleccion_parlamentaria.gd`); datos verificados contra BCN y Servel y redistribución 2029 aplicada (DECISIONES DL).** **HECHO etapa 2 (rama feat/congreso-pantalla, 7-dic-2026): resultado parlamentario en pantalla tras la 1ª vuelta y en la pestaña «Congreso» (DECISIONES DR); etapas 3 a 6 pendientes en `docs/DISENO_CONGRESO_ELECCION.md`.**
191. [S] Diputados 155 y senadores 50: coinciden con `hemiciclo` [V]. **YA RESUELTO (verificado: 155 y 50 en `hemiciclo`).**
192. [S] Gobernadores regionales: segunda vuelta si nadie llega al 40 % (Art. 111). Coincide con `motor_intermedias.gd` [V]. **YA RESUELTO (verificado: `motor_intermedias.gd`, 40 % y segunda vuelta 4 semanas después).**
193. [S] Municipales: los alcaldes se eligen por mayoría simple (sin segunda vuelta); verificar que el «premio a la mayoría» del motor no contradiga esto en el texto. **YA RESUELTO (verificado: las alcaldías se definen en la primera vuelta y la pantalla lo dice; el «premio» es solo el reparto del modelo).**
194. [S] Delegados presidenciales regionales: el Presidente los designa (dato útil para las giras). **PENDIENTE: el texto de las giras vive en las cartas (`data/`).**
195. [S] Ministerios: 25 en `gabinete.tamano` [V]: revisar que la lista corresponda a la estructura vigente de 2026. **YA RESUELTO (66badf5: 25 ministerios en `gabinete.tamano`, con Seguridad Pública).**
196. [S] Rotular todas las cifras ilustrativas con «(ilustrativo)» de forma consistente, como pide `CLAUDE.md`. **PENDIENTE: auditoría transversal de textos y datos.**
197. [S] Ficha «¿Sabías que…?» al final de cada ley aprobada, con el artículo constitucional (`articulo_constitucional` ya está en los datos [V]). — **HECHO (f50c45b): `OverlaysDia.sabias_que`, bajo las consecuencias cuando la ley se promulga**
198. [S] Revisar el uso de «Cámara de Diputadas y Diputados» (nombre oficial desde 2022) en `congreso.nombres.camara` [V: hoy dice «Cámara de Diputados»]. **DECISIÓN DEL DUEÑO: el texto vigente de la CPR (Art. 52, `data/bcn/normas.json`) todavía dice «Cámara de Diputados»; «Diputadas y Diputados» es el nombre que usa la corporación. Cambiarlo toca `data/leyes.json`.** **HECHO (7-dic-2026, dueño «1 Cámara de Diputadas y Diputados»: `congreso.nombres.camara` y la ficha de la Cámara en `data/instituciones.json`; las citas literales de la CPR y los registros históricos no cambian).**
199. [S] Cargo de «Ministra o Ministro del Interior» (desde 2025 existe el Ministerio de Seguridad Pública separado: verificar la lista). **YA RESUELTO (66badf5: `data/ministros.json` trae el Ministerio de Seguridad Pública).**
200. [S] Votación obligatoria desde 2022: mencionarla en la elección y en la participación. **HECHO (1a0b61f: la pantalla de elección dice que el voto es obligatorio, Art. 15 CPR).**

## 9. Audio

201. [V] Solo hay 3 pistas de música (campaña, gobierno, oposición): agregar una pista corta para la elección y otra para el fin. **HECHO (9-dic-2026, §ET): `musica_eleccion.ogg` y `musica_fin.ogg` con `tools/audio/generar_musica.py`; la música definitiva sigue en el Hito 1 (tarea humana).**
202. [V] Los efectos de sonido son `.wav`: están bien por la latencia, pero son pequeños; revisar que se importen como «ADPCM» para ahorrar memoria. **YA RESUELTO (los `.import` no se versionan y Godot 4.7 importa los `.wav` con `compress/mode=2`, Quite OK Audio, más liviano que PCM).**
203. [S] Deslizadores separados para música y efectos (ya existe el bus propio en `musica.gd` [V]). **PENDIENTE: en Windows ya existen (`AjustesEscritorio`); en Android exige tocar `pantalla_ajustes.gd` y la maqueta de Ajustes.** **HECHO (12-dic-2026, §FB): deslizadores de música y efectos también en Android.**
204. [S] Bus «SFX» propio para poder silenciar los efectos sin tocar Master. **HECHO (6e372b0: el bus de efectos existe en todas las plataformas).**
205. [V] La atenuación de -14 dB al perder el foco ya existe: confirmar que pause del todo en Android al ir a segundo plano (ahorro de batería). **YA RESUELTO (66badf5: `Musica.pausar` detiene la música en segundo plano; `tests/test_segundo_plano.gd`).**
206. [S] Sonido de pluma para la firma de ley. **HECHO (f26e4c9: `pluma.wav` sintetizado, suena al trazar la rúbrica).**
207. [S] Sonido de mazo para la votación del Congreso. **HECHO (891b78e: `mazo.wav` sintetizado, suena en la votación de cada cámara).**
208. [S] Cueca corta (sintetizada) para Fiestas Patrias. **PENDIENTE: la cueca pide composición; música definitiva en el Hito 1.** **HECHO (12-dic-2026, §FB): cueca sintetizada para Fiestas Patrias (`musica_fiestas.ogg`).**
209. [S] Variar el tono de `toque.wav` ±5 % para que no canse. **HECHO (eaec5c7: `toque` con tono aleatorio de 0,95 a 1,05, solo presentación).**
210. [S] Fundido cruzado de 1 s entre pistas al cambiar de etapa. **YA RESUELTO (66badf5: `Musica.FUNDIDO` = 1,5 s con dos reproductores).**
211. [S] Respetar el modo silencio del teléfono en el primer arranque (música apagada por defecto en Android). **DECISIÓN DEL DUEÑO: apagar la música por defecto cambia la primera impresión del juego.** **HECHO (7-dic-2026, dueño «2 si»: en Android la música parte apagada en el primer arranque; Windows sin cambio; `Ajustes.musica_por_defecto`).**

## 10. Accesibilidad

212. [S] Modo daltónico: el verde y coral de `mapa_vivo.gd` cuesta distinguirlos con deuteranopía; agregar un patrón o flecha ▲/▼. **YA RESUELTO (66badf5: «Colores para daltonismo» en Ajustes pasa la escala a azul-naranja Okabe-Ito, y el riel de regiones muestra flechas de subida y bajada).**
213. [S] Tamaño de texto ajustable (85 %, 100 %, 120 %) en Ajustes. **DECISIÓN DEL DUEÑO: hoy hay «Texto grande» (×1,15, 66badf5); pasar a tres tamaños (85/100/120 %) cambia el diseño de todas las pantallas y la maqueta.** **HECHO (7-dic-2026, decisión 11): Normal, Grande y Muy grande (×1; ×1,15; ×1,3) en Opciones; `docs/DECISIONES.md` «Accesibilidad: decisión 11».**
214. [S] Contraste: revisar `TEXTO_SUAVE` sobre `PANEL` (mínimo 4,5:1). **YA RESUELTO (66badf5: `TEXTO_SUAVE` #B9C9D8 sobre `PANEL` #16405F da 6,4:1).**
215. [V] Ya existe «Reducir movimiento» (`Movimiento.activo()`): aplicarlo también en `mapa_decor.gd` (ver bug 268). **YA RESUELTO (f55b5d5, ver Top 20 n.º 12).**
216. [S] Etiquetas `tooltip_text` o `accessibility_name` en los botones de solo ícono (`icono.gd`). **YA RESUELTO (66badf5: los botones de solo ícono llevan `tooltip_text`: transporte, mundo, cambio de carta, capital, barra de navegación).**
217. [S] Lectura con TalkBack: seguir `docs/ACCESIBILIDAD_LECTOR.md` y revisar lo pendiente. **PENDIENTE: requiere probar con TalkBack en un teléfono real (`docs/ACCESIBILIDAD_LECTOR.md`); tarea humana.**
218. [S] Evitar que la información dependa solo del color en el hemiciclo. **YA RESUELTO (verificado el 8-dic-2026: los dos hemiciclos, el del panel Congreso y el de la votación, llevan leyenda con texto y cifra por bloque: «Tu bancada 12», «A favor 80»…; el color nunca es el único dato).**
219. [S] Duración ajustable de los toasts. **HECHO (1e86267: «Avisos más largos» en Ajustes duplica la duración de los avisos, de 2,6 a 5,2 s; `tests/test_accesibilidad.gd`).**
220. [S] Opción para desactivar la vibración. **YA RESUELTO (66badf5: interruptor «Vibración» en Ajustes; `Feedback.vibrar` lo respeta).**
221. [S] Fuente legible para dislexia como opción (si la licencia lo permite). **DECISIÓN DEL DUEÑO: elegir la fuente (licencia OFL) y aceptar una tipografía fuera de Space Grotesk e Inter (CLAUDE.md §5).** **HECHO (7-dic-2026, decisión 11): «Letra para dislexia» con Atkinson Hyperlegible (OFL).**
222. [S] Zonas táctiles mínimas de 48×48 dp en el riel de regiones. **HECHO (76738df: los botones del riel de regiones pasan de 44 a 48 px de alto).**
223. [S] Texto alternativo en las fichas de cartas para lectores de pantalla. **PENDIENTE: depende de la revisión con TalkBack del n.º 217.**
224. [S] Pausar el juego al abrir el teclado o una notificación. **YA RESUELTO (66badf5: `main.gd` atenúa la música con `NOTIFICATION_APPLICATION_FOCUS_OUT` y detiene todo con `NOTIFICATION_APPLICATION_PAUSED`; el juego es por turnos).**
225. [S] Subtítulos para cualquier audio con voz futuro. **PENDIENTE: aún no hay audio con voz.**

## 11. Rendimiento Android

226. [V] `mapa_decor.gd::_process` redibuja cada 0,05 s aunque las animaciones estén apagadas: condicionar a `Movimiento.activo()`. **YA RESUELTO (f55b5d5, ver Top 20 n.º 12).**
227. [V] `mapa_chile.gd` ya limita el redibujo con `Movimiento.toca_redibujar`: reutilizar el mismo patrón en `particulas.gd` y `escena_tv.gd`. **YA RESUELTO (66badf5: `particulas.gd` y `escena_tv.gd` usan `Movimiento.toca_redibujar`).**
228. [S] Detener `_process` de los nodos ocultos (`set_process(false)` en `visibility_changed`). **PENDIENTE: cambio transversal en muchos componentes; medir antes con `tests/medir_cuadros.gd`.** **HECHO (13-dic-2026, §FB): los componentes ocultos dejan de procesar (`ProcesoVisible`).**
229. [S] Cachear los JSON leídos varias veces (`Datos.leer_json("res://data/vecinos.json")` se lee cada vez que se arma el panel Nación [V]). **YA RESUELTO (100448c: caché estática de `vecinos.json` en `PanelNacionCompleto`).**
230. [S] Cachear `sudamerica.json` igual (`panel_nacion_completo.gd`) [V]. **YA RESUELTO (100448c: caché estática de `sudamerica.json`).**
231. [S] Medir el tiempo de arranque y diferir la carga de `cartas_reales.json` hasta que se necesite. **PENDIENTE: `cartas_reales.json` se carga en `sim/datos.gd` y entra en la huella de datos; diferirlo toca el núcleo y las huellas de oro.**
232. [S] Limitar los FPS a 30 en los menús y a 60 en el mapa (`Engine.max_fps`). **PENDIENTE: requiere medir en el teléfono (`docs/MEDICION_TELEFONO.md`) y tocar `main.gd` (tope de líneas).** **HECHO (13-dic-2026, §FB): tope de 60 fps en el día y 30 en menús en el teléfono (`RitmoCuadros`).**
233. [S] Modo «ahorro de batería» que apague el mapa vivo. **DECISIÓN DEL DUEÑO: ya existen «Reducir movimiento» y «Animaciones»; apagar el mapa vivo choca con la regla del mapa de más de un tercio de pantalla.** **HECHO (7-dic-2026, decisión 11): «Ahorro de batería» (30 fps, bajo consumo, sin animaciones decorativas, mapa vivo a 10 Hz pero visible).**
234. [S] Comprimir texturas a ETC2 (ya está activo [V]) y revisar el tamaño del APK con `tools/auditar_apk.py`. **YA RESUELTO (ETC2 activo y `tools/auditar_apk.py` existe; la revisión se hace en cada exportación).**
235. [S] Dividir los JSON grandes de cartas por etapa. **PENDIENTE: dividir los JSON toca `data/` y la huella (fuera de este PR).**
236. [S] Evitar `queue_free` y la reconstrucción completa de paneles en cada `_abrir_panel` (`pantalla_dia.gd` libera y rehace todo) [V]: reutilizar el panel si no cambió el estado. **PENDIENTE: el cambio vive en `pantalla_dia.gd` (tope de 450 líneas), excluido de este PR.** **HECHO (13-dic-2026, §FB): el panel se reutiliza si nada cambió (`CachePanel`).**
237. [S] Pool de toasts en vez de crearlos cada vez. **YA RESUELTO (66badf5: `PantallaDia` crea un solo `Toast` y lo reutiliza; un aviso nuevo reemplaza al anterior).**
238. [S] Reducir los vértices de los contornos regionales en zoom bajo (LOD simple). **PENDIENTE: medir primero con `tests/medir_zoom.gd`.**
239. [S] Comprobar el uso de memoria en un teléfono de 3 GB (`docs/MEDICION_TELEFONO.md`). **PENDIENTE: medición en un teléfono real de 3 GB (tarea humana).**

## 12. Guardado y estabilidad

240. [V] `guardado_partida.gd::escribir` ignora el resultado de `DirAccess.copy_absolute` (respaldo): registrar si falla. **YA RESUELTO (3df8838, issue #109).**
241. [S] Verificar en Windows que `DirAccess.rename_absolute` sobre un archivo existente reemplace (en algunas plataformas falla si el destino existe); si falla, borrar el destino antes. **YA RESUELTO (3df8838, issue #109; ver Top 20 n.º 14).**
242. [S] Autoguardado al ir a segundo plano en Android (`NOTIFICATION_APPLICATION_PAUSED`). **YA RESUELTO (66badf5, ver Top 20 n.º 13).**
243. [S] Mostrar «Guardado» con un ícono discreto tras cada semana. **PENDIENTE: el aviso iría en `pantalla_dia.gd` o `main.gd` (topes de líneas), excluidos de este PR.** **HECHO (12-dic-2026, §FB): indicador «Guardado» al cerrar la semana.**
244. [S] Opción «Restaurar respaldo» en el menú si `guardado.json` está dañado (`guardado.bak` ya existe [V]). **PENDIENTE: la carga vive en `main.gd`; hoy `guardado.bak` se recupera solo (`tests/test_respaldo_guardado.gd`), falta la opción manual.** **HECHO (12-dic-2026, §FB): «Restaurar respaldo» en el menú si el guardado está dañado.**
245. [S] Varios espacios de guardado (3). **DECISIÓN DEL DUEÑO: varios espacios de guardado cambian el menú y el formato.**
246. [S] Exportar la partida a un archivo (para soporte técnico). **DECISIÓN DEL DUEÑO: en Windows ya se abre la carpeta de guardados desde Ajustes; en Android hay que elegir un mecanismo (compartir, permisos).**
247. [S] Comprobar que `instancia.lock` no quede huérfano tras un cierre forzado en Windows. **YA RESUELTO (66badf5: `AjustesEscritorio` ignora un `instancia.lock` cuyo proceso ya no existe).**
248. [S] Versión del formato en el guardado con un aviso claro si no es compatible (`docs/FORMATO_GUARDADO.md`). **YA RESUELTO (66badf5: un guardado de otra versión se descarta con el aviso «el guardado estaba dañado o es de otra versión del juego»).**
249. [S] Borrar `guardado.cache` al actualizar la versión. **YA RESUELTO (66badf5: `guardado.cache` se descarta si es vieja o está dañada; `tests/test_instantanea.gd`).**
250. [S] Prueba de «matar la app a mitad del guardado» en `tests/`. **YA RESUELTO (66badf5: `tests/test_guardado_seguro.gd` y `tests/test_respaldo_guardado.gd` cubren el `.tmp` a medias).**

## 13. Textos y ortografía

251. [S] Pasar `tools/validar_textos.py` también por las cadenas de `game/`. **YA RESUELTO (66badf5: `tests/test_textos.gd` recorre los textos que muestra la UI de `game/` y revisa tildes, tamaño y glifos).**
252. [S] Unificar «Región Metropolitana» y «RM» en las etiquetas. **PENDIENTE: revisión de textos en muchas pantallas; hay que decidir la forma por pantalla.**
253. [S] Revisar los nombres regionales con tilde: Ñuble, Biobío, Aysén, Tarapacá, Los Ríos, Valparaíso. **YA RESUELTO (no hay formas sin tilde en `game/`; `tools/validar_textos.py` y `tests/test_textos.gd` las vigilan).**
254. [S] Unificar las formas de tratamiento (tú en toda la UI). **YA RESUELTO (verificado: no queda «usted» ni imperativos de usted en `game/`).**
255. [S] Evitar mezclar «turno» y «semana» en la misma pantalla. **HECHO (11b63d1: «semana» en vez de «turno» en avisos de equipo, razones y tutorial).**
256. [S] Glosario de siglas (PA, TC, LOC, FEES, SECTRA) con texto educativo. **PENDIENTE: contenido educativo nuevo con fuente; tarea de contenido.** **HECHO (12-dic-2026, §FB): glosario de siglas (PA, TC, LOC, FEES, SECTRA…).**
257. [S] Revisar los textos largos de eventos que se cortan en pantallas de 390 px. **YA RESUELTO (66badf5: `tests/test_fichas_largas.gd` prueba cada carta y evento con letra ×1,15 y ×1,5).**
258. [V] `CLAUDE.md` tiene un error tipográfico («indepdata», por «independientes») — documento interno. **YA RESUELTO (la palabra ya no aparece en `CLAUDE.md`).**
259. [S] Plurales correctos en todos los contadores (ya existe el patrón `"obra" if n == 1` [V]; extenderlo). **HECHO (cd01c35: semanas y movimientos concuerdan en avisos de consecuencias, ficha ampliada, presupuestos, luna de miel y acciones rápidas).**
260. [S] Signos de apertura ¿¡ en todas las preguntas y exclamaciones. **YA RESUELTO (66badf5: no hay preguntas sin «¿» en las cadenas de `game/`).**
261. [S] Revisar comillas: usar «» en toda la UI de forma consistente. **YA RESUELTO en `game/` (sin comillas rectas ni inglesas); en `data/` solo quedan citas literales de títulos oficiales, que no se tocan.**

## 14. Bugs encontrados en el código

262. [V] **Región equivocada al aprobar propuestas** (`game/pantallas/pantalla_dia.gd::_aprobar` + `sim/motor_cartas.gd::aprobar_propuesta`): `_region` seleccionada pisa `prop.region` → Metro en otra región. — **YA RESUELTO (`MotorCartas.aprobar_propuesta` usa `prop.region`)**
263. [V] **Eventos encima del tutorial** (`game/pantallas/pantalla_dia.gd::_ready`): `_siguiente_evento()` se llama antes de crear el `Tutorial`. — **YA RESUELTO (`_siguiente_evento` espera con `Tutorial.abierto`)**
264. [V] **Partido nuevo con 6–22 senadores** (`data/ideologia.json › escanos`, `sim/generador_partido.gd::escanos_para`): poco realista. — **HECHO (0b44320): el motor ya daba 0 con `escanos_fijos`; faltaba la proyección de la pantalla de fundación**
265. [V] **Umbral presidencial en 52 %** (`data/leyes.json › hemiciclo.umbral_victoria_presidencial`): difiere de la regla de mayoría absoluta. — **YA RESUELTO (rotulado en `PantallaEleccion.nota_umbral`, issue #104)**
266. [V] **Respaldo de guardado sin comprobar** (`game/componentes/guardado_partida.gd::escribir`): `copy_absolute` sin revisar. — **YA RESUELTO (`GuardadoPartida._respaldar` revisa copy y rename)**
267. [V] El camino de la ley marca como «hecho» el paso 0 aunque `i == 0` todavía no se vota (`overlays_dia.gd::_camino`, `hecho := k < i or (k == i and i == 0)`): revisar que sea intencional. — **DESCARTADO: intencional; `_camino(…, 0, …)` solo se dibuja cuando la cámara de origen ya aprobó**
268. [V] `mapa_decor.gd::_process` ignora «Reducir movimiento» (redibuja a ~20 FPS). — **YA RESUELTO (`mapa_decor.gd::_process` vuelve si `Movimiento.intenso()` es falso)**
269. [V] Al cambiar de semana con un panel abierto, `_abrir_panel(_panel_actual)` reconstruye el panel antes de los eventos: puede mostrar datos de la semana nueva tras un evento que los cambia. Verificar el orden [S]. — **DESCARTADO: el panel se rehace con el estado de la semana nueva; las decisiones de evento solo cambian indicadores, que `_refrescar` repinta**
270. [V] El botón Mundo desaparece en campaña (`panel_nacion_completo.gd`): perder acceso al mapa exterior durante 8 semanas. — **YA RESUELTO (Mundo visible en campaña, issue #100)**
271. [S] `paneles_dia.gd` muestra «1 propuesta nueva» solo si la región es «metropolitana», aunque `prop_tren_valparaiso` es de Valparaíso [V]: debería filtrar por la región de la propuesta. — **HECHO (97ccc74)**
272. [S] Posibles condiciones de carrera al cerrar overlays con dos toques rápidos (doble llamada a `_siguiente_evento`). — **HECHO (84f485c)**
273. [S] Revisar la división por cero en `aprobar_propuesta` si `variante["costo_musd"]` = 0 (hoy no ocurre con los datos, pero falta la guarda). — **YA RESUELTO (guarda `costo_musd <= 0`)**
274. [S] `MotorObras.iniciar`: el id usa `obras_en_curso.size() + obras_terminadas.size()`; si se cancelan obras, se pueden repetir ids. Verificar. — **DESCARTADO: las obras no se cancelan; las terminadas pasan a `obras_terminadas`, así la suma solo crece y el id no se repite**

## 15. Herramientas y tests

275. [S] Test: aprobar una propuesta con otra región seleccionada mantiene la región de la propuesta (bug 262). — **YA RESUELTO (`tests/test_regresion_03dic.gd`)**
276. [S] Test: con el tutorial activo, la cola de eventos no se muestra (bug 263). — **YA RESUELTO (`tests/test_regresion_03dic.gd`)**
277. [S] Test: un partido «propio» parte con 0 escaños. — **YA RESUELTO (`tests/test_regresion_03dic.gd`)**
278. [S] Test de datos: cada propuesta de `data/propuestas.json` tiene `region`. — **YA RESUELTO (`tools/validate_data.py::validar_propuestas` exige región válida)**
279. [S] Test que valide los feriados contra una tabla de `data/`. — **DESCARTADO: los feriados viven en `game/componentes/feriados.gd` y ya tienen `tests/test_feriados_mapa.gd`; moverlos a `data/` cambia la huella**
280. [S] Agregar los tests nuevos a `tools/run_all_tests.sh`. — **YA RESUELTO (`run_all_tests.sh` corre todo `tests/test_*.gd`); pruebas nuevas de 271 y 272 en `tests/test_regresion_03dic.gd` (05e395c)**
281. [S] Validador de que ningún `_process` corra con `Movimiento` apagado (grep en `tools/check_limits.py`). — **DESCARTADO: lo cubre `tests/test_segundo_plano.gd` y `test_movimiento.gd` en ejecución; un grep estático daría falsos positivos**
282. [S] Captura automática de las pantallas nuevas en `tests/captura.gd` (regla de oro del proyecto). — **DESCARTADO: sin pantallas nuevas en este PR**
283. [S] Test de rendimiento: 208 semanas simuladas en menos de X segundos (ya existen bots: `docs/INFORME_BOTS.md`). — **YA RESUELTO (`tests/test_rendimiento.gd` y bots)**
284. [S] Script que liste las cartas sin fuente en `fuentes.json`. — **DESCARTADO: `validate_data.py` ya exige fuente válida en cada carta**
285. [S] Integración continua (CI) que corra `validate_data.py` y `validar_textos.py` antes de exportar el APK. — **YA RESUELTO (`.github/workflows/ci.yml` corre ambos validadores)**
286. [S] Informe de cobertura de pantallas (`docs/COBERTURA_GAME.md`) actualizado de forma automática. — **DESCARTADO: fuera de alcance de un PR de bugs**
287. [S] Semilla fija para reproducir partidas reportadas por los probadores (`registro_prueba.jsonl` [V]). — **DESCARTADO: fuera de alcance (requiere diseño de la pantalla de pausa)**
288. [S] Botón «Enviar informe» en la pausa que exporte el registro de prueba. — **DESCARTADO: fuera de alcance (pantalla/flujo nuevo)**

## 16. Presentación para el Fondo Audiovisual

289. [S] Video de 60 s grabado del juego: campaña → elección → firma de una ley → mapa vivo con Fiestas Patrias. **PENDIENTE: borrador en `docs/fondo/video_fondo_borrador.mp4` (3df8838); el corte final necesita el arte definitivo (Hito 1, tarea humana).**
290. [S] Tres capturas clave: mapa de Chile, hemiciclo votando, mapa de transporte público. **YA RESUELTO (3df8838: `docs/fondo/capturas/`).**
291. [S] Una página con los objetivos de educación cívica y su vínculo con el currículo de Formación Ciudadana (3.° y 4.° medio). **YA RESUELTO (3df8838: `docs/fondo/MATERIALES.md` §1).**
292. [S] Tabla de fuentes oficiales usadas (BCN, Servel, DIPRES, EFE, Metro) a partir de `data/fuentes.json`. **YA RESUELTO (3df8838: `docs/fondo/FUENTES_OFICIALES.md`).**
293. [S] Métricas de la prueba cerrada (sesiones, duración media de ~20 min) desde `docs/PRUEBA_CERRADA_INFORMES.md`. **DECISIÓN DEL DUEÑO: las métricas reales salen de la prueba cerrada con personas (`docs/PRUEBA_CERRADA_INFORMES.md`).**
294. [S] Plan de accesibilidad y regionalidad (las 16 regiones representadas). **YA RESUELTO (3df8838: `docs/fondo/MATERIALES.md` §3).**
295. [S] Carta de apoyo de un docente o liceo que lo haya probado. **DECISIÓN DEL DUEÑO: la carta la firma un docente; el modelo está en `docs/fondo/MATERIALES.md` §8.**
296. [S] Presupuesto desglosado de la Beta (arte, audio, pruebas). **DECISIÓN DEL DUEÑO: las cifras las fija el dueño; la estructura está en `MATERIALES.md` §4.**
297. [S] Cronograma de la Beta en 3 hitos. **YA RESUELTO (3df8838: `MATERIALES.md` §5, tres hitos).**
298. [S] Declaración de neutralidad política y de uso de alias satíricos (`docs/COMPLIANCE_CHILE_ONU.md`). **YA RESUELTO (3df8838: `MATERIALES.md` §6).**
299. [S] Ficha técnica: Godot 4, Android y Windows, sin conexión, sin anuncios intrusivos. **YA RESUELTO (3df8838: `MATERIALES.md` §7).**
300. [S] Kit de prensa corto (logo `icon.svg`, 3 capturas, 2 párrafos). **YA RESUELTO (3df8838: `MATERIALES.md` §9).**

---

## Top 20 para la Beta (en orden de prioridad)

1. Bug de región en propuestas: Metro tagueado en la RM (#3, #262). **YA RESUELTO (23aec98: `aprobar_propuesta` usa la región de la propuesta).**
2. Eventos encima del tutorial (#4, #71, #263). **YA RESUELTO (23aec98: los eventos esperan a `Tutorial.cerrado`).**
3. Partido nuevo con 0 parlamentarios (#7, #264). **YA RESUELTO (eec63b7: `afiliacion › escanos_fijos` = 0 para propio e independiente).**
4. Acceso directo a «Transporte público» (#1, #13). **YA RESUELTO (3df8838, issue #99: botón «BotonTransporte» en el mapa).**
5. Acceso directo a Mundo/Continente y no ocultarlo en campaña (#6, #270). **YA RESUELTO (3df8838, issue #100: «Mundo» visible también en campaña).**
6. Firma presidencial animada al aprobar una ley (#5, #45). **YA RESUELTO (3df8838: `game/componentes/firma_ley.gd`; veto en 0033354).**
7. Ley de Presupuestos anual como evento fijo (#11, #165). **YA RESUELTO (02e20d9: `sim/motor_ley_presupuestos.gd`).**
8. Zoom del mapa a 8x (#9, #114). **YA RESUELTO (a17636c: `mapa_zoom.gd › MAX` = 8).**
9. Umbral presidencial >50 % o rotulado como dificultad (#180, #265). **YA RESUELTO (3df8838, issue #104: rotulado como margen de dificultad en `PantallaEleccion.nota_umbral`).**
10. Verificar el quórum de leyes interpretativas y el control obligatorio del TC (#181, #184). **YA RESUELTO (3df8838, issue #105: quórum contrastado con el Art. 66 y `control_preventivo_tc` obligatorio).**
11. Botón atrás de Android que cierre overlays (#16). **YA RESUELTO (66badf5: `Main.atras` con `NOTIFICATION_WM_GO_BACK_REQUEST`).**
12. «Reducir movimiento» en `mapa_decor.gd` (#226, #268). **YA RESUELTO (f55b5d5: `mapa_decor.gd` sin `_process` si no hay `Movimiento.intenso()`).**
13. Autoguardado al ir a segundo plano (#242). **YA RESUELTO (66badf5: guarda en `NOTIFICATION_APPLICATION_PAUSED`).**
14. Comprobar el respaldo y el rename del guardado en Windows (#240, #241). **YA RESUELTO (3df8838, issue #109: errores registrados y recuperación del .tmp en Windows).**
15. Carta «Gira presidencial» (#10, #138). **YA RESUELTO (006f8b8: carta `pol_gira_presidencial`).**
16. Alcaldías visibles en la ficha regional y 2 cartas de alcaldes (#8, #139). **YA RESUELTO (006f8b8: alcaldías en la ficha regional y cartas `des_alcalde_fondos` y `des_alcalde_coalicion`).**
17. Feriados y Fiestas Patrias en el mapa vivo (#12, #131, #140). **YA RESUELTO (3df8838, issue #112: `game/componentes/feriados.gd`).**
18. Trenes EFE y Merval en la vista de transporte (#2). **YA RESUELTO (3df8838, issue #113: `PantallaTrenes` y `data/trenes_efe.json`).**
19. Tests de regresión para los 3 primeros bugs (#275–#277). **YA RESUELTO (3df8838, issue #114: `tests/test_regresion_03dic.gd`).**
20. Video de 60 s y capturas para el Fondo Audiovisual (#289, #290). **PENDIENTE: el borrador del video y las capturas existen (84c11ca, `docs/fondo/`); el corte final necesita el arte definitivo (Hito 1, tarea humana).**
