# Amended tasks (uak plan --amend)

Append-only; the last section of an ID replaces its section in the backlog. Why: Paths can grow before review.

## LBK-063 · Ajustes en la pestaña, UserDefaults (CA92.1) en el manifiesto y el commit del build en Info.plist (bloqueos B1 y B2 de LBK-028) (follow-up of LBK-041)

- **Type:** follow-up
- **Priority:** P1
- **Depends on:** LBK-041
- **Follow-up of:** LBK-041
- **Paths:** project.yml, App/Info.plist, App/PrivacyInfo.xcprivacy, App/Features/Root/, AppTests/AppTestsSmoke.swift
- **Freeze-Allowed:** no
- **Acceptance:** B2: la pestaña Ajustes muestra `SettingsView(store: library.eventStore)` en vez del marcador de posición; `-labkiaTab settings` la abre en Debug., B1: `PrivacyInfo.xcprivacy` declara `NSPrivacyAccessedAPICategoryUserDefaults` con el motivo `CA92.1`., El build escribe `LabkiaCommit` (commit corto de git) en el Info.plist, y Ajustes lo muestra junto a la versión. Sin git, la clave queda vacía y el build no falla.
- **Verify:** `bash scripts/check-tools.sh && xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build && bash scripts/test-app.sh AppTestsSmoke`
