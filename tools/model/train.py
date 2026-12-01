#!/usr/bin/env python3
"""Entrena la capa 3 de Labkia (IDEA §5.3) fuera de la app. Solo biblioteca estándar.

Uso:
  python3 -I tools/model/train.py senales.csv [--out weights.json] [--version TEXTO] [--min-real 30]
  python3 -I tools/model/train.py --selftest

Lee el CSV de `labkia-eval --features` (una fila por momento candidato: las señales de `DoubtFeatures`, lo que
decidieron las capas 1 + 2 en `capas_1_2` y la `etiqueta`), ajusta una regresión logística y la valida dejando
fuera una sesión a la vez. Escribe `weights.json` solo si, en las sesiones reales que no vio, da menos pistas de
sobra que las capas 1 + 2 sin perder ninguna traba más, con al menos 30 sesiones reales. Si no, lo dice y no
escribe nada.
"""
import argparse
import csv
import json
import math
import os
import random
import sys
import tempfile

META = ["sesion", "origen", "t", "oracion", "palabra"]
RULES, LABEL, BIAS = "capas_1_2", "etiqueta", "sesgo"


def read_rows(path):
    """Devuelve (señales, filas etiquetadas, filas sin etiqueta). Las señales son las columnas del CSV."""
    with open(path, newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        names = [c for c in reader.fieldnames or [] if c not in META + [RULES, LABEL]]
        rows, unlabeled = [], 0
        for raw in reader:
            if raw[LABEL] == "":
                unlabeled += 1
                continue
            rows.append({"session": raw["sesion"], "real": raw["origen"] == "real",
                         "x": [float(raw[n]) for n in names], "rules": int(raw[RULES]), "y": int(raw[LABEL])})
    return names, rows, unlabeled


def sigmoid(z):
    return 1 / (1 + math.exp(-z)) if z >= 0 else math.exp(z) / (1 + math.exp(z))


def probability(model, x):
    return sigmoid(model["bias"] + sum(w * v for w, v in zip(model["w"], x)))


def fit(rows, n, steps=400, rate=1.0, l2=0.001):
    """Regresión logística por descenso de gradiente sobre señales estandarizadas; devuelve pesos en escala cruda.

    Determinista (pesos iniciales en cero, sin azar). El umbral no pierde ninguna traba de entrenamiento: queda a
    la mitad entre la traba menos probable y el momento sin traba más probable por debajo de ella, dentro de
    (0.05, 0.95). La regla es bajar pistas de sobra sin perder trabas.
    """
    count = len(rows)
    mean = [sum(r["x"][j] for r in rows) / count for j in range(n)]
    std = [math.sqrt(sum((r["x"][j] - mean[j]) ** 2 for r in rows) / count) for j in range(n)]
    live = [j for j in range(n) if std[j] > 0]          # una señal constante no aporta: su peso queda en cero
    z = [[(r["x"][j] - mean[j]) / std[j] for j in live] for r in rows]
    y = [r["y"] for r in rows]
    w, b = [0.0] * len(live), 0.0
    for _ in range(steps):
        gw, gb = [0.0] * len(live), 0.0
        for xi, yi in zip(z, y):
            error = sigmoid(b + sum(wj * xj for wj, xj in zip(w, xi))) - yi
            gb += error
            for k, xk in enumerate(xi):
                gw[k] += error * xk
        w = [wk - rate * (gk / count + l2 * wk) for wk, gk in zip(w, gw)]
        b -= rate * gb / count
    raw = [0.0] * n
    for k, j in enumerate(live):
        raw[j] = w[k] / std[j]
    model = {"w": raw, "bias": b - sum(raw[j] * mean[j] for j in range(n))}
    positives = [probability(model, r["x"]) for r in rows if r["y"] == 1]
    if positives:
        lowest = min(positives)
        below = [p for p in (probability(model, r["x"]) for r in rows if r["y"] == 0) if p < lowest]
        model["threshold"] = min(0.95, max(0.05, (lowest + max(below, default=0.0)) / 2))
    else:
        model["threshold"] = 0.5
    return model


def score(rows, predictions):
    """(pistas de sobra, trabas sin pista) de una lista de decisiones 0/1."""
    extra = sum(1 for r, p in zip(rows, predictions) if p and not r["y"])
    missed = sum(1 for r, p in zip(rows, predictions) if not p and r["y"])
    return extra, missed


def leave_one_session_out(rows, n, sessions):
    """Para cada sesión de `sessions`: entrena con todas las demás y decide en ella. Devuelve filas y decisiones."""
    held, predictions = [], []
    for session in sessions:
        train = [r for r in rows if r["session"] != session]
        test = [r for r in rows if r["session"] == session]
        if not train or not test:
            continue
        model = fit(train, n)
        held += test
        predictions += [1 if probability(model, r["x"]) >= model["threshold"] else 0 for r in test]
    return held, predictions


def train(path, out, version, min_real, log=print):
    """Devuelve True si escribió `out`."""
    names, rows, unlabeled = read_rows(path)
    sessions = sorted({r["session"] for r in rows})
    real = sorted({r["session"] for r in rows if r["real"]})
    log("filas etiquetadas: %d (sin etiqueta, fuera: %d) · sesiones: %d (reales: %d) · trabas: %d"
        % (len(rows), unlabeled, len(sessions), len(real), sum(r["y"] for r in rows)))
    if len(sessions) < 2 or not names:
        log("SIN_PESOS: hacen falta al menos dos sesiones con filas etiquetadas para validar")
        return False

    target = real or sessions
    held, predictions = leave_one_session_out(rows, len(names), target)
    rules_extra, rules_missed = score(held, [r["rules"] for r in held])
    model_extra, model_missed = score(held, predictions)
    log("validación dejando fuera una sesión a la vez, sobre %d sesiones %s (%d momentos):"
        % (len(target), "reales" if real else "de la suite (no hay reales)", len(held)))
    log("                 pistas de sobra  trabas sin pista")
    log("  capas 1 + 2    %15d  %16d" % (rules_extra, rules_missed))
    log("  capa 3         %15d  %16d" % (model_extra, model_missed))

    if len(real) < min_real:
        log("SIN_PESOS: hay %d sesiones reales y hacen falta %d; no se escribe %s" % (len(real), min_real, out))
        return False
    if model_missed > rules_missed or model_extra >= rules_extra:
        log("SIN_PESOS: la capa 3 no les gana a las capas 1 + 2 (menos pistas de sobra sin perder trabas); "
            "no se escribe %s" % out)
        return False

    model = fit(rows, len(names))
    weights = {BIAS: model["bias"]}
    weights.update({name: value for name, value in zip(names, model["w"])})
    if not all(math.isfinite(v) for v in weights.values()):
        log("SIN_PESOS: el ajuste dio números no finitos; no se escribe %s" % out)
        return False
    with open(out, "w", encoding="utf-8") as handle:
        json.dump({"version": version, "threshold": model["threshold"], "weights": weights}, handle,
                  indent=2, sort_keys=True, ensure_ascii=False)
        handle.write("\n")
    log("PESOS_ESCRITOS: %s (versión %s, umbral %.3f). Falta: labkia-eval --check antes de reemplazar el de la app"
        % (out, version, model["threshold"]))
    return True


# Los nombres de `DoubtFeatures.names` (solo para la autoprueba: al entrenar se leen del encabezado del CSV).
SELFTEST_NAMES = ["silencio_relativo", "pausa_media_oracion", "pausa_natural", "pausa_fin_oracion",
                  "posicion_en_oracion", "inicio_de_seccion", "segundos_sin_avanzar", "muletillas", "prior",
                  "segundos_desde_ultima_pista"]


def synthetic_csv(path, sessions, rules_are_perfect=False, seed=7):
    """Sesiones inventadas: la traba es un silencio largo a media oración; las reglas también dan pista en comas."""
    rng = random.Random(seed)
    with open(path, "w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(META + SELFTEST_NAMES + [RULES, LABEL])
        for s in range(sessions):
            for i in range(6):
                mid = 1 if rng.random() < 0.5 else 0
                long = rng.random() < 0.5
                silence = rng.uniform(3.5, 6.0) if long else rng.uniform(1.0, 2.3)
                label = 1 if mid and long else 0
                rules = label if rules_are_perfect else (1 if silence > 3.0 else 0)
                x = [silence, mid, 1 - mid, 0, rng.random(), 0, silence * 0.4, 0, 0, 60]
                writer.writerow(["s%02d" % s, "real", i, 0, 0] + x + [rules, label])
            writer.writerow(["s%02d" % s, "real", 99, 0, 0] + [5.0, 1, 0, 0, 0.5, 0, 2.0, 0, 0, 60] + [1, ""])


def selftest():
    quiet = lambda *_: None  # noqa: E731
    with tempfile.TemporaryDirectory() as folder:
        data, out = os.path.join(folder, "senales.csv"), os.path.join(folder, "weights.json")

        synthetic_csv(data, sessions=30)
        names, rows, unlabeled = read_rows(data)
        assert names == SELFTEST_NAMES and unlabeled == 30 and len(rows) == 180, "lectura del CSV"
        assert train(data, out, "selftest", 30, quiet), "con 30 sesiones reales y ganando, escribe los pesos"
        with open(out, encoding="utf-8") as handle:
            written = json.load(handle)
        assert set(written) == {"version", "threshold", "weights"}, "formato de ModelWeights"
        assert set(written["weights"]) == set(SELFTEST_NAMES + [BIAS]), "nombres de DoubtFeatures más el sesgo"
        assert 0 < written["threshold"] < 1 and all(math.isfinite(v) for v in written["weights"].values())
        model = {"bias": written["weights"][BIAS], "w": [written["weights"][n] for n in SELFTEST_NAMES]}
        stall = [5.0, 1, 0, 0, 0.5, 0, 2.0, 0, 0, 60]
        comma = [5.0, 0, 1, 0, 0.5, 0, 2.0, 0, 0, 60]
        assert probability(model, stall) >= written["threshold"] > probability(model, comma), "separa traba de coma"
        os.remove(out)

        synthetic_csv(data, sessions=29)
        assert not train(data, out, "selftest", 30, quiet) and not os.path.exists(out), "con 29 sesiones no escribe"

        synthetic_csv(data, sessions=30, rules_are_perfect=True)
        assert not train(data, out, "selftest", 30, quiet) and not os.path.exists(out), "si no gana, no escribe"
    print("SELFTEST_OK")


def main():
    parser = argparse.ArgumentParser(description="Entrena la capa 3 de Labkia; solo escribe los pesos si gana.")
    parser.add_argument("csv", nargs="?", help="salida de labkia-eval --features")
    parser.add_argument("--out", default="weights.json")
    parser.add_argument("--version", default="capa3-sin-version")
    parser.add_argument("--min-real", type=int, default=30, help="sesiones reales mínimas (IDEA §5.3: 30)")
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()
    if args.selftest:
        selftest()
    elif args.csv:
        train(args.csv, args.out, args.version, args.min_real)
    else:
        parser.error("falta el CSV (o --selftest)")


if __name__ == "__main__":
    main()
