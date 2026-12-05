import SwiftUI
import UniformTypeIdentifiers

struct ImageTextReview: View {
  let apply: (String) -> Void
  @Environment(\.dismiss) private var dismiss
  @State private var choosing = false
  @State private var imageURL: URL?
  @State private var text = ""
  @State private var message: LocalizedStringKey?
  @State private var recognizing = false

  var body: some View {
    VStack(alignment: .leading, spacing: Constant.padding) {
      Text("ocr_title").appFont(.headline)
      Text("ocr_review_hint").appFont(.body).fixedSize(horizontal: false, vertical: true)
      Button("ocr_choose_image") { choosing = true }
        .appNeumorphicButtonStyle(Capsule())
        .disabled(recognizing)
      if recognizing { ProgressView("ocr_recognizing") }
      if let message { Text(message).appFont(.body) }
      TextEditor(text: $text)
        #if os(iOS)
        .autocorrectionDisabled()
        #endif
        .appFont(.body)
        .accessibilityLabel(Text("ocr_review_text"))
        .disabled(recognizing)
      HStack {
        Button("Cancel") { dismiss() }.appNeumorphicButtonStyle(Capsule())
        Spacer()
        Button("ocr_use_text") { apply(text); dismiss() }
          .appNeumorphicButtonStyle(Capsule())
          .disabled(recognizing || text.isEmpty)
      }
    }
    .padding()
    #if os(macOS)
    .frame(minWidth: 360, idealWidth: 500, minHeight: 320, idealHeight: 440)
    #endif
    .fileImporter(isPresented: $choosing, allowedContentTypes: [.png, .jpeg, .heic]) { result in
      do {
        imageURL = try result.get()
      } catch {
        if (error as NSError).code != NSUserCancelledError { message = "ocr_error" }
      }
    }
    .task(id: imageURL) {
      guard let imageURL else { return }
      recognizing = true
      message = nil
      defer { if !Task.isCancelled { recognizing = false; self.imageURL = nil } }
      do {
        let recognized = try await ImageTextRecognizer.recognize(imageURL)
        try Task.checkCancellation()
        text = recognized
      } catch {
        guard !Task.isCancelled else { return }
        message = (error as? ImageTextRecognizer.Failure) == .noText ? "ocr_no_text" : "ocr_error"
      }
    }
  }
}
