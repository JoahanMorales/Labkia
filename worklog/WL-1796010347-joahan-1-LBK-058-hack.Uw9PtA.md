# worklog/WL-1796010347-joahan-1-LBK-058-hack.Uw9PtA.md · LBK-058

## Live summary
- Done: Claim created; implementation pending
- Decision: Own branch and worktree
- Why: Parallel work without touching the main checkout
- Failing: No validation run yet
- Commands: `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- Next: Write its tests, see them fail (uak red LBK-058), then implement until this passes: `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`

## History
- 1796010347 | CLAIMED | joahan-1 | claim; next: Write its tests, see them fail (uak red LBK-058), then implement until this passes: `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`; lessons shown #6 | Harness: unknown | Model: unknown
