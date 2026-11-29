# Datos de Labkia: qué se guarda, cómo y dónde

Decidido el 2026-11-29. Lo leen todas las tareas que tocan `Models/`, `Session/`, `Journal/`, `Backup/` o `App/Platform/Storage/`.
Meta: **desde el día 1 no se pierde nada de lo que pase en un ensayo**, y ninguna decisión de hoy obliga a tirar datos mañana.

## 1. Principios
1. **El teléfono es la fuente de verdad.** Guardar nunca depende de la red. Sin conexión, todo funciona y todo se guarda.
2. **Solo se agrega, nunca se reescribe.** Lo que pasó (un bloque de audio medido, una palabra reconocida, una pista, una etiqueta) es un hecho inmutable. Si el usuario cambia su respuesta a "¿la necesitabas?", se agrega una etiqueta nueva y gana la más reciente; la anterior se conserva.
3. **Lo derivado se recalcula.** `TroubleMap`, `Insights`, `UserBaseline` y los resúmenes son cachés: se pueden borrar y reconstruir desde los hechos en cualquier momento, con cualquier versión del motor.
4. **Se guarda mientras pasa, no al final.** El flujo de la sesión se escribe en bloques cada 2 s y al pasar a segundo plano. Si la app se cierra, se queda sin batería o falla a media sesión, al abrirla se recupera como "sesión interrumpida", con todo lo que alcanzó a pasar.
5. **Todo se puede reproducir.** Cada sesión guarda su flujo crudo y su contexto completo (versión del motor, `DetectorConfig` entero, ruta de audio, reconocedor). Con eso, `Replay` da exactamente las mismas decisiones, y un motor nuevo puede re-evaluar todo el historial: así el modelo mejora con datos viejos.
6. **Ids y tiempos que nunca chocan.** Ids UUIDv7 generados en el teléfono (ordenados por tiempo, únicos entre dispositivos, se pueden mezclar sin conflictos). Fechas en UTC con la zona horaria del usuario; tiempos dentro de la sesión en segundos relativos y monotónicos.
7. **Esquema compatible con iCloud desde el día 1.** Aunque la sincronización se encienda después, el esquema ya cumple las reglas de CloudKit: todo atributo opcional o con valor por defecto, sin `@Attribute(.unique)` (la unicidad se garantiza por id al mezclar), relaciones opcionales, sin regla de borrado `.deny`. Cambios de esquema: solo agregar campos; nunca renombrar ni cambiar tipos (CloudKit lo trata como borrar y crear). Versionado con `VersionedSchema` y cada registro lleva `schemaVersion`.
8. **El usuario manda sobre sus datos.** Puede exportarlos todos y puede borrarlos de verdad (borrado real, también en iCloud). Es la única excepción a "nunca se borra".

## 2. Qué se guarda
| Hecho | Detalle | Tamaño aprox. |
|---|---|---|
| Guion y **todas sus versiones** | Editar crea una versión nueva; las sesiones apuntan a la versión que se ensayó | pocos KB |
| Sesión | modo (ensayo, lo difícil, calentamiento, ensayo general, demostración), plan, inicio y fin, estado (completa, interrumpida, recuperada) | <1 KB |
| Contexto de la sesión | versión de la app y del motor, `DetectorConfig` completo, modelo de iPhone, versión de iOS, ruta de audio (integrado, cable, Bluetooth), reconocedor (API, idioma, en el dispositivo sí o no) | ~2 KB |
| Flujo de audio medido | RMS y pico cada 20 ms (no es audio: no se puede escuchar) | ~100 KB por 3 min |
| Palabras reconocidas | texto, provisional o final, `spokenAt`, `receivedAt`. Se quedan en el teléfono y el iCloud del usuario | ~20 KB por 3 min |
| Decisiones del detector | todas, también las de **no** dar pista en cada silencio o atasco candidato (más de 0.5 s), con señales y motivo | ~10 KB |
| Pistas | `CueEvent` inmutable: posición, disparador, escalón, retomó, segundos hasta retomar | <5 KB |
| Etiquetas | `CueLabelEvent` (del usuario o implícita), con fecha; se agregan, no se reemplazan | <1 KB |
| Planes de práctica | qué se propuso y cómo salió | <1 KB |

Un año de uso diario: cerca de 50 MB. Cabe sin problema en el teléfono y en iCloud.

**Qué no se guarda:** el audio. Excepción: el **modo laboratorio** (LBK-040), que solo existe en builds de desarrollo para Joahan y Cristopher, con aviso visible. La App Store nunca recibe un build que grabe audio.

## 3. Dónde vive y cómo se respalda
1. **En el teléfono (día 1):** SwiftData en `Application Support`, que entra al respaldo normal del iPhone (iCloud Backup o Finder). Los audios de las pistas van en `Caches` porque se regeneran desde el guion. Guardados explícitos tras cada bloque, sin depender del autoguardado.
2. **iCloud privado del usuario (LBK-039, cuando exista la membresía de Apple):** SwiftData con CloudKit en la base privada. Si pierdes o cambias el teléfono, todo regresa. Nadie del equipo puede leerlo y no hay servidor que mantener. Para la App Store sigue siendo "Datos no recolectados", porque el equipo no tiene acceso.
3. **Exportar todo (LBK-038):** un archivo con todos tus datos para guardarlo donde quieras y restaurarlo; restaurar dos veces no duplica nada.
4. **Datos para mejorar el modelo (LBK-035):** exportación con permiso explícito, **redactada**: posiciones del guion, marcas de muletilla y "fuera de guion", etiquetas y flujo medido; nunca audio ni lo que dijiste fuera del guion.

## 4. ¿Base de datos en Render o Supabase?
**Recomendación: no para los datos de los usuarios en el prototipo.**
- Un servidor obliga a cuentas, y con cuentas la App Store exige borrar la cuenta desde la app (guía 5.1.1(v)). También cambia la etiqueta de privacidad a "datos recolectados" y rompe la promesa de que todo se queda en el teléfono (C5).
- **Render, plan gratis:** la base expira a los 30 días; tras 14 días de gracia se borra con todos sus datos, y no tiene respaldos. Es justo lo contrario de "no perder nada" ([Render](https://render.com/docs/free)).
- **Supabase, plan gratis:** el proyecto se pausa tras una semana con poca actividad, no tiene respaldos automáticos y solo se restaura dentro de 90 días ([Supabase](https://supabase.com/docs/guides/platform/free-project-pausing)).
- iCloud privado da lo que se busca (nada se pierde si cambias de teléfono) sin servidor, sin cuentas y sin costo extra.

**Cuándo sí un servidor:** para juntar datos de investigación de testers que den permiso, cuando haya testers externos. Entonces: Supabase en plan Pro (respaldos diarios, sin pausas), solo inserciones con un id anónimo, políticas de fila que no permiten leer lo ajeno, y únicamente líneas de tiempo redactadas. Es una decisión humana con `uak decision` (dependencia nueva, red y etiqueta de privacidad).

## 5. Cómo se comprueba
- `LabkiaCore`: pruebas del diario (bloques cada 2 s, recuperación de una sesión interrumpida, nunca reescribe un bloque), de reproducción (una sesión guardada da las mismas decisiones) y de respaldo (restaurar dos veces no duplica).
- App: pruebas de almacenamiento en el simulador (`scripts/test-app.sh`): ida y vuelta de cada registro, el esquema cumple las reglas de CloudKit, una sesión cortada se recupera.
- En iPhone real (`docs/demo/CHECKLIST.md`): cerrar la app a la fuerza a media sesión y verificar que se recupera; borrar y reinstalar con iCloud encendido y verificar que todo regresa.
