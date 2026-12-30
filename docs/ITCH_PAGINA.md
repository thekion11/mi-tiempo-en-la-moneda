# Página de itch.io: «Mis Años en La Moneda» (texto listo para pegar)

Se crea a mano en https://itch.io/game/new: la API de itch.io no permite crear ni editar la página (texto, etiquetas, imágenes). Lo que sí se hace desde aquí es subir y actualizar las descargas con butler.

## Campos
- **Title:** Mis Años en La Moneda
- **Project URL:** `mi-tiempo-en-la-moneda` → `https://thekion11.itch.io/mi-tiempo-en-la-moneda`
- **Short description / tagline:** Gobierna Chile cuatro años, una semana por turno. Simulador político satírico.
- **Classification:** Games · **Kind of project:** Downloadable
- **Release status:** In development (beta)
- **Pricing:** No payments (gratis). Donaciones opcionales: apagadas.
- **Genre:** Strategy · **Tags:** political, simulation, turn-based, card-game, satire, chile, strategy, singleplayer, spanish
- **Languages:** Spanish · **Inputs:** Mouse, Touchscreen · **Accessibility:** Configurable controls, Subtitles (texto grande y letra para dislexia)
- **Platforms:** Windows, Android
- **Comments:** activados (ahí se reportan los fallos).
- **Visibility:** primero «Draft» para revisar; luego «Public».

## Descargas (las sube butler)
| Canal de butler | Archivo | Rótulo en la página |
|---|---|---|
| `windows-installer` | `Mi-Tiempo-en-La-Moneda-Setup-<versión>.exe` | Windows: instalador (recomendado; crea acceso en el menú Inicio) |
| `windows-portable` | `Mi-Tiempo-en-La-Moneda-<versión>-portable.zip` | Windows: portable (sin instalar) |
| `android` | `mi-tiempo-en-la-moneda.apk` | Android: APK |

Comandos (con `BUTLER_API_KEY` en los Network secrets del entorno; nunca en el repositorio ni en el chat):
```
butler push Mi-Tiempo-en-La-Moneda-Setup-0.11.0.exe thekion11/mi-tiempo-en-la-moneda:windows-installer --userversion 0.11.0
butler push Mi-Tiempo-en-La-Moneda-0.11.0-portable.zip thekion11/mi-tiempo-en-la-moneda:windows-portable --userversion 0.11.0
butler push mi-tiempo-en-la-moneda.apk thekion11/mi-tiempo-en-la-moneda:android --userversion 0.11.0
```

## Descripción (pegar en «Description»)

**Mis Años en La Moneda** es un simulador político por turnos donde eres Presidente de Chile durante un mandato completo, una semana por turno.

**Qué haces**
- Juegas cartas de políticas públicas sobre un mapa de las 16 regiones y ves cómo cambia la aprobación región por región.
- Negocias proyectos de ley en la Cámara y el Senado, voto a voto, con quórum y Tribunal Constitucional.
- Cuadras el presupuesto: impuestos, gasto y la Ley de Presupuestos de cada año.
- Planificas y construyes nuevas líneas del Metro de Santiago.
- Vives cada año del mandato: la Cuenta Pública, Fiestas Patrias y el Te Deum, la Asamblea General de la ONU, cumbres, desastres y protestas.
- Nombras y delegas en tu gabinete, y sobrevives cuatro años de sátira.

**Antes de jugar**
- Solo en español (por ahora).
- Es una obra de ficción satírica: los políticos reales aparecen solo con alias de parodia, los demás personajes son ficticios y las cifras son ilustrativas.
- Funciona sin conexión. No pide cuenta ni permisos especiales.
- Beta gratuita: busco **cazadores de fallos** (cierres, pantallas rotas, números sin sentido). Repórtalos en los comentarios de esta página.

**Windows:** el instalador puede mostrar un aviso de SmartScreen porque el ejecutable aún no tiene firma de código: «Más información» → «Ejecutar de todas formas».
**Android:** descarga el APK y permite instalar desde esta fuente cuando el sistema lo pida.

Hecho por The Kion. © Todos los derechos reservados.

## Imágenes
- **Cover (630×500):** a partir de la captura del menú.
- **Capturas:** menú, mapa y cartas, votación en el Congreso, elección, Metro, Hacienda, y menú y votación en Windows (horizontal).
- **Video:** gameplay de 40 s (YouTube o similar; itch.io acepta un enlace de video, no un archivo).

## Post de Reddit (r/playmygame)
Texto aprobado por el dueño en el chat del 9-dic-2026, con el nombre ajustado a «Mis Años en La Moneda» y los enlaces de itch.io. Se publica solo con su OK.
