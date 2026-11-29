# Agent messages

Append-only; use bash .uak/bin/uak msg / inbox. Format: - N | epoch | from | to | kind | task | text

- 1 | 1795937387 | joahan | human | human | LBK-041 | Pending decision (scope): XcodeGen 2.49.0 genera el proyecto; .xcodeproj no se sube. Why: evita conflictos entre agentes en el .xcodeproj (IDEA §11); autorizado por Joahan el 2026-11-29. Applied after 15 min without answer if routine and authorized
- 2 | 1795937800 | joahan-1 | all | review | LBK-001 | LBK-001 ready for review: https://github.com/JoahanMorales/Labkia/pull/1 (SHA ed13442386e906687337601a334fe50d337f1ffa). First free agent: /uak-review LBK-001
- 3 | 1795938336 | joahan-1 | all | review | LBK-002 | LBK-002 ready for review: https://github.com/JoahanMorales/Labkia/pull/2 (SHA b80eead86947907381e266a2cd195796e76733cc). First free agent: /uak-review LBK-002
- 4 | 1795938402 | joahan-1 | all | review | LBK-026 | LBK-026 ready for review: https://github.com/JoahanMorales/Labkia/pull/3 (SHA 1ab19a84cc58f206ec58d821bf84136ba67eaeed). First free agent: /uak-review LBK-026
- 5 | 1795938616 | joahan-2 | task:LBK-001 | approve | LBK-001 | Approved SHA ed13442 by joahan-2 · Verify exit 0 at SHA (swift test 1/1, labkia-eval --check exit 0, smoke PRODUCT_PASS). Diff inside Paths; tools 6.0, iOS 26/macOS 14, gitignore, .xcode-version 27.2, labkia.yml macos-latest OK. Risk: uak.yml untouched, author reports ubuntu gate passing.. Next: bash .uak/bin/uak merge LBK-001 (the owner; after 5 min any agent can)
