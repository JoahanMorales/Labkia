# Diseño de Labkia

> **Elección pendiente:** Joahan y Cristopher eligen una de las tres direcciones viendo las capturas
> (`docs/design-lock/index.html`, o la carpeta `docs/design-lock/screens/`). Después se borran las otras dos de
> `App/DesignSystem/Theme.swift`, `Theme.current` queda fijo y se crea el ícono con la dirección elegida.

Punto de partida (IDEA §0): **azul pastel** y el motivo del **viento**, porque la app *te sopla* lo que sigue. Referencias de producto: Granola y Wispr Flow (sobrias, cálidas, poca interfaz). Reglas en `docs/ios/GUIDE.md` §3.

## Las tres direcciones
| | Brisa | Cielo | Papel |
|---|---|---|---|
| Idea | Cielo pastel en calma; corrientes de viento que crecen con tu voz | Blanco luminoso con tarjetas azul pastel; nubes que pasan | Papel cálido de cuaderno; trazos de viento a mano |
| Fondo claro / oscuro | `#EAF3FB` / `#0E1A2B` | `#FBFDFF` / `#0B1220` | `#FAF6EE` / `#1A1814` |
| Azul pastel (superficies) | `#B9D8F2` / `#3C6E9E` | `#A8CFF0` / `#2F5F8F` | `#BFD9EE` / `#3F6688` |
| Texto (contraste AA) | `#0F2D52` / `#E7F0FA` | `#10243F` / `#EEF4FB` | `#1C2A3A` / `#F1EBDF` |
| Pista activa | `#1F5FA8` / `#8CC2F5` | `#2257A0` / `#9CCBF7` | `#2A5C93` / `#9FC6EC` |
| Tipografía | SF Pro Rounded | SF Pro | Títulos New York (serifa), texto SF Pro |
| Viento | Corrientes onduladas (`WindView.Style.currents`) | Nubes (`.clouds`) | Trazos (`.strokes`) |
| Esquinas | 20 pt | 20 pt | 10 pt |

Las tres usan el mismo mapa de calor (dominada → casi → se traba). Ese mapa no depende solo del color: lleva leyenda y las palabras donde te trabas van en negrita. En las tres, el texto sobre azul pastel usa el azul profundo, nunca el pastel. Con Reduce Motion el viento se queda quieto.

## Recetas por pantalla
| Pantalla | Recipe | Hero | Tarea |
|---|---|---|---|
| Guion (pegar y guardar) | flow | el guion partido en oraciones numeradas | LBK-018 |
| Ensayo | detail | la oración actual resaltada (lo dicho en tinta, lo que sigue atenuado) y la insignia de la pista | LBK-019 |
| Resumen | list | el guion coloreado por estado | LBK-021 |
| Tu progreso | dashboard | el guion como mapa de calor por palabra | LBK-032 |
| Práctica | flow | el botón del calentamiento del día con sus puntos | LBK-024 |

## Componentes (`App/DesignSystem/`)
- `Theme`: los tokens de cada dirección; se pasa por el entorno (`\.theme`). Ninguna vista escribe un color a mano.
- `WindView`: el viento animado; recibe `intensity` (0–1) del nivel de voz; quieto con Reduce Motion.
- `LabkiaCard`, `CueBadge`, `PrimaryButton`, `FlowWords` (mapa de calor), `WrapLayout`.

## Capturas
`bash docs/design-lock/shoot.sh` regenera las 12 capturas en el simulador del agente: 3 direcciones × ensayo y tablero × claro y oscuro.
