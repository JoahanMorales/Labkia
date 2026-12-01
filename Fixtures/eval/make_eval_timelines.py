#!/usr/bin/env python3
"""Genera la suite de evaluación (Fixtures/eval/*.json) con los casos difíciles de IDEA §5.3.

Determinista y solo con la biblioteca estándar. Usa el mismo orador que Fixtures/timelines/make_pitch_timeline.py
(lo importa como biblioteca) sobre las primeras 8 oraciones del pitch, y en cada caso cambia una sola cosa. Un caso
puede traer su propio guion sintético (`script`) y deletrear o partir una palabra (`spell`).
Uso: python3 -I Fixtures/eval/make_eval_timelines.py [--check]
Los números esperados de cada caso están explicados en Fixtures/eval/README.md.
"""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "Fixtures" / "eval"
_spec = importlib.util.spec_from_file_location("pitch", ROOT / "Fixtures" / "timelines" / "make_pitch_timeline.py")
pitch = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(pitch)

SENTENCES = 8                      # oraciones 1 a 8 del pitch (segments 0 a 7)
PITCH_SCRIPT = "Fixtures/scripts/pitch-labkia.txt"
FILLERS = ["eeeh", "este", "eeeh", "mmm"]


def read_script(relative: str) -> list[list[str]]:
    """Las oraciones (una por línea) de un guion propio del caso, con sus palabras tal como se escriben."""
    text = (ROOT / relative).read_text(encoding="utf-8")
    return [line.split() for line in text.splitlines() if line.strip()]


def speak(case: dict) -> dict:
    script = case.get("script", PITCH_SCRIPT)
    if script == PITCH_SCRIPT:
        sentences, _ = pitch.read_sentences()
        sentences = sentences[:SENTENCES]
    else:
        sentences = read_script(script)
    lcg = pitch.Lcg(case.get("seed", 7))
    lag_min, lag_max = case.get("lag", (0.3, 0.9))
    noise_from = case.get("noise_from")            # (segundo, ruido nuevo)
    words_out, silences = [], []
    t, cycle = pitch.CALIBRATION, 0

    def next_pause():
        nonlocal cycle
        value = pitch.PAUSES[cycle % len(pitch.PAUSES)]
        cycle += 1
        return value

    def say(text, segment, word, scripted=True):
        nonlocal t
        duration = pitch.grid(min(0.56, 0.16 + 0.045 * len(pitch.normalize(text))))
        words_out.append({"segment": segment, "word": word, "text": text, "start": round(t, 2),
                          "end": round(t + duration, 2), "scripted": scripted})
        t = pitch.grid(t + duration)

    for s, tokens in enumerate(sentences):
        replacements = case.get("replace", {}).get(s, {})
        for w, token in enumerate(tokens):
            spelled = case.get("spell", {}).get((s, w))
            if spelled:                                  # el reconocedor deletrea o parte la palabra (una sigla)
                for i, part in enumerate(spelled):
                    if i:
                        t = pitch.grid(t + 0.06)
                    say(part, s, w, scripted=False)
            else:
                say(pitch.spoken_text(replacements.get(w, token)), s, w)
            hook = case.get("after", {}).get((s, w))
            last = w == len(tokens) - 1
            if hook and hook[0] == "fillers":           # se atora diciendo muletillas, sin callarse
                for filler in hook[1]:
                    t = pitch.grid(t + 0.06)
                    say(filler, s, w, scripted=False)
                t = pitch.grid(t + 0.06)
                continue
            if hook and hook[0] == "insert":             # improvisa palabras propias
                for extra in hook[1]:
                    t = pitch.grid(t + 0.06)
                    say(extra, s, w, scripted=False)
                t = pitch.grid(t + 0.06)
                continue
            if hook and hook[0] == "pause":
                silences.append((t, hook[1]))
                t = pitch.grid(t + hook[1])
                continue
            if hook and hook[0] == "restart":            # se calla y retoma la oración desde una palabra anterior
                silences.append((t, hook[1]))
                t = pitch.grid(t + hook[1])
                for again in range(hook[2], w + 1):
                    say(pitch.spoken_text(replacements.get(again, tokens[again])), s, again)
                    t = pitch.grid(t + 0.06)
                continue
            if last:
                if s == len(sentences) - 1:
                    break
                gap = next_pause()
                silences.append((t, gap))
                t = pitch.grid(t + gap)
            elif token.endswith((",", ";", ":")):
                gap = next_pause()
                silences.append((t, gap))
                t = pitch.grid(t + gap)
            else:
                t = pitch.grid(t + pitch.MICRO_GAPS[int(lcg.unit() * len(pitch.MICRO_GAPS))])
    end_of_speech = t
    total = pitch.grid(end_of_speech + 1.0)

    events = []
    spans = [(x["start"], x["end"]) for x in words_out]
    silent = [(a, a + d) for a, d in silences]
    wi = 0
    for k in range(int(round(total / pitch.FRAME))):
        ft = round(k * pitch.FRAME, 2)
        noise = pitch.NOISE_RMS
        voice_gain = 1.0
        if noise_from and ft >= noise_from[0]:
            noise, voice_gain = noise_from[1], 1.3
        while wi < len(spans) and spans[wi][1] <= ft:
            wi += 1
        in_word = wi < len(spans) and spans[wi][0] <= ft < spans[wi][1]
        quiet = ft < pitch.CALIBRATION or ft >= end_of_speech or any(a <= ft < b for a, b in silent)
        if in_word:
            a, b = spans[wi]
            rms = (0.09 + 0.12 * lcg.unit()) * (0.6 if min(ft - a, b - ft) < pitch.FRAME else 1.0) * voice_gain
        elif quiet:
            rms = noise + noise * 0.2 * (lcg.unit() - 0.5)
        else:
            rms = max(noise * 3.5, pitch.RESIDUAL_RMS) + 0.008 * (lcg.unit() - 0.5)
        events.append((ft, 0, {"t": ft, "type": "level", "rms": round(rms, 4)}))

    sentence_end = {}
    for x in words_out:
        sentence_end[x["segment"]] = x["end"]
    for x in words_out:
        lag = min(lag_max, max(lag_min, (x["end"] - x["start"]) + 0.15 + 0.30 * lcg.unit()))
        arrival = round(x["start"] + lag, 3)
        events.append((arrival, 1, {"t": arrival, "type": "word", "text": x["text"], "final": False,
                                    "spoken_at": x["start"]}))
        final_at = round(max(sentence_end[x["segment"]] + 0.6, arrival + 0.1), 3)
        events.append((final_at, 2, {"t": final_at, "type": "word", "text": x["text"], "final": True,
                                     "spoken_at": x["start"]}))
    events.sort(key=lambda e: (e[0], e[1], e[2].get("spoken_at", 0)))

    data = {
        "name": case["name"],
        "description": case["description"],
        "script": script,
        "frame_seconds": pitch.FRAME,
        "segments": len(sentences),
        "expected": case["expected"],
    }
    if case.get("history"):
        data["history"] = case["history"]
    data["events"] = [e[2] for e in events]
    return data


CASES = [
    {
        "name": "atasco-muletillas",
        "description": "A mitad de la oración 7, tras 'sopla', se atora diciendo 'eeeh este eeeh mmm' sin callarse.",
        "after": {(6, 9): ("fillers", FILLERS + FILLERS)},
        "expected": [{"segment": 6, "word": 10, "level": "corta", "trigger": "atasco", "after_silence": 3.0}],
    },
    {
        "name": "pausa-en-coma",
        "description": "En la oración 6 hace una pausa natural de 1.2 s en la coma tras 'voz'. No debe dar pista.",
        "after": {(5, 4): ("pause", 1.2)},
        "expected": [],
    },
    {
        "name": "calle-ruidosa",
        "description": "Desde el segundo 20 el ruido sube de 0.010 a 0.030 (calle) y sigue hablando. No debe dar pistas falsas.",
        "noise_from": (20.0, 0.030),
        "expected": [],
    },
    {
        "name": "reconocimiento-lento",
        "description": "El reconocedor entrega cada palabra 1.5 s después de decirse y hay una pausa de 1.4 s al final de la oración 4.",
        "lag": (1.5, 1.5),
        "after": {(3, 12): ("pause", 1.4)},
        "expected": [],
    },
    {
        "name": "improvisacion",
        "description": "Tras la oración 5 improvisa una frase propia de 8 palabras sin muletillas. No debe dar pista.",
        "after": {(4, 14): ("insert", ["y", "esto", "lo", "digo", "con", "mis", "propias", "palabras"])},
        "expected": [],
    },
    {
        "name": "parafrasis",
        "description": "En la oración 6 cambia 'escucha' por 'oye' y 'sabe' por 'conoce'. El puntero sigue; no hay pistas.",
        "replace": {5: {2: "oye", 12: "conoce"}},
        "expected": [],
    },
    {
        "name": "misma-traba-tres-sesiones",
        "description": "Se trabó en la oración 7 tras 'sopla' las dos sesiones anteriores; hoy calla 0.75 s ahí. Con la capa 2 la pista llega anticipada a los 0.6 s; sin historial no habría pista.",
        "after": {(6, 9): ("pause", 0.75)},
        "history": [
            {"days_ago": 2, "cues": [{"segment": 6, "word": 10, "level": "corta", "trigger": "silencio", "after_silence": 1.0}]},
            {"days_ago": 1, "cues": [{"segment": 6, "word": 10, "level": "corta", "trigger": "silencio", "after_silence": 1.0}]},
        ],
        "expected": [{"segment": 6, "word": 10, "level": "corta", "trigger": "silencio", "after_silence": 0.6}],
    },
    {
        "name": "siglas-y-nombre-largo",
        "description": "Guion propio (sintético): la oración 2 trae el nombre de una ley de 16 palabras y su sigla entre paréntesis; 'ley', 'de', 'la', 'proceso' y 'departamento' se repiten más adelante. Lo lee de corrido; el reconocedor deletrea la sigla ('ele efe pe de pe pe ce de': dos letras suenan como 'de', que acaba de decir) y cambia 'personas' por 'persona' y 'compra' por 'compras'. No debe dar pistas.",
        "script": "Fixtures/eval/siglas-y-nombre-largo.txt",
        "replace": {1: {14: "persona", 19: "compras"}},
        "spell": {(1, 21): ["ele", "efe", "pe", "de", "pe", "pe", "ce", "de"]},
        "expected": [],
    },
    {
        "name": "siglas-y-nombre-largo-traba",
        "description": "El mismo guion y reconocedor que siglas-y-nombre-largo, pero a media oración 2, dentro del nombre de la ley y tras 'Procesos', se queda callado 2.0 s: una traba real. Exactamente 1 pista, en la traba.",
        "script": "Fixtures/eval/siglas-y-nombre-largo.txt",
        "replace": {1: {14: "persona", 19: "compras"}},
        "spell": {(1, 21): ["ele", "efe", "pe", "de", "pe", "pe", "ce", "de"]},
        "after": {(1, 17): ("pause", 2.0)},
        "expected": [{"segment": 1, "word": 18, "level": "corta", "trigger": "silencio", "after_silence": 1.2}],
    },
    {
        "name": "sigues-hablando-tras-la-pista",
        "description": "A media oración 8, tras 'Labkia', se calla 1.6 s; recibe la pista y unos 0.4 s después retoma la oración desde 'Cuando' (palabras ya dichas: el puntero no avanza hasta llegar a 'te sopla'). La pista se cancela al retomar y no sube de escalón.",
        "after": {(7, 7): ("restart", 1.6, 0)},
        "expected": [{"segment": 7, "word": 8, "level": "corta", "trigger": "silencio", "after_silence": 1.2}],
    },
]


def main() -> int:
    check = "--check" in sys.argv[1:]
    stale = []
    for case in CASES:
        out = OUT_DIR / f"{case['name']}.json"
        text = pitch.render(speak(case))
        if check:
            if not out.exists() or out.read_text(encoding="utf-8") != text:
                stale.append(out.name)
        else:
            out.write_text(text, encoding="utf-8")
    if check:
        if stale:
            print("no coinciden con el generador: " + ", ".join(stale), file=sys.stderr)
            return 1
        print(f"OK {len(CASES)} líneas de tiempo coinciden con el generador")
        return 0
    print(f"escritas {len(CASES)} líneas de tiempo en Fixtures/eval/")
    return 0


if __name__ == "__main__":
    sys.exit(main())
