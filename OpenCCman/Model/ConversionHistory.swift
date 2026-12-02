import Combine
import Foundation

struct HistoryEntry: Codable, Identifiable, Sendable {
  let id: UUID
  let date: Date
  private let sourceBytes: Data
  private let resultBytes: Data
  var source: String { String(decoding: sourceBytes, as: UTF8.self) }
  var result: String { String(decoding: resultBytes, as: UTF8.self) }
  var excerpt: String {
    let byteLimit = 324
    // Four bytes include the next complete UTF-8 scalar at the cutoff. This
    // tells Swift whether the last character continues beyond the byte limit.
    let sample = String(decoding: sourceBytes.prefix(byteLimit + 4), as: UTF8.self)
    var preview = sample.prefix(80)
    while preview.utf8.count > byteLimit { preview.removeLast() }
    return preview.isEmpty && !sourceBytes.isEmpty ? "…" : String(preview)
  }
  var payloadBytes: Int { sourceBytes.count + resultBytes.count }
  private let sourceStandard: String
  private let targetStandard: String
  private let phrasePreference: String

  init(_ snapshot: ConversionDiffSnapshot<ConversionConfiguration>, date: Date) {
    id = snapshot.id
    self.date = date
    sourceBytes = Data(snapshot.source.utf8)
    resultBytes = Data(snapshot.result.utf8)
    sourceStandard = snapshot.configuration.source.rawValue
    targetStandard = snapshot.configuration.target.rawValue
    phrasePreference = snapshot.configuration.phrases.rawValue
  }

  var configuration: ConversionConfiguration? {
    guard let from = ConversionConfiguration.Standard(rawValue: sourceStandard),
          let to = ConversionConfiguration.Standard(rawValue: targetStandard),
          let phrases = ConversionConfiguration.Region(rawValue: phrasePreference),
          ConversionConfiguration.accepts(source: from, target: to) else { return nil }
    return ConversionConfiguration(source: from, target: to, phrases: phrases)
  }
}

/// The folder is private to this application, never shared with extensions. Opting
/// in creates it. One atomic file keeps eviction and insertion together.
struct HistoryArchive: Sendable {
  static let lifetime: TimeInterval = 7 * 24 * 60 * 60
  static let byteLimit = 10 * 1024 * 1024
  let directory: URL
  private var file: URL { directory.appendingPathComponent("history-v1.plist") }

  private var optInFile: URL { directory.appendingPathComponent("record-on-this-device") }
  var recordingEnabled: Bool { FileManager.default.fileExists(atPath: optInFile.path) }

  func saveOptIn(_ enabled: Bool) throws {
    if enabled {
      try prepareDirectory()
      try Data().write(to: optInFile, options: .atomic)
    } else {
      try removeIfPresent(optInFile)
    }
  }

  private func prepareDirectory() throws {
    var folder = directory
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try folder.setResourceValues(values)
  }

  enum Change: Sendable {
    case refresh, append(ConversionDiffSnapshot<ConversionConfiguration>, Date), remove(UUID), clear
  }
  struct State {
    let entries: [HistoryEntry]
    let skipped: Bool
  }

  func update(_ change: Change, now: Date) throws -> State {
    if case .clear = change {
      try removeIfPresent(file)
      return State(entries: [], skipped: false)
    }
    let previous: [HistoryEntry]
    do {
      previous = try PropertyListDecoder().decode([HistoryEntry].self, from: Data(contentsOf: file))
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      previous = []
    }
    var entries = previous.filter { $0.date.addingTimeInterval(Self.lifetime) > now }
    var changed = entries.count != previous.count
    var skipped = false
    var encoded: Data?
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    switch change {
    case .append(let snapshot, let date):
      if date.addingTimeInterval(Self.lifetime) > now {
        if snapshot.source.utf8.count + snapshot.result.utf8.count > Self.byteLimit {
          skipped = true
        } else {
          let entry = HistoryEntry(snapshot, date: date)
          var candidates = [entry] + entries.prefix(19)
          var bytes = candidates.reduce(0) { $0 + $1.payloadBytes }
          while bytes > Self.byteLimit { bytes -= candidates.removeLast().payloadBytes }
          while !candidates.isEmpty {
            let data = try encoder.encode(candidates)
            if data.count <= Self.byteLimit {
              entries = candidates
              encoded = data
              changed = true
              break
            }
            candidates.removeLast()
          }
          skipped = candidates.isEmpty
        }
      }
    case .remove(let id):
      let count = entries.count
      entries.removeAll { $0.id == id }
      changed = changed || entries.count != count
    case .refresh, .clear: break
    }
    if changed {
      if entries.isEmpty {
        try removeIfPresent(file)
      } else {
        try prepareDirectory()
        let data = try encoded ?? encoder.encode(entries)
        #if os(iOS)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: file, options: .atomic)
        #endif
      }
    }
    return State(entries: entries, skipped: skipped)
  }

  private func removeIfPresent(_ file: URL) throws {
    do { try FileManager.default.removeItem(at: file) }
    catch let error as CocoaError where error.code == .fileNoSuchFile { }
  }
}

@MainActor
final class ConversionHistory: ObservableObject {
  static let shared = ConversionHistory(
    directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent(Bundle.main.bundleIdentifier ?? "OpenCCman").appendingPathComponent("ConversionHistory"))
  private let archive: HistoryArchive
  private let queue: DispatchQueue
  private var stateRevision = 0
  private var pendingOptIn: Bool?
  private var expiry: Task<Void, Never>?
  @Published private(set) var enabled: Bool
  @Published private(set) var entries: [HistoryEntry] = []
  @Published private(set) var unavailable = false
  private(set) var consent: UUID?

  init(directory: URL, queue: DispatchQueue = DispatchQueue(label: "OpenCCman.conversion-history", qos: .utility)) {
    self.queue = queue
    archive = HistoryArchive(directory: directory)
    enabled = archive.recordingEnabled
    consent = enabled ? UUID() : nil
  }

  func setEnabled(_ on: Bool) {
    guard enabled != on else { return }
    stateRevision += 1
    do { try archive.saveOptIn(on) }
    catch { pendingOptIn = on; unavailable = true; return }
    pendingOptIn = nil
    consent = on ? UUID() : nil
    enabled = on
    refresh()
  }

  func record(_ snapshot: ConversionDiffSnapshot<ConversionConfiguration>, consent original: UUID?,
              notice: @escaping (String) -> Void) {
    guard let original, original == consent else { return }
    submit(.append(snapshot, Date()), notice: notice)
  }

  /// Only an explicit retry repeats a failed consent choice. Automatic refreshes
  /// may reload entries, but must neither change the choice nor hide its error.
  func retry() {
    if let pendingOptIn { setEnabled(pendingOptIn) }
    else { refresh() }
  }

  func refresh() { submit(.refresh) }
  func remove(_ id: UUID) { submit(.remove(id)) }
  func clear() { submit(.clear) }

  private func submit(_ change: HistoryArchive.Change, notice: ((String) -> Void)? = nil) {
    let revision = stateRevision
    queue.async { [archive] in
      let result = Result { try archive.update(change, now: Date()) }
      DispatchQueue.main.async {
        self.expiry?.cancel()
        switch result {
        case .success(let state):
          self.entries = state.entries
          // Keep newer consent-write errors, but still publish accepted archive
          // changes, notices and expiry scheduling from this completion.
          if revision == self.stateRevision { self.unavailable = self.pendingOptIn != nil }
          if state.skipped { notice?("history_oversize") }
          if let oldest = state.entries.map(\.date).min() {
            let delay = min(HistoryArchive.lifetime, max(0, oldest.addingTimeInterval(HistoryArchive.lifetime).timeIntervalSinceNow))
            self.expiry = Task { [weak self] in
              try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
              guard !Task.isCancelled else { return }
              self?.refresh()
            }
          }
        case .failure:
          self.entries = []
          self.unavailable = true
          notice?("history_unavailable")
        }
      }
    }
  }
}
