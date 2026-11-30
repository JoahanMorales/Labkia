# Lista para la App Store

Auditoría hecha con la skill `app-store-review` el **2026-11-30**. Se revisó contra `main` en `002f702`, con un build Release de simulador. Las fuentes se leyeron ese mismo día:

- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), actualizada el 16 de octubre de 2026.
- [Upcoming requirements](https://developer.apple.com/news/upcoming-requirements/).
- [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/).
- [App privacy details](https://developer.apple.com/app-store/app-privacy-details/).
- [Required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api). La página no se pudo leer completa; el código `CA92.1` sale de la guía de la skill (`references/privacy-manifest.md`). Antes de subir, confírmalo en esa página.

## 1. Bloqueos: sin resolverlos no se sube

| # | Qué falla | Requisito y fuente | Qué hacer | Tarea |
|---|---|---|---|---|
| B1 | El build Release usa `UserDefaults` (`@AppStorage("labkiaHaptics")` en el ensayo, en la demo y en Ajustes, y el interruptor de `ExportModel`), pero `App/PrivacyInfo.xcprivacy` declara `NSPrivacyAccessedAPITypes` vacío. App Store Connect rechaza la subida si falta el motivo (ITMS-91053). | APIs con motivo obligatorio, exigido desde el 1 de mayo de 2024 (Upcoming requirements) | Declarar `NSPrivacyAccessedAPICategoryUserDefaults` con el motivo `CA92.1`: datos que solo lee la propia app. | **Resuelto** en LBK-063 (2026-11-30) |
| B2 | La pestaña Ajustes muestra un marcador de posición vacío. `SettingsView` ya existe, pero `RootView` no la usa. | 2.1, app completa sin marcadores de posición | En `RootView`, cambiar `placeholder(...)` de la pestaña Ajustes por `SettingsView(store: library.eventStore)`. | **Resuelto** en LBK-063 (2026-11-30) |
| B3 | La política de privacidad necesita una URL pública en App Store Connect, además de estar dentro de la app. Dentro de la app ya está: Ajustes → Privacidad. | 5.1.1(i) | Publicar `docs/app-store/privacy-policy.md` en una URL pública, por ejemplo GitHub Pages o un sitio del equipo, y pegarla en App Store Connect. | **humano** (publicar es decisión suya) |
| B4 | Hace falta la membresía de pago de Apple Developer para el perfil de distribución, el archivo y la subida. Hoy se firma con el equipo personal gratuito. | Envío por App Store Connect | Inscribirse en el Apple Developer Program. | **humano** (cuesta dinero) |

## 2. Arreglos menores: no bloquean la subida

| # | Qué | Qué hacer |
|---|---|---|
| M1 | La versión de la app es siempre `0.1.0 (1)`. | **Resuelto en parte** en LBK-063: el build escribe `LabkiaCommit` (con `*` si había cambios sin commit) y Ajustes lo muestra junto a la versión. Falta subir `CFBundleVersion` en cada entrega a TestFlight. |
| M2 | Las fechas de archivos (`creationDateKey`) solo se leen en `LabAudioRecorder`, que existe únicamente con `LABKIA_LAB` (Debug). | Nada mientras el modo laboratorio siga fuera de Release. Si algún día entra a Release, declarar `NSPrivacyAccessedAPICategoryFileTimestamp` con `C617.1`. |
| M3 | El nombre «Labkia» es provisional (IDEA §0). | Lo decide el humano antes de crear la ficha. |

## 3. Lo que ya está bien (comprobado en el código)

- **SDK:** desde el 28 de abril de 2026 se exige Xcode 26 o posterior con el SDK de iOS 26. Se compila con Xcode 27.2.
- **Textos de permisos:**
  - `NSMicrophoneUsageDescription` y `NSSpeechRecognitionUsageDescription` explican para qué se usan y que el audio no sale del teléfono (`App/Info.plist`).
  - Los dos permisos se piden al ensayar, no al abrir la app.
  - La Voz personal no lleva texto en Info.plist: iOS muestra su propio aviso. Ajustes explica qué es antes de pedirla.
- **Sin rastreo:** `NSPrivacyTracking = false`, sin dominios y sin ATT. La app no tiene SDKs de terceros ni hace llamadas de red, así que no debe mostrar el aviso de ATT.
- **Pagos:** no hay compras ni enlaces de pago, así que la guía 3.1.1 no aplica.
- **Segundo plano:** solo el modo `audio` en `UIBackgroundModes`, porque el ensayo sigue con la pantalla bloqueada. No hay otros modos.
- **Cifrado:** `ITSAppUsesNonExemptEncryption = NO`.
- **Permisos de la app:** los dos archivos de permisos (`App/Labkia.entitlements` y `App/Labkia-Dev.entitlements`) están vacíos. iCloud (LBK-039) agregará los suyos con su propia revisión.
- **Funcionalidad mínima (4.2):** la app escucha, decide cuándo te trabas y te sopla la palabra. Es más que un lector de texto.
- **Datos de muestra** (`-labkiaProgressSample`, «Datos de muestra») y **modo laboratorio:** existen solo en Debug (`#if DEBUG`, `LABKIA_LAB`).

## 4. Etiqueta de privacidad (App Store Connect → App Privacy)

Apple define «recolectar» como mandar datos fuera del teléfono de forma que tú o tus socios puedan verlos por más tiempo del necesario para atender la solicitud en ese momento.

| Dato | ¿Se recolecta? | Por qué |
|---|---|---|
| Audio y voz | **No** | Se procesan en el teléfono y se descartan. No hay servidor. |
| Guiones, ensayos, pistas | **No** | Viven en el teléfono. iCloud es la cuenta privada del usuario y el equipo no tiene acceso, así que no entra en la definición de Apple. |
| «Exportar todo» (respaldo) | **No** | El usuario lo manda a donde él elija (Archivos, AirDrop). Nunca llega al equipo por diseño de la app. |
| «Ayudar a mejorar Labkia» | **Sí**: Interacción con el producto, no vinculada, sin rastreo, para Analítica (decisión A) | Si el usuario lo manda al equipo, el equipo sí tiene acceso. |

**Decisión sobre «Ayudar a mejorar Labkia»: A, tomada por Joahan el 2026-11-30.** Apple deja de declarar un dato solo si se cumplen todos sus criterios, entre ellos que «el nombre o la cuenta del usuario se muestre de forma visible» al enviarlo. Labkia no tiene cuentas, así que ese criterio no se cumple y, según la regla («si cumple algunos pero no todos, se declara»), el dato se declara. Hay dos caminos:

- **A (elegida):** declarar **Uso → Interacción con el producto**:
  - no vinculado a la identidad;
  - sin rastreo;
  - propósito: Analítica.

  El cambio va en dos lugares:
  - **App Store Connect:** la etiqueta queda en «Datos no vinculados a ti».
  - **`PrivacyInfo.xcprivacy`:** agregar `NSPrivacyCollectedDataTypeProductInteraction` con `Linked = false`, `Tracking = false` y propósito `NSPrivacyCollectedDataTypePurposeAnalytics`. Va en el mismo followup de LBK-041 que B1.
- **B (descartada):** quitar el interruptor del build de la App Store (dejarlo solo en TestFlight) y declarar «Datos no recolectados».

`PrivacyInfo.xcprivacy` ya lo declara (LBK-063, comprobado en `AppTestsSmoke`). Falta que App Store Connect diga lo mismo: en **Datos no vinculados a ti**, Uso → Interacción con el producto → Analítica; todo lo demás, no recolectado. La política ya describe ese envío.

## 5. Clasificación por edad

**4+.** Respuestas del cuestionario:

- Violencia, contenido sexual, lenguaje, drogas, apuestas y terror: ninguno.
- Contenido generado por usuarios: **no**. Los guiones son del propio usuario y nadie más los ve.
- Navegador web sin restricciones: no.
- Mensajería entre usuarios: no.
- Funciones de salud o médicas: no.

## 6. Nombre y subtítulo (máximo 30 caracteres cada uno)

- **Nombre:** «Labkia» (6). Es provisional.
- **Subtítulo propuesto:**
  - «Tu apuntador para ensayar» (25).
  - Alternativa: «Ensaya sin trabarte» (19).
- Sin precios, sin nombres de competidores y sin promesas que el build no cumpla (2.3).

## 7. Notas para el revisor (2.1)

> Labkia es un apuntador de ensayo: escucha al usuario mientras lee su guion en voz alta y, si se traba (silencio o muletillas), le sopla la siguiente palabra en voz baja.
>
> **Para probar sin hablar:** en la pestaña Guiones toque «Ver demostración» (el botón de reproducir arriba a la derecha, o en la pantalla vacía). Reproduce un ensayo grabado con datos de muestra: se ve el resaltado avanzar y las pistas subir de corta a media y larga. No necesita micrófono.
>
> **Para probar con la voz:**
> 1. Cree un guion con «Nuevo guion» y pegue cualquier texto de unos párrafos.
> 2. Toque «Ensayar» y permita el micrófono y el reconocimiento de voz.
> 3. Lea en voz alta y quédese callado unos segundos a la mitad de una oración: Labkia dice la siguiente palabra.
> 4. Al terminar, la pestaña Progreso muestra dónde se trabó, y «Practicar» ensaya solo esos tramos.
>
> **Privacidad:** todo el reconocimiento ocurre en el dispositivo. La app no tiene cuentas, servidor ni red. El permiso de Voz personal es opcional y solo cambia la voz de las pistas. La política está en Ajustes → Privacidad.
>
> No se necesitan cuentas de prueba.

## 8. Capturas

La pantalla obligatoria es la de iPhone de 6.9 pulgadas. Si se entregan esas, la de 6.5 deja de ser obligatoria.

- **Tamaños aceptados:** 1320×2868, 1290×2796 o 1260×2736, en vertical.
- **Cantidad:** de 1 a 10 por idioma.
- **Cómo tomarlas:**
  - Simulador «iPhone 18 Pro Max» (1320×2868), barra de estado a las 9:41.
  - `-labkiaProgressSample YES` para tener ensayos de muestra.
  - Antes de tomarlas hay que quitar la etiqueta «Datos de muestra», que solo aparece en Debug. También se pueden tomar con un build Release y datos reales de ensayo.

| # | Pantalla | Qué se ve | Cómo abrirla (Debug) |
|---|---|---|---|
| 1 | Ensayo con pista | El guion resaltado y la burbuja de la pista | `-labkiaSeed pitch -labkiaRehearsal corta` |
| 2 | Guiones | La lista con el boleto de la fecha de presentación | `-labkiaSeed pitch` |
| 3 | Resumen al terminar | Dónde te trabaste y «Ensayar lo difícil» | Pendiente: `SummaryView` todavía no se muestra al terminar un ensayo ni tiene ruta de captura en la app (`SummaryDebugScreen`, `-labkiaSummary seeded`, no está conectada) |
| 4 | Progreso | El mapa de calor del guion y las trabas bajando | `-labkiaTab progress` |
| 5 | Practicar | El calentamiento del día con tus puntos difíciles | `-labkiaTab progress -labkiaOpenPractice YES` |
| 6 | Ajustes → Privacidad | «Tu voz no sale de tu iPhone» | `-labkiaTab settings -labkiaSettingsScroll version` |

Los textos sobre las capturas, si se usan, deben describir lo que hace el build y nada más (2.3).

## 9. Antes de cada envío

1. Volver a leer las fuentes de arriba y anotar la fecha nueva.
2. Archivar en Release con el perfil de distribución, validar en el Organizer y subir a TestFlight.
3. Revisar en TestFlight, en dos tamaños de iPhone:
   - modo demostración;
   - ensayo con voz;
   - permisos negados (el ensayo explica cómo darlos y ofrece la demostración);
   - Ajustes → Privacidad.
4. Confirmar que la etiqueta de privacidad, `PrivacyInfo.xcprivacy` y esta política dicen lo mismo.
