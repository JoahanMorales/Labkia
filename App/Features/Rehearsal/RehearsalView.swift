import LabkiaCore
import SwiftUI

/// El ensayo (receta «Ensayo» de DESIGN.md, Hero: la oración actual resaltada). Siempre en escena oscura: la pista es
/// lo más grande y lo único que cambia al trabarte, para leerse con el teléfono en la mesa. Funciona con la pantalla
/// bloqueada (audio en segundo plano) y un háptico sutil, desactivable, acompaña cada pista.
struct RehearsalView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("labkiaHaptics") private var haptics = true
    /// Voz o solo pantalla, y el volumen de la pista: se recuerdan entre ensayos (LBK-061).
    @AppStorage(CueOutput.modeKey) private var cueMode = CueOutputMode.voice
    @AppStorage(CueOutput.volumeKey) private var cueVolume = CueOutput.defaultVolume
    @AppStorage(CueOutput.voiceNoticeKey) private var voiceNoticeShown = false
    @State private var showCueControl = false
    @State private var showVoiceNotice = false
    @State private var model: RehearsalModel
    /// Al terminar se muestra el resumen de esa sesión con «Ensayar lo difícil» (LBK-067).
    @State private var after: AfterRehearsalModel?
    private let store: (any EventStore)?
    /// Al terminar: la sesión guardada (el resumen, LBK-021, la abre).
    let onFinish: (Session?) -> Void
    /// Si se niega el micrófono: abrir el modo demostración (LBK-020). Sin él, solo se ofrece Ajustes.
    let onDemo: (() -> Void)?

    init(request: RehearsalRequest, store: any EventStore, onFinish: @escaping (Session?) -> Void,
         onDemo: (() -> Void)? = nil) {
        _model = State(initialValue: RehearsalModel(request: request, store: store))
        self.store = store
        self.onFinish = onFinish
        self.onDemo = onDemo
    }

    #if DEBUG
    init(model: RehearsalModel) {
        _model = State(initialValue: model)
        store = nil
        onFinish = { _ in }
        onDemo = {}
    }
    #endif

    var body: some View {
        if let after {
            // El resumen va con el tema de la app, no con el escenario oscuro del ensayo.
            AfterRehearsalView(model: after, onRehearseHard: { request in rehearse(request) },
                               onDone: { onFinish(model.session) })
        } else {
            stageBody
        }
    }

    /// «Ensayar lo difícil»: un ensayo nuevo, solo con esos tramos, en esta misma pantalla.
    private func rehearse(_ request: RehearsalRequest) {
        guard let store else { return }
        model = RehearsalModel(request: request, store: store)
        after = nil
    }

    private var stageBody: some View {
        ZStack {
            theme.stage
                .overlay {
                    Ellipse().fill(RadialGradient(colors: [theme.spot.opacity(0.2), theme.spot.opacity(0)],
                                                  center: .center, startRadius: 0, endRadius: 240))
                        .frame(width: 520, height: 440).offset(y: -130)
                }
                .clipped()
                .ignoresSafeArea()
                .accessibilityHidden(true)
            content
                .padding(.horizontal, 22).padding(.vertical, 8)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.impact(weight: .light), trigger: model.cueCount) { _, _ in haptics }
        .task(id: ObjectIdentifier(model)) {
            model.setCueOutput(mode: cueMode, volume: cueVolume)
            decideVoiceNotice()
            await model.appear()
        }
        .onChange(of: cueMode) { _, mode in model.setCueOutput(mode: mode, volume: cueVolume) }
        .onChange(of: cueVolume) { _, volume in model.setCueOutput(mode: cueMode, volume: volume) }
        .onChange(of: model.phase) { _, phase in
            guard phase == .finished else { return }
            // Con sesión guardada: su resumen. Sin ella (o en vistas previas), se cierra como antes.
            if let store, let session = model.session {
                after = AfterRehearsalModel(store: store, scriptID: session.scriptID, sessionID: session.id)
            } else {
                onFinish(model.session)
            }
        }
        .statusBarHidden(model.phase == .rehearsing || model.phase == .calibrating)
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .primer: primer
        case .denied: denied
        case .failed(let message): failed(message)
        default: stage
        }
    }

    // MARK: En escena

    private var stage: some View {
        VStack(spacing: 0) {
            HStack {
                Circle().fill(theme.spot).frame(width: 8, height: 8)
                Text("EN ESCENA").font(theme.body(.caption).weight(.bold)).tracking(1.2)
                Spacer()
                cueControl
                Text(Self.clock(model.elapsed)).font(theme.title(.title3).monospacedDigit())
                    .accessibilityLabel("Tiempo \(Self.clock(model.elapsed))")
            }
            .foregroundStyle(theme.stageInk)
            if !model.recognitionAvailable, model.phase != .preparing {
                Text("Sin reconocimiento de voz: te ayudo solo con los silencios.")
                    .font(theme.body(.footnote)).foregroundStyle(theme.stageSoft)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
            }
            Spacer()
            cueArea.frame(minHeight: 150).padding(.bottom, 24)
            sentence
            Spacer()
            RehearsalTimeline(segments: model.segments, current: model.alignment?.segmentIndex ?? 0)
            Text("Oración \((model.alignment?.segmentIndex ?? 0) + 1) de \(model.segments.count)")
                .font(theme.body(.caption)).foregroundStyle(theme.stageDim).padding(.top, 8)
            Button {
                Task { await model.finish() }
            } label: {
                Group {
                    if model.phase == .finishing { ProgressView().tint(theme.stageInk) } else { Text("Terminar") }
                }
                .font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 15)
            }
            .foregroundStyle(theme.stageInk)
            .background(theme.stageInk.opacity(0.12), in: .capsule)
            .disabled(model.phase == .finishing || model.phase == .preparing)
            .padding(.top, 16)
        }
        // Encima, bajo la cabecera: aparecer o cerrarse no mueve la pista ni la oración.
        .overlay(alignment: .top) {
            if showVoiceNotice, cueMode == .voice, model.phase != .preparing {
                voiceNotice.padding(.top, 52)
            }
        }
    }

    @ViewBuilder private var cueArea: some View {
        switch model.phase {
        case .preparing:
            VStack(spacing: 10) {
                ProgressView().tint(theme.spot)
                Text("Preparando el micrófono").font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
            }
        case .calibrating:
            VStack(spacing: 8) {
                Text("Calibrando").font(theme.title(.largeTitle)).foregroundStyle(theme.spot)
                Text("Quédate en silencio 2 segundos para medir el ruido de fondo.")
                    .font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft).multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
        default:
            if let cue = model.activeCue {
                cueView(cue, preview: false)
            } else if let cue = model.previewCue {
                cueView(cue, preview: true)
            }
        }
    }

    /// La pista en pantalla. El aviso previo (motor v2) usa el mismo componente, atenuado y sin escalera: aún no suena.
    private func cueView(_ cue: Cue, preview: Bool) -> some View {
        let label = preview ? Self.previewLabel : Self.label(for: cue)
        return VStack(spacing: 8) {
            Text(cue.text).font(.system(size: Self.cueSize(cue.level, screenOnly: cueMode == .screen),
                                        weight: .bold, design: .rounded))
                .foregroundStyle(theme.spot).multilineTextAlignment(.center)
                .minimumScaleFactor(0.5).lineLimit(5)
            HStack(spacing: 8) {
                Text(label).font(theme.body(.caption).weight(.bold)).tracking(1.2)
                    .foregroundStyle(theme.stageSoft)
                if !preview { CueLadder(level: Self.step(cue.level)) }
            }
        }
        .opacity(preview ? Self.previewOpacity : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label.capitalized): \(cue.text)")
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
    }

    /// La oración actual: lo dicho en tinta, lo que sigue atenuado.
    private var sentence: some View {
        let index = model.alignment?.segmentIndex ?? 0
        let said = model.displayedWord
        let segment = model.segments.first { $0.index == index }
        let tokens = segment?.text.split(separator: " ").map(String.init) ?? []
        var spoken = AttributedString(tokens.prefix(said).joined(separator: " "))
        spoken.foregroundColor = theme.stageInk
        var rest = AttributedString((said > 0 && said < tokens.count ? " " : "") + tokens.dropFirst(said).joined(separator: " "))
        rest.foregroundColor = theme.stageSoft
        return Text(spoken + rest).font(theme.title(.title2).weight(.medium))
            .multilineTextAlignment(.center).lineSpacing(6)
            .accessibilityLabel(segment?.text ?? "")
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: said)
    }

    // MARK: Cómo llega la pista (LBK-061)

    /// Control discreto junto al cronómetro: Voz / Solo pantalla y el volumen del susurro.
    private var cueControl: some View {
        Button { showCueControl = true } label: {
            Image(systemName: cueMode == .voice ? "speaker.wave.1.fill" : "text.bubble.fill")
                .font(.body).foregroundStyle(theme.stageSoft)
                .frame(width: 44, height: 44).contentShape(.rect)
        }
        .accessibilityLabel(String(localized: "rehearsal.cue.control.a11y", table: "Rehearsal"))
        .accessibilityValue(cueMode == .voice ? String(localized: "rehearsal.cue.mode.voice", table: "Rehearsal")
                                              : String(localized: "rehearsal.cue.mode.screen", table: "Rehearsal"))
        .popover(isPresented: $showCueControl) {
            cueControlPanel.presentationCompactAdaptation(.popover)
        }
    }

    private var cueControlPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(String(localized: "rehearsal.cue.title", table: "Rehearsal"))
                .font(theme.body(.headline)).foregroundStyle(theme.stageInk)
            Picker(String(localized: "rehearsal.cue.title", table: "Rehearsal"), selection: $cueMode) {
                Text(String(localized: "rehearsal.cue.mode.voice", table: "Rehearsal")).tag(CueOutputMode.voice)
                Text(String(localized: "rehearsal.cue.mode.screen", table: "Rehearsal")).tag(CueOutputMode.screen)
            }
            .pickerStyle(.segmented)
            Text(cueMode == .voice ? String(localized: "rehearsal.cue.mode.voice.detail", table: "Rehearsal")
                                   : String(localized: "rehearsal.cue.mode.screen.detail", table: "Rehearsal"))
                .font(theme.body(.footnote)).foregroundStyle(theme.stageSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Image(systemName: "speaker.fill").accessibilityHidden(true)
                Slider(value: $cueVolume, in: 0.1...1)
                    .accessibilityLabel(String(localized: "rehearsal.cue.volume", table: "Rehearsal"))
                    .accessibilityValue("\(Int((cueVolume * 100).rounded())) %")
                Image(systemName: "speaker.wave.2.fill").accessibilityHidden(true)
            }
            .font(.footnote).foregroundStyle(theme.stageSoft).tint(theme.spot)
            .disabled(cueMode == .screen).opacity(cueMode == .screen ? 0.4 : 1)
        }
        .padding(18)
        .frame(width: 300)
        .background(theme.stage)
        .environment(\.colorScheme, .dark)
    }

    /// Una sola vez: sin voz en español Mejorada o Premium la pista suena robótica. Dice dónde descargarla; Labkia no
    /// descarga nada. iOS no deja abrir esa pantalla directo: el botón abre Ajustes.
    private var voiceNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "rehearsal.voice.notice.title", table: "Rehearsal"))
                .font(theme.body(.subheadline).weight(.semibold)).foregroundStyle(theme.stageInk)
            Text(String(localized: "rehearsal.voice.notice.body", table: "Rehearsal"))
                .font(theme.body(.footnote)).foregroundStyle(theme.stageSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 18) {
                Button(String(localized: "rehearsal.voice.notice.settings", table: "Rehearsal")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .foregroundStyle(theme.spot)
                Button(String(localized: "rehearsal.voice.notice.dismiss", table: "Rehearsal")) {
                    showVoiceNotice = false
                }
                .foregroundStyle(theme.stageSoft)
            }
            .font(theme.body(.subheadline).weight(.semibold))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.stageInk.opacity(0.08), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .contain)
    }

    /// El aviso de la voz sale en el primer ensayo con voz que lo necesita, y nunca más.
    private func decideVoiceNotice() {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "labkiaVoiceNoticeForce") { showVoiceNotice = true; return }
        #endif
        guard !voiceNoticeShown, cueMode == .voice, CueVoice.needsBetterVoice() else { return }
        showVoiceNotice = true
        voiceNoticeShown = true
    }

    // MARK: Permisos y errores

    private var primer: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("Para soplarte necesito escucharte").font(theme.title(.title)).foregroundStyle(theme.stageInk)
            point("mic.fill", "Micrófono", "Para saber en qué parte de tu guion vas y notar cuando te quedas callado.")
            point("text.bubble.fill", "Reconocimiento de voz", "Para seguir tu guion palabra por palabra. Sin él, te ayudo solo con los silencios.")
            point("lock.fill", "Todo se queda en tu iPhone", "El audio no se guarda ni sale del teléfono.")
            Spacer()
            stageButton("Empezar") { Task { await model.requestPermissionsAndStart() } }
            Button("Ahora no") { dismiss() }.font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
                .frame(maxWidth: .infinity)
        }
    }

    private var denied: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Sin micrófono no puedo escucharte").font(theme.title(.title)).foregroundStyle(theme.stageInk)
            Text("Actívalo en Ajustes › Labkia › Micrófono. Mientras, puedes ver cómo funciona con el modo demostración.")
                .font(theme.body(.body)).foregroundStyle(theme.stageSoft)
            Spacer()
            stageButton("Abrir Ajustes") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            if let onDemo {
                Button("Ver la demostración", action: onDemo).font(theme.body(.headline)).foregroundStyle(theme.spot)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            Button("Cerrar") { dismiss() }.font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
                .frame(maxWidth: .infinity)
        }
    }

    private func failed(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Algo salió mal").font(theme.title(.title)).foregroundStyle(theme.stageInk)
            Text(message).font(theme.body(.body)).foregroundStyle(theme.stageSoft)
            Spacer()
            stageButton("Cerrar") { onFinish(model.session) }
        }
    }

    private func point(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(theme.spot).frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(theme.body(.headline)).foregroundStyle(theme.stageInk)
                Text(detail).font(theme.body(.subheadline)).foregroundStyle(theme.stageSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func stageButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(theme.body(.headline)).frame(maxWidth: .infinity).padding(.vertical, 15)
        }
        .foregroundStyle(theme.stage)
        .background(theme.spot, in: .capsule)
    }

    // MARK: Formato

    static func clock(_ seconds: Double) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func label(for cue: Cue) -> String {
        if cue.anticipated { return "PISTA ANTICIPADA" }
        switch cue.level {
        case .corta: return "PISTA CORTA"
        case .media: return "PISTA MEDIA"
        case .larga: return "PISTA LARGA"
        }
    }

    /// El aviso previo: lo que sigue, sin sonido, antes de la pista.
    static let previewLabel = "LO QUE SIGUE"
    static let previewOpacity = 0.4

    /// La pista es siempre lo más grande y nunca menos de 56 pt (DESIGN.md); si una larga no cabe, se encoge sola.
    /// En «Solo pantalla» es el único aviso: más grande todavía, para leerse a un metro.
    static func cueSize(_ level: CueLevel, screenOnly: Bool = false) -> CGFloat {
        switch (level, screenOnly) {
        case (.corta, false): 66
        case (_, false): 56
        case (.corta, true): 84
        case (_, true): 72
        }
    }

    static func step(_ level: CueLevel) -> Int {
        switch level {
        case .corta: 1
        case .media: 2
        case .larga: 3
        }
    }
}

/// La presentación completa: un segmento por oración, agrupados por sección, con el punto donde vas.
struct RehearsalTimeline: View {
    @Environment(\.theme) private var theme
    let segments: [Segment]
    let current: Int

    private var sections: [[Segment]] {
        segments.reduce(into: [[Segment]]()) { groups, segment in
            if segment.isSectionStart || groups.isEmpty { groups.append([segment]) } else { groups[groups.count - 1].append(segment) }
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                HStack(spacing: 2) {
                    ForEach(section, id: \.index) { segment in
                        Capsule()
                            .fill(segment.index < current ? theme.spot
                                  : segment.index == current ? theme.stageInk : theme.stageDim.opacity(0.4))
                            .frame(height: segment.index == current ? 8 : 4)
                    }
                }
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}
