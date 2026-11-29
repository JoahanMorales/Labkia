# Diseño de Labkia

**Dirección elegida: Escenario** (design lock LBK-017, ronda 4, elegida por Joahan). El teléfono es un monitor de confianza: fuera del ensayo, papel claro y tarjetas sobrias; en el ensayo, pantalla oscura y la pista enorme. Paleta Brisa: azul pastel y azul profundo (IDEA §0). Ícono: B1, glifo de viento azul pastel sobre azul profundo. Reglas en `docs/ios/GUIDE.md` §3.

Pantallas de referencia (copiar de aquí): `App/DesignSystem/ReferenceScreens.swift` y sus capturas en `docs/design-lock/screens/` (`home`, `rehearsal`, `dashboard`, `tabs`, en `-light` y `-dark`). Las rondas descartadas quedan en `docs/design-lock/screens/ronda-1/` a `ronda-4/`.

## Principios de UX
1. **El ensayo se usa con el teléfono en la mesa.** La pista es lo más grande de la pantalla (66 pt, nunca menos de 56) y es lo único que cambia al trabarte; se lee a un metro.
2. **El ensayo siempre va en escena oscura**, también en modo claro: no deslumbra, ahorra batería en OLED y separa «estoy en escena» del resto de la app.
3. **Al trabarte: pista arriba, oración debajo.** Lo dicho en `stageInk`, lo que sigue en `stageSoft`, y el escalón de la pista (corta → media → larga) con `CueLadder`.
4. **Lo que importa para el día de la presentación:** cuenta regresiva, duración contra meta, ritmo (palabras por minuto) y dónde te trabas.
5. **Cada trabada tiene su acción** («Practicar»).
6. **Tres formas de ensayar:** todo, por secciones, y solo tus trabas.

## Sin relleno de IA (Joahan: «quítale el slop de AI»)
- Nada de etiquetas en MAYÚSCULAS con espaciado; los rótulos van en tipo normal y `inkSoft`.
- Nada de resplandores, degradados decorativos, sombras de adorno ni formas de juguete (boletos con muescas, nubes, orbes).
- Nada de íconos decorativos junto a títulos o en botones de texto; un ícono solo si es el control (pestañas, chevron).
- Textos llanos y concretos: «Último ensayo», «Dónde te trabaste», «Practicar». Sin metáforas de teatro ni frases motivacionales.
- No afirmar lo que no se mide (nada de «ritmo ideal»): solo números que salen de los datos.
- Rojo, rosa y amarillo prohibidos: todo en la familia de azules.

## Tokens (`App/DesignSystem/Theme.swift`)
| Token | Claro | Oscuro | Uso |
|---|---|---|---|
| `background` | `#F5F8FC` | `#0B1524` | papel, fondo fuera del ensayo |
| `surface` | `#FFFFFF` | `#15233A` | tarjetas y botones secundarios |
| `accent` | `#B9D8F2` | `#3C6E9E` | azul pastel: realces, nunca texto |
| `ink` | `#0F2D52` | `#E7F0FA` | texto principal (AA) y botón principal |
| `inkSoft` | `#3D5A7A` | `#A9BDD3` | texto secundario (AA) |
| `inkFaint` | `#6C86A3` | `#7189A6` | solo texto grande (≥ 3:1) |
| `cue` | `#1F5FA8` | `#8CC2F5` | acciones y la pista fuera de escena |
| `cueGlow` | `#D3E7FA` | `#1F4670` | fondo de `CueBubble` |
| `wind` | `#8DBDE8` | `#4F86BC` | viento y oraciones fluidas |
| `line` | `#D5E3F0` | `#253A55` | divisores |
| `stage` | `#09121F` | igual | fondo del ensayo |
| `spot` | `#8CC2F5` | igual | la pista en escena y lo recorrido |
| `stageInk` | `#F1F6FC` | igual | lo dicho en escena |
| `stageSoft` | `#A3B7CF` | igual | lo que sigue de la oración y la etiqueta de la pista |
| `stageDim` | `#6F86A3` | igual | secundarios en escena (≥ 4.5:1 sobre `stage`) |
| `heatFluent` | `#6497CE` | `#3F6E9E` | fluida (≥ 3:1 contra `surface`) |
| `heatAlmost` | `#2F6AAE` | `#6FA8E0` | dudaste (barra con un punto encima) |
| `heatStuck` / `heatStuckInk` | `#D3E7FA` / `#0F2D52` | `#1F4670` / `#BFE2FF` | te trabaste (fondo del resaltado / barra, número y texto) |

Tipografía: SF Pro Rounded; títulos semibold; números con `monospacedDigit()`. Esquinas 22 pt (tarjetas), 16 pt (filas y mosaicos), cápsula (botones). El mapa de calor va **todo en azules, sin rojo ni amarillo** (decisión de Joahan): más intenso = más te costó. No depende solo del color: la diferencia es de luminosidad, la altura de la barra es la fluidez, «dudaste» lleva un punto encima, las trabas van numeradas y en negrita, con leyenda; en texto, «dudaste» va subrayado con puntos (`HeatScript`). Con Reduce Motion el viento se queda quieto.

## Recetas por pantalla
| Pantalla | Recipe | Hero | Referencia | Tarea |
|---|---|---|---|---|
| Inicio / Guiones | flow | la próxima presentación: días que faltan, duración, palabras por minuto, trabas; debajo «Ensayar» y las otras dos formas | `HomeReference` | LBK-018 |
| Ensayo | detail (escena) | la pista enorme centrada sobre la oración; sección y cronómetro contra meta arriba, la presentación por secciones (`TalkTimeline`) y Pausa/Terminar abajo | `RehearsalReference` | LBK-019 |
| Resumen | list | el guion con sus marcas (`HeatScript`) y dónde te trabaste | `DashboardReference` | LBK-021 |
| Tu progreso | dashboard | el último ensayo por oración (`Ribbon`), duración, palabras por minuto y trabas, y dónde te trabaste con «Practicar» | `DashboardReference` | LBK-032 |
| Práctica | flow | «Solo mis trabas»: cada trabada con «Practicar» | `DashboardReference` | LBK-024 |

## Componentes (`App/DesignSystem/`)
- `Theme`: tokens; se pasa por el entorno (`\.theme`). Ninguna vista escribe un color a mano.
- `Components.swift`: `LabkiaCard`, `CueBubble`, `CueLadder`, `PrimaryButton`, `QuietButton`, `HeatScript`, `HeatLegend`.
- `WindView`: viento con `intensity` 0–1 (nivel de voz), quieto con Reduce Motion.
- `ReferenceScreens.swift`: `HomeReference`, `RehearsalReference`, `DashboardReference`, `TalkTimeline`, `Ribbon`. Se borra cuando LBK-018, LBK-019 y LBK-032 tengan sus pantallas reales; `TalkTimeline` y `Ribbon` se mudan a `Components.swift` en la primera tarea que los use.

## Ícono
`App/Assets.xcassets/AppIcon.appiconset/AppIcon.png` (1024 × 1024, opaco). Se regenera con `swift docs/design-lock/make-icon.swift`. Sin SF Symbols: su licencia no permite usarlos en íconos de app.

## Capturas
`bash docs/design-lock/shoot.sh` regenera las capturas de referencia en el simulador del agente.
