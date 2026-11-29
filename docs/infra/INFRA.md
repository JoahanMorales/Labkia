# Infraestructura de Labkia y cuellos de botella

Planeado el 2026-11-29. Labkia no tiene servidor: su "infraestructura" son dos Mac, dos iPhone, el kit de agentes, la integración continua, la firma de Apple, TestFlight, iCloud y el diagnóstico. Aquí está cada pieza, dónde se puede atorar y qué lo evita.

## 1. Las piezas
| Pieza | Decisión | Tarea |
|---|---|---|
| Herramientas | Xcode 27.2 (SDK iOS 27.2) en las dos Mac, fijado en `.xcode-version`; XcodeGen fijado en `scripts/check-tools.sh`; Swift 6 | LBK-001, LBK-041 |
| iOS mínimo | iOS 26: cubre la versión actual (27) y la anterior; `SpeechAnalyzer` y Liquid Glass existen desde 26 | LBK-041 |
| Código | `LabkiaCore` (Swift puro, Mac y Linux) + app delgada; `Package.swift` declara todos los objetivos desde el día 1 | LBK-001 |
| Proyecto | `project.yml` (XcodeGen); el `.xcodeproj` no se sube | LBK-041 |
| Firma | Cada desarrollador firma con su propio equipo sin tocar archivos compartidos: `Config/Local.xcconfig` (fuera de git) con `DEVELOPMENT_TEAM` y un sufijo de bundle id | LBK-041 |
| Pruebas | Núcleo: `swift test` (segundos). App: `scripts/test-app.sh` en un simulador propio por agente. Detector: `labkia-eval --check` | LBK-001, LBK-041, LBK-034 |
| Integración continua | GitHub Actions: núcleo en `macos-latest` y en ubuntu (trabajo `uak`), más `labkia-eval --check`. La app no se compila en CI (los runners tardan en tener la versión nueva de Xcode); se compila en cada Mac antes de `uak done` | LBK-001 |
| Datos | SwiftData de solo agregar en el teléfono; iCloud privado; exportar todo (`docs/data/DATA.md`) | LBK-016, LBK-037 a LBK-039 |
| Distribución | TestFlight interno desde la semana 2 con `scripts/archive.sh`; externo antes del 20 de diciembre | LBK-042 |
| Diagnóstico | `os.Logger` por categoría, signposts de latencia, MetricKit guardado en el teléfono; reportes de fallos de TestFlight en Xcode Organizer. Sin SDKs de terceros | LBK-043 |
| Coordinación | Kit uak en modo sprint: claims, revisiones cruzadas, `uak board` | instalado |

## 2. Cuellos de botella y cómo se evitan
| # | Cuello de botella | Impacto si no se atiende | Mitigación | Dónde |
|---|---|---|---|---|
| 1 | **La autorización de XcodeGen bloqueaba todo**: el setup juntaba paquete y app, y el contrato esperaba la app | Nadie empieza el núcleo hasta que Joahan autorice | El setup se partió: LBK-001 (paquete, 30 min, sin XcodeGen) desbloquea el contrato; LBK-041 (app) va en paralelo | TASKS |
| 2 | **Una sola membresía de pago, la de Cristopher** (decidido 2026-11-29). Si es Individual, solo él obtiene certificados de ese equipo | Joahan no podría instalar con el equipo de Cristopher | Si es Organization, Cristopher invita a Joahan al equipo. Si es Individual, Joahan firma con su equipo personal gratuito y su sufijo de bundle id en `Local.xcconfig`, sin iCloud en esos builds (`Labkia-Dev.entitlements`), y prueba iCloud vía TestFlight interno. Cristopher archiva y sube | LBK-041, H6, H10 |
| 3 | **La membresía de Apple** | Sin iCloud ni TestFlight; todo se descubre en la semana 5 | Resuelto: Cristopher ya tiene una activa; falta confirmar su tipo (H6) | H6 |
| 4 | **El esquema de CloudKit no se publica en Producción** | En TestFlight y en la App Store la sincronización falla en silencio | Inicializar el esquema en Desarrollo y publicarlo en Producción antes del primer TestFlight con iCloud. Producción solo acepta agregar, igual que nuestra regla | LBK-039, H9 |
| 5 | **Dos agentes usan el mismo simulador a la vez** | Pruebas que fallan sin razón, simuladores colgados | `scripts/test-app.sh` crea y usa un simulador propio por agente (`Labkia-<agente>`), y `DerivedData` por worktree en `.build/` | LBK-041 |
| 6 | **16 GB de RAM con 2 agentes + Xcode + simulador** | Builds lentos, Mac congelada | Máximo un trabajo con simulador a la vez por Mac (el segundo agente toma tareas del núcleo, que no usan simulador); el kit ya limita a 2 agentes por persona | INFRA, PROJECT |
| 7 | **Archivos compartidos con un solo dueño** (`project.yml`, `Package.swift`, `Info.plist`, `Models/`, `DesignSystem/`) | Tareas esperando a que otra edite un archivo ajeno | Todo se declara desde el inicio: objetivos del paquete, claves de `Info.plist`, fuentes por carpeta (XcodeGen toma `App/` entera), catálogos de textos por feature. Tipos internos de un módulo viven en el módulo; `Models/` solo para lo compartido o guardado. Un componente nuevo se crea en la carpeta de la feature y se promueve a `DesignSystem/` con `uak followup` | GUIDE, TASKS |
| 8 | **Ruta crítica larga** (setup → contrato → escalera → motor → ensayo → demo) | El primer ensayo real llega tarde | Contrato y Fakes en la ola 2; módulos contra el contrato; adaptadores en paralelo; `Uses contract` en vez de dependencias duras | grafo |
| 9 | **Decisiones humanas** (XcodeGen, dirección visual, spikes, membresía) | Agentes ociosos | Calendario abajo: todas en la semana 1, con dueño | PROJECT |
| 10 | **Revisión de Apple en vacaciones** (24–25 y 31 de diciembre) | El TestFlight externo no sale a tiempo | Primer TestFlight interno en la semana 2; externo (requiere revisión beta) antes del 20 de diciembre | LBK-042 |
| 11 | **Latencia de la pista** (meta menor de 150 ms) | La pista llega tarde y se siente torpe | Audio de la oración actual y la siguiente precargado en memoria; nunca leer disco al dar la pista; signpost que mide la latencia real | LBK-015, LBK-043 |
| 12 | **Hilo de audio en tiempo real** | Cortes de audio, cuadros perdidos | En el hilo de audio solo se calcula RMS y pico, sin memoria nueva ni bloqueos; los frames pasan al motor por un búfer acotado; SwiftData nunca en el hilo de audio ni en el principal | LBK-013, LBK-016 |
| 13 | **Reconocimiento largo** (sesiones de 30 min, calor, batería) | El reconocedor se detiene; el teléfono se calienta | Reinicio transparente si el reconocedor se cae, con el hueco marcado en el diario; medir batería y temperatura por 30 min en la lista de comprobación | LBK-014, LBK-026, LBK-043 |
| 14 | **Crecimiento de datos** (miles de sesiones) | Tablero lento, arranque lento | Consultas con límite; cachés derivadas recalculadas en segundo plano; bloques de flujo en almacenamiento externo; nunca cargar todas las sesiones al abrir | LBK-016, LBK-031 |
| 15 | **CI sin la versión nueva de Xcode** | PRs en rojo por la herramienta, no por el código | CI solo compila el núcleo (Swift 6.0 basta); la app se compila en las Mac con la versión fijada | LBK-001 |
| 16 | **Secretos** (llave de App Store Connect para subir builds) | Una llave filtrada en git | La llave `.p8` vive en el llavero de la Mac de Cristopher; `scripts/archive.sh` la lee de ahí; `secret-scan` del kit en cada commit | LBK-042 |
| 17 | **Números de build en conflicto** | Subidas rechazadas por repetir número | Número de build = número de commits de `main` (`git rev-list --count HEAD`), calculado al archivar | LBK-042 |
| 18 | **Uso del plan de los agentes** (ventana de 5 h) | Agentes detenidos a media tarea | `uak pace` y los límites del kit; tareas de 60 min o menos con un siguiente paso exacto | kit |

## 3. Capacidad
- 40 tareas de unos 55 min ≈ 37 h de agente, más revisiones (≈10 h) y retrabajo (≈30 %): unas 60 h de agente. Con 2 a 4 agentes son 3 a 5 días de trabajo de agentes.
- **El límite real son las personas y Apple:** decisiones, pruebas en iPhone, spikes, membresía, revisión beta. Por eso el calendario adelanta todo lo humano.

## 4. Calendario
| Semana | Fechas | Meta de salida |
|---|---|---|
| 1 | 30 nov – 6 dic | Día 1: XcodeGen autorizado (H4, hecho), tipo de membresía de Cristopher confirmado (H6), firma en las dos Mac (H10). Spikes H1–H3. Núcleo con `Replay` verde (LBK-011). App vacía corriendo en los dos iPhone. Dirección visual elegida (H5) |
| 2 | 7 – 13 dic | Ensayo real en los dos iPhone con pistas, diario y almacenamiento; modo demostración; **primer TestFlight interno** |
| 3 | 14 – 20 dic | Capa 2, análisis, tablero, práctica, exportar, respaldo, iCloud con esquema en Producción (H9); video plan B v1 (17 dic); **TestFlight externo enviado antes del 20**; ensayo diario con etiquetas (H7, H8) |
| 4 | 21 – 26 dic | Ajuste de umbrales con `labkia-eval` y sesiones reales; diagnóstico; auditoría de la App Store |
| 5 | 27 dic – 3 ene | Congelamiento: solo pulido, README, ensayo final desde un clon limpio, video final |
