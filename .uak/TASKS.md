# TASKS · Labkia (backlog v1)

El estado vive en la rama `claims` (`uak status`); este archivo solo tiene tareas. Fuente: `IDEA.md` (§4 pasos, §5 núcleo y modelo, §6 contrato, §11 rutas, §12 notas para el planificador).
Prioridad `P0/P1/P2`. Tipo `setup/contract/spike/feature/bug/integration/demo/docs`. Grafo: `bash .uak/bin/uak graph`.

Convenciones para todas las tareas:
- Toda tarea de `App/` o `Packages/` sigue `docs/ios/GUIDE.md` y carga las skills que ahí se indican (`swiftui-expert-skill` para escribir, `swiftui-pro` para revisar, `swift-testing-expert` para pruebas).
- `LabkiaCore` solo importa Foundation y compila en Linux. Ninguna prueba usa la hora real: todo pasa por el protocolo `Clock` (`FakeClock` en `Tests/LabkiaCoreTests/Support/`).
- Pruebas con Swift Testing (`import Testing`, `@Test func nombre_de_la_prueba()`), una suite por módulo llamada `<Módulo>Tests` para que `--filter <Módulo>` la encuentre.
- Índices de segmento empiezan en 0 en el código (`Segment.index`); la interfaz numera desde 1. "Oración 7" de IDEA §3 es `segment: 6`. El historial se guarda por id estable de oración, no por índice.
- Todos los números del detector, la escalera y la capa 2 son puntos de partida **[Por validar]** (IDEA §5) y viven solo en `DetectorConfig`. Ningún cambio de umbral entra sin correr `labkia-eval` (LBK-034) cuando exista.
- Tareas de app (`App/`): capa delgada sin lógica; la lógica y sus pruebas viven en `LabkiaCore`. Se verifican compilando y con la lista de comprobación en iPhone real (`docs/demo/CHECKLIST.md`).
- Toda tarea que guarda o lee datos sigue `docs/data/DATA.md`: solo agregar, nunca reescribir; lo derivado se recalcula; ids UUIDv7; esquema compatible con CloudKit.
- Las tareas humanas (spikes en iPhone, elegir la dirección visual, TestFlight) no son reclamables: están en `.uak/PROJECT.md` §Tareas humanas.

## LBK-001 · Setup del núcleo: paquete LabkiaCore, smoke e integración continua

- **Type:** setup
- **Priority:** P0
- **Estimate:** 30 min
- **Rubric / Spec:** C5 · IDEA §5.1, §11, `docs/infra/INFRA.md`
- **Depends on:** None
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Package.swift, Packages/LabkiaCore/Sources/LabkiaCore/LabkiaCore.swift, Packages/LabkiaCore/Sources/LabkiaEval/main.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/PackageTests.swift, .gitignore, .xcode-version, .github/workflows/, .uak/bin/smoke-project, .uak/bin/.smoke-project.provenance
- **Freeze-Allowed:** no
- **Acceptance:**
  - `Package.swift` (swift-tools-version 6.0) declara desde el día 1 todos los objetivos: biblioteca `LabkiaCore`, ejecutable `labkia-eval` (objetivo `LabkiaEval`) y pruebas `LabkiaCoreTests`. Plataformas iOS 26 y macOS 14: el núcleo es solo Foundation, así sus pruebas corren en cualquier Mac y en Linux. Swift 6 con concurrencia estricta. No necesita XcodeGen.
  - `labkia-eval` por ahora imprime su uso y, con `--check`, sale con 0 diciendo "aún sin suite" (LBK-034 lo implementa sin tocar la integración continua).
  - `.gitignore` agrega `*.xcodeproj`, `.build/`, `Config/Local.xcconfig`, `Fixtures/real/` y `*.p8`. `.xcode-version` dice `27.2`.
  - `bash .uak/bin/uak init-smoke --command "swift test --package-path Packages/LabkiaCore"` escribe `.uak/bin/smoke-project`; `bash .uak/bin/smoke` sale con 0.
  - `.github/workflows/labkia.yml` en cada PR, en `macos-latest`: `swift test --package-path Packages/LabkiaCore` y `swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures`. El trabajo `uak` (ubuntu) también pasa; si al runner le falta Swift, se agrega su instalación en `.github/workflows/uak.yml`.
- **Test-First:** no (configuración del paquete: se verifica con el smoke)
- **Verify:** `swift test --package-path Packages/LabkiaCore && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures && bash .uak/bin/smoke`
- **Next step:** escribir `Packages/LabkiaCore/Package.swift`.

## LBK-041 · Setup de la app: XcodeGen, permisos, privacidad, firma por desarrollador y pruebas en simulador

- **Type:** setup
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C5 · IDEA §11, `docs/ios/GUIDE.md` §4, `docs/infra/INFRA.md` §2 (1, 2, 5, 6)
- **Depends on:** LBK-001
- **Uses contract:** None
- **Paths:** project.yml, Config/, App/LabkiaApp.swift, App/Info.plist, App/PrivacyInfo.xcprivacy, App/Labkia.entitlements, App/Labkia-Dev.entitlements, App/Features/Root/, AppTests/AppTestsSmoke.swift, scripts/test-app.sh, scripts/check-tools.sh
- **Freeze-Allowed:** no
- **Acceptance:**
  - `uak decision LBK-041 --option "XcodeGen genera el proyecto; .xcodeproj no se sube" --why "evita conflictos entre agentes en el .xcodeproj (IDEA §11)" --reversible yes --authorized no --class scope` registrado; Joahan la autoriza (H4, dependencia nueva).
  - `project.yml` genera el esquema `Labkia`: todo `App/` como fuentes (una carpeta nueva no requiere editar `project.yml`), el paquete local como dependencia, `Fixtures/scripts/` y `Fixtures/timelines/` como recursos, región `es-MX`, iOS 26 mínimo, advertencias como errores en Release, condición `LABKIA_LAB` solo en Debug, objetivo de pruebas `AppTests`, y `DerivedData` en `.build/` del worktree.
  - Firma por desarrollador sin tocar archivos compartidos: `Config/Shared.xcconfig` incluye `Config/Local.xcconfig` si existe (fuera de git) con `DEVELOPMENT_TEAM`, `LABKIA_BUNDLE_SUFFIX` y `LABKIA_ENTITLEMENTS`; `Config/Local.xcconfig.example` lo documenta. `App/Labkia.entitlements` (vacío, lo llena LBK-039) para el equipo de pago; `App/Labkia-Dev.entitlements` sin iCloud para equipos personales.
  - `App/Info.plist` con todas las claves desde el inicio: `NSMicrophoneUsageDescription` y `NSSpeechRecognitionUsageDescription` en español de México, `UIBackgroundModes: audio`, `ITSAppUsesNonExemptEncryption: NO`, sin excepciones de ATS. `App/PrivacyInfo.xcprivacy`: sin rastreo, sin datos recolectados.
  - `LabkiaApp.swift` muestra `App/Features/Root/RootView.swift` (marcador de posición, lo reemplaza el design lock).
  - `scripts/check-tools.sh` falla con un mensaje claro si la versión de Xcode no es la de `.xcode-version` o falta XcodeGen. `scripts/test-app.sh [Filtro]` crea (si no existe) y usa un simulador propio por agente (`Labkia-$UAK_AGENT`), así dos agentes nunca comparten simulador.
  - Decisión anotada con `uak decision`: `UI-Paths: -` porque `design-lint` no lee SwiftUI (IDEA §12).
- **Test-First:** no (configuración del proyecto: se verifica compilando y con la prueba de humo de la app)
- **Verify:** `bash scripts/check-tools.sh && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh AppTestsSmoke`
- **Next step:** `brew install xcodegen` (tras la decisión autorizada), luego escribir `project.yml` y `Config/Shared.xcconfig`.

## LBK-002 · Fixtures del caso de demostración: el pitch y la línea de tiempo con dos trabas

- **Type:** contract
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C2 · IDEA §3, §6
- **Depends on:** None
- **Uses contract:** None
- **Paths:** Fixtures/scripts/, Fixtures/timelines/, Fixtures/README.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - `Fixtures/scripts/pitch-labkia.txt`: el pitch de Labkia (IDEA §1), 20 oraciones, unos 3 minutos en voz alta; secciones separadas por una línea en blanco, una de ellas la de precios; varias oraciones con comas.
  - `Fixtures/timelines/pitch-labkia-dos-trabas.json` con el formato de IDEA §6: eventos `level` (`rms`) y `word` (`text`, `final`, `spoken_at`), donde `t` es cuándo llega la palabra: entre 0.3 y 0.9 s después de `spoken_at`, como el reconocimiento real. Usuario sin historial.
  - Los primeros 2 s son ruido de fondo. El habla sigue el texto del guion, con pausas cortas entre palabras (mediana de 0.4 s).
  - Tres silencios: 1.2 s al final de la oración 3 (`segment: 2`, no da pista); 1.4 s a mitad de la oración 7 (`segment: 6`, lejos de cualquier coma); 2.6 s en la transición a la sección de precios.
  - `expected` lista exactamente dos pistas, `level: "corta"`, `trigger: "silencio"`, con `segment`, `word` y el `after_silence` que dan las reglas de IDEA §5.3 (1.0 s a media oración con mediana 0.4; 2.0 s al final de oración). Ninguna llega a media porque el silencio termina antes de 1.5 s más.
  - `Fixtures/README.md` describe el formato y de dónde sale cada número de `expected`.
- **Test-First:** no (son datos; los consumen LBK-003 y LBK-011)
- **Verify:** `python3 -m json.tool Fixtures/timelines/pitch-labkia-dos-trabas.json > /dev/null && test "$(grep -cE '[.?!]' Fixtures/scripts/pitch-labkia.txt)" -ge 10 && grep -q spoken_at Fixtures/timelines/pitch-labkia-dos-trabas.json && test -s Fixtures/README.md`
- **Next step:** escribir `Fixtures/scripts/pitch-labkia.txt` a partir de IDEA §1 y §4.

## LBK-003 · Contrato: modelos, protocolos, configuración y Fakes del núcleo

- **Type:** contract
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C3, C4, C6 · IDEA §6
- **Depends on:** LBK-001, LBK-002
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Models/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Models/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Support/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Las entidades de IDEA §6 como `struct` `Codable`, `Sendable` y `Equatable`, con los campos de esa tabla: Script, Segment, Cue, SegmentAudio, AudioFrame, RecognizedWord (`spokenAt`, `receivedAt`), AlignmentState, DoubtDecision, CueEvent, Session, UserBaseline, TroubleSpot, Insights, PracticePlan, ModelWeights, Timeline (con `expected` e `history` opcional). Enums: `CueLevel` (`corta | media | larga`), `CueTrigger` (`silencio | atasco`), `CueLabel` (`necesaria | sobraba | sinRespuesta`).
  - Registros de `docs/data/DATA.md`: ScriptVersion, SessionContext, StreamChunk, CandidateDecision, CueLabelEvent. Todo registro lleva `id` UUIDv7 (`RecordID.make(clock:)`, ordenado por tiempo) y `schemaVersion`; fechas en UTC con zona horaria; tiempos de sesión relativos.
  - `PositionPrior` (factor de umbral y escalón inicial) con un valor neutro por defecto, para que la capa 1 funcione sin la capa 2.
  - Los 5 protocolos: `AudioInput`, `SpeechRecognizing`, `CueSpeaking`, `Clock`, `EventStore`. `SystemClock` (solo Foundation) es la implementación real de `Clock`; ninguna prueba la usa.
  - `DetectorConfig`: todos los números de IDEA §5 en un solo lugar (0.9 s, 2.5 ×, 1.4 s en coma, 2.0 s en fin de oración, 1.5 s entre escalones, 3.0 s de atasco, 2 y 5 palabras, tope del prior 40 % y piso 0.6 s, olvido 0.5, 0.3 s para "sobraba", 1.5 s de espera máxima al reconocimiento, 200 ms de cola de eco).
  - En `Tests/LabkiaCoreTests/Support/`: `FakeClock`, `FakeAudioInput`, `FakeSpeechRecognizer`, `FakeCueSpeaker` (registra lo que se le pidió decir y cuándo), `InMemoryEventStore`, `FixtureLoader` (lee `Fixtures/` relativo a `#filePath`) y un constructor de sesiones de prueba.
  - Mensaje `uak msg all --kind contract` con la firma de cada tipo cuando se integra.
- **Tests:** la_linea_de_tiempo_del_pitch_se_decodifica, los_modelos_van_y_vuelven_por_json, el_reloj_falso_solo_avanza_cuando_se_le_pide, el_prior_neutro_no_cambia_nada, los_ids_se_ordenan_por_tiempo_y_no_chocan
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Models`
- **Next step:** crear `Packages/LabkiaCore/Sources/LabkiaCore/Models/Timeline.swift` a partir del formato de IDEA §6.

## LBK-004 · Paso 1: ScriptSegmenter parte el guion en oraciones con id estable

- **Type:** feature
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C3, C6 · IDEA §4 paso 1, §5.1 identidad estable
- **Depends on:** LBK-003
- **Uses contract:** LBK-002
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Segmenter/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Segmenter/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ScriptSegmenter.segment(_ text: String) -> [Segment]` parte por `.`, `?`, `!`, `¿…?` y `¡…!`, sin partir abreviaturas comunes en español (`Sr.`, `Dra.`, `p. ej.`, `etc.`, `núm.`).
  - Cada segmento trae palabras normalizadas (minúsculas, sin acentos ni puntuación), las posiciones de pausa natural (después de coma, punto y coma o dos puntos) e `isSectionStart` cuando lo precede una línea en blanco.
  - Id estable: texto normalizado más el número de aparición (dos oraciones idénticas no comparten id). Editar otra oración no cambia el id de esta.
  - El pitch de `Fixtures/scripts/pitch-labkia.txt` da 20 segmentos.
- **Tests:** parte_por_punto_y_signos_de_interrogacion, conserva_abreviaturas_sin_partir, marca_inicio_de_seccion_en_linea_en_blanco, marca_pausas_naturales_en_comas, la_misma_oracion_conserva_su_id_al_editar_el_guion
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Segmenter`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Segmenter/SegmenterTests.swift` y `uak red LBK-004`.

## LBK-005 · Pasos 1, 3 y 4: CueBuilder y CueLadder (te sopla más palabras mientras sigas trabado)

- **Type:** feature
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1 · IDEA §4 pasos 3 y 4, §5.2 escalera [Decidido 2026-11-29]
- **Depends on:** LBK-003
- **Uses contract:** LBK-004, LBK-007
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Cues/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Cues/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `CueBuilder.build(segments:)` devuelve lo que hay que pregenerar al guardar: un pedido de audio por oración con su lista de palabras, para que `CueSpeaking` guarde el tiempo de cada una (`SegmentAudio`). No genera audio.
  - `CueLadder.next(after:at:prior:)` arma la pista desde el puntero (`AlignmentState`): corta = 2 palabras que siguen (2 o 3 al inicio de oración, 3 si la segunda es artículo o preposición); media = las ~5 que siguen; larga = el resto de la oración. Cada escalón repite desde el puntero; después de la larga devuelve nada. Si el prior dice "empieza en media", el primer escalón es media y la pista va marcada como anticipada.
  - Cerca del final de la oración un escalón nunca pasa a la siguiente: si quedan menos palabras que las del escalón, da las que quedan y salta a larga.
- **Tests:** corta_son_las_dos_palabras_que_siguen_al_puntero, al_inicio_de_oracion_corta_usa_dos_o_tres_palabras, cada_escalon_repite_desde_el_puntero_con_mas_palabras, la_escalera_termina_en_el_resto_de_la_oracion, con_prior_empieza_en_media_y_marca_anticipada
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Cues`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Cues/CuesTests.swift` y `uak red LBK-005`.

## LBK-006 · PauseDetector: silencio medido en el audio, con ruido que se adapta

- **Type:** feature
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C2 · IDEA §5.1 detector de pausa
- **Depends on:** LBK-003
- **Uses contract:** LBK-002
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/PauseDetector/, Packages/LabkiaCore/Tests/LabkiaCoreTests/PauseDetector/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Calibra el ruido de fondo con los `AudioFrame` de los primeros 2 s; después, silencio = RMS por debajo del ruido por un margen de `DetectorConfig`. El ruido se re-estima despacio durante los silencios (sube si la calle se pone ruidosa, sin confundir voz con ruido).
  - Reporta el inicio y la duración del silencio en curso a cada frame; la voz baja por encima del ruido no cuenta como silencio.
  - Lleva la mediana de las pausas entre palabras para `UserBaseline`, empezando por la guardada de sesiones anteriores.
- **Tests:** calibra_ruido_en_los_primeros_segundos, no_marca_silencio_con_voz_baja, reporta_duracion_del_silencio, se_adapta_si_sube_el_ruido_de_fondo
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter PauseDetector`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/PauseDetector/PauseDetectorTests.swift` y `uak red LBK-006`.

## LBK-007 · Paso 2: ScriptAligner sigue el guion aunque cambies palabras o el reconocimiento llegue tarde

- **Type:** feature
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C3 · IDEA §4 paso 2, §5.1 alineador
- **Depends on:** LBK-003
- **Uses contract:** LBK-004
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Aligner/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Aligner/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `ScriptAligner.advance(with: RecognizedWord) -> AlignmentState` compara las últimas 4 a 6 palabras reconocidas contra las siguientes 30 del guion, normalizadas, con coincidencia aproximada. Ordena por `spokenAt`, no por llegada.
  - Ignora muletillas ("eh", "este", "o sea", "pues") para avanzar, pero las cuenta; no salta más de 2 oraciones de golpe; palabras repetidas en el guion no hacen retroceder el puntero.
  - `AlignmentState` reporta los segundos sin avanzar y las muletillas o repeticiones desde el último avance (lo usa el atasco, LBK-029).
- **Tests:** avanza_con_palabras_exactas, tolera_una_palabra_cambiada, no_salta_mas_de_dos_oraciones, ignora_muletillas_pero_las_cuenta, reporta_cuanto_lleva_sin_avanzar
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Aligner`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Aligner/AlignerTests.swift` y `uak red LBK-007`.

## LBK-008 · Paso 3: DoubtDetector capa 1, regla de silencio

- **Type:** feature
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C2 · IDEA §4 paso 3, §5.3 capa 1
- **Depends on:** LBK-003
- **Uses contract:** LBK-006, LBK-007, LBK-030
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/DoubtDetector/DoubtDetector.swift, Packages/LabkiaCore/Sources/LabkiaCore/DoubtDetector/SilenceRule.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/DoubtDetector/SilenceRuleTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `DoubtDetector.decide(silence:alignment:baseline:prior:now:) -> DoubtDecision` combina reglas (esta y el atasco de LBK-029, que se registra después). Regla de silencio: pista si el silencio supera el mayor de 0.9 s y 2.5 × la pausa mediana; 1.4 s en una pausa natural (coma); 2.0 s al final de oración.
  - El prior de una posición multiplica el umbral (tope 40 % de rebaja, nunca por debajo de 0.6 s) y la decisión dice que fue anticipada.
  - Cada decisión trae disparador, motivo legible ("1.3 s callado a media oración") y silencio medido. Determinista: la misma entrada da la misma decisión.
- **Tests:** da_pista_tras_silencio_a_media_oracion, umbral_intermedio_en_comas, no_da_pista_en_pausa_de_fin_de_oracion, usa_la_pausa_mediana_del_usuario, aplica_el_prior_sin_bajar_de_0_6_segundos
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter SilenceRule`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/DoubtDetector/SilenceRuleTests.swift` y `uak red LBK-008`.

## LBK-009 · SessionRecorder: eventos de pista con etiquetas, nunca audio

- **Type:** feature
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C4, C5, C6 · IDEA §5.3 etiquetas, §6 CueEvent y Session, §9 ética
- **Depends on:** LBK-003
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Session/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Session/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Registra un `CueEvent` por traba (id estable de la oración, palabra, disparador, silencio previo, escalón máximo). Cuando el puntero avanza, marca que retomó y los segundos hasta retomar.
  - `CueEvent` es inmutable. Las etiquetas son `CueLabelEvent` que se agregan: implícita ("sobraba probable" si retomó antes de 0.3 s del inicio de la pista; "ayudó" si retomó diciendo las palabras de la pista) y del usuario con `label(event:as:)` desde el resumen. Cambiar la respuesta agrega otra; gana la más reciente.
  - Registra un `CandidateDecision` por cada silencio o atasco candidato (más de 0.5 s), también cuando la decisión fue no dar pista, con sus señales y motivo: así se miden las trabas sin pista y se entrena el modelo.
  - Cierra la `Session` con inicio, fin, duración (del `Clock`), modo, estado, palabras por minuto, muletillas y porcentaje del guion recorrido. `UserBaseline` se recalcula como caché. Todo se guarda por `EventStore` en cuanto ocurre, no al final.
  - Ningún tipo guarda audio.
- **Tests:** registra_evento_con_palabra_y_silencio_previo, marca_que_retomo_cuando_el_puntero_avanza, etiqueta_sobraba_si_retoma_antes_de_0_3_segundos, las_etiquetas_se_agregan_sin_borrar_las_anteriores, registra_decisiones_de_no_dar_pista_en_silencios_candidatos
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter SessionTests`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Session/SessionTests.swift` y `uak red LBK-009`.

## LBK-010 · RehearsalEngine: une pausa, alineador, detector, escalera y sesión

- **Type:** integration
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C2 · IDEA §4 pasos 2 a 4, §5.1 eco y retraso, §14
- **Depends on:** LBK-005, LBK-006, LBK-007, LBK-008, LBK-009
- **Uses contract:** LBK-029, LBK-030, LBK-037
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Engine/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Engine/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `RehearsalEngine` recibe `AudioFrame` y `RecognizedWord`, produce `DoubtDecision` y llamadas a `CueSpeaking`, y registra todo en `SessionRecorder`. Es la única pieza que usan la app, el modo demostración y `Replay`. Recibe un proveedor de priors (neutro por defecto; el real es LBK-030).
  - Escalones corta → media → larga, cada uno tras 1.5 s más de traba. Si el puntero avanza mientras suena una pista, la cancela.
  - La traba sigue mientras el puntero no avance: el nivel del micrófono durante la pista y 200 ms después (eco de la propia pista) no la interrumpe ni reinicia el conteo para el siguiente escalón.
  - Antes de decidir si una pausa es de fin de oración, espera a que llegue una palabra dicha en el último tramo de voz antes del silencio, o hasta 1.5 s (`DetectorConfig`); con reconocimiento lento la pista a media oración llega tarde, pero nunca se dispara una falsa en fin de oración. Sin reconocimiento, decide solo con el audio.
  - Entrega cada frame, palabra y decisión al `SessionJournal` (LBK-037) en cuanto ocurren.
  - Acepta el guion completo o un `PracticePlan` (solo ciertos tramos, cada uno con su oración de contexto).
- **Tests:** emite_corta_media_y_larga_si_sigue_la_traba, cancela_la_pista_si_el_puntero_avanza, no_se_cancela_con_el_audio_de_su_propia_pista, espera_palabras_atrasadas_antes_de_decidir_el_tipo_de_pausa, registra_cada_pista_en_la_sesion
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Engine`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Engine/EngineTests.swift` con `FakeClock` y `FakeCueSpeaker`, y `uak red LBK-010`.

## LBK-011 · Replay: la línea de tiempo del pitch da exactamente dos pistas

- **Type:** integration
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C2 · IDEA §3, §5.3 evaluación, §8
- **Depends on:** LBK-002, LBK-004, LBK-010, LBK-037
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Replay/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Replay/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `TimelineReplayer` reproduce una `Timeline` por `RehearsalEngine` con `FakeClock`, respetando `t` (llegada) y `spoken_at`, sin micrófono, sin simulador y sin red. Si la línea trae `history`, la carga antes como sesiones previas.
  - Con `pitch-labkia-dos-trabas.json` da exactamente las dos pistas de `expected` (segmento, palabra, nivel, disparador), y la pausa de 1.2 s de la oración 3 no da pista aunque las palabras lleguen tarde.
  - `TimelineMetrics`: pistas de sobra, trabas sin pista y retraso entre el umbral y la pista.
  - Es la prueba de aceptación del prototipo.
- **Tests:** la_linea_de_tiempo_del_pitch_produce_dos_pistas, la_pausa_natural_de_la_oracion_3_no_da_pista, la_misma_linea_de_tiempo_da_las_mismas_decisiones, una_sesion_guardada_en_el_diario_se_reproduce_con_las_mismas_decisiones
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Replay`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Replay/ReplayTests.swift` con `FixtureLoader` y `uak red LBK-011`.

## LBK-012 · Paso 5: SessionSummary colorea el guion y encuentra tus 3 puntos de traba

- **Type:** feature
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C4 · IDEA §4 paso 5
- **Depends on:** LBK-003
- **Uses contract:** LBK-009
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Progress/SessionSummary.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/Progress/SessionSummaryTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `SessionSummary.build(session:history:script:)` da pistas por oración y por sección, un estado por oración (dominada, casi, se traba) y las 3 palabras con más trabas de la sesión, ordenadas por gravedad (escalón × tiempo en retomar).
  - Dominada solo tras dos sesiones sin pistas en esa oración en días distintos (días según `Clock`, zona del dispositivo).
- **Tests:** cuenta_pistas_por_segmento, marca_dominado_tras_dos_sesiones_sin_pistas_en_dias_distintos, marca_se_traba_con_pista_larga_en_la_ultima_sesion, lista_las_tres_palabras_con_mas_trabas_de_la_sesion
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter SessionSummary`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Progress/SessionSummaryTests.swift` y `uak red LBK-012`.

## LBK-013 · Adaptador de audio: AVAudioEngine a AudioInput, con cancelación de eco

- **Type:** integration
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1 · IDEA §5.1 eco, §7 spike 1
- **Depends on:** LBK-003, LBK-041
- **Uses contract:** None
- **Paths:** App/Platform/Audio/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `AVAudioSession` en `playAndRecord` con salida a audífonos (incluidos Bluetooth); `AVAudioEngine` con el procesamiento de voz del sistema activado (cancelación de eco) entrega RMS por bloque como `AudioFrame` con `t` del `Clock`.
  - En el hilo de audio solo se calcula RMS y pico, sin reservar memoria ni bloquear; los frames pasan al motor por un búfer acotado. Nada de SwiftData ni del hilo principal ahí (`docs/infra/INFRA.md` §2.12). Informa la ruta de audio actual para el `SessionContext`.
  - El audio nunca se escribe a disco (salvo el modo laboratorio, LBK-040).
  - Sigue escuchando con la pantalla bloqueada (`UIBackgroundModes: audio`, puesto por LBK-041), para ensayar caminando.
  - Maneja interrupciones (llamadas) y cambio de ruta (desconectar audífonos) sin cerrar la app: pausa el ensayo y lo dice.
  - Los parámetros que decida el spike 1 (tamaño de bloque, ruta, eco) quedan en una sola constante comentada con el resultado del spike.
- **Test-First:** no (adaptador de plataforma: se verifica compilando y en iPhone real con `docs/demo/CHECKLIST.md`)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Platform/Audio/EngineAudioInput.swift` que implemente `AudioInput`.

## LBK-014 · Adaptador de voz a texto: Speech en es-MX, en el dispositivo

- **Type:** integration
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C3, C5 · IDEA §5.1 entrada, §7 spike 2
- **Depends on:** LBK-003, LBK-041
- **Uses contract:** None
- **Paths:** App/Platform/Speech/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Implementa `SpeechRecognizing` con el framework Speech en `es-MX`, en el dispositivo (sin red), con la skill `speech-recognition`. Entrega `RecognizedWord` con `spokenAt` (tiempo del audio) y `receivedAt`; los resultados provisionales se reemplazan por los finales, nunca se duplican.
  - Si el reconocedor se detiene en una sesión larga, se reinicia sin cortar el ensayo y el hueco queda marcado en el diario.
  - Si el dispositivo no soporta es-MX sin conexión o faltan los recursos del modelo, lo dice en pantalla y el ensayo sigue solo con silencio (el atasco se apaga).
  - Qué API usar lo decide el spike 2 (Cristopher); mientras, `SpeechTranscriber` de iOS 26 con respaldo a `SFSpeechRecognizer` en el dispositivo, y se anota.
- **Test-First:** no (adaptador de plataforma: se verifica compilando y en iPhone real en modo avión)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Platform/Speech/OnDeviceSpeechRecognizer.swift` que implemente `SpeechRecognizing`.

## LBK-015 · Adaptador de voz de las pistas: AVSpeechSynthesizer pregenerado por palabra

- **Type:** integration
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1 · IDEA §5.2 audio, §7 spike 3
- **Depends on:** LBK-003, LBK-041
- **Uses contract:** LBK-005
- **Paths:** App/Platform/TTS/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Al guardar el guion genera un archivo por oración con `AVSpeechSynthesizer.write(_:toBufferCallback:toMarkerCallback:)` en una voz es-MX y guarda el tiempo de inicio de cada palabra (`SegmentAudio`); nunca sintetiza durante el ensayo. Si se edita una oración, solo se regenera esa.
  - El audio de la oración actual y la siguiente queda precargado en memoria mientras ensayas; nunca se lee disco al dar la pista.
  - `CuePlayer.play(cue)` reproduce solo el tramo del `Cue` con un desvanecido corto, por la misma sesión de audio de LBK-013, y se cancela al instante. Mide y registra la latencia (meta menor de 150 ms).
  - Si falta un archivo, reproduce un tono corto (respaldo de IDEA §7).
- **Test-First:** no (adaptador de plataforma: se verifica compilando y escuchando en iPhone real a volumen bajo)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Platform/TTS/SynthesizedCueSpeaker.swift` que implemente `CueSpeaking`.

## LBK-016 · Almacenamiento: SwiftData de solo agregar, listo para iCloud

- **Type:** integration
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C4, C5, C6 · `docs/data/DATA.md` §1 y §3
- **Depends on:** LBK-003, LBK-041
- **Uses contract:** LBK-009, LBK-030, LBK-037
- **Paths:** App/Platform/Storage/, AppTests/Storage/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Implementa `EventStore` con SwiftData (skill `swiftdata`) para todos los registros de `docs/data/DATA.md` §2. Solo agrega: no hay API para modificar un hecho; las cachés (`TroubleSpot`, `UserBaseline`) se pueden borrar y reconstruir.
  - Esquema compatible con CloudKit desde el día 1: todo atributo opcional o con valor por defecto, sin `@Attribute(.unique)`, relaciones opcionales, sin `.deny`. `VersionedSchema` v1 y un `SchemaMigrationPlan` vacío listo para crecer. Los bloques del flujo usan `@Attribute(.externalStorage)`.
  - El store vive en `Application Support` (entra al respaldo del iPhone); los audios de pistas en `Caches`. Guarda explícitamente tras cada bloque y al pasar a segundo plano.
  - Sincronización con iCloud apagada (`cloudKitDatabase: .none`) hasta LBK-039.
  - Borrar mis datos: borra de verdad todos los registros del usuario (derecho de privacidad).
- **Tests:** guarda_y_lee_cada_tipo_de_registro, el_esquema_cumple_las_reglas_de_cloudkit, una_sesion_cortada_a_la_mitad_se_recupera_al_abrir, el_store_vive_en_application_support_y_los_audios_en_caches
- **Verify:** `bash scripts/test-app.sh StorageTests`
- **Next step:** escribir las pruebas en `AppTests/Storage/StorageTests.swift` y `uak red LBK-016`.

## LBK-017 · Design lock: tres direcciones en capturas, Joahan y Cristopher eligen una

- **Type:** setup
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C4 · IDEA §0 look, §12 design lock, `docs/ios/GUIDE.md` §3
- **Depends on:** LBK-041
- **Uses contract:** None
- **Paths:** DESIGN.md, App/DesignSystem/, App/Features/Root/, App/Assets.xcassets/, docs/design-lock/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Con `/uak-design-lock` adaptado a SwiftUI y las skills `swiftui-expert-skill`, `swiftui-animation` e `ios-accessibility`: tres direcciones dentro del punto de partida de IDEA §0 (azul pastel, motivo de viento, referencias Granola y Wispr Flow). Cada una con capturas del simulador a 390×844 de la pantalla de ensayo y del tablero, en claro y oscuro, en `docs/design-lock/screens/`.
  - Joahan y Cristopher eligen una viendo las capturas (tarea humana). La dirección final no se escribe en este plan.
  - Cumple `docs/ios/GUIDE.md` §3: contraste AA (azul pastel en superficies, azul profundo en texto), modo oscuro, Dynamic Type, viento que reacciona a algo real y se detiene con Reduce Motion.
  - `DESIGN.md` con la dirección elegida, los tokens (incluida la escala de color del mapa de calor, legible para daltonismo) y una fila por pantalla (`Recipe` y `Hero`); `App/DesignSystem/` con colores, tipografía y componentes en SwiftUI.
  - `App/Features/Root/`: navegación con pestañas Guiones, Progreso y Ajustes (Ajustes y Progreso con marcador de posición hasta LBK-028 y LBK-032). Ícono provisional en `App/Assets.xcassets/`.
- **Test-First:** no (design lock: se verifica con capturas y la elección humana)
- **Verify:** `test -s DESIGN.md && ls docs/design-lock/screens/*.png && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** leer IDEA §0 y `docs/ios/GUIDE.md` §3, y abrir granola.ai y wisprflow.ai antes de proponer las tres direcciones.

## LBK-018 · Paso 1 en pantalla: pegar el guion, fecha de presentación, "Pistas listas"

- **Type:** feature
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C3, C6 · IDEA §4 paso 1
- **Depends on:** LBK-004, LBK-005, LBK-017
- **Uses contract:** LBK-015, LBK-016
- **Paths:** App/Features/ScriptEditor/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Recipe: flow · Hero: el guion partido en oraciones numeradas.
  - Pegar texto y tocar Guardar muestra las oraciones numeradas desde 1 y, al terminar de pregenerar el audio, el aviso "Pistas listas". Fecha de presentación opcional.
  - Lista de guiones con su fecha y su preparación; editar un guion conserva el historial de las oraciones que no cambiaron.
  - Estados vacío, generando y error, en español de México.
- **Test-First:** no (pantalla sin lógica: segmentar y construir pistas ya se prueban en LBK-004 y LBK-005)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Features/ScriptEditor/ScriptEditorView.swift` con los componentes de `App/DesignSystem/`.

## LBK-019 · Pasos 2 a 4 en pantalla: ensayo con oración resaltada y pista corta, media y larga

- **Type:** feature
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C2, C3, C6 · IDEA §4 pasos 2 a 4
- **Depends on:** LBK-010, LBK-013, LBK-014, LBK-015, LBK-017, LBK-037
- **Uses contract:** LBK-016, LBK-030
- **Paths:** App/Features/Rehearsal/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Recipe: detail · Hero: la oración actual resaltada.
  - Tocar Ensayar calibra 2 s (lo dice en pantalla) y la oración resaltada avanza con la voz. Al trabarse oye las palabras que siguen y la pantalla marca "Pista corta"; si sigue, "Pista media" y luego "Pista larga". Si la pista fue anticipada por la capa 2, marca "Pista anticipada".
  - Recibe un guion completo o un plan de práctica (LBK-024 lo usa para "lo difícil" y el calentamiento).
  - Tocar Terminar guarda la sesión y abre el resumen.
  - Se usa sin mirar la pantalla: funciona con la pantalla bloqueada y un háptico sutil (desactivable) acompaña cada pista.
  - Los permisos de micrófono y reconocimiento se piden al tocar Ensayar por primera vez, con una pantalla previa que explica para qué; si se niegan, ofrece el modo demostración y el enlace a Ajustes.
- **Test-First:** no (pantalla sin lógica: el comportamiento lo prueban LBK-010 y LBK-011)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Features/Rehearsal/RehearsalView.swift` que observe `RehearsalEngine`.

## LBK-020 · Modo demostración: reproduce la línea de tiempo con "datos de muestra"

- **Type:** feature
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C2 · IDEA §4 plan B, §9 simulado
- **Depends on:** LBK-011, LBK-019
- **Uses contract:** None
- **Paths:** App/Features/Demo/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Un botón "Ver demostración" reproduce `pitch-labkia-dos-trabas.json` (del bundle) en la pantalla de ensayo, a velocidad real, con las dos pistas audibles.
  - La etiqueta "datos de muestra" se ve todo el tiempo.
  - Funciona en el simulador y en modo avión, sin permisos de micrófono. Es lo que usa el revisor de la App Store.
- **Test-First:** no (la reproducción ya la prueba LBK-011; esto es la pantalla)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Features/Demo/DemoModeView.swift` que alimente la vista de ensayo con `TimelineReplayer`.

## LBK-021 · Paso 5 en pantalla: resumen con el guion coloreado y "¿la necesitabas?"

- **Type:** feature
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C4, C6 · IDEA §4 paso 5, §5.3 etiquetas
- **Depends on:** LBK-009, LBK-012, LBK-016, LBK-017
- **Uses contract:** None
- **Paths:** App/Features/Progress/Summary/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Recipe: list · Hero: el guion coloreado (dominada, casi, se traba), con leyenda que no dependa solo del color.
  - Arriba, "Dónde te trabaste": las 3 palabras con más trabas de la sesión, cada una con su oración.
  - Lista de pistas de la sesión; cada una con "¿la necesitabas?" (sí / no), que se guarda con `SessionRecorder.label`. Responder es opcional y rápido.
  - Estado vacío antes del primer ensayo.
- **Test-First:** no (pantalla sin lógica: el resumen lo prueba LBK-012 y las etiquetas LBK-009)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Features/Progress/Summary/SummaryView.swift`.

## LBK-022 · Privacidad verificable: sin red, sin audio guardado, solo Foundation en el núcleo

- **Type:** feature
- **Priority:** P0
- **Estimate:** 30 min
- **Rubric / Spec:** C5 · IDEA §8 C5, §9 ética
- **Depends on:** LBK-041
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Tests/LabkiaCoreTests/Privacy/, scripts/check-privacy.sh
- **Freeze-Allowed:** no
- **Acceptance:**
  - Una prueba del paquete lee las fuentes de `LabkiaCore` y falla si alguna importa algo distinto de Foundation.
  - `scripts/check-privacy.sh` falla si `App/` usa `URLSession` o `Network`, si importa CloudKit fuera de `App/Platform/Sync/`, si escribe audio a disco fuera de `App/Platform/TTS/` (pistas) y de `App/Platform/Lab/` (y todo lo de `Lab/` está dentro de `#if LABKIA_LAB`), o si `Info.plist` tiene excepciones de ATS.
- **Tests:** el_nucleo_solo_importa_foundation, ningun_modelo_guarda_audio
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Privacy && bash scripts/check-privacy.sh`
- **Next step:** escribir `Tests/LabkiaCoreTests/Privacy/PrivacyTests.swift` y `uak red LBK-022`.

## LBK-023 · Paso 6: PracticePlanner arma "lo difícil", el calentamiento del día y el plan hacia la presentación

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C4, C6 · IDEA §4 paso 6, §5.4 plan hacia el día
- **Depends on:** LBK-012, LBK-030
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Progress/PracticePlanner.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/Progress/PracticePlannerTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `PracticePlanner.plan(kind:script:spots:today:presentationDate:)` con tres tipos: lo difícil (tramos "se traba" con la oración anterior como contexto, en orden del guion), calentamiento del día (los peores puntos primero, unos 5 minutos) y plan hacia la fecha (repetición espaciada: lo que fallas vuelve al día siguiente, lo que ya dominas se espacia).
  - Cuarto tipo, ensayo general: el guion completo sin pistas anticipadas (prior neutro), para medir si ya lo dominas solo; el plan hacia la fecha pone uno el día anterior a la presentación y el índice de preparación pesa más sus resultados (LBK-031).
  - Sin puntos débiles devuelve vacío con un motivo ("nada difícil por ahora").
- **Tests:** lo_dificil_trae_los_tramos_en_rojo_con_la_oracion_anterior, el_calentamiento_empieza_por_los_peores_puntos, reparte_los_puntos_debiles_hasta_la_fecha_de_presentacion, lo_dominado_se_espacia_mas, sin_puntos_debiles_devuelve_vacio
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter PracticePlanner`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Progress/PracticePlannerTests.swift` y `uak red LBK-023`.

## LBK-024 · Paso 6 en pantalla: "Ensayar lo difícil", "Calentamiento del día" y el plan diario

- **Type:** feature
- **Priority:** P1
- **Estimate:** 45 min
- **Rubric / Spec:** C4, C6 · IDEA §4 paso 6
- **Depends on:** LBK-019, LBK-021, LBK-023
- **Uses contract:** None
- **Paths:** App/Features/Practice/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Recipe: flow · Hero: el botón del calentamiento del día con los puntos que incluye.
  - Desde el resumen y el tablero: "Ensayar lo difícil" y "Calentamiento del día" abren una sesión de ensayo solo con esos tramos.
  - Si el guion tiene fecha, muestra el plan de hoy y los días que faltan.
- **Test-First:** no (pantalla sin lógica: el plan lo prueba LBK-023)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Features/Practice/PracticeEntryView.swift`.

## LBK-025 · Capa 3: regresión logística con weights.json (apagada hasta tener datos)

- **Type:** feature
- **Priority:** P2
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C2, C6 · IDEA §5.3 capa 3
- **Depends on:** LBK-008, LBK-029, LBK-030
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/DoubtDetector/LogisticDoubtModel.swift, Packages/LabkiaCore/Sources/LabkiaCore/DoubtDetector/DoubtFeatures.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/DoubtDetector/LogisticDoubtModelTests.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/DoubtDetector/weights-ejemplo.json
- **Freeze-Allowed:** no
- **Acceptance:**
  - `DoubtFeatures` calcula las señales de IDEA §5.3 capa 3 en un solo lugar; lo usan el detector y la exportación de señales (LBK-036), así entrenamiento y teléfono nunca difieren.
  - `LogisticDoubtModel` lee `ModelWeights` de un `weights.json` reemplazable sin publicar otra versión. Apagado por defecto: decide la capa 1 + 2 hasta que un `weights.json` validado le gane en la suite (IDEA §5.3).
- **Tests:** lee_los_pesos_de_weights_json, sin_pesos_validos_usa_las_reglas, la_misma_entrada_da_la_misma_probabilidad
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter LogisticDoubtModel`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/DoubtDetector/LogisticDoubtModelTests.swift` y `uak red LBK-025`.

## LBK-026 · Lista de comprobación en iPhone real y video del plan B

- **Type:** demo
- **Priority:** P0
- **Estimate:** 30 min
- **Rubric / Spec:** C1, C2, C5 · IDEA §7, §8, §13
- **Depends on:** None
- **Uses contract:** LBK-019, LBK-020
- **Paths:** docs/demo/
- **Freeze-Allowed:** yes
- **Acceptance:**
  - `docs/demo/CHECKLIST.md`: los 6 pasos de IDEA §4 en iPhone real, con audífonos Bluetooth y con cable, con la pantalla bloqueada, caminando en la calle y en modo avión, y qué anotar en cada uno (latencia de la pista, pistas de sobra, trabas sin pista, si la pista se canceló sola).
  - Pruebas de datos: cerrar la app a la fuerza a media sesión y verificar que se recupera; borrar y reinstalar con iCloud encendido y verificar que todo regresa; exportar todo y restaurar.
  - Se escribe desde IDEA §4 y §8 sin esperar las pantallas; se ajusta cuando LBK-019 y LBK-020 se integran.
  - `docs/demo/README.md` dice cómo grabar el video del modo demostración (v1 y final) y dónde queda.
- **Test-First:** no (documento de demostración)
- **Verify:** `test -s docs/demo/CHECKLIST.md && test -s docs/demo/README.md`
- **Next step:** escribir `docs/demo/CHECKLIST.md` siguiendo IDEA §4 y §8.

## LBK-027 · README del producto: correr la demo sin micrófono en 5 minutos

- **Type:** docs
- **Priority:** P0
- **Estimate:** 30 min
- **Rubric / Spec:** C4 · IDEA §0, §9
- **Depends on:** LBK-020
- **Uses contract:** None
- **Paths:** README.md
- **Freeze-Allowed:** yes
- **Acceptance:**
  - En inglés: qué es Labkia, capturas reales, requisitos (macOS, Xcode, `brew install xcodegen`), `xcodegen generate`, cómo correr las pruebas del núcleo, `labkia-eval` y el modo demostración sin micrófono ni llaves.
  - Dice qué números están medidos y cuáles no (los umbrales del detector no lo están hasta que los ajuste la suite y el teléfono).
- **Test-First:** no (documentación)
- **Verify:** `grep -q xcodegen README.md && grep -q "swift test" README.md`
- **Next step:** escribir `README.md` desde un clon limpio, siguiendo los pasos tal cual.

## LBK-028 · Lista para la App Store: privacidad, notas de revisión y capturas

- **Type:** docs
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C5 · `docs/ios/GUIDE.md` §4, IDEA §9
- **Depends on:** LBK-020, LBK-021, LBK-022, LBK-035
- **Uses contract:** None
- **Paths:** docs/app-store/, App/Features/Settings/
- **Freeze-Allowed:** yes
- **Acceptance:**
  - Auditoría con la skill `app-store-review` contra el build actual, con fecha y fuente de cada requisito; los bloqueos se separan de los arreglos menores y cada bloqueo se vuelve tarea con `uak followup`.
  - `docs/app-store/privacy-policy.md`: política corta en español (audio procesado en el teléfono y descartado, sin red, sin cuentas, eventos de pista solo en el teléfono, exportación opcional que el usuario comparte por su cuenta). `App/Features/Settings/` la muestra dentro de la app y enlaza la exportación (LBK-035).
  - `docs/app-store/CHECKLIST.md`: respuestas de la etiqueta de privacidad (el iCloud privado del usuario no cuenta como recolección porque el equipo no tiene acceso; decidir si la exportación compartida sí), clasificación por edad, notas para el revisor (cómo probar sin micrófono con el modo demostración), nombre y subtítulo de hasta 30 caracteres, y la lista de capturas de 6.9 pulgadas.
  - La etiqueta de privacidad, `PrivacyInfo.xcprivacy` y lo que hace la app dicen lo mismo.
- **Test-First:** no (documentación y una pantalla de ajustes sin lógica)
- **Verify:** `test -s docs/app-store/CHECKLIST.md && test -s docs/app-store/privacy-policy.md && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** cargar la skill `app-store-review` y abrir las fuentes de `docs/ios/GUIDE.md` §4.

## LBK-029 · Capa 1: regla de atasco (te trabas diciendo "eeeh…" sin quedarte callado)

- **Type:** feature
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C2 · IDEA §5.3 capa 1, atasco
- **Depends on:** LBK-008
- **Uses contract:** LBK-007
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/DoubtDetector/StallRule.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/DoubtDetector/StallRuleTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Pista con disparador `atasco` si el puntero no avanza en 3.0 s y lo dicho en ese tiempo son muletillas o repeticiones (`AlignmentState`). Se registra en `DoubtDetector` junto a la regla de silencio; la que se cumple primero dispara.
  - Palabras nuevas con sentido (improvisación) no cuentan como atasco, ni tampoco voz sin palabras reconocidas (un hipo del reconocedor). Sin reconocimiento disponible, la regla no dispara.
  - El prior de la capa 2 también acorta los 3.0 s en los puntos conocidos (mismo tope y piso proporcional).
- **Tests:** da_pista_si_se_atora_con_muletillas_sin_avanzar, no_da_pista_si_improvisa_con_palabras_nuevas, sin_reconocimiento_no_dispara_atasco
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter StallRule`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/DoubtDetector/StallRuleTests.swift` y `uak red LBK-029`.

## LBK-030 · Capa 2, te conoce: TroubleMap y prior por posición

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C6 · IDEA §5.3 capa 2
- **Depends on:** LBK-003
- **Uses contract:** LBK-009
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Adaptive/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Adaptive/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `TroubleMap.update(with: Session)` acumula por guion, oración estable y palabra: trabas con olvido (cada sesión sin traba ahí pesa la mitad), escalón típico y segundos típicos hasta retomar. Las etiquetas "sobraba" del usuario restan.
  - `TroubleMap.prior(for:)` da un `PositionPrior`: factor de umbral (hasta 40 % menos, nunca por debajo de 0.6 s) y escalón inicial media si la corta nunca bastó ahí en las últimas sesiones. Un guion nuevo o una oración editada dan el prior neutro.
  - Implementa el proveedor de priors que recibe `RehearsalEngine`.
- **Tests:** acumula_trabas_por_palabra_entre_sesiones, olvida_a_la_mitad_cada_sesion_sin_traba, baja_el_umbral_donde_ya_te_trabaste_con_tope_del_40_por_ciento, empieza_en_media_si_la_corta_nunca_basto_ahi, un_guion_nuevo_no_tiene_prior
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Adaptive`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Adaptive/AdaptiveTests.swift` y `uak red LBK-030`.

## LBK-031 · InsightsEngine: el análisis de dónde fallas, entre sesiones

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C4 · IDEA §5.4
- **Depends on:** LBK-003, LBK-030
- **Uses contract:** LBK-009, LBK-012
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Progress/Insights/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Progress/Insights/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `InsightsEngine.analyze(script:sessions:map:today:)` devuelve `Insights`: mapa de calor por palabra (últimas sesiones), puntos de traba ordenados por gravedad (frecuencia con olvido × escalón × tiempo en retomar), patrones (transiciones entre secciones, inicio de oración, media idea), muletillas por minuto, velocidad por sección frente a tu promedio, tendencia de trabas por sesión y por sección, y si cada punto mejora sin ayuda.
  - Índice de preparación explicado (porcentaje dominado, puntos abiertos y el último ensayo general sin pistas anticipadas, que pesa más) y días hasta la presentación. Sin sesiones devuelve "sin datos todavía", nunca ceros inventados.
  - Cada patrón trae una frase en español lista para mostrar ("Te trabas más al cambiar de sección: 5 de tus 8 trabas").
- **Tests:** ordena_los_puntos_de_traba_por_gravedad, detecta_que_las_transiciones_son_el_punto_debil, calcula_la_tendencia_de_trabas_por_sesion, cuenta_muletillas_por_minuto, sin_sesiones_dice_sin_datos_en_vez_de_cero
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Insights`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Progress/Insights/InsightsTests.swift` y `uak red LBK-031`.

## LBK-032 · Tablero "Tu progreso": mapa de calor, puntos de traba, tendencias y preparación

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C4, C6 · IDEA §5.4
- **Depends on:** LBK-016, LBK-017, LBK-031
- **Uses contract:** LBK-024
- **Paths:** App/Features/Progress/Dashboard/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Recipe: dashboard · Hero: el guion como mapa de calor por palabra; tocar una palabra muestra su historia (trabas por sesión, escalón, si mejora sin ayuda) y "Practicar este punto".
  - Tarjetas: tus puntos de traba, patrones (con la frase de `Insights`), tendencia con Swift Charts (trabas por sesión y por sección), muletillas por minuto y preparación con los días que faltan.
  - Gráficas accesibles: descripción para VoiceOver y gráfica de audio; escala de color legible para daltonismo (`DESIGN.md`).
  - Estado "sin datos todavía" con una invitación a ensayar, nunca gráficas vacías.
- **Test-First:** no (pantalla sin lógica: el análisis lo prueba LBK-031)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Features/Progress/Dashboard/DashboardView.swift` con los tokens de `App/DesignSystem/`.

## LBK-033 · Suite de evaluación: siete líneas de tiempo con los casos difíciles

- **Type:** contract
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C2, C3, C6 · IDEA §5.3 evaluación
- **Depends on:** LBK-002
- **Uses contract:** LBK-003
- **Paths:** Fixtures/eval/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Siete líneas de tiempo sobre el guion del pitch, con el formato de IDEA §6 y su `expected`: atasco con "eeeh" sin silencio; pausa natural en coma (no da pista); calle con ruido que sube a mitad (no da pista falsa); reconocimiento lento de 1.5 s (la pausa de fin de oración no da pista); improvisación con palabras nuevas (no da pista); paráfrasis de una oración (el puntero sigue); la misma traba en tres sesiones (`history`; en la tercera da "Pista anticipada" antes).
  - `Fixtures/eval/README.md` explica cada caso y de dónde sale cada número esperado.
- **Test-First:** no (son datos; los consumen LBK-034 y las pruebas de cada módulo)
- **Verify:** `for f in Fixtures/eval/*.json; do python3 -m json.tool "$f" > /dev/null || exit 1; done && test "$(ls Fixtures/eval/*.json | wc -l)" -ge 7 && test -s Fixtures/eval/README.md`
- **Next step:** escribir `Fixtures/eval/README.md` con los siete casos y luego cada JSON.

## LBK-034 · labkia-eval: corre toda la suite y reporta las métricas del detector

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C2, C6 · IDEA §5.3 evaluación
- **Depends on:** LBK-011, LBK-029, LBK-030, LBK-033
- **Uses contract:** None
- **Paths:** Packages/LabkiaCore/Sources/LabkiaEval/, Packages/LabkiaCore/Sources/LabkiaCore/Evaluation/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Evaluation/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `SuiteRunner` (en el núcleo, probado) reproduce todas las líneas de `Fixtures/timelines/` y `Fixtures/eval/` y compara con `expected`.
  - `swift run --package-path Packages/LabkiaCore labkia-eval Fixtures` imprime una tabla por línea y el total: pistas de sobra por sesión, trabas sin pista, retraso medio entre el umbral y la pista, y precisión de la "Pista anticipada". `--check` sale con 1 si falta o sobra una pista esperada; `--json` para comparar dos versiones de `DetectorConfig`.
- **Tests:** evalua_toda_la_suite_y_falla_si_falta_una_pista_esperada, el_reporte_trae_sobra_faltan_y_retraso
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Evaluation && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Evaluation/EvaluationTests.swift` y `uak red LBK-034`.

## LBK-035 · Exportar una línea de tiempo con permiso, sin audio ni texto libre

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C5, C6 · IDEA §5.3 etiquetas, §9 ética
- **Depends on:** LBK-017, LBK-037
- **Uses contract:** LBK-009
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Export/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Export/, App/Features/Export/
- **Freeze-Allowed:** no
- **Acceptance:**
  - El diario (LBK-037) ya guarda todo en el teléfono. `TimelineExporter` convierte sesiones del diario en líneas de tiempo para compartir con el equipo, solo con el interruptor "Ayudar a mejorar Labkia" encendido (apagado por defecto).
  - La línea exportada guarda posiciones del guion, marcas de muletilla y "fuera de guion" y las etiquetas de cada pista; nunca audio ni las palabras dichas fuera del guion.
  - `App/Features/Export/`: lista de sesiones exportables y la hoja de compartir del sistema; nada sale del teléfono sin que el usuario la comparta.
- **Tests:** exporta_sin_audio_ni_texto_libre, cambia_palabras_fuera_del_guion_por_una_marca, la_linea_exportada_se_reproduce_con_las_mismas_decisiones
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Export && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Export/ExportTests.swift` y `uak red LBK-035`.

## LBK-036 · Entrenar la capa 3 fuera de la app, con la regla de que solo entra si gana

- **Type:** feature
- **Priority:** P2
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C2, C6 · IDEA §5.3 capa 3
- **Depends on:** LBK-025, LBK-034, LBK-035
- **Uses contract:** None
- **Paths:** tools/model/, Packages/LabkiaCore/Sources/LabkiaCore/Evaluation/FeatureExport.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/Evaluation/FeatureExportTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - `labkia-eval --features salida.csv carpeta/` escribe las señales de `DoubtFeatures` y la etiqueta de cada momento candidato, para líneas exportadas y de la suite.
  - `tools/model/train.py`, solo biblioteca estándar de Python (sin dependencias nuevas): regresión logística, validación dejando fuera una sesión a la vez, y un reporte comparado con las capas 1 + 2. Escribe `weights.json` solo si gana en pistas de sobra sin perder trabas, con al menos 30 sesiones reales; si no, lo dice y no escribe nada.
  - `tools/model/README.md` explica el flujo: exportar con permiso → etiquetar → entrenar → `labkia-eval --check` → reemplazar `weights.json`.
- **Tests:** la_exportacion_de_senales_coincide_con_lo_que_ve_el_detector
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter FeatureExport && python3 -I tools/model/train.py --selftest`
- **Next step:** escribir la prueba en `Tests/LabkiaCoreTests/Evaluation/FeatureExportTests.swift` y `uak red LBK-036`.

## LBK-037 · SessionJournal: el ensayo se guarda mientras pasa y nada se pierde si la app se cierra

- **Type:** feature
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C4, C6 · `docs/data/DATA.md` §1 principios 2, 4 y 5
- **Depends on:** LBK-003
- **Uses contract:** LBK-009
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Journal/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Journal/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `SessionJournal` abre una sesión con su `SessionContext` completo (versión de la app y del motor, `DetectorConfig` entero, iPhone, iOS, ruta de audio, reconocedor) y recibe frames (RMS y pico cada 20 ms), palabras y decisiones.
  - Escribe un `StreamChunk` inmutable cada 2 s y al pasar a segundo plano, por `EventStore`. Un bloque escrito nunca se reescribe.
  - Al abrir, una sesión sin cierre se marca "interrumpida" con todo lo que alcanzó a guardarse, y se puede ver en el resumen.
  - `journal.timeline(for:)` convierte una sesión guardada en `Timeline`, para reproducirla con `TimelineReplayer` y re-evaluarla con un motor nuevo.
- **Tests:** guarda_el_flujo_en_bloques_cada_dos_segundos, nunca_reescribe_un_bloque_ya_guardado, recupera_una_sesion_interrumpida_al_abrir, guarda_el_contexto_completo_de_la_sesion, el_diario_se_convierte_en_una_timeline
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Journal`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Journal/JournalTests.swift` con `FakeClock` e `InMemoryEventStore`, y `uak red LBK-037`.

## LBK-038 · Exportar todo y restaurar, sin duplicar nada

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C5, C6 · `docs/data/DATA.md` §3
- **Depends on:** LBK-009, LBK-017, LBK-037
- **Uses contract:** LBK-016
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Backup/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Backup/, App/Features/Backup/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `BackupArchive` empaca todos los registros del usuario en un archivo versionado; `RecordMerger` lo restaura mezclando por id UUIDv7, así restaurar dos veces o restaurar sobre datos existentes no duplica nada. Lo usa también la sincronización (LBK-039).
  - Abre respaldos de versiones anteriores del esquema.
  - `App/Features/Backup/`: "Exportar todo" a la hoja de compartir del sistema y "Restaurar" desde Archivos, con un resumen de lo que se agregó.
- **Tests:** el_respaldo_incluye_todos_los_registros, restaurar_dos_veces_no_duplica_nada, abre_respaldos_de_versiones_anteriores
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Backup && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** escribir las pruebas en `Tests/LabkiaCoreTests/Backup/BackupTests.swift` y `uak red LBK-038`.

## LBK-039 · iCloud privado: si pierdes el teléfono, tus ensayos regresan

- **Type:** integration
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C5, C6 · `docs/data/DATA.md` §3 punto 2
- **Depends on:** LBK-016, LBK-038
- **Uses contract:** None
- **Paths:** App/Platform/Sync/, App/Labkia.entitlements, AppTests/Sync/, docs/data/CLOUDKIT.md
- **Freeze-Allowed:** no
- **Acceptance:**
  - Requiere la membresía de pago de Cristopher (tarea humana H6); el contenedor de iCloud vive en su equipo. Activa iCloud con CloudKit en la base privada del contenedor de Labkia y cambia el `ModelConfiguration` de LBK-016 a sincronizar.
  - Inicializa el esquema de CloudKit en Desarrollo (con un paso de depuración que lo crea completo) y deja escrito en `docs/data/CLOUDKIT.md` cómo publicarlo en Producción desde la consola de CloudKit (tarea humana H9) antes del primer TestFlight con iCloud; sin eso la sincronización falla en silencio fuera de Xcode.
  - Como CloudKit no garantiza unicidad, deduplica por id con `RecordMerger` (LBK-038) al recibir cambios; al ser hechos de solo agregar, mezclar es unir.
  - Sin cuenta de iCloud o sin espacio, la app sigue guardando en el teléfono y lo dice en Ajustes ("Solo en este iPhone"). Con iCloud muestra cuándo fue el último respaldo.
  - El equipo no tiene acceso a esos datos (etiqueta de privacidad: "Datos no recolectados").
- **Tests:** deduplica_registros_repetidos_que_llegan_de_icloud, sin_icloud_sigue_guardando_en_el_telefono
- **Verify:** `bash scripts/test-app.sh SyncTests && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** pedir a Cristopher que cree el contenedor de iCloud en su equipo de pago.

## LBK-040 · Modo laboratorio (solo builds de desarrollo): grabar el audio de los ensayos del equipo

- **Type:** feature
- **Priority:** P1
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C2, C6 · `docs/data/DATA.md` §2
- **Depends on:** LBK-013, LBK-037
- **Uses contract:** None
- **Paths:** App/Platform/Lab/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Solo compila con `LABKIA_LAB` (Debug, al correr desde Xcode en los iPhone de Joahan y Cristopher); no existe en Release ni en TestFlight.
  - Con el interruptor por sesión y un aviso rojo visible ("Grabando audio · laboratorio"), guarda el audio comprimido (AAC) junto al diario de la sesión, en el teléfono, y se puede pasar a la Mac por la hoja de compartir.
  - Para qué sirve: si cambia el tamaño de bloque, el reconocedor o las señales del modelo, el equipo puede regenerar líneas de tiempo desde el audio real en vez de perder esas sesiones, y etiquetar con precisión.
- **Test-First:** no (adaptador de plataforma solo de desarrollo: se verifica compilando en Debug y Release y con `scripts/check-privacy.sh`)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -configuration Release -destination 'generic/platform=iOS Simulator' build && xcodebuild -scheme Labkia -configuration Debug -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Platform/Lab/LabAudioRecorder.swift` dentro de `#if LABKIA_LAB`.

## LBK-042 · TestFlight desde la semana 2: archivar y subir con un comando

- **Type:** setup
- **Priority:** P0
- **Estimate:** 45 min
- **Rubric / Spec:** C5 · `docs/infra/INFRA.md` §2 (3, 10, 16, 17)
- **Depends on:** LBK-041
- **Uses contract:** LBK-020
- **Paths:** scripts/archive.sh, scripts/ExportOptions.plist, docs/release/
- **Freeze-Allowed:** yes
- **Acceptance:**
  - `scripts/archive.sh` (lo corre Cristopher, titular de la membresía, en su Mac): revisa herramientas, genera el proyecto, pone el número de build en `git rev-list --count HEAD`, archiva en Release y sube a App Store Connect con la llave de API leída del llavero de la Mac (nunca de un archivo del repositorio).
  - Se niega a subir si hay cambios sin commit, si `main` local no coincide con `origin/main` o si `scripts/check-privacy.sh` falla.
  - `docs/release/README.md`: cómo crear la llave de API y guardarla en el llavero, cómo invitar a Joahan como tester interno, cuándo enviar a revisión beta (antes del 20 de diciembre) y las notas de cada build.
- **Test-First:** no (script de distribución: se verifica con `bash -n` y una corrida en seco)
- **Verify:** `bash -n scripts/archive.sh && bash scripts/archive.sh --dry-run && test -s docs/release/README.md`
- **Next step:** escribir `scripts/archive.sh` con `--dry-run` primero.

## LBK-043 · Diagnóstico sin terceros: Logger, signposts de latencia y MetricKit

- **Type:** feature
- **Priority:** P1
- **Estimate:** 45 min
- **Rubric / Spec:** C1, C5 · `docs/infra/INFRA.md` §2 (11, 13)
- **Depends on:** LBK-041
- **Uses contract:** LBK-013, LBK-015
- **Paths:** App/Platform/Diagnostics/
- **Freeze-Allowed:** no
- **Acceptance:**
  - `os.Logger` con categorías (audio, voz, motor, almacenamiento, sincronización); nada de texto del usuario en los registros.
  - Signposts para medir en Instruments la latencia decisión → primer sonido de la pista y el tiempo de cada guardado del diario.
  - Suscriptor de MetricKit que guarda en el teléfono los reportes de diagnóstico (fallos, cuelgues, energía) y entra al "Exportar todo"; sin SDKs de terceros ni red.
  - `docs/demo/CHECKLIST.md` se apoya en esto para anotar latencia, batería y temperatura por 30 min de ensayo.
- **Test-First:** no (instrumentación de plataforma: se verifica compilando y con Instruments en iPhone real)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** crear `App/Platform/Diagnostics/Log.swift` con las categorías.
