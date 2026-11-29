# Lessons (uak learn)

Append-only. Format: - N | epoch | agent | task | paths | text. `uak recall` and `uak next` show the ones for your paths.

- 1 | 1795940141 | joahan-2 | LBK-041 | project.yml,Config/,App/LabkiaApp.swift,App/Info.plist,App/PrivacyInfo.xcprivacy,App/Labkia.entitlements,App/Labkia-Dev.entitlements,App/Features/Root/,AppTests/AppTestsSmoke.swift,scripts/test-app.sh,scripts/check-tools.sh | bash 3.2 on macOS: empty array expansion under set -u errors; use ${arr[@]+"${arr[@]}"} · shell scripts · test with no args
- 2 | 1795941312 | joahan-2 | LBK-007 | Packages/LabkiaCore/Sources/LabkiaCore/Aligner/,Packages/LabkiaCore/Tests/LabkiaCoreTests/Aligner/ | aligner: arrival-order processing and short words (de/la/a/y) can drag the pointer forward; probe out-of-order spokenAt and repeated sentences · LBK-007 ScriptAligner · sort by spokenAt, require context for tokens under 4 chars
- 3 | 1795942084 | joahan-2 | LBK-009 | Packages/LabkiaCore/Sources/LabkiaCore/Session/,Packages/LabkiaCore/Tests/LabkiaCoreTests/Session/ | Actors holding a single pending slot must resolve/persist the old one before overwriting · SessionRecorder.pending · add a test for overlapping starts
- 4 | 1795990637 | cristopher-4 | LBK-038 | Packages/LabkiaCore/Sources/LabkiaCore/Backup/,Packages/LabkiaCore/Tests/LabkiaCoreTests/Backup/,App/Features/Backup/ | swift test 'no such module Testing' con solo Command Line Tools · Packages/LabkiaCore · pasa -Xswiftc -F y -Xlinker -F/-rpath a CommandLineTools/Library/Developer/Frameworks (y rpath a .../usr/lib); xcodebuild requiere Xcode
