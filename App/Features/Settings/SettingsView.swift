import AVFoundation
import LabkiaCore
import SwiftUI
import UIKit

/// Ajustes (LBK-028), en este orden:
/// - la voz de las pistas, con el permiso de Voz personal explicado;
/// - la vibración;
/// - tus datos (respaldo, LBK-038) y «Ayudar a mejorar Labkia» (LBK-035);
/// - la política de privacidad dentro de la app (guía 5.1.1);
/// - qué versión tienes instalada.
/// Recibe el mismo `EventStore` de la app para que el respaldo y la exportación vean tus ensayos.
struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("labkiaHaptics") private var haptics = true
    @State private var voice = VoiceStatus.read()
    @State private var path: [SettingsRoute] = []

    let store: any EventStore

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Ajustes").font(theme.title()).foregroundStyle(theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    voiceCard
                    hapticsCard
                    BackupView(store: store)
                    ExportView(store: store)
                    privacyCard
                    versionFooter.id("version")
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
            #if DEBUG
            .task { await openFromLaunchArguments(proxy) }
            #endif
            }
            .background(theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: SettingsRoute.self) { _ in PrivacyPolicyView() }
        }
        // Al volver de los Ajustes de iOS el permiso o la voz pudieron cambiar.
        .onChange(of: scenePhase) { _, phase in if phase == .active { voice = VoiceStatus.read() } }
    }

    // MARK: Voz

    private var voiceCard: some View {
        LabkiaCard {
            Text("Voz de las pistas").font(theme.title(.title3)).foregroundStyle(theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(voice.summary).font(theme.body(.headline)).foregroundStyle(theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            if voice.isBasic {
                Text("Es la voz básica y suena robótica. Para bajar una mejor: Ajustes de iOS → Accesibilidad → Contenido leído → Voces → Español, y descarga una Mejorada o Premium. Después vuelve a guardar tus guiones para que sus pistas se generen con la voz nueva.")
                    .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                QuietButton(title: String(localized: "Abrir Ajustes de iOS"), systemImage: "gear") { openSystemSettings() }
            }
            Text("Para que las pistas suenen como tú, abre un guion y toca «Grabar con mi voz». También sirve tu Voz personal de iOS, si ya la creaste.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            switch voice.permission {
            case .notDetermined:
                PrimaryButton(title: String(localized: "Usar mi Voz personal"), systemImage: "person.wave.2") {
                    Task {
                        _ = await AVSpeechSynthesizer.requestPersonalVoiceAuthorization()
                        voice = VoiceStatus.read()
                    }
                }
            case .denied:
                Text("Le quitaste el permiso a Labkia. Lo puedes dar en Ajustes de iOS → Labkia → Voz personal.")
                    .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                QuietButton(title: String(localized: "Abrir Ajustes de iOS"), systemImage: "gear") { openSystemSettings() }
            case .authorized where !voice.usingPersonal:
                EmptyView()
            default:
                EmptyView()
            }
        }
    }

    #if DEBUG
    /// Capturas: `-labkiaSettingsScroll version` baja hasta Privacidad y la versión; `-labkiaSettingsRoute privacy` abre la política.
    private func openFromLaunchArguments(_ proxy: ScrollViewProxy) async {
        let defaults = UserDefaults.standard
        if let anchor = defaults.string(forKey: "labkiaSettingsScroll") {
            try? await Task.sleep(for: .milliseconds(500))
            proxy.scrollTo(anchor, anchor: .bottom)
        }
        if defaults.string(forKey: "labkiaSettingsRoute") == "privacy" { path = [.privacy] }
    }
    #endif

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }

    // MARK: Vibración

    private var hapticsCard: some View {
        LabkiaCard {
            Toggle(isOn: $haptics) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Vibrar con cada pista").font(theme.body(.headline)).foregroundStyle(theme.ink)
                    Text("Un toque suave en la mano cuando Labkia te sopla.")
                        .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(theme.cue)
        }
    }

    // MARK: Privacidad

    private var privacyCard: some View {
        LabkiaCard {
            Text("Privacidad").font(theme.title(.title3)).foregroundStyle(theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Tu voz se procesa en tu iPhone y se descarta. Sin cuentas, sin servidor, sin anuncios. Nada sale del teléfono a menos que tú lo compartas.")
                .font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            NavigationLink(value: SettingsRoute.privacy) {
                Label("Leer la política de privacidad", systemImage: "hand.raised")
                    .font(theme.body(.subheadline).weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
            }
            .foregroundStyle(theme.ink)
            .background(theme.background, in: .capsule)
        }
    }

    // MARK: Versión

    private var versionFooter: some View {
        Text(AppVersion.current.label)
            .font(theme.body(.footnote)).foregroundStyle(theme.inkSoft)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .textSelection(.enabled)
            .accessibilityLabel("Versión instalada: \(AppVersion.current.label)")
    }
}

enum SettingsRoute: Hashable { case privacy }

/// Qué voz dirá las pistas con el permiso de hoy, en palabras.
struct VoiceStatus: Equatable {
    var permission: AVSpeechSynthesizer.PersonalVoiceAuthorizationStatus
    var usingPersonal: Bool
    /// El nombre de la voz que se usa (p. ej. «Paulina») y su calidad: 1 básica, 2 Mejorada, 3 Premium (LBK-068).
    var name: String? = nil
    var quality: Int = 1

    static func read() -> VoiceStatus {
        let permission = AVSpeechSynthesizer.personalVoiceAuthorizationStatus
        let voice = CueVoice.resolve(personalAllowed: permission == .authorized)
        return VoiceStatus(permission: permission, usingPersonal: voice?.voiceTraits.contains(.isPersonalVoice) ?? false,
                           name: voice?.name, quality: voice?.quality.rawValue ?? 1)
    }

    /// Solo hay voz básica (la que suena robótica) y no se usa la Voz personal.
    var isBasic: Bool { !usingPersonal && quality < 2 }

    var qualityLabel: String {
        switch quality {
        case 3: String(localized: "Premium")
        case 2: String(localized: "Mejorada")
        default: String(localized: "básica")
        }
    }

    var summary: String {
        if usingPersonal { return String(localized: "Las pistas suenan con tu Voz personal.") }
        guard let name, !name.isEmpty else { return String(localized: "Las pistas usan la voz en español del teléfono.") }
        return String(localized: "Las pistas usan la voz \(name), calidad \(qualityLabel).")
    }
}

/// Versión, compilación y, si el build lo trae (`LabkiaCommit` en Info.plist), el cambio exacto de `main`.
struct AppVersion: Equatable {
    var version: String
    var build: String
    var commit: String?

    static var current: AppVersion {
        let info = Bundle.main.infoDictionary ?? [:]
        let commit = (info["LabkiaCommit"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return AppVersion(version: info["CFBundleShortVersionString"] as? String ?? "—",
                          build: info["CFBundleVersion"] as? String ?? "—", commit: commit)
    }

    var label: String {
        let base = "Labkia \(version) (\(build))"
        return commit.map { "\(base) · \($0)" } ?? base
    }
}
