# Fixtures

Datos fijos con resultado conocido para probar el núcleo sin micrófono, sin simulador y sin red (IDEA §3, §6).

| Archivo | Qué es |
|---|---|
| `scripts/pitch-labkia.txt` | El pitch de Labkia: 20 oraciones, una por línea; una línea en blanco abre sección. Secciones: problema (1–3), cómo funciona (4–9), ventaja (10–14), **precios (15–17)**, cierre (18–20) |
| `timelines/pitch-labkia-dos-trabas.json` | Ese pitch leído por un usuario sin historial que se traba dos veces. Es la prueba de aceptación del prototipo (LBK-011) y el modo demostración (LBK-020) |
| `timelines/make_pitch_timeline.py` | Genera el JSON de forma determinista desde el guion. Si cambias el guion o el modelo del orador, córrelo: `python3 -I Fixtures/timelines/make_pitch_timeline.py`; `--check` verifica que el JSON del repositorio coincide |
| `eval/` | Suite de casos difíciles (LBK-033) |

## Formato de una línea de tiempo
```json
{
  "name": "...", "description": "...",
  "script": "Fixtures/scripts/pitch-labkia.txt",
  "frame_seconds": 0.02,
  "segments": 20,
  "section_starts": [0, 3, 9, 14, 17],
  "marks": [ { "kind": "...", "segment": 6, "word": 10, "start": 54.42, "duration": 1.4, "expect_cue": true } ],
  "expected": [ { "segment": 6, "word": 10, "level": "corta", "trigger": "silencio", "after_silence": 1.0 } ],
  "events": [
    { "t": 0.0,   "type": "level", "rms": 0.0094 },
    { "t": 2.527, "type": "word",  "text": "te", "final": false, "spoken_at": 2.0 }
  ]
}
```
- `events` va ordenado por `t`, **el momento en que el evento llega al núcleo**. Para `level`, `t` es el inicio del bloque de 20 ms. Para `word`, `t` es cuando el reconocedor entrega la palabra y `spoken_at` es cuando empezó a decirse.
- Cada palabra llega dos veces: como provisional (`final: false`), entre 0.3 y 0.9 s después de `spoken_at`, y como final (`final: true`), 0.6 s después de que termina su oración. El alineador las une por `spoken_at` y texto.
- El texto reconocido viene como lo entrega un reconocedor: minúsculas con acentos y sin puntuación. El alineador normaliza.
- Índices desde 0: `segment` es la oración (`segment: 6` = oración 7) y `word` la palabra dentro de ella. En `expected`, `word` es la primera palabra que debe decir la pista, es decir, la siguiente que el usuario no ha dicho.
- `marks` describe los silencios importantes para las pruebas; no son entrada del motor.
- Campos opcionales que usará la suite: `history` (sesiones previas, para la capa 2).

## El orador simulado
- **0 a 2 s:** ruido de fondo, RMS 0.010 ± 0.001. Es la calibración (IDEA §5.1).
- **Palabras:** duran 0.16 s + 0.045 s por letra (tope 0.56 s). RMS de voz entre 0.09 y 0.21, un poco más bajo en el primer y último bloque de cada palabra. Unas 130 palabras por minuto; el pitch dura 2.6 min.
- **Entre palabras de una frase:** huecos de 40 a 80 ms con voz residual (RMS 0.045 ± 0.004). Quedan por encima del ruido, así que **no son silencio**.
- **Pausas normales**, tras una coma o un final de oración: nivel de ruido, en ciclo 0.30, 0.34, 0.40, 0.46 y 0.50 s, con **mediana de 0.40 s**. Ninguna llega a 0.9 s.
- **Qué cuenta como pausa** para la mediana del usuario: un silencio de al menos 0.15 s. Los huecos entre palabras no cuentan. Este número debe vivir en `DetectorConfig` (LBK-003) y usarlo `PauseDetector` (LBK-006).

## Los tres silencios marcados y de dónde sale `expected`
Reglas v0 de IDEA §5.3. A media oración el umbral es el mayor de 0.9 s y 2.5 × la pausa mediana; al final de una oración es 2.0 s. Tras una pista, el siguiente escalón llega 1.5 s después.

| Marca | Dónde | Silencio | Umbral | ¿Pista? |
|---|---|---|---|---|
| Pausa natural | Final de la oración 3 (`segment: 2`), que además cierra la sección | 1.2 s desde 28.62 s | 2.0 s (fin de oración) | **No**: 1.2 < 2.0 |
| Traba a media oración | Oración 7 (`segment: 6`), tras "sopla" (palabra 9), lejos de cualquier coma | 1.4 s desde 54.42 s | max(0.9, 2.5 × 0.40) = **1.0 s**. La mediana sale de las 11 pausas completas antes de la traba | **Sí, corta**, a 1.0 s: "al oído" (`word: 10`). La media llegaría a 2.5 s, pero el silencio termina a 1.4 s |
| Traba en la transición | Antes de la oración 15 (`segment: 14`), la primera de precios | 2.6 s desde 110.46 s | 2.0 s (fin de oración) | **Sí, corta**, a 2.0 s: "puedes ensayar" (`word: 0`). La media llegaría a 3.5 s |

**Por qué la pausa de la oración 3 no engaña al motor aunque el reconocimiento llegue tarde:** la última palabra de la oración llega a lo mucho 0.9 s después de empezar a decirse, así que llega antes de 1.0 s de silencio. Para entonces el puntero ya sabe que es fin de oración y el umbral es 2.0 s (LBK-010, "espera palabras atrasadas").
