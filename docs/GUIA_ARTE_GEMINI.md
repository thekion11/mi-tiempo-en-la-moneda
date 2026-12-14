# Guía de arte para Gemini (8-dic-2026)

Pedido del dueño (8-dic-2026): «las ilustraciones y arte la puedo hacer con gemini» (`docs/DECISIONES.md` §DW). Amplía `docs/ARTE_PROMPTS.md` (bloque de estilo de las ilustraciones de cartas, 24-nov-2026), que sigue valiendo.

## 0. Reglas que no se negocian
- **Todo es ficticio.** Nada de políticos reales reconocibles, ni rostros parecidos a personas reales, ni logotipos, escudos, banderas de partidos o marcas reales (Codelco, ENAP, Metro, canales de TV…). La bandera de Chile solo como forma simple, sin detalle oficial, y mejor evitarla. Si sale algo así: «regenera sin rostros reconocibles, sin logos y sin texto».
- **Sin texto dentro de la imagen** (el juego pone los textos; además Gemini escribe mal).
- **Paleta congelada (CLAUDE.md §5):** océano `#0B2236`, panel `#16405F`, oro `#F2C14E`, rojo `#C23B2E` (solo un acento), crema `#FBF7EC`. Celeste `#5BC0EB` **solo** para lo de tecnología. Nada de verdes o morados dominantes (la escala de aprobación `#4CC38A`–`#E8705A` es de la interfaz, no del arte).
- **Estilo único:** ilustración editorial plana en vector, formas geométricas simples, sin degradados complejos ni texturas fotográficas, sin marco, una sola escena.
- Antes de publicar en la tienda: confirmar la licencia de uso comercial de imágenes de Gemini (pendiente ya anotado en `docs/ARTE_PROMPTS.md`).
- Entrega: subir a Drive «banda presidencial › arte» con el **nombre de archivo exacto** de las tablas; Claude recorta, revisa paleta y contraste, y abre el PR. Máximo 10 MB por imagen.

**Bloque de estilo** (pegar siempre primero en cada conversación de Gemini):
```
Ilustración editorial plana en vector, estilo infografía de prensa moderna, formas geométricas simples, sin degradados complejos, sin texturas fotográficas. Paleta cerrada: azul océano profundo #0B2236 (fondo), azul panel #16405F (planos secundarios), dorado #F2C14E (acento principal), rojo #C23B2E (un detalle pequeño), crema #FBF7EC (luces y siluetas). Sujeto central grande y legible a tamaño pequeño, borde seguro del 8 %. SIN texto, SIN letras, SIN números, SIN logotipos, SIN banderas reales, SIN personas reales ni rostros reconocibles. Una sola escena, sin collage, sin marco.
```

## 1. Lista priorizada
| Prio | Pieza | Cant. | Tamaño final (px) | Formato | Carpeta del repo | ¿Necesita código? |
|---|---|---|---|---|---|---|
| 1 | Gráfico destacado de Play (portada de la ficha) | 1 | 1024 × 500 | PNG o JPG 24 bits, **sin transparencia** | `docs/tienda/feature_1024x500.png` | No |
| 2 | Ícono de tienda (rediseño opcional; ya existe uno) | 1 | 512 × 512 | PNG 32 bits | `game/arte/marca/icono_512.png` (+ `icono_fg_432.png` frente transparente y `icono_bg_432.png` fondo, ícono adaptable) | No |
| 3 | Fondo para las capturas de tienda | 1 | 1080 × 1920 | PNG sin transparencia | `docs/tienda/fondo_capturas.png` | No |
| 4 | Retratos ficticios de ministros y personajes | 12 iniciales | 512 × 512 (se muestra en círculo) | PNG con fondo `#16405F` liso | `game/arte/retratos/<id>.png` | No (§DX: si la imagen existe se usa; si no, el dibujo por código) |
| 5 | Arte de cartas: reemplazo o mejora por categoría | 38 existentes | 1280 × 1024 (el juego usa 640 × 512) | JPG calidad 85 | `game/arte/cartas/<categoria>.jpg` | No (mismo nombre reemplaza) |
| 6 | Fondos de eventos por tipo | 8 | 1080 × 1440 (3:4) | JPG calidad 85 | `game/arte/eventos/<familia>.jpg` | No (§DX: si la imagen existe se usa; si no, el fondo de siempre) |
| 7 | Pantalla de carga (splash; ya existe) | 1 | 1080 × 1920 | PNG | `game/arte/marca/splash.png` | No |

**Ya hechas por Claude (14-dic-2026, vector propio, equivalente a CC0):** los 13 fondos de eventos que faltaban (pieza 6: `politica`, `ministerio`, `institucion`, `externo`, `economia`, `cadena`, `naturaleza`, `vecino`, `medios`, `comision`, `oposicion`, `memoria`, `partido`; `social` ya era del dueño) y los fondos de pantalla `cambio_mando` (1080 × 1640), `fin_mandato` y `derrota` (1440 × 1060, la proporción con que los dibuja `Tema.fondo_hero`). Dibujadas a mano como SVG en código, sin IA de imágenes; fuentes y generador en `tools/arte/` (`tools/arte/svg/README.md`), revisión de paleta y peso con `tools/arte/revisar_paleta.py`. Si Gemini entrega una versión mejor, basta reemplazar el JPG con el mismo nombre. Ronda 4 (14-dic-2026): seis fondos insignia compartidos (`acusacion`, `interpelacion`, `terremoto`, `incendio`, `cuenta_publica`, `eleccion`), segunda versión de `naturaleza`, `economia`, `externo`, `vecino` y `comision`, y más profundidad (capas, viñeta, luz de contorno) en el resto; en escritorio la franja se recorta alrededor del sujeto (`ArtePropio.FOCO`). Ocho cartas del plan del dueño tienen ilustración propia en `cartas_id/` (`plan_refinacion_cobre`, `plan_litio_baterias`, `plan_hidrogeno_enap`, `plan_desaladoras`, `plan_carretera_hidrica`, `plan_exportar_agua`, `plan_empresa_ia`, `plan_fondo_soberano`; 640 × 512, `tools/arte/cartas_plan.py`). No se hizo `cartas/tecnologia.jpg`: ninguna carta usa hoy esa categoría ni ese arte.

**Capturas de tienda:** Google Play exige capturas reales del juego (2 a 8, teléfono 9:16, mínimo 1080 × 1920). Se sacan del juego con `tests/captura_comparar.gd` o desde el teléfono; Gemini solo hace el **fondo** (pieza 3) y Claude compone encima la captura y un titular corto (textos de `docs/FICHA_TIENDA.md`). No inventar pantallas que el juego no tiene.

## 2. Prompts por tipo (pegar después del bloque de estilo)

### 2.1 Gráfico destacado (1024 × 500)
```
Formato panorámico 2:1 (1024×500). Vista de La Moneda estilizada como edificio neoclásico genérico (sin escudo ni bandera), al anochecer, sobre fondo océano #0B2236; a la izquierda una mano sostiene un abanico de cinco cartas doradas boca abajo; banda presidencial genérica en rojo y dorado cruzando la escena. Deja el tercio derecho más limpio para un título que se agregará después.
```

### 2.2 Ícono (512 × 512)
```
Ícono cuadrado 1:1 para tienda de apps, legible a 48 px. Una banda presidencial genérica dorada #F2C14E cruzada en diagonal sobre un círculo océano #0B2236, con una estrella crema #FBF7EC. Sin texto, sin bordes finos, sin sombras complejas. Para el ícono adaptable: entregar también la banda sola sobre fondo transparente, centrada en el 66 % interior.
```

### 2.3 Fondo de capturas (1080 × 1920)
```
Vertical 9:16. Fondo abstracto: mapa estilizado de Chile alargado en azul panel #16405F sobre océano #0B2236, líneas finas doradas como rutas, mucho espacio vacío al centro para colocar una captura de teléfono. Sin texto.
```

### 2.4 Retratos ficticios (512 × 512)
Personajes **inventados** (no se parecen a ningún ministro real): uno por rol, variar edad, género y rasgos.
```
Retrato de busto 1:1, persona chilena ficticia de [edad] años, [mujer/hombre], [rasgo: canas, lentes, barba corta, pelo rizado…], traje formal [color], expresión [seria/amable/cansada]. Mismo estilo plano vectorial con sombras en bloque, fondo liso #16405F, luz cálida dorada desde la izquierda. No debe parecerse a ninguna persona real ni a políticos conocidos.
```
Lista inicial: `ministra_interior`, `ministro_hacienda`, `ministra_salud`, `ministro_educacion`, `ministra_obras`, `ministro_trabajo`, `asesora_comunicacion`, `asesor_economico`, `vocera`, `presidente_jugador_a`, `presidenta_jugadora_b`, `periodista`.

### 2.5 Arte de cartas (1280 × 1024, 5:4)
Usar la escena de cada categoría de `docs/ARTE_PROMPTS.md` (tablas A y B). Prioridad por cantidad de cartas: `seguridad_justicia`, `obras_vial`, `politica_reforma`, `salud_hospitales`, `trabajo`, `social_familia`, `medioambiente_agua`. Plantilla:
```
Horizontal 5:4. [Escena de la categoría]. Sujeto central grande; el tercio inferior más oscuro porque el título de la carta va encima.
```
Tecnología (cartas permanentes con borde celeste, §DI): mismo estilo pero el acento es celeste `#5BC0EB` en vez de dorado; archivo `tecnologia.jpg`.

### 2.6 Fondos de eventos (1080 × 1440, 3:4)
Familias (las de `data/eventos.json › familia`, que es como el juego busca el archivo): `politica`, `ministerio`, `social`, `externo`, `cadena`, `economia`, `institucion`, `naturaleza`, `vecino`, `medios`, `comision`, `oposicion`, `memoria`, `partido`. Prioridad por cantidad de eventos: `politica`, `ministerio`, `social`, `externo`, `cadena`, `economia`, `institucion`, `naturaleza`.
```
Vertical 3:4. [Escena: p. ej. «multitud de siluetas anónimas con pancartas sin texto frente a un edificio público, humo leve»]. Composición con el sujeto en la mitad superior; la mitad inferior casi lisa en océano #0B2236 porque ahí va el texto del evento. Atmósfera [tensa/esperanzadora], sin rostros.
```

## 2.7 Dónde dejar las imágenes (el juego las toma solas, §DX)
El juego busca estas rutas; si el archivo existe lo muestra, y si no, sigue con el diseño actual. No hay que tocar código: basta copiar el archivo con el nombre exacto y abrir el proyecto en Godot (lo importa solo). Formatos: `.png`, `.jpg` o `.webp` (se prueba en ese orden). Las imágenes se cargan solo cuando se dibujan por primera vez (`game/componentes/arte_propio.gd`).

| Qué | Ruta | Nombre del archivo | Si falta |
|---|---|---|---|
| Arte de una carta concreta | `game/arte/cartas_id/` | `<id de la carta>` de `data/cartas.json` (p. ej. `viv_acelerar.jpg`) | arte de su categoría (`game/arte/cartas/<categoria>.jpg`) |
| Arte de una categoría de cartas | `game/arte/cartas/` | `<categoria>.jpg` (reemplaza el actual) | — |
| Fondo de un evento concreto | `game/arte/eventos/` | `<id del evento>` de `data/eventos.json` | el de su familia |
| Fondo de un evento insignia (compartido) | `game/arte/eventos/` | `acusacion`, `interpelacion`, `terremoto`, `incendio`, `cuenta_publica`, `eleccion` (lo usan los eventos cuyo id contiene esa palabra; `eleccion`: los `evt_elecciones_*`; lista en `ArtePropio.TEMAS`) | el de su familia |
| Fondo de una familia de eventos | `game/arte/eventos/` | `<familia>` (lista en §2.6) | fondo radial de siempre |
| Retrato de un ministro o candidato | `game/arte/retratos/` | `<id>` de `data/ministros.json` (los presentadores de TV: `tv_<id>`) | busto dibujado por código |
| Fondo de pantalla | `game/arte/pantallas/` | `menu`, `cambio_mando`, `fin_mandato`, `derrota` | portada o arte de categoría actual |

La lista de §2.4 (`ministra_interior`, …) sirve para encargar los personajes; al integrarlos se guardan con el `id` del ministro de `data/ministros.json`. El peso cuenta para el APK (< 150 MB): cartas < 120 KB, eventos y pantallas < 250 KB, retratos < 60 KB.

## 3. Revisión antes de integrar (la hace Claude)
1. Recorte al tamaño exacto y peso (cartas < 120 KB, eventos < 250 KB): el APK debe seguir bajo 150 MB.
2. Paleta: ningún color dominante fuera de la paleta; contraste del texto encima ≥ 4,5:1 (`tests/test_paleta.gd`, `tests/test_claridad.gd`).
3. Sin texto, logos ni rostros reconocibles (revisión a ojo, dos personas).
4. Registrar en `docs/LICENCIAS.md` el origen («generado con Gemini, fecha, prompt»).
