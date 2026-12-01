import Foundation
import Vision

for path in CommandLine.arguments.dropFirst() {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["zh-Hant", "zh-Hans", "en-US"]
    request.usesLanguageCorrection = true
    let start = ProcessInfo.processInfo.systemUptime
    try VNImageRequestHandler(url: URL(fileURLWithPath: path)).perform([request])
    print(path, ProcessInfo.processInfo.systemUptime - start)
    for row in request.results ?? [] {
        if let first = row.topCandidates(1).first { print(first.string) }
    }
}
