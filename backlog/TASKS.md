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
