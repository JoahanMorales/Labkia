# Diseño de Labkia

> **Elegido hasta ahora:** Brisa (ronda 1) → variante **Aire** e ícono **B** (ronda 2). En la ronda 3 Joahan y
> Cristopher eligen una variación de Aire (Amanecer, Foco o Nube) y una versión del ícono (B1–B4) viendo
> `docs/design-lock/index.html`. Después se borran las otras dos de `App/DesignSystem/`, `Theme.current` queda fijo y
> el ícono va a `App/Assets.xcassets/`.

Punto de partida (IDEA §0): **azul pastel** y el motivo del **viento**, porque la app *te sopla* lo que sigue. Referencias de producto: Granola y Wispr Flow (sobrias, cálidas, poca interfaz). Reglas en `docs/ios/GUIDE.md` §3.

## Tokens de Brisa (`App/DesignSystem/Theme.swift`)
| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `background` | `#EAF3FB` | `#0E1A2B` | fondo |
| `sky` | `#CFE4F7` | `#16304F` | parte alta del degradado (Aire) |
| `surface` | `#FFFFFF` | `#16263C` | tarjetas |
| `accent` | `#B9D8F2` | `#3C6E9E` | azul pastel: superficies y realces, nunca texto |
| `ink` | `#0F2D52` | `#E7F0FA` | texto principal (AA) |
| `inkSoft` | `#3D5A7A` | `#A9BDD3` | texto secundario (AA) |
| `inkFaint` | `#6C86A3` | `#7189A6` | lo que sigue del guion; solo texto grande (≥ 3:1) |
| `cue` | `#1F5FA8` | `#8CC2F5` | la pista activa y lo recorrido |
| `cueGlow` | `#D3E7FA` | `#1F4670` | fondo de la pista |
| `wind` | `#8DBDE8` | `#4F86BC` | trazos de viento |
| `heatAlmost` | `#B7791F` | `#E8B85A` | subrayado con puntos: «casi» |
| `heatStuck` / `heatStuckInk` | `#F8D3CA` / `#8A2A1C` | `#5A2C35` / `#FFD9D2` | resaltado y negrita: «se traba» |

Tipografía: SF Pro Rounded (títulos semibold). El mapa de calor no depende solo del color: dominada sin marca, casi subrayado con puntos, se traba resaltado y en negrita, con leyenda. El viento va siempre en su propio espacio (nunca bajo texto), reacciona al nivel de voz y se queda quieto con Reduce Motion.

## Variaciones de Aire (ronda 3)
Todas: cielo en degradado con nubes difusas (`SkyBackground`) y superficies de cristal (`glassEffect`, iOS 26).
| | Amanecer | Foco | Nube |
|---|---|---|---|
| Cielo | azul pastel que baja a durazno (`dawn`, `sun`) | azul | azul con nubes de cristal (`DriftingClouds`) |
| La oración | lo dicho en tinta, la pista resaltada en la oración, lo que sigue atenuado | igual, dentro de una lente de cristal; anterior y siguiente desenfocadas | igual que Amanecer |
| La pista | resaltada + línea «Te soplé…» con la escalera | resaltada + `CueBubble` con la escalera | resaltada + `CloudCue` (una nube) |
| Controles | barra de cristal: pausa, viento de tu voz, terminar | pausa, terminar con anillo de viento (`WindRing`), ver guion | Pausa y Terminar (`QuietButton`) |
| Héroe del tablero | `SunriseGauge`: la preparación es un sol que sale | «Practica «al oído»» con el calentamiento; cifras en mosaicos | la preparación en una nube grande |

## Recetas por pantalla
| Pantalla | Recipe | Hero | Tarea |
|---|---|---|---|
| Guion (pegar y guardar) | flow | el guion partido en oraciones numeradas | LBK-018 |
| Ensayo | detail | la oración actual (lo dicho en tinta, lo que sigue atenuado) y la pista con su escalón | LBK-019 |
| Resumen | list | el guion como mapa de calor | LBK-021 |
| Tu progreso | dashboard | preparación + tendencia; debajo el guion como mapa de calor y «Practica esto primero» | LBK-032 |
| Práctica | flow | el botón del calentamiento del día con sus puntos | LBK-024 |

## Componentes (`App/DesignSystem/`)
- `Theme`: tokens; se pasa por el entorno (`\.theme`). Ninguna vista escribe un color a mano.
- `WindView` (viento con `intensity` 0–1), `SkyBackground`, `SunriseGauge`, `WindRing`, `CloudShape`, `DriftingClouds`, `CloudCue`.
- `LabkiaCard`, `CueBubble`, `CueLadder`, `PrimaryButton`, `QuietButton`, `ReadinessRing`, `HeatScript`, `HeatLegend`.
- Ícono: `WindGlyph`, dibujado a mano (la licencia de SF Symbols no permite usarlos en íconos de app).

## Capturas
`bash docs/design-lock/shoot.sh` regenera las capturas en el simulador del agente: 3 variaciones × ensayo y tablero × claro y oscuro, más `icons.png`. Las rondas anteriores están en `docs/design-lock/screens/ronda-1/` y `ronda-2/`.
