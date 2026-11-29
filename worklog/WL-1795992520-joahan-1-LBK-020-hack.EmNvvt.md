# worklog/WL-1795992520-joahan-1-LBK-020-hack.EmNvvt.md · LBK-020

## Live summary
- Done: Debug y Release BUILD SUCCEEDED; demo en vivo en simulador: pistas a 0:56 y 1:53, fin 2:33 con 2 trabas; design-critic SHIP aaf36b5
- Decision: misma escena que RehearsalView con piezas compartidas; no guarda sesión
- Why: acceptance LBK-020
- Failing: crash al sonar la primera pista (SynthesizedCueSpeaker: búfer mono en player estéreo) → LBK-050
- Commands: hook local temporal en ScriptsScreen (-labkiaDemo live|shot), NO commitear
- Next: Integrated in main: 810e2c1345ed6e615721376410d460a12f420307

## History
- 1795992520 | CLAIMED | joahan-1 | claim; next: crear `App/Features/Demo/DemoModeView.swift` que alimente la vista de ensayo con `TimelineReplayer`. | Harness: unknown | Model: unknown
- 1795992865 | CLAIMED | joahan-1 | pausa: la demo expuso un crash de SynthesizedCueSpeaker (mono vs estéreo al programar la pista); se corrige en un seguimiento de LBK-015 y se retoma | Harness: claude-code | Model: claude-opus-5-5
- 1795992893 | CLAIMED | joahan-1 | checkpoint; next: tras LBK-050: rebase, demo en vivo con capturas en las dos pistas y al final, quitar hook, critic, PR | Harness: unknown | Model: unknown
- 1795992902 | AVAILABLE | joahan-1 | release; claim released by joahan-1; reason: -; summary kept | Harness: unknown | Model: unknown
- 1795993484 | CLAIMED | joahan-1 | claim; next: commit demo, critic, PR | Harness: unknown | Model: unknown
- 1795993568 | REVIEW | joahan-1 | done; PR https://github.com/JoahanMorales/Labkia/pull/42; evidence: Debug y Release BUILD SUCCEEDED; demo en vivo en simulador: pistas a 0:56 y 1:53, fin 2:33 con 2 trabas; design-critic SHIP aaf36b5; reviewer: - | Harness: unknown | Model: unknown
- 1795993620 | REVIEW | joahan-2 | review; approve; SHA aaf36b56cf88d44b91152f75a98032f9c47e2257; reviewer joahan-2 (checks running) | Harness: claude-code | Model: claude-opus-5-5
- 1795993694 | INTEGRATED | joahan-1 | merge; smoke and Verify PASS (smoke: full); commit 810e2c1345ed6e615721376410d460a12f420307; reviewer joahan-2 | Harness: claude-code | Model: claude-opus-5-5
