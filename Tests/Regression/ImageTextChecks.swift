import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

@main
struct ImageTextChecks {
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
    print("PASS: recognized screenshot text, rejected blank and corrupt images, discarded cancelled work")
  }
}
