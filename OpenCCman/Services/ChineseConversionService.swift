import Foundation
import OpenCC

actor ChineseConversionService {
  static let shared = ChineseConversionService()

  private static let cache = ConverterCache()

  // NSServices must return synchronously. Share construction with the background
  // path: SwiftyOpenCC's dictionary cache does not synchronize all of its reads.
  nonisolated static func converter(_ configuration: ChineseConverter.Configuration) throws -> ChineseConverter {
    try cache.converter(configuration)
  }

  nonisolated static func convertSynchronously(_ text: String, configuration: ChineseConverter.Configuration) throws -> String {
    let converter = try converter(configuration)
    // The pinned wrapper passes byte lengths and preserves NUL in its bridge.
    // Avoid a second full UTF-8 scan, especially for NSString-backed input.
    return converter.convert(text)
  }

  func convert(_ text: String, configuration: ChineseConverter.Configuration) throws -> String {
    try Task.checkCancellation()
    // Keep phrase context and every original separator intact.
    let result = try Self.convertSynchronously(text, configuration: configuration)
    try Task.checkCancellation()
    return result
  }

  static let previewByteLimit = 16 * 1024

  enum PreviewError: Error {
    case inputTooLarge, invalidSelection
  }

  struct PreviewResult: Identifiable {
    let configuration: ChineseConverter.Configuration
    let text: String
    var id: String { configuration.rawValue }
  }

  /// Native editors report UTF-16 ranges. A caret previews the whole draft.
  /// A long draft can still be compared by selecting a short passage.
  func preview(_ draft: String, selection: NSRange? = nil) throws -> [PreviewResult] {
    try Task.checkCancellation()
    let text: String
    if let selection, selection.length > 0 {
      guard selection.length <= Self.previewByteLimit else { throw PreviewError.inputTooLarge }
      guard selection.location != NSNotFound, let range = Range(selection, in: draft) else {
        throw PreviewError.invalidSelection
      }
      text = String(draft[range])
    } else {
      text = draft
    }
    guard text.utf8.prefix(Self.previewByteLimit + 1).count <= Self.previewByteLimit else {
      throw PreviewError.inputTooLarge
    }
    return try ChineseConverter.Configuration.allCases.map { configuration in
      let output = try convert(text, configuration: configuration)
      return PreviewResult(configuration: configuration, text: output)
    }
  }

  // ChineseConverter is immutable and thread-safe. Only its construction and
  // this cache need a lock.
  private final class ConverterCache: @unchecked Sendable {
    private let lock = NSLock()
    private var converters: [String: ChineseConverter] = [:]

    func converter(_ configuration: ChineseConverter.Configuration) throws -> ChineseConverter {
      lock.lock()
      defer { lock.unlock() }
      if let converter = converters[configuration.rawValue] {
        return converter
      }
      let converter = try ChineseConverter(configuration: configuration)
      converters[configuration.rawValue] = converter
      return converter
    }
  }
}
