import Foundation

@main
struct ScreenshotSizeProbe {
  static func main() async throws {
    guard CommandLine.arguments.count == 2 else {
      FileHandle.standardError.write(Data("Usage: screenshot-size-probe <image>\n".utf8))
      exit(64)
    }
    let file = URL(fileURLWithPath: CommandLine.arguments[1])
    let started = ProcessInfo.processInfo.systemUptime
    do {
      let text = try await ImageTextRecognizer.recognize(file)
      FileHandle.standardOutput.write(Data(text.utf8))
    } catch ImageTextRecognizer.Failure.noText {
      FileHandle.standardError.write(Data("NO_TEXT\n".utf8))
    }
    let elapsed = ProcessInfo.processInfo.systemUptime - started
    FileHandle.standardError.write(Data("OCR_SECONDS \(elapsed)\n".utf8))
  }
}
