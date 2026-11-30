# Suite de evaluación (IDEA §5.3)

Ocho líneas de tiempo con los casos difíciles. Cada una usa el mismo orador simulado que el pitch (`Fixtures/timelines/make_pitch_timeline.py`) sobre las primeras 8 oraciones del guion, y cambia **una sola cosa**. La excepción es `siglas-y-nombre-largo.json`, que lee su propio guion sintético (`siglas-y-nombre-largo.txt`, inventado: ningún guion de cliente entra al repositorio). Las genera `make_eval_timelines.py` de forma determinista: `python3 -I Fixtures/eval/make_eval_timelines.py` (`--check` verifica que coinciden). El formato es el de `Fixtures/README.md`.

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

## Validación contra el motor (2026-11-29)
Se corrieron por `RehearsalEngine` (LBK-010):
- **Seis de siete coinciden** con su resultado esperado, incluidos el atasco (3.0 s) y la pista anticipada (0.6 s).
- **`improvisacion.json` no coincide: el motor da una pista de más, y el error es del alineador.** La "y" improvisada salta 12 palabras adelante porque un "tu" reciente cuenta como contexto. Lo corrige LBK-047. El resultado esperado (ninguna pista) es el correcto. Exactamente para esto existe la suite.

## LBK-059 (2026-11-30): siglas y nombres largos
Feedback de Cristopher en iPhone: en el tramo de un nombre de ley con su sigla, pistas adelantadas y una traba real sin ayuda. Con `siglas-y-nombre-largo.json` (guion sintético con los mismos rasgos) se reprodujo **una parte**: con el alineador de antes, la sigla deletreada daba una pista de atasco que el orador no necesitaba. Que una traba real se quede sin ayuda **no se reprodujo** aquí, y el avance anticipado del resaltado (LBK-056) queda como otra causa posible de "pistas adelantadas": eso lo revisa LBK-060.
