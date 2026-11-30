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
