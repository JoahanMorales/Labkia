#!/usr/bin/env python3
"""Genera Fixtures/timelines/pitch-labkia-dos-trabas.json a partir de Fixtures/scripts/pitch-labkia.txt.

Determinista (sin azar real): correrlo dos veces da el mismo archivo. Solo biblioteca estándar.
Uso: python3 -I Fixtures/timelines/make_pitch_timeline.py [--check]
  --check  no escribe; sale con 1 si el JSON del repositorio no coincide con lo que genera este script.

Modelo del orador (los números están explicados en Fixtures/README.md):
- 2 s de ruido de fondo al inicio (calibración, IDEA §5.1).
- Cada palabra dura 0.16 s + 0.045 s por letra (tope 0.56 s), en múltiplos de 20 ms (unas 130 palabras por minuto con pausas).
- Entre palabras de una misma frase hay un hueco de 40 a 80 ms con nivel de voz residual (no es silencio).
- Tras una coma o un final de oración hay una pausa con nivel de ruido, tomada en ciclo de
  PAUSES (mediana 0.40 s).
- Tres silencios marcados (IDEA §3): 1.2 s al final de la oración 3, 1.4 s a mitad de la oración 7 (tras
  "sopla"), 2.6 s en la transición a la sección de precios.
- Reconocimiento: cada palabra llega como provisional (final=false) entre 0.3 y 0.9 s después de empezar a
  decirse (spoken_at), y llega otra vez como final (final=true) 0.6 s después de terminar su oración.
"""
from __future__ import annotations

import json
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "Fixtures" / "scripts" / "pitch-labkia.txt"
OUT = ROOT / "Fixtures" / "timelines" / "pitch-labkia-dos-trabas.json"

FRAME = 0.02                       # un nivel de audio cada 20 ms (docs/data/DATA.md §2)
CALIBRATION = 2.0                  # ruido de fondo al inicio
PAUSES = [0.30, 0.34, 0.40, 0.46, 0.50]   # pausas normales en coma y fin de oración; mediana 0.40
MICRO_GAPS = [0.04, 0.06, 0.08]   # huecos entre palabras de una frase: no son pausas
MIN_PAUSE = 0.15                   # un silencio cuenta como pausa (para la mediana) desde 0.15 s

# Silencios marcados. Índices de oración desde 0 (oración 3 = 2, oración 7 = 6).
END_OF_SENTENCE_PAUSE = {2: 1.20}             # pausa natural: no debe dar pista
MID_SENTENCE_STALL = {(6, 9): 1.40}           # (oración, índice de palabra tras la que se calla): traba
SECTION_TRANSITION_STALL = 2.60               # antes de la primera oración de la sección de precios
PRICING_FIRST_WORDS = "puedes ensayar tu primer guion"

# Reglas v0 de IDEA §5.3 (copiadas aquí solo para calcular `expected`; la fuente es DetectorConfig).
MID_FLOOR, MEDIAN_FACTOR, END_OF_SENTENCE_THRESHOLD = 0.9, 2.5, 2.0

NOISE_RMS, RESIDUAL_RMS = 0.010, 0.045


class Lcg:
    """Generador congruencial: variación reproducible sin depender de `random`."""

    def __init__(self, seed: int) -> None:
        self.state = seed

    def unit(self) -> float:
        self.state = (1103515245 * self.state + 12345) % (2 ** 31)
        return self.state / (2 ** 31)


def grid(seconds: float) -> float:
    return round(round(seconds / FRAME) * FRAME, 2)


def normalize(word: str) -> str:
    plain = unicodedata.normalize("NFD", word.lower())
    plain = "".join(c for c in plain if unicodedata.category(c) != "Mn")
    return re.sub(r"[^a-z0-9ñ]", "", plain)


def read_sentences() -> tuple[list[list[str]], list[bool]]:
    """Oraciones (una por línea) con sus palabras tal como se dicen, y si cada una abre sección."""
    sentences: list[list[str]] = []
    section_start: list[bool] = []
    blank_before = True
    for line in SCRIPT.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            blank_before = True
            continue
        sentences.append(line.split())
        section_start.append(blank_before)
        blank_before = False
    return sentences, section_start


def spoken_text(token: str) -> str:
    """Lo que entrega un reconocedor: minúsculas con acentos, sin puntuación."""
    return re.sub(r"[^\wáéíóúüñ]", "", token.lower())


def build() -> dict:
    sentences, section_start = read_sentences()
    pricing = next(i for i, words in enumerate(sentences)
                   if " ".join(normalize(w) for w in words[:5]) == PRICING_FIRST_WORDS)
    lcg = Lcg(20261129)

    words_out: list[dict] = []      # {"segment", "word", "text", "start", "end"}
    silences: list[tuple[float, float]] = []   # (inicio, duración) de cada silencio de nivel de ruido
    marks: list[dict] = []
    t = CALIBRATION
    pause_cycle = 0

    def next_pause() -> float:
        nonlocal pause_cycle
        value = PAUSES[pause_cycle % len(PAUSES)]
        pause_cycle += 1
        return value

    for s, words in enumerate(sentences):
        if s == pricing:
            silences.append((t, SECTION_TRANSITION_STALL))
            marks.append({"kind": "traba_transicion", "segment": s, "word": 0,
                          "start": round(t, 2), "duration": SECTION_TRANSITION_STALL, "expect_cue": True})
            t = grid(t + SECTION_TRANSITION_STALL)
        for w, token in enumerate(words):
            duration = grid(min(0.56, 0.16 + 0.045 * len(normalize(token))))
            words_out.append({"segment": s, "word": w, "text": spoken_text(token),
                              "start": round(t, 2), "end": round(t + duration, 2)})
            t = grid(t + duration)
            last_word = w == len(words) - 1
            if (s, w) in MID_SENTENCE_STALL:
                gap = MID_SENTENCE_STALL[(s, w)]
                silences.append((t, gap))
                marks.append({"kind": "traba_media_oracion", "segment": s, "word": w + 1,
                              "start": round(t, 2), "duration": gap, "expect_cue": True})
                t = grid(t + gap)
            elif last_word:
                if s == len(sentences) - 1:
                    break
                if s + 1 == pricing:
                    continue  # la transición se agrega al abrir la siguiente oración
                gap = END_OF_SENTENCE_PAUSE.get(s, next_pause())
                if s in END_OF_SENTENCE_PAUSE:
                    marks.append({"kind": "pausa_natural_fin_de_oracion", "segment": s, "word": w,
                                  "start": round(t, 2), "duration": gap, "expect_cue": False})
                silences.append((t, gap))
                t = grid(t + gap)
            elif token.endswith((",", ";", ":")):
                gap = next_pause()
                silences.append((t, gap))
                t = grid(t + gap)
            else:
                t = grid(t + MICRO_GAPS[int(lcg.unit() * len(MICRO_GAPS))])
    end_of_speech = t
    total = grid(end_of_speech + 1.0)

    # Niveles de audio cada 20 ms.
    events: list[tuple[float, int, dict]] = []
    word_spans = [(x["start"], x["end"]) for x in words_out]
    silence_spans = [(a, a + d) for a, d in silences]
    wi = 0
    n_frames = int(round(total / FRAME))
    for k in range(n_frames):
        ft = round(k * FRAME, 2)
        while wi < len(word_spans) and word_spans[wi][1] <= ft:
            wi += 1
        in_word = wi < len(word_spans) and word_spans[wi][0] <= ft < word_spans[wi][1]
        in_silence = ft < CALIBRATION or ft >= end_of_speech or any(a <= ft < b for a, b in silence_spans)
        if in_word:
            a, b = word_spans[wi]
            edge = min(ft - a, b - ft)
            base = 0.09 + 0.12 * lcg.unit()
            rms = base * (0.6 if edge < FRAME else 1.0)
        elif in_silence:
            rms = NOISE_RMS + 0.002 * (lcg.unit() - 0.5)
        else:
            rms = RESIDUAL_RMS + 0.008 * (lcg.unit() - 0.5)
        events.append((ft, 0, {"t": ft, "type": "level", "rms": round(rms, 4)}))

    # Palabras reconocidas: provisional con retraso de 0.3 a 0.9 s; final al cerrar la oración.
    sentence_end = {}
    for x in words_out:
        sentence_end[x["segment"]] = x["end"]
    for x in words_out:
        lag = min(0.9, max(0.3, (x["end"] - x["start"]) + 0.15 + 0.30 * lcg.unit()))
        arrival = round(x["start"] + lag, 3)
        events.append((arrival, 1, {"t": arrival, "type": "word", "text": x["text"], "final": False,
                                    "spoken_at": x["start"]}))
        final_at = round(sentence_end[x["segment"]] + 0.6, 3)
        events.append((final_at, 2, {"t": final_at, "type": "word", "text": x["text"], "final": True,
                                     "spoken_at": x["start"]}))
    events.sort(key=lambda e: (e[0], e[1], e[2].get("spoken_at", 0)))

    # Pistas esperadas con las reglas v0, usuario sin historial.
    expected = []
    for mark in marks:
        if not mark["expect_cue"]:
            continue
        if mark["kind"] == "traba_media_oracion":
            prior = [d for a, d in silences if a + d <= mark["start"] and d >= MIN_PAUSE]
            median = sorted(prior)[len(prior) // 2] if len(prior) % 2 else \
                (sorted(prior)[len(prior) // 2 - 1] + sorted(prior)[len(prior) // 2]) / 2
            after = round(max(MID_FLOOR, MEDIAN_FACTOR * median), 2)
            mark["median_pause_before"] = round(median, 3)
            mark["pauses_counted"] = len(prior)
        else:
            after = END_OF_SENTENCE_THRESHOLD
        expected.append({"segment": mark["segment"], "word": mark["word"], "level": "corta",
                         "trigger": "silencio", "after_silence": after})

    return {
        "name": "pitch-labkia-dos-trabas",
        "description": "Pitch de Labkia leído por un usuario sin historial que se traba dos veces (IDEA §3).",
        "script": "Fixtures/scripts/pitch-labkia.txt",
        "frame_seconds": FRAME,
        "segments": len(sentences),
        "section_starts": [i for i, v in enumerate(section_start) if v],
        "marks": marks,
        "expected": expected,
        "events": [e[2] for e in events],
    }


def render(data: dict) -> str:
    """JSON con un evento por línea, para que los cambios se lean bien en un diff."""
    head = {k: v for k, v in data.items() if k != "events"}
    lines = json.dumps(head, ensure_ascii=False, indent=2)[:-2]
    body = ",\n".join("    " + json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in data["events"])
    return f'{lines},\n  "events": [\n{body}\n  ]\n}}\n'


def main() -> int:
    text = render(build())
    if "--check" in sys.argv[1:]:
        current = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        if current != text:
            print("pitch-labkia-dos-trabas.json no coincide con el generador; córrelo sin --check", file=sys.stderr)
            return 1
        print("OK pitch-labkia-dos-trabas.json coincide con el generador")
        return 0
    OUT.write_text(text, encoding="utf-8")
    print(f"escrito {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
