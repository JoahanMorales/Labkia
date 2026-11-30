# worklog/WL-1796007518-joahan-1-LBK-057-hack.tBcnvI.md · LBK-057

## Live summary
- Done: Claim created; implementation pending
- Decision: Own branch and worktree
- Why: Parallel work without touching the main checkout
- Failing: No validation run yet
- Commands: `xcodegen generate && xcodebuild -scheme Labkia -configuration Release -destination 'generic/platform=iOS Simulator' build && xcodebuild -scheme Labkia -configuration Debug -destination 'generic/platform=iOS Simulator' build`
- Next: Write its tests, see them fail (uak red LBK-057), then implement until this passes: `xcodegen generate && xcodebuild -scheme Labkia -configuration Release -destination 'generic/platform=iOS Simulator' build && xcodebuild -scheme Labkia -configuration Debug -destination 'generic/platform=iOS Simulator' build`

## History
- 1796007518 | CLAIMED | joahan-1 | claim; next: Write its tests, see them fail (uak red LBK-057), then implement until this passes: `xcodegen generate && xcodebuild -scheme Labkia -configuration Release -destination 'generic/platform=iOS Simulator' build && xcodebuild -scheme Labkia -configuration Debug -destination 'generic/platform=iOS Simulator' build` | Harness: unknown | Model: unknown
