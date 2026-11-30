# DECISIONS

Coordination decisions on the claims branch.
Why: a reversible option after 15 min keeps work moving.
- 1795938351 | deadline decision/LBK-041-1795937387/1795938287 | BLOCKED_OTHER_TASK | Option: XcodeGen 2.49.0 genera el proyecto; .xcodeproj no se sube; Why: evita conflictos entre agentes en el .xcodeproj (IDEA §11); autorizado por Joahan el 2026-11-29; no money, accounts, publishing or scope expansion.
- 1795940925 | deadline decision/LBK-041-1795939877/1795940777 | REVERSIBLE_AND_LOG | Option: UI-Paths: - en PROJECT.md; Why: design-lint lee clases de CSS web, no SwiftUI (IDEA §12); la calidad visual se cuida con el design lock, swiftui-pro y capturas; no money, accounts, publishing or scope expansion.
- 1795941063 | LBK-044 | follow-up of LBK-006 by joahan-1: PauseDetector: la readaptación del ruido no sube con voz suave (solo baja o deriva poco), estabilidad 3 s y calibración con percentil 20 | Why: same Paths, no scope change
- 1795942186 | LBK-045 | follow-up of LBK-037 by joahan-1: SessionJournal: begin guarda lo pendiente de la sesión anterior antes de empezar otra | Why: same Paths, no scope change
- 1795942814 | LBK-046 | follow-up of LBK-012 by joahan-1: SessionSummary: solo cuentan como días limpios las oraciones que la sesión alcanzó (interrumpidas y oraciones nuevas no dominan por error) | Why: same Paths, no scope change
- 1795943467 | LBK-047 | follow-up of LBK-007 by joahan-1: Alineador: una palabra improvisada corta (y, de, la) no salta adelante; el contexto exige palabras cercanas y no cortas | Why: same Paths, no scope change
- 1795981736 | LBK-017 | Brisa elegida por los humanos; mapa de calor por forma (puntos/resaltado) en vez de solo color | Why: petición de Joahan: otra ronda para mejorar Brisa
- 1795982148 | LBK-017 | Aire + ícono B elegidos en ronda 2; ronda 3 pedida por Joahan | Why: explorar más antes de fijar
- 1795983387 | LBK-017 | rondas 1-3 no convencieron; se replantea UX: pista enorme legible a 1 m, con guion/de memoria, tablero termina en acción | Why: Joahan: más creativo y mejor UX/UI
- 1795988704 | LBK-048 | follow-up of LBK-017 by joahan-1: La pestaña Guiones muestra ScriptsScreen (LBK-018) | Why: same Paths, no scope change
- 1795988722 | deadline decision/LBK-018-1795985580/1795986480 | BLOCKED_OTHER_TASK | Option: Tocar App/Features/Root/RootView.swift (dueño LBK-017, ya integrada, mismo agente) solo para que la pestaña Guiones muestre ScriptsScreen; Why: Sin esa línea la pantalla de LBK-018 no se ve en la app; abrir un followup de LBK-017 para una línea retrasa sin beneficio; no money, accounts, publishing or scope expansion.
- 1795990608 | LBK-021 | Etiqueta con SessionRecorder(store:clock:session:).label sin start(); solo cuenta la respuesta .usuario | Why: start() reabriría la sesión cerrada; la implícita no es respuesta
- 1795990749 | LBK-038 | Record con forma Codable sintetizada congelada; empate se queda lo local | Why: LBK-039 reutiliza RecordMerger
- 1795990828 | LBK-038 | evidencia parcial honesta | Why: Mac sin Xcode
- 1795991024 | LBK-049 | follow-up of LBK-018 by joahan-1: Botón Ensayar en el guion y en el boleto abre el ensayo (LBK-019) | Why: same Paths, no scope change
- 1795992875 | LBK-050 | follow-up of LBK-015 by joahan-1: Bug: la app se cae al sonar la primera pista (búfer mono en reproductor estéreo) | Why: same Paths, no scope change
- 1795992893 | LBK-020 | misma escena que RehearsalView con piezas compartidas; no guarda sesión | Why: acceptance LBK-020
- 1795993700 | LBK-051 | follow-up of LBK-020 by joahan-1: Bug: salir de la demo mientras se prepara deja sonando el audio | Why: same Paths, no scope change
- 1795993926 | LBK-052 | follow-up of LBK-018 by joahan-1: «Ver demostración» en el estado vacío y al negar el micrófono (LBK-020) | Why: same Paths, no scope change
- 1795993939 | deadline lease/LBK-021/1795993739 | REQUIRES_RECOVERY | Claim kept; read the summary and use release --expired --read-summary. No work is deleted.
- 1795994961 | LBK-053 | follow-up of LBK-018 by joahan-1: ScriptsScreen recibe la biblioteca de afuera para compartir el store con Progreso | Why: same Paths, no scope change
- 1795998205 | deadline lease/LBK-053/1795997672 | REQUIRES_RECOVERY | Claim kept; read the summary and use release --expired --read-summary. No work is deleted.
- 1796000332 | LBK-021 | Resumen en Progress/Summary; entrada SummaryView(store:scriptID:sessionID:onRehearse:) | Why: RootView y Rehearsal no están en mis Paths
- 1796003103 | LBK-054 | follow-up of LBK-017 by joahan-1: Pestaña Progreso: tablero con el store compartido y «Practicar» abre el ensayo | Why: same Paths, no scope change
- 1796005426 | LBK-055 | follow-up of LBK-050 by joahan-1: Voz de las pistas: Voz personal del usuario (permiso de iOS) y, si no hay, la mejor voz es-MX instalada (Mejorada/Premium) | Why: same Paths, no scope change
- 1796005443 | LBK-056 | follow-up of LBK-019 by joahan-1: Avance anticipado: con voz activa el resaltado avanza a tu ritmo hasta 4 palabras y nunca cruza la oración; se corrige al confirmar el reconocedor | Why: same Paths, no scope change
- 1796005458 | LBK-057 | follow-up of LBK-040 by joahan-1: Audio del laboratorio blindado: protección de archivo completa, fuera de respaldos, borrado tras exportar y nunca en Release | Why: same Paths, no scope change
- 1796010329 | LBK-058 | follow-up of LBK-032 by joahan-1: Tablero: botón Practicar abre la pantalla de práctica (PracticeEntryView) del guion elegido | Why: same Paths, no scope change
- 1796017970 | LBK-027 | Reuse design-lock captures labeled sample data | Why: Paths is README.md only, cannot add images
- 1796018311 | LBK-035 | palabras parecidas al guion (similar del alineador), muletillas y fragmentos que se juntan se quedan; el resto cambia por una marca de 3 letras; se verifica por replay | Why: replay exacto sin tocar Aligner
- 1796018851 | LBK-035 | parecidas al guion salen canonizadas; chequeo del alineador palabra por palabra | Why: consejo del asesor: fuga de 'perro'
- 1796018909 | LBK-035 | redacción canónica + doble verificación | Why: privacidad y replay exacto
- 1796019660 | plan | cristopher/cristopher | tasks added: LBK-059 LBK-060 LBK-061 LBK-062 | Why: backlog without PR (Plan-Channel: claims)
- 1796020459 | LBK-061 | Botón del aviso abre UIApplication.openSettingsURLString; la ruta exacta va en el texto | Why: iOS no tiene URL pública a Contenido leído › Voces; App-prefs es API privada
- 1796020469 | LBK-063 | follow-up of LBK-041 by joahan-1: Ajustes en la pestaña, UserDefaults (CA92.1) en el manifiesto y el commit del build en Info.plist (bloqueos B1 y B2 de LBK-028) | Why: same Paths, no scope change
- 1796020621 | LBK-059 | palabras opacas (sigla/número/paréntesis) absorben lo no coincidente; contexto empieza en lo último dicho; palabras vacías no saltan solas | Why: la sigla deletreada contaba 'de' como repetición: 3.4 s sin avanzar + 2 muletillas = atasco falso
