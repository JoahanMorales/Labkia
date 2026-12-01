# worklog/WL-1796089046-cris-devin-LBK-036-hack.L2TRiZ.md · LBK-036

## Live summary
- Done: Verify exit 0 (FeatureExport 3/3, SELFTEST_OK); smoke PRODUCT_PASS; suite 114/114; labkia-eval --check SUITE_OK; --features Fixtures: 31 momentos; train.py: SIN_PESOS sin sesiones reales · red at 1bf544e: ✘ Test la_exportacion_de_senales_coincide_con_lo_que_ve_el_detector() recorded an issue at FeatureExportTests.swift:14
- Decision: las señales salen de una regla sonda que anota el DoubtInput del detector; candidatos = los de SessionRecorder
- Why: sin tocar Engine/ (fuera de Paths) y sin recalcular aparte
- Failing: falta el flag --features en Sources/LabkiaEval/main.swift: fuera de Paths y reservado por LBK-062
- Commands: bash .uak/bin/q 'swift test --package-path Packages/LabkiaCore --filter FeatureExport && python3 -I tools/model/train.py --selftest' exit 0
- Next: Another agent reviews https://github.com/JoahanMorales/Labkia/pull/63; run .uak/bin/smoke

## History
- 1796089046 | CLAIMED | cris-devin | claim; next: escribir la prueba en `Tests/LabkiaCoreTests/Evaluation/FeatureExportTests.swift` y `uak red LBK-036`.; lessons shown #6 | Harness: unknown | Model: unknown
- 1796089485 | CLAIMED | cris-devin | checkpoint; next: cuando LBK-062 se integre y el humano amplíe Paths a Sources/LabkiaEval/main.swift: merge origin/main, agregar --features (llama FeatureExport.write), Verify, done | Harness: unknown | Model: unknown
- 1796090575 | REVIEW | cris-devin | done; PR https://github.com/JoahanMorales/Labkia/pull/63; evidence: Verify exit 0 (FeatureExport 3/3, SELFTEST_OK); smoke PRODUCT_PASS; suite 114/114; labkia-eval --check SUITE_OK; --features Fixtures: 31 momentos; train.py: SIN_PESOS sin sesiones reales · red at 1bf544e: ✘ Test la_exportacion_de_senales_coincide_con_lo_que_ve_el_detector() recorded an issue at FeatureExportTests.swift:14; reviewer: - | Harness: unknown | Model: unknown
