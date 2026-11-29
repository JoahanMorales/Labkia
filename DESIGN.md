# Diseño de Labkia

> **Ronda 4 (en elección):** tres conceptos de experiencia sobre la paleta de Brisa (Clima, Escenario, Respira),
> cada uno con inicio, ensayo y tablero, en `docs/design-lock/index.html`. Ícono: B (ronda 2), versión por elegir.
> Las rondas 1–3 (Brisa → Aire → variaciones de Aire) no convencieron y quedan en `docs/design-lock/screens/ronda-N/`.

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

## Principios de UX (valen para cualquier concepto)
1. **El ensayo se usa con el teléfono en la mesa.** La pista es lo más grande de la pantalla (≥ 56 pt) y es lo único que cambia al trabarte; se lee a un metro.
2. **Con guion o de memoria.** El usuario elige si ve el guion; de memoria es el modo que más entrena.
3. **Al trabarte, contexto y pista:** dónde ibas («…Labkia te sopla») y lo que sigue, con su escalón (corta → media → larga).
4. **Cada tablero termina en una acción** (calentamiento de la sección o del momento más débil).
5. **Lo importante para el día de la presentación:** cuenta regresiva, duración contra meta, ritmo y en qué sección te trabas.

## Conceptos de la ronda 4
| | Clima | Escenario | Respira |
|---|---|---|---|
| Metáfora | el clima de tu discurso | monitor de confianza de teatro | una esfera de aire que te escucha |
| Inicio | pronóstico de la presentación y por sección | boleto con cuenta regresiva, duración, ritmo | esfera, una frase de qué hacer hoy, un botón |
| Ensayo | ráfaga: pista de 64 pt con estelas; con guion o de memoria | siempre oscuro con foco; pista centrada; cronómetro y función completa | de memoria; esfera reacciona a la voz; «ibas en…» + pista |
| Tablero | pronóstico por sección, ráfagas, últimos ensayos | cinta oración por oración, duración/ritmo/trabas, momentos críticos | recorrido con nudos, consejo del día, tendencia |
| Superficies | cristal sobre cielo | tarjetas sólidas sobre papel | cristal sobre calma |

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
- `WindView` (viento con `intensity` 0–1), `SkyBackground`. Piezas de los conceptos (en `DesignLockScreens.swift` hasta elegir): `ForecastStrip`, `GustStreaks`, `TicketShape`, `TalkTimeline`, `Ribbon`, `AirOrb`, `PathMap`.
- `LabkiaCard`, `CueBubble`, `CueLadder`, `PrimaryButton`, `QuietButton`, `ReadinessRing`, `HeatScript`, `HeatLegend`.
- Ícono: `WindGlyph`, dibujado a mano (la licencia de SF Symbols no permite usarlos en íconos de app).

## Capturas
`bash docs/design-lock/shoot.sh` regenera las capturas en el simulador del agente: 3 conceptos × inicio, ensayo y tablero × claro y oscuro. Las rondas anteriores están en `docs/design-lock/screens/ronda-1/` a `ronda-3/`.
