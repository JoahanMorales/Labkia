# Suite de evaluación (IDEA §5.3)

Diez líneas de tiempo con los casos difíciles. Cada una usa el mismo orador simulado que el pitch (`Fixtures/timelines/make_pitch_timeline.py`) sobre las primeras 8 oraciones del guion, y cambia **una sola cosa**. La excepción son los dos `siglas-y-nombre-largo*.json`, que leen su propio guion sintético (`siglas-y-nombre-largo.txt`, inventado: ningún guion de cliente entra al repositorio). Las genera `make_eval_timelines.py` de forma determinista: `python3 -I Fixtures/eval/make_eval_timelines.py` (`--check` verifica que coinciden). El formato es el de `Fixtures/README.md`.

`labkia-eval` (LBK-034) las reproduce todas y falla si sobra o falta una pista esperada. Ningún cambio de umbral entra sin correrlas.

| Archivo | Qué cambia | Esperado | Por qué |
|---|---|---|---|
| `atasco-muletillas.json` | Oración 7, tras "sopla": dice "eeeh este eeeh mmm" dos veces sin callarse (unos 4 s) | **1 pista corta, disparador `atasco`**, en la oración 7, palabra 10, a los 3.0 s sin avanzar | Regla de atasco: 3 s sin avanzar con 2 o más muletillas y voz (no hay silencio, la regla de silencio no puede dispararse) |
| `pausa-en-coma.json` | Oración 6: pausa de 1.2 s en la coma tras "voz" | **Ninguna** | En una pausa natural el umbral es 1.4 s |
| `calle-ruidosa.json` | Desde el segundo 20 el ruido sube de 0.010 a 0.030 y la voz sube un 30 %; sigue hablando normal | **Ninguna** | El ruido nuevo primero parece voz (no hay silencio) y a los 3 s estable se toma como ruido; las pausas normales (≤ 0.5 s) nunca llegan a un umbral |
| `reconocimiento-lento.json` | Cada palabra llega 1.5 s después de decirse; pausa de 1.4 s al final de la oración 4 | **Ninguna** | El motor espera la última palabra antes de decidir el tipo de pausa; al llegar, es fin de oración (umbral 2.0 s) |
| `improvisacion.json` | Tras la oración 5 dice 8 palabras propias, sin muletillas | **Ninguna** | Improvisar no es atascarse; y una palabra corta improvisada ("y") no debe saltar el puntero |
| `parafrasis.json` | Oración 6: "escucha" → "oye", "sabe" → "conoce" | **Ninguna** | El alineador tolera palabras cambiadas y sigue |
| `misma-traba-tres-sesiones.json` | Se trabó en la oración 7 tras "sopla" las dos sesiones anteriores (`history`); hoy calla 0.75 s ahí | **1 pista corta, anticipada, a los 0.6 s** | Capa 2: tras dos sesiones seguidas el conteo es 1.5 y el umbral baja al tope del 40 %: 1.0 s × 0.6 = 0.6 s. Sin historial, 0.75 s < 1.0 s y no habría pista |
| `siglas-y-nombre-largo.json` | Guion propio: la oración 2 trae el nombre de una ley de 16 palabras y su sigla "(LFPDPPCD)", y "ley", "de", "la", "proceso" y "departamento" se repiten después. Lo lee de corrido; el reconocedor deletrea la sigla ("ele efe pe de pe pe ce de") y cambia "personas" → "persona" y "compra" → "compras" | **Ninguna** | Mientras el puntero está en una sigla, un número o un paréntesis, lo que no coincide no es muletilla ni repetición (LBK-059). Antes, las dos "de" de la sigla contaban como repetición de la "de" recién dicha: 3.4 s sin avanzar con 2 "muletillas" daban una pista de atasco falsa en la sigla |
| `siglas-y-nombre-largo-traba.json` | El mismo guion y reconocedor que el anterior, pero dentro del nombre de la ley, tras "Procesos", se calla 2.0 s | **Exactamente 1 pista corta**, oración 2, palabra 18 | Una traba real en el tramo de la sigla recibe ayuda una sola vez, y la sigla deletreada no agrega otra (LBK-062) |
| `sigues-hablando-tras-la-pista.json` | Oración 8: se calla 1.6 s tras "Labkia"; unos 0.4 s después de la pista retoma la oración desde "Cuando" (palabras ya dichas: el puntero no avanza hasta "te sopla") | **1 pista corta**, oración 8, palabra 8; con `v1` se cancela al retomar y no sube de escalón | Con `v0` solo un avance del puntero cancela: mientras repites el inicio de la oración, la pista sube a media encima de tu voz. `labkia-eval` no cuenta escalones (solo trabas), así que eso lo verifica la prueba `con_v1_retomar_tras_la_pista_la_cancela_sin_escalon` |

## Validación contra el motor (2026-11-29)
Se corrieron por `RehearsalEngine` (LBK-010):
- **Seis de siete coinciden** con su resultado esperado, incluidos el atasco (3.0 s) y la pista anticipada (0.6 s).
- **`improvisacion.json` no coincide: el motor da una pista de más, y el error es del alineador.** La "y" improvisada salta 12 palabras adelante porque un "tu" reciente cuenta como contexto. Lo corrige LBK-047. El resultado esperado (ninguna pista) es el correcto. Exactamente para esto existe la suite.

## LBK-059 (2026-11-30): siglas y nombres largos
Feedback de Cristopher en iPhone: en el tramo de un nombre de ley con su sigla, pistas adelantadas y una traba real sin ayuda. Con `siglas-y-nombre-largo.json` (guion sintético con los mismos rasgos) se reprodujo **una parte**: con el alineador de antes, la sigla deletreada daba una pista de atasco que el orador no necesitaba. Que una traba real se quede sin ayuda **no se reprodujo** aquí, y el avance anticipado del resaltado (LBK-056) queda como otra causa posible de "pistas adelantadas": eso lo revisa LBK-060.

## LBK-062 (2026-11-30): `DetectorConfig.v1`
Feedback de Cristopher en iPhone: "se adelanta", "me interrumpe". `v1` cambia, respecto a `v0`: piso a media oración 0.9 → **1.2 s**, factor de pausa mediana 2.5 → **3.0**, `cancelOnResumedVoice` **encendido**, `maxCuesPerEpisode` 3 → **2** y `cueCooldownSeconds` 0 → **4.0 s**. Solo la app (`RehearsalModel`) usa `v1` y lo guarda en el contexto de la sesión; el motor, las pruebas, el modo demostración y las sesiones guardadas siguen con `v0`.

### v0 contra v1
Salida real en el commit `90da85b`:
- `swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures` → `total: 11 líneas, 0 de sobra, 0 sin pista · SUITE_OK`, salida 0.
- `swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures --config v1` → `total: 11 líneas, 0 de sobra, 0 sin pista · SUITE_OK`, salida 0.

| Línea de tiempo | Esperadas | v0 de sobra | v0 sin pista | v0 retraso | v1 de sobra | v1 sin pista | v1 retraso |
|---|---|---|---|---|---|---|---|
| `timelines/pitch-labkia-dos-trabas` | 2 | 0 | 0 | +0.00 s | 0 | 0 | +0.10 s |
| `eval/atasco-muletillas` | 1 | 0 | 0 | +0.00 s | 0 | 0 | +0.00 s |
| `eval/calle-ruidosa` | 0 | 0 | 0 | — | 0 | 0 | — |
| `eval/improvisacion` | 0 | 0 | 0 | — | 0 | 0 | — |
| `eval/misma-traba-tres-sesiones` | 1 | 0 | 0 | +0.00 s | 0 | 0 | +0.12 s |
| `eval/parafrasis` | 0 | 0 | 0 | — | 0 | 0 | — |
| `eval/pausa-en-coma` | 0 | 0 | 0 | — | 0 | 0 | — |
| `eval/reconocimiento-lento` | 0 | 0 | 0 | — | 0 | 0 | — |
| `eval/siglas-y-nombre-largo-traba` | 1 | 0 | 0 | −0.30 s | 0 | 0 | −0.00 s |
| `eval/siglas-y-nombre-largo` | 0 | 0 | 0 | — | 0 | 0 | — |
| `eval/sigues-hablando-tras-la-pista` | 1 | 0 | 0 | −0.26 s | 0 | 0 | +0.00 s |

El retraso es el silencio al dar la pista menos el `after_silence` esperado. Los dos casos nuevos esperan el silencio de `v1` (1.2 s), por eso con `v0` salen negativos: `v0` sopla 0.3 s antes. En el pitch y en la capa 2, `v1` sopla 0.10 y 0.12 s más tarde que `v0`; ninguna traba esperada se queda sin pista.

### Cómo se eligieron piso y factor
Barrido de piso {0.9 … 1.4} × factor {2.5, 3.0, 3.5} × enfriamiento {0, 4 s} sobre la suite con `labkia-eval --config v1` (36 corridas). Los valores se cambiaban con un parche temporal que no entró al repositorio; para repetirlo, agrega en `Sources/LabkiaEval/main.swift`, justo después de `let folder = …`:

```swift
if let sweep = ProcessInfo.processInfo.environment["SWEEP"]?.split(separator: ",").compactMap({ Double($0) }), sweep.count == 3 { config.midSentenceFloorSeconds = sweep[0]; config.medianPauseFactor = sweep[1]; config.cueCooldownSeconds = sweep[2] }
```

y corre:

```bash
B=$(swift build --package-path Packages/LabkiaCore --show-bin-path)/labkia-eval; for fl in 0.9 1.0 1.1 1.2 1.3 1.4; do for fa in 2.5 3.0 3.5; do for cd in 0 4; do echo "$fl $fa $cd $(SWEEP=$fl,$fa,$cd $B Fixtures --config v1 | tail -1)"; done; done; done
```

Resultado:
- Pasan todas las combinaciones con piso ≤ 1.2 s y factor ≤ 3.0.
- Con factor 3.5 (cualquier piso) o piso ≥ 1.3 s (cualquier factor) falla **un** caso: `misma-traba-tres-sesiones` se queda sin pista. Ahí la capa 2 baja el umbral como mucho un 40 % y la traba dura 0.75 s, así que el umbral base no puede pasar de 0.75 / 0.6 = 1.25 s.
- Por eso 1.2 s y ×3.0 (con la pausa mediana de la suite, 0.4 s: 3.0 × 0.4 = 1.2 s) son lo más paciente que la suite permite.

### Lo que la suite no mide (honesto)
- El enfriamiento (4.0 s) y el tope de 2 pistas por traba no cambian ningún resultado de la suite: el barrido da lo mismo con 0 y con 4 s, y `labkia-eval` cuenta trabas, no escalones. Son valores de partida **[Por validar]** con sesiones reales: 4.0 s cubre la escalera de `v1` (2 pistas × 1.5 s) con margen.
- La ventana de eco (lección de LBK-060: 0.4 s por palabra de la pista + `echoTailSeconds`) no bloquea la cancelación en `v1`: tras la pista corta (2 palabras) el eco dura 2 × 0.4 + 0.2 = 1.0 s y la voz sostenida cancela a 1.0 + 0.25 = 1.25 s, antes del escalón a 1.5 s; una palabra que no es eco cancela en cuanto llega. Con `maxCuesPerEpisode = 2` no hay escalón «larga», que es donde la ventana de la media (5 palabras, 2.2 s) duraría más que `escalationDelaySeconds`. `cueSecondsPerWord` vive en `Engine/` y no se tocó.
- La cancelación al retomar sí se verifica, con la prueba `con_v1_retomar_tras_la_pista_la_cancela_sin_escalon` sobre `sigues-hablando-tras-la-pista.json`: con `v0` suena corta y luego media; con `v1` solo la corta, cancelada.

## Motor v2 (2026-12-04): `DetectorConfig.v2`
Feedback de Joahan en iPhone: «la pista tarda», «repite la palabra y sigue», «sigue sonando aunque ya hablo» (`docs/research/2026-12-04-motor-v2.md`, en la rama `notas/motor-v2`). `v2` cambia, respecto a `v0`: piso a media oración 0.9 → **0.8 s** (factor de la mediana **2.5**, igual), pausa natural 1.4 → **1.2 s**, fin de oración 2.0 → **1.8 s**, espera del reconocedor 1.5 → **1.0 s**, atasco 3.0 → **2.0 s**, `escalationDelaySeconds` 1.5 → **2.0 s** contada desde el **fin** de la pista (`escalateFromCueEnd`), `bargeInLevelFactor` **0.5**, `previewFraction` **0.5**, y como `v1`: `cancelOnResumedVoice`, 2 pistas por traba y 4.0 s de enfriamiento. `v0` y `v1` no cambian: la prueba `v0_y_v1_deciden_exactamente_igual_que_antes_del_motor_v2` compara una huella de todas sus salidas contra la tomada en `main` (`bfe2779`).

### v0, v1 y v2
Salida real en el commit `dcbda57` (Swift 6.0.3, Linux):
- `swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures --config v0` → `total: 11 líneas, 0 de sobra, 0 sin pista · SUITE_OK`, salida 0.
- `… --config v1` → `total: 11 líneas, 0 de sobra, 0 sin pista · SUITE_OK`, salida 0.
- `… --config v2` → `total: 11 líneas, 3 de sobra, 0 sin pista · SUITE_FALLA`, salida 1.

| Línea de tiempo | Esperadas | v0 de sobra | v0 sin pista | v0 retraso | v1 de sobra | v1 sin pista | v1 retraso | v2 de sobra | v2 sin pista | v2 retraso |
|---|---|---|---|---|---|---|---|---|---|---|
| `timelines/pitch-labkia-dos-trabas` | 2 | 0 | 0 | +0.00 s | 0 | 0 | +0.10 s | 0 | 0 | −0.10 s |
| `eval/atasco-muletillas` | 1 | 0 | 0 | +0.00 s | 0 | 0 | +0.00 s | 0 | 0 | −1.00 s |
| `eval/calle-ruidosa` | 0 | 0 | 0 | — | 0 | 0 | — | 0 | 0 | — |
| `eval/improvisacion` | 0 | 0 | 0 | — | 0 | 0 | — | 0 | 0 | — |
| `eval/misma-traba-tres-sesiones` | 1 | 0 | 0 | +0.00 s | 0 | 0 | +0.12 s | 0 | 0 | +0.00 s |
| `eval/parafrasis` | 0 | 0 | 0 | — | 0 | 0 | — | 0 | 0 | — |
| `eval/pausa-en-coma` | 0 | 0 | 0 | — | 0 | 0 | — | **1** | 0 | — |
| `eval/reconocimiento-lento` | 0 | 0 | 0 | — | 0 | 0 | — | **2** | 0 | — |
| `eval/siglas-y-nombre-largo-traba` | 1 | 0 | 0 | −0.30 s | 0 | 0 | −0.00 s | 0 | 0 | −0.40 s |
| `eval/siglas-y-nombre-largo` | 0 | 0 | 0 | — | 0 | 0 | — | 0 | 0 | — |
| `eval/sigues-hablando-tras-la-pista` | 1 | 0 | 0 | −0.26 s | 0 | 0 | +0.00 s | 0 | 0 | −0.26 s |

Ninguna traba esperada se queda sin pista con `v2`, y sopla antes (el atasco, 1.0 s antes). Pero da **3 pistas de sobra**:
- `pausa-en-coma`: la pausa natural del caso dura 1.2 s, justo el umbral nuevo de pausa natural (1.2 s), así que llega al límite y dispara.
- `reconocimiento-lento`: el reconocedor del caso entrega cada palabra 1.5 s tarde y `v2` solo lo espera 1.0 s. Decide antes de saber que la pausa es de fin de oración, la trata como media oración (piso 0.8 s) y sopla dos veces.

Los valores de `v2` son los que pidió el plan y **no se cambiaron**. Con un parche temporal (que no entró al repositorio) se midió:
- Pausa natural 1.3 s → solo falla `reconocimiento-lento` (2 de sobra).
- Espera del reconocedor 1.5 s → solo falla `pausa-en-coma` (1 de sobra).
- Las dos juntas → `total: 11 líneas, 0 de sobra, 0 sin pista · SUITE_OK`.

Si en el iPhone salen pistas en las comas o al final de las oraciones, ese es el ajuste a probar primero.

### Lo que la suite no mide
- `labkia-eval` cuenta trabas, no escalones ni cancelaciones, y la voz falsa de la reproducción no informa duración: la espera desde el fin de la pista, la cancelación por voz fuerte y el aviso previo no cambian ninguna cifra de la tabla. Se verifican con las pruebas de `Tests/LabkiaCoreTests/Engine/MotorV2Tests.swift`.
- El nivel de la cancelación por voz fuerte (la mitad de la mediana de los bloques con voz) es un punto de partida **[Por validar]**: depende de cuánto eco deje pasar la cancelación de eco del iPhone.

### Ajuste del 2026-12-05: v2 queda en `SUITE_OK`
Se aplicó el parche medido arriba: pausa natural **1.3 s** (antes 1.2) y espera del reconocedor **1.5 s** (antes 1.0). La tabla de arriba es la de antes del ajuste. Salida real en el commit `5e562a9` (Swift de Xcode 27.2, macOS):

- `swift run labkia-eval --check --config v2 ../../Fixtures` → `total: 11 líneas, 0 de sobra, 0 sin pista · SUITE_OK`, salida 0.
- `swift test` → 120 pruebas en verde.

### Riesgo continuo (LBK-065, 2026-12-05)
`v2` enciende `riskFloorSeconds = 0.5`: a media oración el umbral baja en proporción a un puntaje de riesgo de 0 a 1 (prior de posición × 0.5 + dificultad del texto × 0.5 + ritmo que se frena × 0.4, acotado). Con riesgo 0 queda en el piso de siempre (0.8 s); con riesgo 1, en 0.5 s. `v0` y `v1` lo dejan apagado y deciden igual (la huella de `MotorV2Tests` sigue en verde). Los pesos son puntos de partida **[Por validar]**: ningún caso de la suite mide todavía una palabra difícil sin historial.

Salida real, `labkia-eval --check Fixtures --config v2`, antes (commit `a4cf8f4`) y después de encender el riesgo:

| Línea de tiempo | Retraso antes | Retraso después |
|---|---|---|
| `timelines/pitch-labkia-dos-trabas` | −0.10 s | −0.10 s |
| `eval/atasco-muletillas` | −1.00 s | −1.00 s |
| `eval/misma-traba-tres-sesiones` | +0.00 s | +0.00 s |
| `eval/siglas-y-nombre-largo-traba` | −0.40 s | −0.40 s |
| `eval/sigues-hablando-tras-la-pista` | −0.26 s | −0.36 s |

Las tres configuraciones: `total: 11 líneas, 0 de sobra, 0 sin pista · SUITE_OK`. `swift test`: 126 pruebas en verde.
