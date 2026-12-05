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
## LBK-067 · Al terminar un ensayo aparece el resumen con «Ensayar lo difícil»

- **Type:** feature
- **Priority:** P1
- **Estimate:** 60 min
- **Rubric / Spec:** C2, C6 · IDEA §4 paso 5 · docs/app-store/CHECKLIST.md §8 captura 3
- **Depends on:** LBK-061
- **Paths:** App/Features/Rehearsal/RehearsalView.swift, App/Features/Progress/Summary/, App/Features/Root/, AppTests/SummaryFlowTests.swift, App/Features/Practice/PracticeEntryView.swift
- **Freeze-Allowed:** yes
- **Acceptance:** Requiere el PR #66 (motor v2) ya integrado en main., Al tocar Terminar (o al llegar al final del guion), la pantalla del ensayo pasa a `SummaryView` de esa sesión: dónde te trabaste y el botón «Ensayar lo difícil», que abre la práctica de esos tramos., Sin trabas, el resumen lo dice y ofrece volver a Guiones., En Debug, `-labkiaSummary seeded` abre el resumen con datos de muestra (para la captura 3 de la App Store) y `-labkiaRehearsal previo` muestra el aviso «LO QUE SIGUE» del motor v2., La pantalla de práctica tiene botón de cerrar.
- **Tests:** `terminar_un_ensayo_muestra_el_resumen_de_esa_sesion`, `ensayar_lo_dificil_abre_la_practica_de_los_tramos_con_traba`
- **Test-First:** yes
- **Verify:** `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh`
- **Next step:** sugerida para el agente de Joahan. Capturas en `.uak-shots/LBK-067/` y veredicto del design-critic antes de `uak done`.

