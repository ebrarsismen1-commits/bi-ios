import SwiftUI
import UIKit

/// Asked once, before the first photo, meal description or chat message leaves the phone.
struct AssistantConsentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Runs after the person agrees, e.g. the estimate they were about to ask for.
    var onAllow: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("bi' yardımcısı").font(Theme.display(28))
                point("photo", "Öğün fotoğrafın ya da yazdığın öğün, yiyecekleri ve yaklaşık kalorilerini tahmin etmek için gönderilir.")
                point("bubble.left.and.bubble.right", "Sohbette yazdıkların, yanıt üretilsin diye gönderilir. Sohbet telefonunda kalır; uygulamayı kapatınca silinir.")
                point("lock", "Bunlar Google'ın Gemini hizmetiyle yanıtlanır. bi' fotoğrafını ve mesajlarını saklamaz.")
                point("stethoscope", "bi' bir doktor ya da diyetisyen değil. Yanıtlar genel bilgidir; kalori değerleri yaklaşıktır. Acil bir durumda 112'yi ara.")
                Link("Gizlilik politikası", destination: Legal.privacy)
                    .font(Theme.text(.label, .semibold))
                    .foregroundStyle(Theme.teal)
                    .frame(minHeight: 44)
            }
            .padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 4) {
                PrimaryButton(title: "Kabul ediyorum") {
                    model.allowAssistant()
                    dismiss()
                    onAllow()
                }
                Button("Şimdi değil") { dismiss() }
                    .font(Theme.text(.label, .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .background(Theme.ground)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
    }

    private func point(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(Theme.text(.title)).foregroundStyle(Theme.teal).frame(width: 28)
                .accessibilityHidden(true)
            Text(text).font(Theme.text(.body)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The camera, for a photo of the plate. Only offered where the device has one.
struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraPicker

        init(_ parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage { parent.onPick(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
