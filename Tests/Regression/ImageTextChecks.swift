import Foundation
import CoreGraphics
import CoreImage
import CoreText
import ImageIO
import UniformTypeIdentifiers

@main
struct ImageTextChecks {
  static func textImage(_ text: String) -> CGImage {
    let context = CGContext(data: nil, width: 900, height: 320, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(gray: 1, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 900, height: 320))
    let attributed = NSAttributedString(string: text, attributes: [
      NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 72, nil),
      NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0, alpha: 1)
    ])
    context.textPosition = CGPoint(x: 70, y: 130)
    CTLineDraw(CTLineCreateWithAttributedString(attributed), context)
    return context.makeImage()!
  }

  static func checkPrimaryImages(in directory: URL) async throws {
    let labels = ["FIRST PAGE", "SECOND PAGE"]
    let images = labels.map(textImage)
    for primary in 0...1 {
      let url = directory.appendingPathComponent("primary-\(primary).heic")
      let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.heic.identifier as CFString, 2, nil)!
      for index in images.indices {
        CGImageDestinationAddImage(destination, images[index], [kCGImagePropertyPrimaryImage: index == primary] as CFDictionary)
      }
      precondition(CGImageDestinationFinalize(destination), "Could not encode multi-image HEIC")
      let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
      precondition(CGImageSourceGetCount(source) == 2)
      precondition(CGImageSourceGetPrimaryImageIndex(source) == primary, "HEIC primary image metadata missing")
      let recognized = try await ImageTextRecognizer.recognize(url)
      guard recognized == labels[primary] else {
        let message = "FAIL: OCR did not select HEIC primary image at index \(primary): \(recognized)\n"
        try FileHandle.standardError.write(contentsOf: Data(message.utf8))
        exit(1)
      }
      print("PASS: recognized only HEIC primary image at index \(primary)")
    }
    for type in [UTType.png, .jpeg, .heic] {
      let url = directory.appendingPathComponent("single.\(type.preferredFilenameExtension!)")
      let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)!
      // No primary-image property: ImageIO supplies the ordinary index-zero behavior.
      CGImageDestinationAddImage(destination, textImage("SINGLE PAGE"), nil)
      precondition(CGImageDestinationFinalize(destination))
      let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
      precondition(CGImageSourceGetCount(source) == 1 && CGImageSourceGetPrimaryImageIndex(source) == 0)
      let recognized = try await ImageTextRecognizer.recognize(url)
      precondition(recognized == "SINGLE PAGE", "Single-image \(type.identifier) regression")
    }
    print("PASS: single PNG, JPEG and HEIC use the platform index-zero behavior")
  }

  static func checkMirroredHEIC(of screenshot: URL, in directory: URL) async throws {
    let original = CIImage(contentsOf: screenshot)!
    let mirrored = original.oriented(.upMirrored)
    let pixels = CIContext(options: [.useSoftwareRenderer: true]).createCGImage(mirrored, from: mirrored.extent)!
    let url = directory.appendingPathComponent("mirrored.heic")
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.heic.identifier as CFString, 1, nil)!
    let orientation = CGImagePropertyOrientation.upMirrored.rawValue
    CGImageDestinationAddImage(destination, pixels, [kCGImagePropertyOrientation: orientation] as CFDictionary)
    precondition(CGImageDestinationFinalize(destination), "Could not encode mirrored HEIC fixture")
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)! as NSDictionary
    precondition(properties[kCGImagePropertyOrientation] as? UInt32 == orientation, "Orientation tag missing")
    let recognized = try await ImageTextRecognizer.recognize(url)
    precondition(recognized.contains("硅二极管"), "Chinese source sample missing from mirrored HEIC")
  }

  static func main() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let blank = directory.appendingPathComponent("blank.png")
    let context = CGContext(data: nil, width: 128, height: 128, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(gray: 1, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
    let destination = CGImageDestinationCreateWithURL(blank as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(destination))
    do {
      _ = try await ImageTextRecognizer.recognize(blank)
      fatalError("Blank image produced text")
    } catch ImageTextRecognizer.Failure.noText {}
    try Data("broken image".utf8).write(to: blank)
    do {
      _ = try await ImageTextRecognizer.recognize(blank)
      fatalError("Corrupt image was accepted")
    } catch ImageTextRecognizer.Failure.unreadable {}
    let screenshot = URL(fileURLWithPath: CommandLine.arguments[1])
    let cancelled = Task { try await ImageTextRecognizer.recognize(screenshot) }
    cancelled.cancel()
    do {
      _ = try await cancelled.value
      fatalError("Cancelled request returned a result")
    } catch is CancellationError {}
    let recognized = try await ImageTextRecognizer.recognize(screenshot)
    precondition(recognized.contains("硅二极管"), "Chinese source sample missing")
    try await checkMirroredHEIC(of: screenshot, in: directory)
    try await checkPrimaryImages(in: directory)
    print("PASS: recognized mirrored HEIC with its orientation tag")
    print("PASS: recognized screenshot text, rejected blank and corrupt images, discarded cancelled work")
  }
}
