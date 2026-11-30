import SwiftUI

/// La política de privacidad dentro de la app (guía 5.1.1). El texto dice lo mismo que
/// `docs/app-store/privacy-policy.md`; si cambia uno, cambia el otro.
struct PrivacyPolicyView: View {
    @Environment(\.theme) private var theme

    private let sections: [(title: LocalizedStringKey, body: LocalizedStringKey)] = [
        ("Tu voz no sale de tu iPhone",
         "El micrófono y el reconocimiento de voz funcionan dentro del teléfono. Labkia no manda tu audio ni tus palabras a ningún servidor, ni nuestro ni de nadie más. El audio se procesa mientras ensayas y se descarta. Si usas tu Voz personal para las pistas, iOS la genera y la guarda; Labkia solo la usa dentro del teléfono."),
        ("Lo que se guarda, y dónde",
         "Tus guiones, cuándo ensayaste y en qué palabras necesitaste pista, para armar tu progreso y tu práctica. Todo vive en tu iPhone, y en tu iCloud privado si lo usas, al que nosotros no tenemos acceso. Labkia no tiene cuentas, no tiene servidor, no muestra anuncios y no te rastrea entre apps ni sitios web."),
        ("Lo que tú decides compartir",
         "«Exportar todo» crea un archivo con tus guiones y ensayos, y tú eliges a dónde mandarlo. «Ayudar a mejorar Labkia» viene apagado. Si lo enciendes, puedes compartir un ensayo a la vez: en qué parte del guion ibas, las pausas, las muletillas y tus respuestas a «¿la necesitabas?». Nunca va el audio ni lo que dijiste fuera del guion. Si nos lo mandas, solo lo usamos para mejorar cuándo da pistas Labkia; no lo vendemos, no lo usamos para anuncios y lo borramos si nos lo pides."),
        ("Borrar tus datos",
         "Al borrar la app se borra todo lo que guardó en el teléfono. Los respaldos de iCloud se borran desde los Ajustes de iOS. Para borrar un ensayo que nos compartiste, escríbenos al contacto de la ficha de la App Store."),
        ("Niños",
         "Labkia no pide edad ni datos personales, y no está dirigida a menores de 13 años."),
        ("Cambios",
         "Si un día Labkia empieza a mandar datos a un servidor, primero cambiamos esta política y la etiqueta de privacidad de la App Store, y te lo decimos dentro de la app."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Política de privacidad").font(theme.title()).foregroundStyle(theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Vigente desde el 30 de noviembre de 2026").font(theme.body(.subheadline)).foregroundStyle(theme.inkSoft)
                }
                ForEach(sections.indices, id: \.self) { index in
                    LabkiaCard {
                        Text(sections[index].title).font(theme.title(.title3)).foregroundStyle(theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(sections[index].body).font(theme.body(.body)).foregroundStyle(theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview { NavigationStack { PrivacyPolicyView() } }
