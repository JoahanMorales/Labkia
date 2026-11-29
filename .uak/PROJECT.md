# PROJECT · Labkia, prototipo iOS hasta el primer tester (sprint mode)

> Producto, no hackathon: dos personas (Joahan y Cristopher), 5 semanas hasta TestFlight. Fuente de verdad del producto: `IDEA.md`.
> uak lee los campos planos del último bloque desde `main` remoto, así que un worktree viejo nunca cambia permisos.

## Event
| Field | Value |
|---|---|
| Event / challenge | Labkia (provisional), prototipo iOS · repo `JoahanMorales/Labkia` (en IDEA §0 se llama `labkia-ios`) · sin URL oficial: no hay jurado |
| Start | 2026-11-29 00:11 America/Mexico_City |
| Official deadline | 2027-01-03 23:59 America/Mexico_City (fin de la semana 5) · plataformas: TestFlight (build subido por Joahan) |
| Freeze | 2026-12-27 00:00 America/Mexico_City = semana de pulido antes de TestFlight (IDEA §12). Se fijó a mano en vez del 15 % de `uak clock`, que daba 2027-01-03 17:59 |
| Clean rehearsal / plan B | 2027-01-02: ensayo completo desde un clon limpio en iPhone real, más video del modo demostración |
| Internal submission | 2027-01-03: build en TestFlight con al menos un tester invitado |
| Humans | Joahan: construye, elige la dirección visual, aprueba el plan y dependencias · Cristopher: construye junto con Joahan, revisa y ensaya con la app · los dos tienen Mac e iPhone: spikes repartidos (H1–H3) y pruebas en los dos teléfonos · submission owner: Cristopher (titular de la membresía de Apple, pagada entre los dos: firma, TestFlight, iCloud) |
| Agents | joahan-1, joahan-2 · cristopher-1, cristopher-2 (máximo 2 por persona; empezar con 1 por persona hasta la ola 3, que tiene 17 tareas en paralelo; con 16 GB de RAM, máximo un trabajo con simulador a la vez por Mac: el segundo agente toma tareas del núcleo) |
| Machines | MacBook de Joahan con Xcode 27.2 y Swift 6.4 · Mac de Cristopher (Xcode y `brew install xcodegen`) · iPhone de Joahan y de Cristopher (spikes y pruebas reales) · puertos: ninguno (no hay servidor) |

## Official rubric (weights sum to 100)
No hay jurado: es la definición propia de "funciona" (IDEA §8, **[Recomendado]**).

| ID | Criterion | Weight | Evidence in the demo |
|---|---|---:|---|
| C1 | La pista llega a tiempo cuando hay traba, con silencio o con muletillas | 25 | Paso 3; `pitch-labkia-dos-trabas.json` da sus dos pistas; la suite de `labkia-eval` no pierde trabas |
| C2 | No estorba: cero pistas en pausas naturales | 20 | La pausa de la oración 3 no dispara pista; comas, calle ruidosa e improvisación de la suite; conteo de pistas de sobra |
| C3 | Sigue el guion aunque el usuario cambie palabras | 15 | Paso 2; pruebas del alineador con paráfrasis, palabras repetidas y reconocimiento lento |
| C4 | Ves dónde fallas y sabes qué ensayar | 20 | Paso 5 y el tablero Tu progreso: puntos de traba, mapa de calor, patrones y tendencia |
| C5 | Privado y sin conexión | 10 | Sin servidor propio ni llamadas de red de la app; el audio no se guarda; funciona y guarda todo en modo avión; iCloud solo en la base privada del usuario |
| C6 | Aprende de ti: ayuda antes donde ya fallaste y te prepara para el día | 10 | Paso 6; la línea con la misma traba en tres sesiones da "Pista anticipada"; plan hacia la fecha de presentación |

## Event rules
| Topic | Confirmed rule | Source |
|---|---|---|
| AI use / prior code | Sin restricción (proyecto propio). El modelo de lenguaje no decide en vivo: la pista es un cálculo determinista en el teléfono | IDEA §5 |
| Data and licenses | El audio se procesa en el teléfono y no se guarda; solo eventos de pista. Exportar datos requiere permiso explícito del tester | IDEA §9 |
| Pitch and video limits | Demo de 6 pasos en menos de 3 min; wow a los 40 s | IDEA §4 |
| Repository requirements and disqualification rules | No aplica (no hay evento). Requisitos de App Store / TestFlight: cuenta de desarrollador de Apple, textos de permisos de micrófono y reconocimiento de voz | IDEA §13 |
| Sponsor requirements, if required by the official rules | none | - |

## Kit en iOS (IDEA §12, **[Por validar]** en esta primera corrida)
- Instalado con `install.sh --mode sprint --stack none --solo`: no hay preset de Swift.
- No aplican: tarea de landing, `uak deploy`, rutas `web/`. `design-lint` lee clases web, no SwiftUI: `UI-Paths: -` al inicio (decisión anotada en LBK-001).
- Verify del núcleo: `swift test --package-path Packages/LabkiaCore --filter <Módulo>`. Verify de app: `xcodegen generate && xcodebuild -scheme Labkia -destination 'generic/platform=iOS Simulator' build`.
- Diseño de datos (qué se guarda, cómo, dónde): `docs/data/DATA.md`.
- Infraestructura, cuellos de botella y calendario por semana: `docs/infra/INFRA.md`.
- Guía de iOS para todos los agentes: `docs/ios/GUIDE.md` (skills, buenas prácticas, lista de la App Store).
- Smoke del producto: `swift test --package-path Packages/LabkiaCore` (lo instala LBK-001 con `uak init-smoke`).

## Tareas humanas (no reclamables; IDEA §13)
| # | Tarea | Quién | Desbloquea | Dónde se anota |
|---|---|---|---|---|
| H1 | Spike 1 (30 min, iPhone real): grabar y reproducir a la vez con audífonos Bluetooth; ruta de audio que funciona y su latencia | Joahan | LBK-013, iOS mínimo | IDEA §7 → **[Decidido]** |
| H2 | Spike 2 (30 min): Speech en es-MX sin conexión; cuál de sus dos API, retraso por palabra | Cristopher | LBK-014, iOS mínimo | IDEA §7 y §14 |
| H3 | Spike 3 (30 min): ¿se entiende la voz de AVSpeechSynthesizer a volumen bajo mientras hablas? ¿suena natural cortarla por palabra? | Joahan | LBK-015 | IDEA §7 |
| H4 | Autorizar la decisión de XcodeGen (`brew install xcodegen`) el día 1 | Joahan | LBK-041 | `uak decision` |
| H5 | Elegir la dirección visual viendo capturas | Joahan y Cristopher | LBK-017 | DESIGN.md |
| H6 | Se usa la membresía que Cristopher ya tiene (decidido 2026-11-29). Revisar en developer.apple.com/account → Membership si es Individual u Organization: con Organization, invitar a Joahan al equipo; con Individual, solo Cristopher firma con el equipo de pago | Cristopher | LBK-039, LBK-042 | `docs/infra/INFRA.md` §2.2 |
| H9 | Publicar el esquema de CloudKit de Desarrollo a Producción en la consola de CloudKit antes del primer TestFlight con iCloud | Cristopher | LBK-039 en TestFlight | `docs/data/CLOUDKIT.md` |
| H10 | Configurar la firma en su Mac: copiar `Config/Local.xcconfig.example` a `Config/Local.xcconfig`. Cristopher: su equipo de pago. Joahan: el equipo de Cristopher si la membresía es Organization; si es Individual, su equipo personal gratuito con su sufijo de bundle id y sin iCloud. Cristopher invita a Joahan en App Store Connect (Users and Access) como tester interno | Joahan y Cristopher | instalar en los iPhone | `docs/release/README.md` |
| H7 | Ensayar a diario con la app, responder "¿la necesitabas?" y registrar qué estorbó (`uak msg human` o `uak bb add friction`) | Joahan y Cristopher | ajuste de umbrales | IDEA §14 |
| H8 | Cuando exista LBK-035: exportar una sesión real etiquetada al día cada uno (meta: 30 sesiones al final de la semana 5, lo mínimo para evaluar la capa 3) | Joahan y Cristopher | LBK-036 | `Fixtures/real/` (privado) |

## Plan B
- Modo demostración: reproduce `Fixtures/timelines/pitch-labkia-dos-trabas.json` por el núcleo con la etiqueta "datos de muestra" visible. Video del flujo completo en `docs/demo/` (v1 el 2026-12-17, final el 2027-01-02). Se usa si fallan micrófono, audífonos Bluetooth o reconocimiento.

## Executable config
A human sets `yes`. A missing field means `no`.

```text
Mode: sprint
Backlog-Proposed-Epoch: 0
Backlog-Approved: yes
Autonomy: yes
Auto-Merge: yes
Review-Mode: claims
Plan-Channel: claims
Freeze-Epoch: 1798351200
Lease-Seconds: 2700
Review-Lease-Seconds: 14400
Events-Per-Session: 100
Checkpoint-Percent: 60
Merge-Lease-Seconds: 1800
Merge-Wait-Seconds: 180
Merge-Adopt-Seconds: 300
Max-Parallel-Subagents: 4
Opus-Subagents-Per-Session: 2
Pace: auto
Subagent-Hard-Cap: 6
Strong-Hard-Cap: 3
Subagents-Per-Session: 40
Subagents-Per-Machine: 8
Subagent-Burst-Per-Minute: 6
Max-Worktree-Agents: 6
Blackbox: on
Live-URL: -
Additive-Paths: -
UI-Paths: -
Test-First: yes
```
