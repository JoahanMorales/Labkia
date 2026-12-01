# worklog/WL-1796089046-cris-devin-LBK-036-hack.L2TRiZ.md · LBK-036

## Live summary
- Done: FeatureExport (rows/csv/write) con 3 pruebas verdes; tools/model/train.py --selftest OK; README
- Decision: las señales salen de una regla sonda que anota el DoubtInput del detector; candidatos = los de SessionRecorder
- Why: sin tocar Engine/ (fuera de Paths) y sin recalcular aparte
- Failing: falta el flag --features en Sources/LabkiaEval/main.swift: fuera de Paths y reservado por LBK-062
- Commands: bash .uak/bin/q 'swift test --package-path Packages/LabkiaCore --filter FeatureExport && python3 -I tools/model/train.py --selftest' exit 0
- Next: cuando LBK-062 se integre y el humano amplíe Paths a Sources/LabkiaEval/main.swift: merge origin/main, agregar --features (llama FeatureExport.write), Verify, done

## History
- 1796089046 | CLAIMED | cris-devin | claim; next: escribir la prueba en `Tests/LabkiaCoreTests/Evaluation/FeatureExportTests.swift` y `uak red LBK-036`.; lessons shown #6 | Harness: unknown | Model: unknown
- 1796089485 | CLAIMED | cris-devin | checkpoint; next: cuando LBK-062 se integre y el humano amplíe Paths a Sources/LabkiaEval/main.swift: merge origin/main, agregar --features (llama FeatureExport.write), Verify, done | Harness: unknown | Model: unknown
