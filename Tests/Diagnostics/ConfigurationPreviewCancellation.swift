import Dispatch
import Foundation
import OpenCC
import copencc

@main
struct ConfigurationPreviewCancellation {
  static func main() async throws {
    let configurations = ChineseConverter.Configuration.allCases
    guard CommandLine.arguments.count == 2,
          let target = Int(CommandLine.arguments[1]),
          (1..<configurations.count).contains(target) else {
      throw ProbeError.invalidTarget
    }
    precondition(CCConverterGetLiveHandleCount() == 0)
    let service = ChineseConversionService.shared
    let draft = String(repeating: "鼠标", count: 2_700)
    let old = Task.detached { try await service.preview(draft) }
    defer { old.cancel() }

    // A live converter proves the first preview has passed its entry check.
    let start = DispatchTime.now().uptimeNanoseconds
    var observed = CCConverterGetLiveHandleCount()
    while observed < target {
      guard DispatchTime.now().uptimeNanoseconds - start < 5_000_000_000 else {
        throw ProbeError.samplingTimedOut
      }
      try await Task.sleep(nanoseconds: 100_000)
      observed = CCConverterGetLiveHandleCount()
    }
    guard observed < configurations.count else { throw ProbeError.missedWindow }
    old.cancel()
    do {
      _ = try await old.value
      throw ProbeError.cancelledPreviewReturnedRows
    } catch is CancellationError {}

    let sample = "软件"
    let rows = try await service.preview(sample)
    precondition(rows.map(\.configuration) == Array(configurations))
    for row in rows {
      let expected = try await service.convert(sample, configuration: row.configuration)
      precondition(row.text.utf8.elementsEqual(expected.utf8))
    }
    print("PASS: target=\(target) observed=\(observed) cancelled; nextRows=\(rows.count)")
  }

  private enum ProbeError: Error {
    case invalidTarget, samplingTimedOut, missedWindow, cancelledPreviewReturnedRows
  }
}
