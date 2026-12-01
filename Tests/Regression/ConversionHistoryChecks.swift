import Foundation

@MainActor
enum ConversionHistoryChecks {
  static func run() async throws {
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: temp) }
    let store = HistoryArchive(directory: temp.appendingPathComponent("archive"))
    let config = ConversionConfiguration(source: .openCC, target: .simplified, phrases: .taiwan)
    func snapshot(_ source: String, _ result: String) -> ConversionDiffSnapshot<ConversionConfiguration> {
      ConversionDiffSnapshot(source: source, result: result, configuration: config)
    }
    let developer = "👩🏽‍💻"
    let family = "👨‍👩‍👧‍👦"
    let emojiPrefix = String(repeating: developer, count: 21)
    let combiningPrefix = emojiPrefix + "12345678"
    let excerpts = [
      (String(repeating: developer, count: 60), emojiPrefix),
      (String(repeating: family, count: 60), String(repeating: family, count: 12)),
      (combiningPrefix + "e\u{301}后文", combiningPrefix),
      (combiningPrefix + "\r\n后文", combiningPrefix),
      (emojiPrefix + "12345🇹🇼后文", emojiPrefix + "12345"),
      (emojiPrefix + "123456789继续", emojiPrefix + "123456789"),
      (String(repeating: "繁", count: 81), String(repeating: "繁", count: 80)),
      ("原文含�与e\u{301}", "原文含�与e\u{301}"),
      ("e" + String(repeating: "\u{301}", count: 1000), "…"),
      ("", "")
    ]
    for (source, expected) in excerpts {
      let entry = HistoryEntry(snapshot(source, source), date: Date())
      let data = try PropertyListEncoder().encode(entry)
      let restored = try PropertyListDecoder().decode(HistoryEntry.self, from: data)
      precondition(restored.excerpt.utf8.elementsEqual(expected.utf8), "History excerpt split a character")
      precondition(restored.source.utf8.elementsEqual(source.utf8))
      precondition(restored.result.utf8.elementsEqual(source.utf8))
    }
    let now = Date()
    let empty = try store.update(.refresh, now: now)
    precondition(empty.entries.isEmpty && !FileManager.default.fileExists(atPath: temp.path))
    for n in 0..<21 {
      _ = try store.update(.append(snapshot("e\u{301}\r\n\0\(n)", "é\r\n\0\(n)"), now), now: now)
    }
    let latest = try store.update(.refresh, now: now).entries
    precondition(latest.count == 20 && latest.last?.source.hasSuffix("1") == true)
    precondition(latest[0].source.utf8.elementsEqual("e\u{301}\r\n\020".utf8))
    precondition(latest[0].result.utf8.elementsEqual("é\r\n\020".utf8))
    precondition(latest[0].configuration == config)
    let backup = try store.directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
    precondition(backup.isExcludedFromBackup == true)
    let huge = String(repeating: "x", count: HistoryArchive.byteLimit)
    for text in [huge, huge + "x"] {
      let attempt = try store.update(.append(snapshot(text, ""), now), now: now)
      precondition(attempt.skipped && attempt.entries.map(\.id) == latest.map(\.id))
    }
    let half = String(huge.prefix(HistoryArchive.byteLimit / 2))
    _ = try store.update(.append(snapshot(half, "a"), now), now: now)
    let bounded = try store.update(.append(snapshot(half, "b"), now), now: now)
    precondition(bounded.entries.count == 1 && bounded.entries[0].result == "b")
    let beforeExpiry = try store.update(.refresh, now: now.addingTimeInterval(HistoryArchive.lifetime - 1))
    precondition(beforeExpiry.entries.count == 1)
    let expired = try store.update(.refresh, now: now.addingTimeInterval(HistoryArchive.lifetime))
    precondition(expired.entries.isEmpty)
    let emptyFiles = try FileManager.default.contentsOfDirectory(atPath: store.directory.path)
    precondition(emptyFiles.isEmpty)

    let folder = temp.appendingPathComponent("windows")
    let history = ConversionHistory(directory: folder)
    let first = HomeViewModel(history: history)
    let second = HomeViewModel(history: history)
    let quota = coreQuotaCount
    guard !history.enabled && history.consent == nil else { preconditionFailure("Default must be off") }
    // These checks run after the homepage limit tests. Use isolated Pro eligibility for conversions.
    let proKey = UserDefaultsKeys.isPro.rawValue
    let old = UserDefaults.standard.object(forKey: proKey)
    UserDefaults.standard.set(true, forKey: proKey)
    defer { UserDefaults.standard.set(old, forKey: proKey) }
    first.inputText = "默认关闭"
    first.translate()
    try await until { !first.isLoading }
    precondition(!FileManager.default.fileExists(atPath: folder.path))
    history.setEnabled(true)
    let obsoleteConsent = history.consent
    history.setEnabled(false)
    history.setEnabled(true)
    history.record(snapshot("stale", "stale"), consent: obsoleteConsent) { _ in preconditionFailure() }
    first.inputText = "鼠标"
    first.conversion = .init(official: .s2twp)!
    second.inputText = "头发"
    second.conversion = .init(official: .s2t)!
    first.translate()
    second.translate()
    try await until { history.entries.count == 2 && !second.isLoading && !first.isLoading }
    let entry = history.entries.first { $0.source == "鼠标" }!
    precondition(entry.result == "滑鼠")
    history.setEnabled(false)
    let reopened = ConversionHistory(directory: folder)
    precondition(!reopened.enabled)
    reopened.refresh()
    try await until { reopened.entries.count == 2 }
    second.restoreHistory(source: entry.source, result: entry.result, configuration: entry.configuration!)
    precondition(second.inputText == entry.source && second.resultText == entry.result)
    precondition(second.exportSnapshot?.text == entry.result && second.diffSnapshot?.configuration == entry.configuration)
    precondition(coreQuotaCount == quota)
    history.remove(entry.id)
    try await until { history.entries.count == 1 }
    history.clear()
    try await until { history.entries.isEmpty }
    reopened.refresh()
    try await until { reopened.entries.isEmpty }
    print("PASS: opt-in local history, successful workspace snapshots across windows, consent invalidation, byte-exact restore, count/bytes/expiry, backup exclusion, delete and clear")
  }

  private static func until(_ predicate: () -> Bool) async throws {
    for _ in 0..<500 {
      if predicate() { return }
      try await Task.sleep(nanoseconds: 10_000_000)
    }
    preconditionFailure("Timed out waiting for conversion history")
  }
}
