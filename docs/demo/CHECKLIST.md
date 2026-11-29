# Lista de comprobación en iPhone real

Para Joahan y Cristopher, en su propio iPhone. El simulador no sirve para audio (IDEA §7). Se corre:
- al integrar cualquier tarea de `App/Platform/` o de pantallas de ensayo;
- antes de cada build de TestFlight;
- en el ensayo final del 2 de enero.

Copia la tabla de resultados al final en `docs/demo/runs/AAAA-MM-DD-<nombre>.md` y súbela con tu siguiente tarea. Cada número que se reporte sale de aquí; lo que no se midió se anota como "no medido", nunca como 0.

## Antes de empezar
- [ ] Build de Debug desde Xcode (o el TestFlight del día), con la versión anotada abajo.
- [ ] Batería al menos al 80 % y anotada. Modo de bajo consumo apagado.
- [ ] Audífonos: unos Bluetooth y unos con cable (o adaptador).
- [ ] Guion: el pitch de `Fixtures/scripts/pitch-labkia.txt`, pegado en la app.
- [ ] Instruments abierto si vas a medir latencia (signposts de LBK-043).

## Los 6 pasos de la demo (IDEA §4)
| # | Qué haces | Qué debe pasar | Qué anotas |
|---|---|---|---|
| 1 | Pegas el guion, pones una fecha de presentación y tocas Guardar | Oraciones numeradas del 1 al 20 y luego "Pistas listas" | Segundos hasta "Pistas listas" |
| 2 | Tocas Ensayar y lees en voz alta | Primero "Calibrando" 2 s; después la oración resaltada avanza con tu voz, sin adelantarse ni quedarse atrás más de una oración | ¿Se perdió el seguimiento? ¿En qué oración? |
| 3 | En la oración 7, después de "sopla", te quedas callado | En menos de un segundo oyes "al oído" y la pantalla dice "Pista corta" | Latencia percibida; si es posible, la medida en Instruments |
| 4 | Sigues callado | "Pista media" a unos 1.5 s y luego "Pista larga" con el resto de la oración | ¿Se entendió cada pista a volumen bajo mientras hablas? |
| 5 | Terminas y tocas Terminar | Resumen con el guion coloreado, "Dónde te trabaste" y "¿la necesitabas?" en cada pista | ¿Aparece la traba de la oración 7? Responde las preguntas |
| 6 | Tocas Calentamiento del día | Una sesión corta con tus puntos débiles; donde ya te trabaste, "Pista anticipada" | ¿Llega antes la pista en ese punto? |

## Lo que no debe pasar
- [ ] **Pausa natural:** al final de la oración 3 haz una pausa de 1 a 1.5 s. No debe sonar ninguna pista.
- [ ] **Coma:** en una coma haz una pausa de 1 s. No debe sonar ninguna pista.
- [ ] **Retomar a media pista:** cuando empiece a sonar una pista, retoma de inmediato. La pista se corta y no vuelve a sonar.
- [ ] **La pista no se cancela sola:** con la bocina del iPhone (sin audífonos) deja que suene una pista completa. Si se corta sin que hables, la cancelación de eco falló (riesgo de IDEA §14).
- [ ] **Atasco con muletillas:** en una oración di "eeeh… este…" sin avanzar unos 3 s. Debe sonar la pista corta.
- [ ] **Improvisar:** cambia una frase entera por palabras tuyas. No debe sonar pista y el seguimiento debe recuperarse en la siguiente oración.

## Condiciones
| Condición | Qué revisar |
|---|---|
| Audífonos Bluetooth | Se oye bien la pista y el reconocimiento no se degrada (spike 1) |
| Audífonos con cable | Igual que Bluetooth, como respaldo |
| Sin audífonos (bocina) | Lo de "la pista no se cancela sola" |
| Pantalla bloqueada | Bloquea el iPhone a media sesión: sigue escuchando y soplando |
| Caminando en la calle | El ruido sube y no aparecen pistas de sobra; el seguimiento aguanta |
| Modo avión | Todo funciona: reconocimiento en el dispositivo, pistas y guardado |
| Llamada o desconectar audífonos | El ensayo se pausa y lo dice, sin cerrar la app |
| Sesión de 30 min | Batería y temperatura al final (¿se calentó?); el reconocedor no se detuvo |

## Datos (`docs/data/DATA.md`)
- [ ] **Cierre a la fuerza:** a media sesión, cierra la app desde el selector de apps. Al abrir debe aparecer como "sesión interrumpida", con lo que alcanzaste a ensayar.
- [ ] **Reinstalar con iCloud:** con iCloud encendido (build de TestFlight), borra la app, reinstálala y espera. Tus guiones y sesiones regresan.
- [ ] **Exportar todo y restaurar:** exporta todo, restaura el mismo archivo dos veces y comprueba que nada se duplicó.

## Resultados de la corrida
| Campo | Valor |
|---|---|
| Fecha y quién | |
| iPhone, versión de iOS | |
| Build (Debug o TestFlight, número) | |
| Audífonos | |
| Latencia de la pista (medida o "no medido") | |
| Pistas de sobra (cuántas, dónde) | |
| Trabas sin pista (cuántas, dónde) | |
| ¿Alguna pista se canceló sola? | |
| Batería: inicio → fin, minutos | |
| ¿Qué estorbó? | |
