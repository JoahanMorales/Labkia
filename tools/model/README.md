# Capa 3: entrenar fuera de la app

La capa 3 (IDEA §5.3) es una regresión logística sobre las señales de `DoubtFeatures`. Está apagada: deciden las
capas 1 + 2 hasta que un `weights.json` les gane en sesiones reales que no vio. Aquí está cómo se entrena y la regla
para que entre. Nada de esto corre en el teléfono y no hay dependencias: Swift del núcleo y Python de biblioteca estándar.

## El flujo

1. **Exportar con permiso.** En la app, con "Ayudar a mejorar Labkia" encendido, cada quien exporta sus sesiones
   (LBK-035). Cada archivo es un `ExportedTimeline`: niveles, palabras del guion, pistas y su etiqueta; sin audio ni
   texto fuera del guion. Se guardan en `Fixtures/real/`, que git ignora: **no se suben al repositorio**.
2. **Etiquetar.** Las pistas ya traen la respuesta a "¿la necesitabas?" (`necesaria` = 1, `sobraba` = 0; vale la
   más reciente, la del usuario o la implícita). Una pista sin respuesta queda con etiqueta vacía y no se usa. Un silencio que
   terminó sin pista cuenta como 0, salvo que al revisarlo haya sido una traba sin ayuda: en ese caso se agrega a
   `timeline.expected` del archivo exportado (`segment`, `word`, `level`, `trigger`, `after_silence`), y cualquier
   momento candidato en esa oración y palabra queda con etiqueta 1.
3. **Sacar las señales.** Las calcula el mismo código del núcleo que usa el detector, para que entrenamiento y
   teléfono nunca difieran:

   ```bash
   swift run --package-path Packages/LabkiaCore labkia-eval --features senales.csv Fixtures
   ```

   Lee todas las líneas de la carpeta: las exportadas (origen `real`, con la `detectorConfig` con la que se
   grabaron) y las de la suite (origen `suite`). Una fila por momento candidato: un silencio de al menos 0.5 s o un
   atasco, con o sin pista.
4. **Entrenar.**

   ```bash
   python3 -I tools/model/train.py senales.csv --out weights.json --version capa3-AAAA-MM-DD
   ```

   Valida dejando fuera una sesión a la vez (entrena con las demás, decide en la que no vio) y compara con lo que
   decidieron las capas 1 + 2 en esos mismos momentos. Escribe `weights.json` **solo si** hay al menos 30 sesiones
   reales y la capa 3 da menos pistas de sobra sin perder ninguna traba más. Si no, imprime `SIN_PESOS` con el
   motivo y no escribe nada.
5. **`labkia-eval --check`.** La suite entera tiene que seguir pasando antes de tocar nada:
   `swift run --package-path Packages/LabkiaCore labkia-eval --check Fixtures`.
6. **Reemplazar `weights.json`.** Solo entonces el archivo nuevo sustituye al de la app (`LogisticDoubtModel.load`
   rechaza uno con nombres desconocidos, números no finitos o umbral fuera de (0, 1)).

## El CSV

| Columna | Qué es |
|---|---|
| `sesion` | Nombre de la línea (suite) o id de exportación (real). Es la unidad que se deja fuera al validar |
| `origen` | `suite` o `real`. Solo las reales cuentan para las 30 |
| `t`, `oracion`, `palabra` | Cuándo fue y dónde caería la pista |
| las diez señales | Los nombres de `DoubtFeatures.names`, los mismos de `weights.json` |
| `capas_1_2` | 1 si las reglas dieron pista en ese momento |
| `etiqueta` | 1 traba, 0 no era traba, vacía = pista sin respuesta |

## Límites que conviene saber

- La comparación es **por momento**, no por sesión reproducida: una fila con pista se mide en el instante en que
  dispararon las reglas, y una sin pista al final del silencio. Si la capa 3 dice "no" en una fila con traba cuenta
  como traba perdida aunque en vivo pudiera dar la pista un poco después. Es una vara conservadora.
- El motor todavía no consulta la capa 3: `weights.json` no cambia nada en el teléfono hasta que una tarea la
  conecte, y esa tarea debe correr `labkia-eval --check` con la capa encendida.
- Con la suite sola (10 líneas con momentos candidatos, 31 momentos, 6 trabas; salida de `train.py` el 2026-11-30) no hay nada que
  entrenar: las reglas no fallan ahí y `train.py` responde `SIN_PESOS: hay 0 sesiones reales y hacen falta 30`.

## Probar la herramienta

```bash
swift test --package-path Packages/LabkiaCore --filter FeatureExport
python3 -I tools/model/train.py --selftest
```

`--selftest` usa sesiones inventadas, no datos reales: comprueba que con 30 sesiones y ganando escribe pesos con el
formato de `ModelWeights`, y que con 29 sesiones, o sin ganarles a las reglas, no escribe nada.
