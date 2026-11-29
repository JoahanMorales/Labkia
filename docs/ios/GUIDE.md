# Guía iOS de Labkia

Léela antes de tocar `App/` o `Packages/`. La meta: que la app se vea cuidada desde el primer build y que la App Store no la regrese cuando la subamos.
Los requisitos de Apple cambian: cada dato fechado se vuelve a revisar contra la fuente antes de subir (columna "Revisado").

## 1. Skills instaladas (en `.claude/skills/` y `.agents/skills/`)
| Skill | Cuándo cargarla | Origen y licencia |
|---|---|---|
| `swiftui-expert-skill` | Al **escribir** cualquier vista: estado con `@Observable`, composición, rendimiento, animación, Liquid Glass | [AvdLee/SwiftUI-Agent-Skill](https://github.com/AvdLee/SwiftUI-Agent-Skill) @62bd760 · MIT |
| `swiftui-pro` | Al **revisar** código SwiftUI (tuyo antes de `uak done`, o el PR de otro en `/uak-review`) | [twostraws/SwiftUI-Agent-Skill](https://github.com/twostraws/SwiftUI-Agent-Skill) @f2920b6 · MIT |
| `swift-concurrency` | Errores de `Sendable`, actores, `@MainActor`, tareas; Swift 6 estricto | [AvdLee/Swift-Concurrency-Agent-Skill](https://github.com/AvdLee/Swift-Concurrency-Agent-Skill) @3b1580d · MIT |
| `swift-testing-expert` | Al escribir pruebas de `LabkiaCore` (`@Test`, `#expect`, parametrizadas) | [AvdLee/Swift-Testing-Agent-Skill](https://github.com/AvdLee/Swift-Testing-Agent-Skill) @798e9b1 · MIT |
| `speech-recognition` | LBK-014: `SpeechAnalyzer`/`SpeechTranscriber` (iOS 26) y `SFSpeechRecognizer` en el dispositivo | [dpearson2699/swift-ios-skills](https://github.com/dpearson2699/swift-ios-skills) @8d90fd1 · PolyForm Perimeter 1.0.0 |
| `swiftdata` | LBK-016: `@Model`, `ModelContainer`, migraciones | ídem |
| `swiftui-animation` | El viento: `PhaseAnimator`, `KeyframeAnimator`, `TimelineView`, Reduce Motion | ídem |
| `ios-accessibility` | Toda pantalla: VoiceOver, Dynamic Type, contraste; etiquetas de accesibilidad de la App Store | ídem |
| `app-store-review` | LBK-028 y antes de cada subida: privacidad, metadatos, motivos de rechazo | ídem |

Las skills web del kit (`landing-story`, `webapp-testing`, `motionsites-web-builder`, `design-lint`) no aplican a esta app.
La licencia PolyForm Perimeter permite usarlas en Labkia; no se pueden usar para hacer un producto que compita con esa colección de skills.

## 2. Reglas de código
- **Swift 6 con concurrencia estricta.** Sin `@unchecked Sendable` ni `nonisolated(unsafe)` sin un comentario que diga por qué. La interfaz vive en `@MainActor`; el audio y el reconocimiento, fuera del hilo principal.
- **`LabkiaCore` solo importa Foundation** (lo comprueba LBK-022). Nada de AVFoundation, Speech ni SwiftUI ahí.
- **Estado con `@Observable`**, nunca `ObservableObject` nuevo. Vistas pequeñas: cada una recibe solo lo que lee.
- **Navegación con `NavigationStack`** y rutas tipadas; sin `NavigationView`.
- **API actuales**: `foregroundStyle` (no `foregroundColor`), `.task` (no `onAppear` + `Task`), `ContentUnavailableView` para estados vacíos. Si la skill marca una API como obsoleta, no se usa.
- **Textos de la interfaz en String Catalogs**, uno por carpeta de feature (`App/Features/Rehearsal/Rehearsal.xcstrings`, usado con `table: "Rehearsal"`), para que dos agentes nunca editen el mismo catálogo. Región de desarrollo `es-MX`. Ningún texto visible fijo en el código.
- **Sin forzar desenvolvimientos** (`!`, `try!`) fuera de pruebas. Errores visibles con un mensaje claro en español.
- **Pruebas primero en el núcleo** (`uak red`), con `FakeClock`: ninguna prueba usa la hora real.
- **Datos según `docs/data/DATA.md`:** solo agregar, nunca reescribir un hecho; lo derivado se recalcula; ids UUIDv7; esquema de SwiftData compatible con CloudKit (todo opcional o con valor por defecto, sin `.unique`, relaciones opcionales, nunca renombrar campos).
- **Antes de `uak done` en una tarea de app**: compila sin advertencias, revisa con `swiftui-pro`, y pruébala en tu iPhone siguiendo `docs/demo/CHECKLIST.md`.

## 3. Diseño: que se vea bonita desde el inicio
- **Punto de partida (IDEA §0):** azul pastel y el motivo del viento ("te sopla lo que sigue"). Las tres direcciones del design lock (LBK-017) son variantes de esto; Joahan y Cristopher eligen viendo capturas.
- **Contraste:** el azul pastel va en fondos y superficies. El texto y los botones usan un azul profundo de la misma familia con contraste de al menos 4.5:1 (3:1 en texto grande). Se comprueba en modo claro y oscuro.
- **Modo oscuro desde el día uno** (cielo de noche, no gris plano). Todos los colores salen de `App/DesignSystem/`, ninguno escrito a mano en una vista.
- **El viento se mueve con propósito:** animaciones suaves (`TimelineView` + `Canvas`, o `PhaseAnimator`) que reaccionan a algo real. Por ejemplo, la brisa crece con la voz y se calma en el silencio. Con Reduce Motion activado el viento se detiene y queda una imagen fija. Durante el ensayo nada compite con la oración actual.
- **Liquid Glass (iOS 26):** las barras y hojas del sistema lo adoptan solas; vidrio propio solo en controles flotantes, nunca en contenido.
- **Tipografía del sistema con Dynamic Type** hasta los tamaños de accesibilidad, sin cortar texto. SF Symbols para íconos.
- **Hápticos sutiles** al dar una pista (desactivables), porque el usuario puede no estar mirando.
- **Cada pantalla tiene estados vacío, cargando y error**, diseñados con el mismo cuidado que el estado lleno.

## 4. Lista de la App Store (lo que más rechaza Apple, aplicado a Labkia)
| Requisito | Qué hacemos | Tarea | Revisado |
|---|---|---|---|
| Subir con Xcode 26+ y el SDK 26+ (desde el 2026-04-28) | Xcode 27.2 en las dos Mac; iOS mínimo recomendado 26 | LBK-001 | 2026-11-29, skill `app-store-review` |
| Textos de permisos claros y específicos | `NSMicrophoneUsageDescription` y `NSSpeechRecognitionUsageDescription` dicen para qué y que el audio no sale del teléfono. Se piden en el momento de ensayar, no al abrir la app | LBK-001, LBK-019 | — |
| Manifiesto de privacidad (`PrivacyInfo.xcprivacy`) | Sin rastreo y sin datos recolectados. Si se usa `UserDefaults`, se declara su motivo aprobado | LBK-001 | — |
| Etiqueta de privacidad igual al comportamiento real | "Datos no recolectados": el audio se procesa y se descarta, no hay servidor ni cuentas, y lo sincronizado va al iCloud privado del usuario, al que el equipo no tiene acceso. Si un día se suben datos de testers a un servidor, la etiqueta y la política cambian antes | LBK-028 | — |
| Política de privacidad con URL, y accesible dentro de la app | Página corta en español; enlace en Ajustes de la app | LBK-028 | — |
| Modos en segundo plano justificados | `audio` en `UIBackgroundModes`, porque el ensayo sigue con la pantalla bloqueada (se ensaya caminando). Ningún otro modo | LBK-001, LBK-013 | — |
| 2.1 completa, sin marcadores de posición | Nada de "Lorem", "TODO" ni pantallas vacías en el build que se sube. El revisor puede probar sin micrófono con el modo demostración, y las notas de revisión lo dicen | LBK-020, LBK-028 | — |
| 4.2 funcionalidad mínima | La app hace algo propio: escucha, decide y sopla; no es un lector de texto | — | — |
| Cifrado de exportación | `ITSAppUsesNonExemptEncryption = NO` en `Info.plist` | LBK-001 | — |
| Capturas de 6.9 pulgadas | Se toman del simulador del iPhone más grande con datos de muestra marcados | LBK-028 | 2026-11-29, skill `app-store-review` |
| Nombre de hasta 30 caracteres, subtítulo de 30 | "Labkia" es provisional (IDEA §0) | humano | 2026-11-29, skill `app-store-review` |
| Accesibilidad | VoiceOver recorre los 6 pasos; Dynamic Type sin cortes; contraste AA | LBK-017 y pantallas | — |

Fuentes que se revisan antes de subir: [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) · [Upcoming requirements](https://developer.apple.com/news/upcoming-requirements/) · [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files) · [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/).
