# Subir Labkia a TestFlight

Lo hace **Cristopher**, titular de la membresía de Apple (pagada entre los dos), desde su Mac (`docs/infra/INFRA.md` §2.2).

## Una sola vez
1. **App en App Store Connect:** en https://appstoreconnect.apple.com → Apps → "+" → Nueva app. Plataforma iOS, nombre "Labkia" (provisional, IDEA §0), idioma principal español (México), bundle id `com.labkia.app` (créalo primero en developer.apple.com → Identifiers si no aparece).
2. **Llave de API:** App Store Connect → Users and Access → Integrations → App Store Connect API → Team Keys → "+" con rol *App Manager*. Descarga el `.p8` (solo se puede una vez) y anota Key ID e Issuer ID.
3. **Guarda la llave en el llavero, nunca en el repositorio** (`.p8` está en `.gitignore`):
   ```
   security add-generic-password -a "$USER" -s labkia-asc-key -w "$(base64 < ~/Downloads/AuthKey_XXXX.p8)"
   security add-generic-password -a "$USER" -s labkia-asc-key-id -w XXXXXXXXXX
   security add-generic-password -a "$USER" -s labkia-asc-issuer -w xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
   ```
   Después borra el `.p8` de Descargas.
4. **Firma:** `Config/Local.xcconfig` con tu `DEVELOPMENT_TEAM` y `LABKIA_ENTITLEMENTS = App/Labkia.entitlements` (ver `Config/Local.xcconfig.example`).
5. **Invitar a Joahan como tester interno:** App Store Connect → Users and Access → "+" con su Apple ID y rol *Developer*; luego TestFlight → Internal Testing → agrega el grupo y a Joahan.

## Cada build
```
git checkout main && git pull
bash scripts/archive.sh --dry-run   # revisa sin subir
bash scripts/archive.sh             # archiva y sube
```
- El número de build es el número de commits de `main`: nunca se repite.
- El script se niega si hay cambios sin commit, si tu `main` no coincide con `origin/main` o si falla `scripts/check-privacy.sh`.
- Apple tarda de minutos a una hora en procesar el build; aparece en TestFlight y los testers internos lo reciben solos.
- Si el build usa iCloud, antes publica el esquema de CloudKit a Producción (tarea humana H9, `docs/data/CLOUDKIT.md`).

## Testers externos
Requieren **revisión beta de Apple** (1–2 días; más en vacaciones). Envíala **antes del 20 de diciembre** (`docs/infra/INFRA.md` §4). En las notas para el revisor explica cómo probar sin micrófono con el modo demostración.

## Notas de cada build
Anótalas aquí, de la más nueva a la más vieja:
| Build | Fecha | Qué trae | Quién lo probó |
|---|---|---|---|
| — | — | — | — |
