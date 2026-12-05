# Backlog published on claims (uak plan)

Append-only; added to .uak/TASKS.md from main. Why: adding tasks never waits for a PR.

## LBK-044 · PauseDetector: la readaptación del ruido no sube con voz suave (solo baja o deriva poco), estabilidad 3 s y calibración con percentil 20 (follow-up of LBK-006)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-006
- **Follow-up of:** LBK-006
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/PauseDetector/, Packages/LabkiaCore/Tests/LabkiaCoreTests/PauseDetector/
- **Freeze-Allowed:** no
- **Acceptance:**
  - PauseDetector: la readaptación del ruido no sube con voz suave (solo baja o deriva poco), estabilidad 3 s y calibración con percentil 20
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter PauseDetector`

## LBK-045 · SessionJournal: begin guarda lo pendiente de la sesión anterior antes de empezar otra (follow-up of LBK-037)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-037
- **Follow-up of:** LBK-037
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Journal/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Journal/
- **Freeze-Allowed:** no
- **Acceptance:**
  - SessionJournal: begin guarda lo pendiente de la sesión anterior antes de empezar otra
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Journal`

## LBK-046 · SessionSummary: solo cuentan como días limpios las oraciones que la sesión alcanzó (interrumpidas y oraciones nuevas no dominan por error) (follow-up of LBK-012)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-012
- **Follow-up of:** LBK-012
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Progress/SessionSummary.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/Progress/SessionSummaryTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - SessionSummary: solo cuentan como días limpios las oraciones que la sesión alcanzó (interrumpidas y oraciones nuevas no dominan por error)
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter SessionSummary`

## LBK-047 · Alineador: una palabra improvisada corta (y, de, la) no salta adelante; el contexto exige palabras cercanas y no cortas (follow-up of LBK-007)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-007
- **Follow-up of:** LBK-007
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Aligner/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Aligner/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Alineador: una palabra improvisada corta (y, de, la) no salta adelante; el contexto exige palabras cercanas y no cortas
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Aligner`

## LBK-048 · La pestaña Guiones muestra ScriptsScreen (LBK-018) (follow-up of LBK-017)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-017
- **Follow-up of:** LBK-017
- **Paths:** DESIGN.md, App/DesignSystem/, App/Features/Root/, App/Assets.xcassets/, docs/design-lock/
- **Freeze-Allowed:** no
- **Acceptance:**
  - La pestaña Guiones muestra ScriptsScreen (LBK-018)
- **Verify:** `test -s DESIGN.md && ls docs/design-lock/screens/*.png && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-049 · Botón Ensayar en el guion y en el boleto abre el ensayo (LBK-019) (follow-up of LBK-018)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-018
- **Follow-up of:** LBK-018
- **Paths:** App/Features/ScriptEditor/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Botón Ensayar en el guion y en el boleto abre el ensayo (LBK-019)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-050 · Bug: la app se cae al sonar la primera pista (búfer mono en reproductor estéreo) (follow-up of LBK-015)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-015
- **Follow-up of:** LBK-015
- **Paths:** App/Platform/TTS/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Bug: la app se cae al sonar la primera pista (búfer mono en reproductor estéreo)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-051 · Bug: salir de la demo mientras se prepara deja sonando el audio (follow-up of LBK-020)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-020
- **Follow-up of:** LBK-020
- **Paths:** App/Features/Demo/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Bug: salir de la demo mientras se prepara deja sonando el audio
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-052 · «Ver demostración» en el estado vacío y al negar el micrófono (LBK-020) (follow-up of LBK-018)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-018
- **Follow-up of:** LBK-018
- **Paths:** App/Features/ScriptEditor/
- **Freeze-Allowed:** no
- **Acceptance:**
  - «Ver demostración» en el estado vacío y al negar el micrófono (LBK-020)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-053 · ScriptsScreen recibe la biblioteca de afuera para compartir el store con Progreso (follow-up of LBK-018)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-018
- **Follow-up of:** LBK-018
- **Paths:** App/Features/ScriptEditor/
- **Freeze-Allowed:** no
- **Acceptance:**
  - ScriptsScreen recibe la biblioteca de afuera para compartir el store con Progreso
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-054 · Pestaña Progreso: tablero con el store compartido y «Practicar» abre el ensayo (follow-up of LBK-017)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-017
- **Follow-up of:** LBK-017
- **Paths:** DESIGN.md, App/DesignSystem/, App/Features/Root/, App/Assets.xcassets/, docs/design-lock/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Pestaña Progreso: tablero con el store compartido y «Practicar» abre el ensayo
- **Verify:** `test -s DESIGN.md && ls docs/design-lock/screens/*.png && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-055 · Voz de las pistas: Voz personal del usuario (permiso de iOS) y, si no hay, la mejor voz es-MX instalada (Mejorada/Premium) (follow-up of LBK-050)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-050
- **Follow-up of:** LBK-050
- **Paths:** App/Platform/TTS/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Voz de las pistas: Voz personal del usuario (permiso de iOS) y, si no hay, la mejor voz es-MX instalada (Mejorada/Premium)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-056 · Avance anticipado: con voz activa el resaltado avanza a tu ritmo hasta 4 palabras y nunca cruza la oración; se corrige al confirmar el reconocedor (follow-up of LBK-019)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-019
- **Follow-up of:** LBK-019
- **Paths:** App/Features/Rehearsal/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Avance anticipado: con voz activa el resaltado avanza a tu ritmo hasta 4 palabras y nunca cruza la oración; se corrige al confirmar el reconocedor
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## LBK-057 · Audio del laboratorio blindado: protección de archivo completa, fuera de respaldos, borrado tras exportar y nunca en Release (follow-up of LBK-040)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-040
- **Follow-up of:** LBK-040
- **Paths:** App/Platform/Lab/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Audio del laboratorio blindado: protección de archivo completa, fuera de respaldos, borrado tras exportar y nunca en Release
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -configuration Release -destination 'generic/platform=iOS Simulator' build && xcodebuild -scheme Labkia -configuration Debug -destination 'generic/platform=iOS Simulator' build`

## LBK-058 · Tablero: botón Practicar abre la pantalla de práctica (PracticeEntryView) del guion elegido (follow-up of LBK-032)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-032
- **Follow-up of:** LBK-032
- **Paths:** App/Features/Progress/Dashboard/
- **Freeze-Allowed:** no
- **Acceptance:**
  - Tablero: botón Practicar abre la pantalla de práctica (PracticeEntryView) del guion elegido
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
## LBK-059 · El puntero no se adelanta ni se atora con siglas, nombres largos y palabras repetidas

- **Type:** fix
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1 · IDEA §5.1 · feedback de Cristopher en iPhone (2026-11-30)
- **Depends on:** None
- **Uses contract:** LBK-035
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Aligner/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Aligner/, Fixtures/eval/
- **Freeze-Allowed:** yes
- **Acceptance:** Contexto: en un pitch real (Cristopher, iPhone 15) el tramo con el nombre largo de una ley y su sigla entre paréntesis coincidió con pistas adelantadas ("aún ni llegaba a lo que me estaba ayudando") y una traba real sin ayuda. Que la causa sea el alineador es **[Por validar]**: primero, si se puede, reproducir localmente la sesión real del iPhone (exportar su línea de tiempo, LBK-035, o el modo laboratorio) **sin subirla al repositorio**. El guion real es de un cliente y **no entra al repositorio**: el caso se reproduce con un guion sintético con los mismos rasgos., Caso nuevo en la suite, `Fixtures/eval/siglas-y-nombre-largo.json` (generado por `make_eval_timelines.py`, documentado en `Fixtures/eval/README.md`): un guion de 6–8 oraciones con un nombre de ley de 10+ palabras, su sigla entre paréntesis ("(LFPIORPI)"), "mejor conocida como …", y palabras comunes que se repiten más adelante ("ley", "de", "la", "proceso", "departamento"). El orador lo lee de corrido; el reconocedor deletrea o parte la sigla ("ele efe pe", "LF PIO RPI") y cambia 1–2 palabras del nombre largo. Esperado: **ninguna pista**., Una sigla, un número o un tramo que el reconocedor no puede transcribir no deja el puntero atorado: si lo que sigue coincide con el guion, el puntero avanza a esa posición., Una palabra común no hace saltar el puntero a una aparición posterior: un salto necesita que las palabras recientes confirmen el contexto (hoy basta una coincidencia para saltar hasta 3 palabras; revisar que eso no adelante el puntero sobre palabras vacías)., Lo que el usuario dice dentro de un paréntesis o sigla nunca cuenta como muletilla ni repetición para la regla de atasco., Sin cambios en `DetectorConfig` (eso es de LBK-060 y LBK-062) ni en `TextNormalization`: `Segment.stableID` es el texto normalizado y de él cuelgan TroubleMap, CueEvent y las sesiones guardadas; el arreglo vive en `Aligner/`.
- **Tests:** `no_se_atora_en_una_sigla_deletreada`, `avanza_despues_de_un_tramo_irreconocible`, `no_salta_a_una_aparicion_posterior_de_una_palabra_comun`, `lo_dicho_en_una_sigla_no_cuenta_como_muletilla`
- **Test-First:** yes
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter Aligner && python3 -I Fixtures/eval/make_eval_timelines.py --check && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures`
- **Next step:** escribir el guion sintético y la línea de tiempo del caso, y las cuatro pruebas del alineador; `uak red LBK-059`.

## LBK-060 · La pista se calla cuando vuelves a hablar y no se repite sin parar

- **Type:** fix
- **Priority:** P0
- **Estimate:** 60 min
- **Rubric / Spec:** C1 · IDEA §5.2, §5.3 · feedback de Cristopher en iPhone (2026-11-30)
- **Depends on:** LBK-059
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Engine/, Packages/LabkiaCore/Sources/LabkiaCore/Cues/, Packages/LabkiaCore/Sources/LabkiaCore/Models/DetectorConfig.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/Engine/, Packages/LabkiaCore/Tests/LabkiaCoreTests/Cues/
- **Freeze-Allowed:** yes
- **Acceptance:** Contexto: hoy una traba sube corta → media → larga cada 1.5 s y **solo un avance del puntero la cancela** (`RehearsalEngine`: "el micrófono no la interrumpe"). Si el usuario sigue hablando pero el puntero no avanza, la pista lo interrumpe y "no se calla", y repite la ayuda demasiadas veces., Cada comportamiento nuevo va detrás de un campo nuevo de `DetectorConfig` cuyo valor por defecto **conserva el de hoy** (así `v0`, las pruebas existentes como `emite_corta_media_y_larga_si_sigue_la_traba` y `no_se_cancela_con_el_audio_de_su_propia_pista`, y las sesiones guardadas no cambian; decodificación tolerante, `docs/data/DATA.md` §1.7). LBK-062 los enciende en `v1`:, `cancelOnResumedVoice` (hoy `false`): si el usuario vuelve a hablar (palabras reconocidas que no son el eco de la propia pista, o voz sostenida pasado `echoTailSeconds` tras el fin de la pista), la pista en curso se cancela y no sube de escalón., `maxCuesPerEpisode` (hoy 3): tope de pistas por traba, contando la primera y cada escalón., `cueCooldownSeconds` (hoy 0): tras una pista, no hay otra en la misma oración hasta que el puntero avance una oración o pase ese tiempo., Una traba real sigue recibiendo ayuda: el caso `atasco-muletillas` y las dos trabas del pitch siguen dando su pista., Las pruebas nuevas usan una configuración con los campos encendidos; la suite (`labkia-eval`, con `v0`) sigue igual. Los casos de eval con estos campos encendidos los agrega LBK-062.
- **Tests:** `se_calla_cuando_vuelves_a_hablar`, `el_eco_de_la_pista_no_la_cancela`, `respeta_el_tope_de_pistas_por_traba`, `no_repite_pista_en_la_misma_oracion_durante_el_enfriamiento`, `una_traba_real_tras_una_pista_falsa_recibe_ayuda`
- **Test-First:** yes
- **Verify:** `swift test --package-path Packages/LabkiaCore && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures`
- **Next step:** escribir las cinco pruebas del motor con `FakeClock` y `FakeCueSpeaker`; `uak red LBK-060`.

## LBK-061 · Una pista sutil: voz más suave, volumen bajo y modo solo pantalla

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C4, C6 · IDEA §5.2 · DESIGN.md · feedback de Cristopher en iPhone (2026-11-30): "la voz es muy molesta", "no se siente sutil"
- **Depends on:** None
- **Paths:** App/Platform/TTS/, App/Features/Rehearsal/
- **Freeze-Allowed:** yes
- **Acceptance:** La pista suena como un susurro de apoyo, no como un anuncio: volumen de la pista por debajo de la voz del usuario (por defecto ~40 % del volumen del sistema), entrada con fundido corto, sin el tono de 880 Hz antes de la palabra por defecto., Voz: si no hay una voz en español Mejorada o Premium instalada, el ensayo lo dice una vez con un enlace a Ajustes → Accesibilidad → Contenido leído → Voces (no se descarga nada sin el usuario); la Voz personal sigue teniendo prioridad (LBK-055)., En la pantalla del ensayo, un control rápido y discreto: **Voz / Solo pantalla** y volumen de la pista. "Solo pantalla" muestra la pista grande, legible a 1 m, sin sonido. Se recuerda entre ensayos (`@AppStorage`)., La pista en pantalla se apaga sola al retomar (sigue a `EngineOutput.cancelled`)., Textos en `Rehearsal.xcstrings`; capturas claro/oscuro en `.uak-shots/LBK-061/`; probada en iPhone real con la lista de `docs/demo/CHECKLIST.md`.
- **Tests:** `la_preferencia_solo_pantalla_no_reproduce_audio`, `el_volumen_de_la_pista_se_aplica_al_reproducir`
- **Test-First:** yes
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh`
- **Next step:** escribir las dos pruebas en `AppTests/`, luego el volumen y el modo en `SynthesizedCueSpeaker`; `uak red LBK-061`.

## LBK-062 · Umbrales v1: más paciente a media oración, medido con la suite

- **Type:** fix
- **Priority:** P1
- **Estimate:** 45 min
- **Rubric / Spec:** C1 · IDEA §5.3 · feedback de Cristopher en iPhone (2026-11-30): "se adelanta", "me interrumpe"
- **Depends on:** LBK-059, LBK-060, LBK-061
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/Models/DetectorConfig.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/Models/, Packages/LabkiaCore/Sources/LabkiaEval/, Fixtures/eval/, App/Features/Rehearsal/RehearsalModel.swift, docs/data/
- **Freeze-Allowed:** yes
- **Acceptance:** Hoy la regla de silencio da pista a media oración desde 0.9 s (`midSentenceFloorSeconds`): respirar en una frase larga basta para recibir ayuda que no pediste., Nuevo `DetectorConfig.v1` (sin tocar `v0`, que siguen usando las sesiones guardadas, las pruebas y el modo demostración): enciende `cancelOnResumedVoice`, `maxCuesPerEpisode = 2` y un `cueCooldownSeconds`, y usa un piso a media oración y un factor de pausa mediana más pacientes, elegidos corriendo la suite. El motor conserva `.v0` por defecto; solo `RehearsalModel` pasa `.v1` (una línea)., `labkia-eval` puede correr la suite con `v1` (`--config v1`); casos nuevos `sigues-hablando-tras-la-pista.json` (retomas 0.4 s después de una pista: se cancela, sin escalón) y el de LBK-059 con una traba real a media oración (**exactamente 1 pista**, en la traba), esperados con `v1`., `Fixtures/eval/README.md` anota la tabla v0 vs v1 (pistas esperadas, sobrantes y faltantes por caso) con la salida real de `labkia-eval`; ningún número sin su comando., Ningún caso de la suite pierde su pista esperada.
- **Tests:** `v1_es_mas_paciente_que_v0_a_media_oracion`, `una_sesion_guardada_con_v0_se_sigue_leyendo`
- **Test-First:** yes
- **Verify:** `swift test --package-path Packages/LabkiaCore && python3 -I Fixtures/eval/make_eval_timelines.py --check && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures --config v1 && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** correr `labkia-eval` con varios pisos y factores sobre la suite y anotar la tabla.

## LBK-063 · Ajustes en la pestaña, UserDefaults (CA92.1) en el manifiesto y el commit del build en Info.plist (bloqueos B1 y B2 de LBK-028) (follow-up of LBK-041)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-041
- **Follow-up of:** LBK-041
- **Paths:** project.yml, Config/, App/LabkiaApp.swift, App/Info.plist, App/PrivacyInfo.xcprivacy, App/Labkia.entitlements, App/Labkia-Dev.entitlements, App/Features/Root/, AppTests/AppTestsSmoke.swift, scripts/test-app.sh, scripts/check-tools.sh
- **Freeze-Allowed:** no
- **Acceptance:**
  - Ajustes en la pestaña, UserDefaults (CA92.1) en el manifiesto y el commit del build en Info.plist (bloqueos B1 y B2 de LBK-028)
- **Verify:** `bash scripts/check-tools.sh && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh AppTestsSmoke`

## LBK-064 · CHECKLIST §4: decisión A de Joahan (2026-11-30), declarar «Interacción con el producto» no vinculada, sin rastreo, Analítica; B1 y B2 resueltos en LBK-063 (follow-up of LBK-028)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-028
- **Follow-up of:** LBK-028
- **Paths:** docs/app-store/, App/Features/Settings/
- **Freeze-Allowed:** no
- **Acceptance:**
  - CHECKLIST §4: decisión A de Joahan (2026-11-30), declarar «Interacción con el producto» no vinculada, sin rastreo, Analítica; B1 y B2 resueltos en LBK-063
- **Verify:** `test -s docs/app-store/CHECKLIST.md && test -s docs/app-store/privacy-policy.md && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
## LBK-065 · Puntaje de riesgo continuo: el umbral baja donde es probable que te trabes (sin entrenar)

- **Type:** feature
- **Priority:** P1
- **Estimate:** 90 min
- **Rubric / Spec:** C1 · IDEA §5.3 · docs/research/2026-12-04-motor-v2.md §3 cambio 6 (rama notas/motor-v2) · feedback de Joahan en iPhone (2026-12-04): "solo habla cuando ya llevo rato callado"
- **Depends on:** LBK-062
- **Paths:** Packages/LabkiaCore/Sources/LabkiaCore/DoubtDetector/, Packages/LabkiaCore/Tests/LabkiaCoreTests/DoubtDetector/, Packages/LabkiaCore/Sources/LabkiaCore/Models/DetectorConfig.swift, Packages/LabkiaCore/Sources/LabkiaCore/Engine/RehearsalEngine.swift, Fixtures/eval/
- **Freeze-Allowed:** yes
- **Acceptance:** Requiere el PR #66 (motor v2) ya integrado en main., Un puntaje de riesgo entre 0 y 1 por posición del guion que junta, con pesos fijos anotados en `DetectorConfig`: el prior de posición (capa 2), la dificultad del texto (palabra de 10 letras o más, número, sigla, nombre propio, inicio de oración) y la desaceleración del ritmo (el hueco entre las últimas palabras crece respecto a la mediana de la sesión)., Con riesgo alto el umbral de silencio a media oración baja de forma continua hasta un piso de 0.5 s; con riesgo bajo queda igual que hoy. Detrás de un campo nuevo apagado por defecto: v0 y v1 deciden igual (la huella de `MotorV2Tests` sigue en verde)., `labkia-eval --check --config v2` sigue en SUITE_OK y la tabla de `Fixtures/eval/README.md` anota el retraso antes y después., Cada decisión guarda el puntaje y sus tres componentes en la razón de `DoubtDecision`, para poder entrenar después con esos mismos datos.
- **Tests:** `el_riesgo_alto_baja_el_umbral_hasta_el_piso`, `el_riesgo_bajo_deja_el_umbral_igual`, `una_palabra_larga_o_un_numero_suben_el_riesgo`
- **Test-First:** yes
- **Verify:** `swift test --package-path Packages/LabkiaCore && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures --config v2`
- **Next step:** sugerida para el agente de Cristopher. Escribir las tres pruebas con una regla `RiskRule` vacía; `uak red LBK-065`.

## LBK-066 · Tu propia voz en las pistas: graba el guion una vez y la pista suena con tu voz

- **Type:** feature
- **Priority:** P1
- **Estimate:** 120 min
- **Rubric / Spec:** C4 · IDEA §5.2 · docs/research/2026-12-04-motor-v2.md §4.1 · feedback de Joahan (2026-12-04): "la voz suena robótica y nunca usó la mía"
- **Depends on:** LBK-055, LBK-057
- **Paths:** App/Platform/TTS/, App/Features/ScriptEditor/, AppTests/RecordedVoiceTests.swift
- **Freeze-Allowed:** yes
- **Acceptance:** En el detalle del guion, «Grabar con mi voz»: el usuario lee el guion completo una vez; el reconocedor del teléfono da el inicio de cada palabra y se guarda un audio por oración con sus tiempos, en el mismo formato que usa `SynthesizedCueSpeaker` (`SegmentAudio`)., Si una oración tiene grabación, la pista suena con ese recorte; si no, con la voz sintética de hoy. Una oración que no se reconoció bien se puede volver a grabar sola., El audio se guarda solo en el teléfono, con protección de archivo completa y fuera de respaldos, igual que el audio de laboratorio (LBK-057); «Borrar mi voz» lo elimina todo., La Voz personal de iOS deja de ser la vía principal: su licencia es de uso personal y no comercial, y los desarrolladores reportan que no funciona al sintetizar a archivo., Si se edita el texto de una oración, su grabación se descarta.
- **Tests:** `una_oracion_grabada_suena_con_la_grabacion_y_no_con_la_voz_sintetica`, `editar_una_oracion_descarta_su_grabacion`, `borrar_mi_voz_no_deja_archivos`
- **Test-First:** yes
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh`
- **Next step:** sugerida para el agente de Joahan. Pruebas en `AppTests/RecordedVoiceTests.swift` con un grabador falso; `uak red LBK-066`.

## LBK-067 · Al terminar un ensayo aparece el resumen con «Ensayar lo difícil»

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C2, C6 · IDEA §4 paso 5 · docs/app-store/CHECKLIST.md §8 captura 3
- **Depends on:** LBK-061
- **Paths:** App/Features/Rehearsal/RehearsalView.swift, App/Features/Progress/Summary/, App/Features/Root/, AppTests/SummaryFlowTests.swift
- **Freeze-Allowed:** yes
- **Acceptance:** Requiere el PR #66 (motor v2) ya integrado en main., Al tocar Terminar (o al llegar al final del guion), la pantalla del ensayo pasa a `SummaryView` de esa sesión: dónde te trabaste y el botón «Ensayar lo difícil», que abre la práctica de esos tramos., Sin trabas, el resumen lo dice y ofrece volver a Guiones., En Debug, `-labkiaSummary seeded` abre el resumen con datos de muestra (para la captura 3 de la App Store) y `-labkiaRehearsal previo` muestra el aviso «LO QUE SIGUE» del motor v2., La pantalla de práctica tiene botón de cerrar.
- **Tests:** `terminar_un_ensayo_muestra_el_resumen_de_esa_sesion`, `ensayar_lo_dificil_abre_la_practica_de_los_tramos_con_traba`
- **Test-First:** yes
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh`
- **Next step:** sugerida para el agente de Joahan. Capturas en `.uak-shots/LBK-067/` y veredicto del design-critic antes de `uak done`.

## LBK-068 · Ajustes dice qué voz usan las pistas y cómo bajar una mejor

- **Type:** fix
- **Priority:** P2
- **Estimate:** 30 min
- **Rubric / Spec:** C4 · docs/research/2026-12-04-motor-v2.md §4.4
- **Depends on:** LBK-055
- **Paths:** App/Features/Settings/
- **Freeze-Allowed:** yes
- **Acceptance:** La tarjeta de voz de Ajustes muestra el nombre y la calidad de la voz que se está usando (básica, Mejorada o Premium)., Si solo hay voz básica en español, explica en dos líneas cómo bajar una Mejorada o Premium en Ajustes de iOS y avisa que los guiones ya guardados se regeneran al volver a guardarlos., El párrafo de la Voz personal se acorta y ya no la presenta como la opción principal.
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh`
- **Next step:** sugerida para el agente de Joahan. Capturas en `.uak-shots/LBK-068/`.

## LBK-069 · Silero VAD en el iPhone: medir si detecta la voz mejor que el RMS

- **Type:** spike
- **Priority:** P2
- **Estimate:** 90 min
- **Rubric / Spec:** C1 · IDEA §5.1 · docs/research/2026-12-04-motor-v2.md §5
- **Depends on:** LBK-040
- **Paths:** App/Platform/Audio/, App/Resources/Models/, docs/research/silero-vad.md
- **Freeze-Allowed:** yes
- **Acceptance:** El modelo Silero VAD en CoreML (640 KB) corre en el modo laboratorio (solo Debug) junto al detector de RMS actual, sobre el mismo audio., `docs/research/silero-vad.md` anota, medido en un iPhone real: milisegundos por bloque, uso de CPU, y en cuántos bloques los dos detectores no coinciden con voz baja, con ruido de calle y con la pista sonando., El documento termina con una recomendación: reemplazar el RMS, combinarlos o dejarlo. No cambia nada en Release., La licencia del modelo queda anotada.
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- **Next step:** sugerida para el agente de Cristopher. Necesita un iPhone para medir.

## LBK-070 · Modelos pequeños ya entrenados para anticipar la traba: probarlos con audio en español

- **Type:** spike
- **Priority:** P2
- **Estimate:** 120 min
- **Rubric / Spec:** C1 · docs/research/2026-12-04-motor-v2.md §5 · pedido de Joahan (2026-12-04): modelos muy pequeños ya hechos, sin recolectar datos para entrenar ahora
- **Depends on:** None
- **Paths:** tools/research/, docs/research/modelos-pequenos.md
- **Freeze-Allowed:** yes
- **Acceptance:** Se prueban en una computadora, con los audios de laboratorio en español del equipo, tres candidatos: Smart Turn v3 (¿la frase quedó completa?), Voice Activity Projection (¿seguirá hablando en los próximos 2 s?) y Wren (muletillas)., Por cada uno, `docs/research/modelos-pequenos.md` anota: tamaño, licencia, si funciona en español, cuánto antes del silencio da señal en las trabas reales y cuántas falsas alarmas da en lectura fluida., El documento termina con cuál vale la pena llevar al iPhone y cuál no, con los números que lo sostienen. Los audios no salen de la computadora ni entran al repositorio.
- **Verify:** `python3 -I tools/research/check_models.py --selftest`
- **Next step:** sugerida para Cristopher. Usar solo audios exportados del modo laboratorio (LBK-040).

## LBK-071 · Grabar con mi voz: la toma no se queda en «Guardando» si el reconocedor no responde, y detalles de la crítica (barra azul, área de toque de Cerrar) (follow-up of LBK-066)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-066
- **Follow-up of:** LBK-066
- **Paths:** App/Platform/TTS/, App/Features/ScriptEditor/, AppTests/RecordedVoiceTests.swift
- **Freeze-Allowed:** no
- **Acceptance:**
  - Grabar con mi voz: la toma no se queda en «Guardando» si el reconocedor no responde, y detalles de la crítica (barra azul, área de toque de Cerrar)
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh`
