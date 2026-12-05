import Foundation
import ImageIO
import Vision

enum ImageTextRecognizer {
  enum Failure: Error { case unreadable, noText }

  static func recognize(_ url: URL) async throws -> String {
    let worker = Task.detached(priority: .userInitiated) {
      try Task.checkCancellation()
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
            let image = CGImageSourceCreateThumbnailAtIndex(source, CGImageSourceGetPrimaryImageIndex(source), [
              kCGImageSourceCreateThumbnailFromImageAlways: true,
              kCGImageSourceCreateThumbnailWithTransform: true,
              kCGImageSourceThumbnailMaxPixelSize: 3072
            ] as CFDictionary) else { throw Failure.unreadable }
      try Task.checkCancellation()
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      let supported = try request.supportedRecognitionLanguages()
      let languages = ["zh-Hant", "zh-Hans", "en-US"].filter(supported.contains)
      if !languages.isEmpty { request.recognitionLanguages = languages }
      request.usesLanguageCorrection = true
      try await withTaskCancellationHandler {
        try Task.checkCancellation()
        try VNImageRequestHandler(cgImage: image).perform([request])
      } onCancel: {
        request.cancel()
      }
      try Task.checkCancellation()
      let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
      guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Failure.noText }
      return text
    }
    return try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
  }
}
