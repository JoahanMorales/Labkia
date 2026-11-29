# Diseño de Labkia

> **Dirección elegida (ronda 1): Brisa.** En la ronda 2, Joahan y Cristopher eligen una variante (Corriente, Aire o
> Susurro) y un ícono (A–D) viendo `docs/design-lock/index.html`. Después se borran las otras dos variantes de
> `App/DesignSystem/`, `Theme.current` queda fijo y el ícono elegido va a `App/Assets.xcassets/`.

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

## Variantes de la ronda 2
| | Corriente | Aire | Susurro |
|---|---|---|---|
| Superficies | tarjetas sólidas, esquinas 22 pt | cristal (Liquid Glass) sobre cielo en degradado con nubes difusas | sin tarjetas; divisores |
| Avance del ensayo | corriente con un punto por oración (`WindProgress`) | barra | texto «7 de 20» |
| La pista | burbuja con la escalera corta → media → larga (`CueBubble`) | resaltada dentro de la oración, con la escalera debajo | nota al margen con trazo a mano (`WhisperStroke`) |
| Controles del ensayo | Pausa y Terminar discretos | una barra de cristal: viento de tu voz y Terminar | enlace «Terminar ensayo» |
| Héroe del tablero | anillo de preparación, cifras y tendencia | igual, en cristal | «72 % listo» grande con una frase y la tendencia |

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
- `WindView` (viento con `intensity` 0–1), `WindProgress`, `SkyBackground`, `WhisperStroke`.
- `LabkiaCard`, `CueBubble`, `CueLadder`, `PrimaryButton`, `QuietButton`, `ReadinessRing`, `HeatScript`, `HeatLegend`.
- Ícono: `WindGlyph`, dibujado a mano (la licencia de SF Symbols no permite usarlos en íconos de app).

## Capturas
`bash docs/design-lock/shoot.sh` regenera las capturas en el simulador del agente: 3 variantes × ensayo y tablero × claro y oscuro, más `icons.png`. Las de la ronda 1 están en `docs/design-lock/screens/ronda-1/`.
