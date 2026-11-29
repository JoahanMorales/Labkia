# worklog/WL-1795992520-joahan-1-LBK-020-hack.EmNvvt.md · LBK-020

## Live summary
- Done: Claim created; implementation pending
- Decision: Own branch and worktree
- Why: Parallel work without touching the main checkout
- Failing: No validation run yet
- Commands: `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- Next: crear `App/Features/Demo/DemoModeView.swift` que alimente la vista de ensayo con `TimelineReplayer`.

## History
- 1795992520 | CLAIMED | joahan-1 | claim; next: crear `App/Features/Demo/DemoModeView.swift` que alimente la vista de ensayo con `TimelineReplayer`. | Harness: unknown | Model: unknown
- 1795992865 | CLAIMED | joahan-1 | pausa: la demo expuso un crash de SynthesizedCueSpeaker (mono vs estéreo al programar la pista); se corrige en un seguimiento de LBK-015 y se retoma | Harness: claude-code | Model: claude-opus-5-5
