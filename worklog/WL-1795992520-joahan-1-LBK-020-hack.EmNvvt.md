# worklog/WL-1795992520-joahan-1-LBK-020-hack.EmNvvt.md · LBK-020

## Live summary
- Done: DemoModel + DemoModeView compilan (Debug y Release); demo arranca y avanza en simulador
- Decision: misma escena que RehearsalView con piezas compartidas; no guarda sesión
- Why: acceptance LBK-020
- Failing: crash al sonar la primera pista (SynthesizedCueSpeaker: búfer mono en player estéreo) → LBK-050
- Commands: hook local temporal en ScriptsScreen (-labkiaDemo live|shot), NO commitear
- Next: commit demo, critic, PR

## History
- 1795992520 | CLAIMED | joahan-1 | claim; next: crear `App/Features/Demo/DemoModeView.swift` que alimente la vista de ensayo con `TimelineReplayer`. | Harness: unknown | Model: unknown
- 1795992865 | CLAIMED | joahan-1 | pausa: la demo expuso un crash de SynthesizedCueSpeaker (mono vs estéreo al programar la pista); se corrige en un seguimiento de LBK-015 y se retoma | Harness: claude-code | Model: claude-opus-5-5
- 1795992893 | CLAIMED | joahan-1 | checkpoint; next: tras LBK-050: rebase, demo en vivo con capturas en las dos pistas y al final, quitar hook, critic, PR | Harness: unknown | Model: unknown
- 1795992902 | AVAILABLE | joahan-1 | release; claim released by joahan-1; reason: -; summary kept | Harness: unknown | Model: unknown
- 1795993484 | CLAIMED | joahan-1 | claim; next: commit demo, critic, PR | Harness: unknown | Model: unknown
