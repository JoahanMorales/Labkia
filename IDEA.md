# IDEA · Labkia

> Producto, no hackathon: prototipo de app para iOS, dos personas (Joahan y Cristopher), 5 semanas hasta el primer tester.
> Etiquetas: **[Decidido]** · **[Recomendado]** · **[Por validar]**.
> §4 → tareas verticales · §6 → contrato · §7 → spikes · §8 → aceptación · §11 → estructura y Paths · §12 → cómo adaptar el kit a iOS.
> Todo número citable sale de §10 con su fuente. Los valores numéricos del detector son puntos de partida, no medidas.

## 0. Nombre y marca (fijos en T0)
- Nombre: Labkia (provisional) · repo: `labkia-ios` · lema: Te sopla lo que sigue cuando te trabas.
- El nombre definitivo se decide antes de cobrar, con dominio y marca revisados. Renombrar después de la semana 3 necesita un `uak decision` humano.
- Look: referencias de producto, Granola (granola.ai) y Wispr Flow (wisprflow.ai): sobrios, cálidos, poca interfaz. Color de marca: **azul pastel** (preferencia de Joahan, 2026-11-29). Motivo: **viento y aire** (corrientes, ráfagas suaves, nubes), que conecta con el lema: la app *te sopla* lo que sigue. Las tres direcciones del design lock exploran variantes de esto; la dirección final se elige viendo capturas.
- Calidad desde el inicio **[Decidido]**: la app se construye como si mañana se subiera a la App Store. Guía en `docs/ios/GUIDE.md` (skills instaladas, buenas prácticas de Swift y SwiftUI, lista de revisión de la App Store).
- Pedido: Ensaya tu próxima exposición con Labkia en TestFlight.

## 1. Una línea
Para **estudiantes y emprendedores en México**, que **se quedan en blanco al exponer o dar un pitch**, **Labkia** les permite **ensayar en voz alta y oír en el audífono solo la pista que necesitan, justo cuando se traban**, a diferencia de **leer un teleprompter o memorizar con tarjetas**.
Ventaja frente a otros: los teleprompters siguen la voz pero obligan a leer; las apps de actores dan el pie de diálogos, no detectan la duda en un monólogo; el único teleprompter de audio que encontré no escucha. Labkia sigue tu propio texto, decide cuándo hablar y dice lo mínimo. Funciona con cualquier audífono, sin hardware propio.

## 2. Usuarios
| Persona | Momento | Necesidad | Paso del flujo |
|---|---|---|---|
| Estudiante de prepa o universidad | Tres días antes de una exposición o examen oral | Aprenderse el contenido sin leerlo y saber qué partes le fallan | 1 a 6 |
| Emprendedor o profesionista | La semana previa a un pitch o presentación | Ensayar solo, caminando, sin mirar pantalla | 2 a 5 |
| Persona que memoriza textos largos (actor, abogado, opositor) | Práctica diaria | Recibir cada vez menos ayuda hasta no necesitarla | 3 a 6 |
| Joahan y Cristopher, quienes construyen | Todos los días del prototipo | Ensayar su propio pitch con la app para encontrar lo que estorba | 1 a 6 |

## 3. Caso de demostración
El pitch de Labkia, de unos 3 minutos y 20 oraciones, guardado en `Fixtures/scripts/pitch-labkia.txt`. Va junto con una línea de tiempo grabada, `Fixtures/timelines/pitch-labkia-dos-trabas.json`, donde el orador se traba dos veces: a mitad de la oración 7 (silencio de 1.4 s) y en la transición a la sección de precios (silencio de 2.6 s), y hace una pausa natural de 1.2 s al final de la oración 3 que no debe disparar pista. Las palabras reconocidas llegan con el retraso realista del reconocimiento (0.3 a 0.9 s), para que la prueba no sea más fácil que la vida real.

Por qué este caso: recorre todo el flujo, tiene resultado conocido (dos pistas, cero pistas de sobra) y deja probar el núcleo sin micrófono, sin simulador y sin red. Es la prueba de aceptación del prototipo y la base del modo demostración.

## 4. Flujo de la demo (6 pasos, menos de 3 minutos; cada paso = una tarea vertical)
| # | Usuario hace | Ve en pantalla | API | Prio |
|---|---|---|---|---|
| 1 | Pega su guion, pone la fecha de su presentación (opcional) y toca Guardar | El texto partido en oraciones numeradas y el aviso "Pistas listas" | `ScriptSegmenter.segment` + `CueBuilder.build` | P0 |
| 2 | Toca Ensayar y empieza a hablar | La oración actual resaltada, que avanza al ritmo de su voz | `ScriptAligner.advance` | P0 |
| 3 | Se queda callado a media idea, o se atora en "eeeh…" | **Wow:** oye en el audífono las dos palabras que siguen y la pantalla marca "Pista corta" | `DoubtDetector.decide` + `CuePlayer.play` | P0 |
| 4 | Sigue trabado | Oye más palabras ("Pista media") y, si sigue, el resto de la oración ("Pista larga") | `CueLadder.next` | P0 |
| 5 | Toca Terminar | Resumen: el guion coloreado (dominada, casi, se traba), **las 3 palabras donde más se trabó** y, por cada pista, "¿la necesitabas?" | `SessionSummary.build` + `SessionRecorder.label` | P0 |
| 6 | Toca Calentamiento del día | Una sesión corta solo con sus puntos débiles, en orden de gravedad; en esos puntos la app le sopla antes ("Pista anticipada") | `PracticePlanner.plan` + `TroubleMap.prior` | P1 |

- Wow en una frase: te quedas callado a media idea y en menos de un segundo oyes al oído las dos palabras que siguen · segundos hasta el wow: 40.
- Segundo wow: la app ya sabe dónde te trabas. En la siguiente sesión te sopla antes justo ahí, y el día de tu presentación te arma un calentamiento con esas palabras.
- Plan B para micrófono y audífonos: modo demostración que reproduce la línea de tiempo de §3, con la etiqueta "datos de muestra" visible.
- La columna API nombra funciones del paquete `LabkiaCore`, no rutas HTTP: la primera versión no tiene servidor.
- Fuera de la demo pero en el producto: el tablero **Tu progreso** (§5.4) con el mapa de calor del guion, tendencias, transiciones, muletillas y preparación para el día.

## 5. Núcleo técnico

### 5.1 Arquitectura y señales
- **Arquitectura [Decidido]:** toda la lógica vive en `LabkiaCore`, un paquete Swift puro (solo Foundation, compatible con Linux para que la integración continua lo pruebe). No importa AVFoundation, Speech ni SwiftUI. La app es una capa delgada que conecta micrófono, reconocimiento y voz con el núcleo por medio de protocolos. Así cada tarea se prueba con `swift test` en segundos.
- **Entrada del núcleo:** dos flujos con marca de tiempo: niveles de audio (RMS por bloque) y palabras reconocidas. Cada palabra trae **cuándo se dijo** (`spokenAt`, tiempo del audio) y **cuándo llegó** (`receivedAt`), porque el reconocimiento llega tarde (entre 0.3 y 1.5 s, por medir en el spike 2). El alineador usa `spokenAt`; las decisiones solo pueden usar lo que ya llegó.
- **Detector de pausa [Recomendado]:** silencio = nivel por debajo del ruido de fondo. El ruido se calibra en los primeros 2 s y luego se re-estima despacio en cada silencio (caminar por la calle cambia el ruido). Se mide en el audio, no en el texto.
- **Eco de la propia pista [Decidido]:** la pista suena en el oído mientras el micrófono escucha. El motor ignora la voz durante la pista salvo que el alineador avance (el usuario retomó de verdad); el adaptador de audio usa el procesamiento de voz del sistema (cancelación de eco). Si no, la pista se cancelaría a sí misma.
- **Alineador [Recomendado]:** guion y reconocimiento normalizados (minúsculas, sin acentos ni puntuación). Un puntero avanza comparando las últimas 4 a 6 palabras reconocidas contra las siguientes 30 del guion, con coincidencia aproximada. Ignora muletillas, no salta más de 2 oraciones de golpe, y reporta cuánto lleva sin avanzar y cuántas muletillas o palabras fuera del guion hubo desde entonces.
- **Identidad estable de cada oración [Decidido]:** si el usuario edita el guion, las oraciones que no cambiaron conservan su historial (se identifican por su texto normalizado); las que cambiaron empiezan de cero.

### 5.2 Pistas
- **Escalera [Decidido, 2026-11-29]:** la pista sale desde donde va el puntero, no desde el inicio de la oración, y crece mientras sigas trabado. Corta: las 2 palabras que siguen (al inicio de una oración, 2 o 3). Media: las ~5 que siguen. Larga: el resto de la oración. Cada escalón repite desde el puntero para que oigas el contexto y llega tras 1.5 s más de traba; después de la larga no hay más pistas hasta que vuelvas a avanzar.
- **Audio [Decidido]:** se genera al guardar el guion, nunca durante el ensayo: un archivo por oración con el tiempo de inicio de cada palabra (marcadores de `AVSpeechSynthesizer`). Una pista reproduce el tramo de la palabra *i* a la *i + n* con un desvanecido corto. Respaldo si el corte suena mal: corta (primeras palabras) y larga pregeneradas por oración. Meta de latencia: menos de 150 ms entre la decisión y el primer sonido **[Por validar]**.

### 5.3 El modelo: tres capas, de lo seguro a lo aprendido
La decisión de dar pista siempre es un cálculo determinista en el teléfono, explicable ("te soplé porque llevabas 1.3 s callado a media oración") y reproducible con una línea de tiempo. **El modelo de lenguaje no decide en vivo [Decidido]**: los modelos de lenguaje se usan fuera de la app, para ayudar a etiquetar sesiones y proponer pesos.

1. **Capa 1, reglas (v0) [Por validar]:** dos disparadores.
   - *Silencio:* pista si el silencio supera el mayor de 0.9 s y 2.5 × tu pausa mediana. En una coma, punto y coma o dos puntos el umbral es 1.4 s; al final de una oración, 2.0 s.
   - *Atasco:* pista si el puntero no avanza en 3.0 s y lo que dijiste en ese tiempo son muletillas ("eeeh", "este", "o sea") o repeticiones. Así se detecta al que se traba sin quedarse callado. Si el reconocimiento no está disponible, solo cuenta el silencio.
2. **Capa 2, te conoce (prior personal por posición) [Recomendado]:** el `TroubleMap` guarda, por guion, oración estable y palabra, cuántas veces te trabaste ahí, qué escalón necesitaste y cuánto tardaste en retomar, con olvido gradual (cada sesión sin traba ahí pesa la mitad). De ahí sale un prior que ajusta la capa 1 solo en esos puntos: baja el umbral hasta un 40 % (nunca por debajo de 0.6 s) y, si la corta nunca te bastó ahí, empieza en media. En la pantalla se ve como "Pista anticipada". Es determinista, se prueba con fixtures y funciona desde la segunda sesión, sin esperar datos de testers.
3. **Capa 3, regresión logística (v1) [Por validar]:** probabilidad de traba con pocas señales: silencio relativo a tu mediana, tipo de pausa (media oración, coma, fin de oración), posición en la oración, inicio de sección, tiempo sin avanzar, muletillas recientes, prior de la capa 2, velocidad de habla relativa y tiempo desde la última pista. Pesos en `weights.json`, reemplazable sin publicar otra versión. Se entrena **fuera de la app** con líneas de tiempo etiquetadas; las señales las calcula el mismo código Swift del núcleo (`labkia-eval --features`) para que entrenamiento y teléfono nunca difieran. Solo reemplaza a las reglas si les gana en sesiones que no vio, con al menos 30 sesiones reales.

**Etiquetas (el combustible del modelo):** cada pista queda con una etiqueta.
- *Explícita:* en el resumen, "¿la necesitabas?" (sí / no). Es la mejor señal y no interrumpe el ensayo.
- *Implícita:* si retomaste antes de 0.3 s de que empezara la pista, probablemente sobraba. Si retomaste diciendo las palabras de la pista, ayudó. Si necesitaste la larga, la traba era seria.
- *Traba sin pista:* silencios largos que terminaron sin pista y con salto en el guion; quedan como candidatos para revisar.

**Evaluación honesta:** una suite de líneas de tiempo etiquetadas (`Fixtures/timelines/` y `Fixtures/eval/`) que cubre trabas con silencio, atascos con muletillas, pausas en comas, calle ruidosa, reconocimiento lento, improvisación sin traba y la misma traba repetida en tres sesiones. `labkia-eval` la reproduce entera y reporta pistas de sobra por sesión, trabas sin pista, retraso entre el umbral y la pista, y precisión de la "Pista anticipada". Ningún cambio de umbral entra sin correrla. Los números de esta sección no están medidos: se ajustan con pruebas en teléfono real.

### 5.4 Análisis: dónde fallas y qué hacer
Todo se calcula en el teléfono a partir de eventos de pista (sin audio ni texto libre).
- **Mapa de calor del guion:** cada palabra coloreada por cuántas trabas tuvo en las últimas sesiones; tocar una muestra su historia.
- **Tus puntos de traba:** las palabras donde más te trabas, ordenadas por gravedad (frecuencia × escalón que necesitaste × tiempo en retomar), con la oración donde están.
- **Patrones:** si te trabas más en las transiciones entre secciones, al inicio de oración o a media idea; muletillas por minuto; velocidad por sección comparada con tu promedio.
- **Tendencia:** trabas por sesión y por sección a lo largo del tiempo (Swift Charts), y oraciones dominadas (dos sesiones sin pistas en días distintos).
- **Ensayo general:** el guion completo sin pistas anticipadas, para medir si ya lo dominas solo; el plan pone uno el día antes de la presentación. Así la capa 2 ayuda a aprender sin volverse muleta.
- **Preparación para el día:** porcentaje del guion dominado, puntos débiles que siguen abiertos y el último ensayo general, con los días que faltan para la presentación. Es un índice explicado, no una calificación; sin sesiones dice "sin datos todavía".
- **Plan hacia el día:** si hay fecha de presentación, reparte los puntos débiles en los días que faltan (repetición espaciada: lo que fallas vuelve pronto, lo que ya dominas se espacia) y el mismo día ofrece un calentamiento de 5 minutos con tus peores puntos y la oración anterior como contexto.

## 6. Datos (contrato en `Packages/LabkiaCore/Sources/LabkiaCore/Models/`)
Diseño completo y sus razones en `docs/data/DATA.md` **[Decidido 2026-11-29]**: el teléfono es la fuente de verdad, solo se agregan hechos (nunca se reescriben), lo derivado se recalcula, se guarda mientras pasa, cada sesión se puede reproducir, ids UUIDv7, esquema compatible con iCloud desde el día 1.

| Entidad | Campos clave | Fuente |
|---|---|---|
| Script | id, título, fecha de creación, fecha de presentación (opcional), versión actual | El usuario |
| ScriptVersion | id, guion, texto, segmentos, fecha (editar crea una versión nueva; nunca se reescribe) | El usuario |
| Segment | índice, id estable (texto normalizado), texto, palabras normalizadas, posiciones de pausa natural (comas, dos puntos), inicio de sección | `ScriptSegmenter` |
| Cue | id estable del segmento, palabra de inicio, número de palabras, nivel (corta, media o larga), texto, anticipada (sí o no) | `CueLadder` |
| SegmentAudio | id estable del segmento, archivo de audio, tiempo de inicio de cada palabra | `CueBuilder` + `CueSpeaking` |
| AudioFrame | t, rms | Micrófono, o línea de tiempo |
| RecognizedWord | spokenAt, receivedAt, texto, final (sí o no) | Reconocimiento, o línea de tiempo |
| AlignmentState | segmento actual, palabra actual, confianza, segundos sin avanzar, muletillas desde el último avance | `ScriptAligner` |
| DoubtDecision | t, dar pista (sí o no), nivel, disparador (silencio o atasco), motivo legible, silencio medido, prior aplicado | `DoubtDetector` |
| CueEvent | sesión, t, id estable del segmento, palabra, disparador, silencio previo, escalón máximo, anticipada, retomó (sí o no), segundos hasta retomar; inmutable (las etiquetas van en `CueLabelEvent`) | `SessionRecorder` |
| Session | id, versión del guion, modo (ensayo, lo difícil, calentamiento, ensayo general, demostración), plan, inicio (UTC + zona), fin, estado (completa, interrumpida, recuperada), palabras por minuto, muletillas, porcentaje recorrido | `SessionRecorder` |
| SessionContext | versión de la app y del motor, `DetectorConfig` completo, modelo de iPhone, iOS, ruta de audio, reconocedor | `SessionJournal` |
| StreamChunk | sesión, número de bloque, frames (RMS y pico cada 20 ms) y palabras reconocidas de ese tramo; inmutable | `SessionJournal` |
| CandidateDecision | sesión, t, posición, señales, decisión (también las de no dar pista), motivo | `SessionRecorder` |
| CueLabelEvent | pista, origen (usuario o implícita), etiqueta, fecha; se agregan, gana la más reciente | `SessionRecorder` |
| UserBaseline | pausa mediana, ruido de fondo, palabras por minuto (caché derivada de las sesiones) | Se calcula en el teléfono |
| TroubleSpot | guion, id estable del segmento, palabra, trabas con olvido, escalón típico, segundos típicos hasta retomar, última vez (caché derivada) | `TroubleMap` |
| Insights | puntos de traba ordenados, patrones, tendencia, índice de preparación | `InsightsEngine` |
| PracticePlan | tramos (segmento, palabra, contexto), motivo, fecha sugerida | `PracticePlanner` |
| ModelWeights | versión, umbral, pesos por señal | `weights.json` |
| Timeline | lista de AudioFrame y RecognizedWord, más las pistas esperadas | `Fixtures/` |

Todo registro guardado lleva `id` (UUIDv7) y `schemaVersion`. Protocolos del contrato (cada uno con su Fake para pruebas): `AudioInput`, `SpeechRecognizing`, `CueSpeaking`, `Clock`, `EventStore`.

Formato de una línea de tiempo: JSON con `events` y `expected`. Cada evento tiene `t` en segundos (cuándo llega) y `type`: `level` con `rms`, o `word` con `text`, `final` y `spoken_at`. `expected` es la lista de pistas esperadas con `segment`, `word`, `level`, `trigger` y `after_silence`; puede traer `history` (sesiones previas) para probar la capa 2. El mismo archivo sirve para pruebas, para `labkia-eval` y para el modo demostración.

## 7. IA y APIs externas (cada una = un spike de 30 min + un respaldo)
No hay llaves ni red en la primera versión. Todo spike se hace en un iPhone real, por una persona; el simulador no sirve para audio.

| Uso | API [Por validar] | Dueño | Respaldo |
|---|---|---|---|
| Grabar y reproducir a la vez, con micrófono del iPhone y salida a audífonos Bluetooth, con cancelación de eco | AVAudioSession (playAndRecord) + AVAudioEngine con procesamiento de voz | Joahan | Audífonos con cable; o micrófono de los audífonos aceptando menor calidad |
| Voz a texto en vivo, en español de México, en el dispositivo | Framework Speech de Apple: `SpeechAnalyzer`/`SpeechTranscriber` (iOS 26) o `SFSpeechRecognizer` con reconocimiento en el dispositivo | Cristopher | Reconocimiento con conexión; o solo detección de silencio (el atasco con muletillas se apaga) |
| Voz de las pistas | AVSpeechSynthesizer, audio pregenerado con marcadores por palabra | Joahan | Tono corto como pista de nivel cero; corta y larga pregeneradas por oración |
| Partir el texto en oraciones | Swift puro, por puntuación | Agente | Framework NaturalLanguage |
| Guardar todo | SwiftData en el teléfono detrás de `EventStore`, esquema compatible con CloudKit; iCloud privado del usuario cuando exista la membresía (`docs/data/DATA.md`) | Agente | Archivos JSON de solo agregar; "Exportar todo" |
| Entrenar la capa 3 | Script fuera de la app sobre las señales de `labkia-eval` | Agente | Ajustar a mano los umbrales de la capa 1 con la suite |

Qué debe responder cada spike: ruta de audio que funciona, su latencia y si la cancelación de eco evita que la pista se oiga en el micrófono; retraso por palabra del reconocimiento, si corre sin conexión en es-MX y si reconoce muletillas ("eh", "este"); si la voz se entiende a volumen bajo mientras hablas, y si cortar el audio de una oración por palabra suena natural. El resultado se anota aquí y cambia la etiqueta a **[Decidido]**.

## 8. Rúbrica → evidencia
No hay jurado. Esta rúbrica es mi propuesta de qué significa "funciona" **[Recomendado]**; los pesos se pueden mover.

| Criterio | Peso | Paso o artefacto que lo prueba |
|---|---|---|
| C1. La pista llega a tiempo cuando hay traba, con silencio o con muletillas | 25 | Paso 3; la línea de tiempo de §3 da sus dos pistas; la suite de `labkia-eval` no pierde trabas |
| C2. No estorba: cero pistas en pausas naturales | 20 | La pausa de la oración 3 no dispara pista; pausas en comas e improvisación de la suite; conteo de pistas de sobra |
| C3. Sigue el guion aunque el usuario cambie palabras | 15 | Paso 2; pruebas del alineador con paráfrasis, palabras repetidas y reconocimiento lento |
| C4. Ves dónde fallas y sabes qué ensayar | 20 | Paso 5 y el tablero Tu progreso: puntos de traba, mapa de calor, patrones y tendencia |
| C5. Privado y sin conexión | 10 | Sin servidor propio ni llamadas de red de la app; el audio no se guarda; funciona y guarda todo en modo avión; iCloud solo en la base privada del usuario |
| C6. Aprende de ti: ayuda antes donde ya fallaste y te prepara para el día | 10 | Paso 6; la línea de tiempo con la misma traba en tres sesiones da "Pista anticipada"; plan hacia la fecha de presentación |

## 9. Alcance
- **Fuera:** escucha continua, memoria de conversaciones, servidor, cuentas, pagos, Android, plugin de Obsidian, entrenamiento del modelo dentro de la app, landing web.
- **Servidor propio (Render, Supabase) [Decidido: no en el prototipo]:** iCloud privado cubre "no perder nada" sin cuentas ni servidor. Un servidor solo para datos de investigación con permiso, cuando haya testers externos (`docs/data/DATA.md` §4).
- **Modo presentación en vivo (frente al público) [Abierta, se decide después de probar en teléfono]:** el plan original lo dejaba fuera. Con la capa 2 ya construida sería un modo aparte: solo pistas cortas, más discreto, con los puntos débiles conocidos. Se decide con `uak decision` después de probar el ensayo en teléfono real. Nunca se ofrece para exámenes donde esté prohibida la ayuda.
- **Simulado con datos de muestra:** el modo demostración reproduce una línea de tiempo y lo dice en pantalla.
- **Después del prototipo:** importar notas (Obsidian), pesos de la capa 3 aprendidos con datos de testers, plan de pago, pase por evento.
- **Idioma de la interfaz:** español de México.
- **Ética y datos:** el audio se procesa en el teléfono y no se guarda (salvo el modo laboratorio de los builds de desarrollo del equipo). Se guarda todo lo demás de cada ensayo (`docs/data/DATA.md`), en el teléfono y en el iCloud privado del usuario; el equipo no tiene acceso. El usuario puede exportar o borrar todo. Exportar una línea de tiempo para afinar el modelo requiere permiso explícito, guarda solo posiciones del guion y marcas de muletilla o "fuera de guion", y nunca sale del teléfono sin que el usuario la comparta. Es una herramienta de ensayo: no se presenta para usarse en exámenes donde esté prohibida la ayuda.

## 10. Datos citables (verificados el 2026-11-22)
| Dato | URL de la fuente |
|---|---|
| Dos de cada tres personas batallan para hablar en público, según datos internos de Yoodli citados por TechCrunch | https://techcrunch.com/2025/12/05/ex-googlers-yoodli-triples-valuation-to-300m-with-ai-built-to-assist-not-replace-people |
| El teleprompter de audio Scriptate reproduce pistas que el usuario avanza a mano; su página no dice que escuche | https://apps.apple.com/us/app/scriptate/id6760196174 |
| Ya hay apps para actores que escuchan la línea y dan el pie, como Cue Line | https://apps.apple.com/app/id6759760764 |
| Granola vale 1,500 millones de dólares y Wispr 2,000 millones, según sus rondas de 2026 | https://app.dealroom.co/news/note/granola-launches-free-voice-typing-moving-onto-wispr-s-turf |
| Meta compró Limitless en diciembre de 2025 y dejó de vender su dispositivo | https://www.layer3labs.io/guides/best-ai-wearable-pendants-2026 |
| Orai, coach de oratoria, cobra 9.99 dólares al mes o 39.99 al año | https://beginnersinai.org/orai-explained/ |
| El reconocimiento de voz en streaming se cotiza cerca de 0.0077 dólares por minuto | https://deepgram.com/learn/best-speech-to-text-apis |

## 11. Estructura del repositorio y Paths
Un módulo por carpeta, con sus pruebas en la carpeta espejo, para que dos agentes nunca toquen los mismos archivos.

```text
project.yml · Config/                        # proyecto de Xcode (XcodeGen) y firma por desarrollador (Local.xcconfig fuera de git); dueño: setup de la app
scripts/                                     # test-app.sh (simulador por agente), check-tools.sh, archive.sh (TestFlight), check-privacy.sh
docs/infra/INFRA.md                          # infraestructura, cuellos de botella, calendario
App/LabkiaApp.swift · App/Info.plist · App/PrivacyInfo.xcprivacy   # entrada, permisos y privacidad; dueño: setup
App/DesignSystem/ · App/Assets.xcassets/     # colores, tipografía, componentes, ícono; dueño: design lock
App/Features/Root/                           # navegación; dueño: design lock
App/Features/ScriptEditor/                   # paso 1
App/Features/Rehearsal/                      # pasos 2 a 4
App/Features/Demo/                           # modo demostración
App/Features/Progress/Summary/               # paso 5
App/Features/Progress/Dashboard/             # tablero Tu progreso
App/Features/Practice/                       # paso 6: lo difícil, calentamiento, plan hacia el día
App/Features/Export/ · App/Features/Settings/   # exportar líneas de tiempo con permiso; ajustes y privacidad
App/Platform/Audio/                          # adaptador de AVAudioEngine a AudioInput
App/Platform/Speech/                         # adaptador de Speech a SpeechRecognizing
App/Platform/TTS/                            # adaptador de AVSpeechSynthesizer a CueSpeaking
App/Platform/Storage/                        # SwiftData detrás de EventStore
Packages/LabkiaCore/Package.swift            # dueño: setup
Packages/LabkiaCore/Sources/LabkiaCore/Models/         # contrato; dueño: tarea de contrato
Packages/LabkiaCore/Sources/LabkiaCore/Segmenter/
Packages/LabkiaCore/Sources/LabkiaCore/Cues/
Packages/LabkiaCore/Sources/LabkiaCore/PauseDetector/
Packages/LabkiaCore/Sources/LabkiaCore/Aligner/
Packages/LabkiaCore/Sources/LabkiaCore/DoubtDetector/  # capa 1 (reglas) y capa 3 (logística)
Packages/LabkiaCore/Sources/LabkiaCore/Adaptive/       # capa 2: TroubleMap y prior por posición
Packages/LabkiaCore/Sources/LabkiaCore/Engine/         # RehearsalEngine: une todo; lo usan la app y Replay
Packages/LabkiaCore/Sources/LabkiaCore/Session/
Packages/LabkiaCore/Sources/LabkiaCore/Progress/       # SessionSummary, InsightsEngine, PracticePlanner
Packages/LabkiaCore/Sources/LabkiaCore/Replay/         # reproduce una línea de tiempo por el núcleo
Packages/LabkiaCore/Sources/LabkiaCore/Export/         # línea de tiempo sin audio ni texto libre
Packages/LabkiaCore/Sources/LabkiaCore/Journal/        # diario de la sesión en bloques, recuperación
Packages/LabkiaCore/Sources/LabkiaCore/Backup/         # exportar todo, restaurar y mezclar por id
App/Platform/Sync/ · App/Platform/Lab/       # iCloud privado; modo laboratorio (solo Debug)
AppTests/                                    # pruebas de la app en el simulador (almacenamiento)
docs/data/DATA.md                            # diseño de datos
Packages/LabkiaCore/Sources/LabkiaEval/                # CLI labkia-eval: suite, métricas y señales del modelo
Packages/LabkiaCore/Tests/LabkiaCoreTests/             # una carpeta por módulo, mismo nombre
Fixtures/scripts/ · Fixtures/timelines/      # caso de §3; dueño: tarea de fixtures
Fixtures/eval/                               # suite de evaluación; dueño: tarea de la suite
tools/model/                                 # entrenamiento de la capa 3, fuera de la app
docs/ios/GUIDE.md                            # skills, buenas prácticas, App Store
DESIGN.md                                    # dueño: design lock
```

- **Por qué XcodeGen [Recomendado]:** el archivo `.xcodeproj` cambia con cada archivo nuevo y provoca conflictos entre agentes. Con `project.yml` el proyecto se regenera y `.xcodeproj` no se sube al repositorio. Es una dependencia nueva: confirmarla con un `uak decision`.
- **Archivos de un solo dueño:** `project.yml`, `Package.swift`, `App/LabkiaApp.swift`, `App/Info.plist`.

## 12. Notas para el planificador: adaptar el kit a iOS
El kit trae presets para web y Expo, no para Swift nativo. Leí su README, la plantilla de IDEA, el modo sprint y el comando de plan; no lo he ejecutado con un proyecto iOS, así que estas notas son **[Por validar]** en la primera corrida.

- **Instalación sugerida:** `bash ~/.uak-kit/install.sh --mode sprint --stack none --solo .` Sprint porque es el modo que lee IDEA.md y fusiona tras la revisión; `none` porque no hay preset de Swift; `--solo` porque al inicio había una sola persona (con Joahan y Cristopher las revisiones siguen en `claims`, entre agentes de los dos). Pasar a marathon cuando haya usuarios reales.
- **Reloj:** inicio hoy, fecha límite al final de la semana 5. El congelamiento del sprint equivale a la semana de pulido antes de TestFlight.
- **Máquina:** Joahan y Cristopher tienen cada uno Mac con Xcode e iPhone. Máximo 4 agentes a la vez (2 por persona). Los dos prueban en su iPhone y los spikes se reparten.
- **Prefijo de tareas:** `LBK`.
- **Verify por tipo de tarea:**
  - núcleo: `swift test --package-path Packages/LabkiaCore --filter NombreDelModulo`
  - app: `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
  - smoke del producto: `bash .uak/bin/uak init-smoke --command "swift test --package-path Packages/LabkiaCore"`
- **No aplican (son de proyectos web):** la tarea de landing, `uak deploy` y las rutas `web/`. Si `design-lint` no entiende SwiftUI, dejar `UI-Paths` vacío al inicio y anotar la decisión.
- **Design lock:** sí aplica, adaptado. Rutas: `DESIGN.md` y `App/DesignSystem/`. Las capturas se toman del simulador. Las pantallas dependen de él; mientras llega, los agentes trabajan en el núcleo.
- **Ola 1, ancha y sin dependencias duras:** setup (proyecto, paquete, permisos), contrato (modelos, protocolos, Fakes, las dos fixtures de §3), y los módulos del núcleo contra el contrato. Los tres spikes de §7 son tareas humanas en paralelo.
- **Primero las pruebas:** cada módulo del núcleo lista sus `Tests`. Sugerencias:
  - Segmenter: `parte_por_punto_y_signos_de_interrogacion`, `conserva_abreviaturas_sin_partir`, `marca_inicio_de_seccion_en_linea_en_blanco`
  - PauseDetector: `calibra_ruido_en_los_primeros_segundos`, `no_marca_silencio_con_voz_baja`, `reporta_duracion_del_silencio`
  - Aligner: `avanza_con_palabras_exactas`, `tolera_una_palabra_cambiada`, `no_salta_mas_de_dos_oraciones`, `ignora_muletillas`
  - DoubtDetector: `da_pista_tras_silencio_a_media_oracion`, `no_da_pista_en_pausa_de_fin_de_oracion`, `usa_la_pausa_mediana_del_usuario`, `sube_de_escalon_si_sigue_el_silencio`
  - Replay: `la_linea_de_tiempo_del_pitch_produce_dos_pistas`, `la_misma_linea_de_tiempo_da_las_mismas_decisiones`
  - Progress: `cuenta_pistas_por_segmento`, `marca_dominado_tras_dos_sesiones_sin_pistas_en_dias_distintos`
- **Reloj congelado:** ninguna prueba usa la hora real; todo pasa por el protocolo `Clock`.
- **Tareas sin prueba previa:** design lock, permisos en Info.plist, adaptadores de plataforma (se verifican compilando y con la lista de comprobación en teléfono real).
- **Un contrato sin tarea es un hueco:** cada protocolo de §6 necesita su adaptador real en `App/Platform/` y su Fake en las pruebas.

## 13. Tareas que solo hace una persona
- Los tres spikes de §7 en un iPhone real, y anotar el resultado aquí. Reparto sugerido: Joahan hace el 1 (audio) y el 3 (voz de las pistas); Cristopher hace el 2 (reconocimiento), en paralelo.
- Membresía de desarrollador de Apple y subida a TestFlight.
- Elegir la dirección visual viendo capturas.
- Ensayar a diario con la app y registrar qué estorbó.
- Aprobar el plan y cualquier dependencia nueva.

## 14. Riesgos y decisiones abiertas
| Riesgo o decisión | Estado | Qué lo resuelve |
|---|---|---|
| El micrófono Bluetooth degrada el audio | Por validar | Spike 1 |
| El reconocimiento en es-MX no corre sin conexión o llega tarde | Por validar | Spike 2; el detector de pausa no depende de él |
| La pista suena mientras el usuario retoma y lo interrumpe | Por validar | Cancelar la pista si el alineador avanza; probar en teléfono |
| La pista se oye en el micrófono y se cancela sola | Por validar | Cancelación de eco (spike 1) y el motor ignora la voz durante la pista salvo avance del puntero |
| El reconocimiento llega tarde y una pausa de fin de oración parece de media oración | Por validar | `spokenAt` frente a `receivedAt`; fixture con retraso realista; el motor espera lo que falta por llegar antes de decidir el tipo de pausa |
| El atasco con muletillas da pistas cuando el usuario improvisa a propósito | Por validar | Solo cuenta muletillas y repeticiones, no palabras nuevas con sentido; fixture de improvisación sin traba |
| Editar el guion borra el historial | Decidido | Id estable por oración y versiones del guion: lo que no cambió conserva su historia |
| Se pierden datos si la app se cierra a media sesión | Decidido | Diario en bloques cada 2 s y recuperación al abrir (LBK-037) |
| Se pierden datos si se pierde el teléfono | Decidido | iCloud privado (LBK-039) y "Exportar todo" (LBK-038); requiere la membresía de Apple en la semana 1 |
| Un cambio de esquema rompe la sincronización o borra datos | Decidido | Solo agregar campos, nunca renombrar; `VersionedSchema` y pruebas de almacenamiento |
| El modo laboratorio llega a la App Store | Por validar | Solo compila en Debug (`LABKIA_LAB`) y `scripts/check-privacy.sh` lo comprueba |
| Firma y equipo de Apple con dos personas | Recomendado | Membresía individual de Joahan el día 1; Cristopher firma con su equipo personal vía `Config/Local.xcconfig` y prueba iCloud en TestFlight (`docs/infra/INFRA.md` §2.2) |
| El esquema de CloudKit no llega a Producción | Por validar | Tarea humana H9 antes del primer TestFlight con iCloud |
| La revisión beta de Apple se atrasa en vacaciones | Por validar | TestFlight interno en la semana 2; externo enviado antes del 20 de diciembre |
| La "Pista anticipada" se vuelve muleta | Por validar | Olvido gradual y tope del 40 %; el tablero muestra si el punto mejora sin ayuda |
| Modo presentación en vivo | Abierta | Decisión humana tras probar el ensayo en teléfono (§9) |
| Los umbrales del detector son suposiciones | Por validar | Ajuste con uso diario y luego con testers |
| El kit no tiene preset de Swift | Por validar | Primera corrida con `--stack none`; anotar lo que falle |
| Versión mínima de iOS | Recomendado: iOS 26 | La App Store exige compilar con el SDK 26 desde el 2026-04-28; `SpeechAnalyzer` y Liquid Glass son de iOS 26. El spike 2 lo confirma |
| El corte por palabra del audio de la pista suena mal | Por validar | Spike 3; respaldo: corta y larga pregeneradas por oración |
| Rechazo en la revisión de la App Store | Por validar | `docs/ios/GUIDE.md` y LBK-028 (auditoría con la skill `app-store-review`) |
| Color de marca y nombre definitivo | Abierta | Design lock; decisión antes de cobrar |
| Qué exportan los testers y con qué permiso | Recomendado | Línea de tiempo sin audio ni texto libre, con permiso explícito (§9); confirmar antes de invitar testers externos |

## Event
- Length: 5 semanas
- Team size: 2 people (Joahan, Cristopher)
