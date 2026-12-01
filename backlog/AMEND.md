# Amended tasks (uak plan --amend)

Append-only; the last section of an ID replaces its section in the backlog. Why: Paths can grow before review.

## LBK-063 · Ajustes en la pestaña, UserDefaults (CA92.1) en el manifiesto y el commit del build en Info.plist (bloqueos B1 y B2 de LBK-028) (follow-up of LBK-041)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-041
- **Follow-up of:** LBK-041
- **Paths:** project.yml, App/Info.plist, App/PrivacyInfo.xcprivacy, App/Features/Root/, AppTests/AppTestsSmoke.swift
- **Freeze-Allowed:** no
- **Acceptance:** B2: la pestaña Ajustes muestra `SettingsView(store: library.eventStore)` en vez del marcador de posición; `-labkiaTab settings` la abre en Debug., B1: `PrivacyInfo.xcprivacy` declara `NSPrivacyAccessedAPICategoryUserDefaults` con el motivo `CA92.1`., El build escribe `LabkiaCommit` (commit corto de git) en el Info.plist, y Ajustes lo muestra junto a la versión. Sin git, la clave queda vacía y el build no falla.
- **Verify:** `bash scripts/check-tools.sh && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh AppTestsSmoke`
## LBK-036 · Entrenar la capa 3 fuera de la app, con la regla de que solo entra si gana

- **Type:** feature
- **Priority:** P2
- **Estimate:** 60 min
- **Rubric / Spec:** C1, C2, C6 · IDEA §5.3 capa 3
- **Depends on:** LBK-025, LBK-034, LBK-035
- **Uses contract:** None
- **Paths:** tools/model/, Packages/LabkiaCore/Sources/LabkiaEval/main.swift, Packages/LabkiaCore/Sources/LabkiaCore/Evaluation/FeatureExport.swift, Packages/LabkiaCore/Tests/LabkiaCoreTests/Evaluation/FeatureExportTests.swift
- **Freeze-Allowed:** no
- **Acceptance:** `labkia-eval --features salida.csv carpeta/` escribe las señales de `DoubtFeatures` y la etiqueta de cada momento candidato, para líneas exportadas y de la suite., `tools/model/train.py`, solo biblioteca estándar de Python (sin dependencias nuevas): regresión logística, validación dejando fuera una sesión a la vez, y un reporte comparado con las capas 1 + 2. Escribe `weights.json` solo si gana en pistas de sobra sin perder trabas, con al menos 30 sesiones reales; si no, lo dice y no escribe nada., `tools/model/README.md` explica el flujo: exportar con permiso → etiquetar → entrenar → `labkia-eval --check` → reemplazar `weights.json`.
- **Tests:** la_exportacion_de_senales_coincide_con_lo_que_ve_el_detector
- **Verify:** `swift test --package-path Packages/LabkiaCore --filter FeatureExport && python3 -I tools/model/train.py --selftest`
- **Next step:** escribir la prueba en `Tests/LabkiaCoreTests/Evaluation/FeatureExportTests.swift` y `uak red LBK-036`.
