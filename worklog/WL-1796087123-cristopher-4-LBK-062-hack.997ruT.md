# worklog/WL-1796087123-cristopher-4-LBK-062-hack.997ruT.md · LBK-062

## Live summary
- Done: Claim created; implementation pending
- Decision: Own branch and worktree
- Why: Parallel work without touching the main checkout
- Failing: No validation run yet
- Commands: `swift test --package-path Packages/LabkiaCore && python3 -I Fixtures/eval/make_eval_timelines.py --check && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures && swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures --config v1 && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`
- Next: correr `labkia-eval` con varios pisos y factores sobre la suite y anotar la tabla.

## History
- 1796087123 | CLAIMED | cristopher-4 | claim; next: correr `labkia-eval` con varios pisos y factores sobre la suite y anotar la tabla.; lessons shown #9,#8,#6 | Harness: unknown | Model: unknown
- 1796087581 | CLAIMED | cristopher-4 | pending decision LBK-062-1796087581; option: RehearsalModel cambia 2 líneas, no 1: config .v1 al motor y detectorConfig .v1 en SessionContext; Why: guardar v0 mientras el motor corre v1 rompe DATA.md §5 (Replay da las mismas decisiones con la config guardada) | Harness: unknown | Model: unknown
