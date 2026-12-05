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
    try await checkToggleRetry(in: temp.appendingPathComponent("toggle-retry"), oversized: huge)
    print("PASS: opt-in local history, successful workspace snapshots across windows, consent invalidation, byte-exact restore, count/bytes/expiry, backup exclusion, delete and clear")
  }

  private static func checkToggleRetry(in folder: URL, oversized: String) async throws {
    let manager = FileManager.default
    let queue = DispatchQueue(label: "HistoryRetryChecks")
    let history = ConversionHistory(directory: folder, queue: queue)
    let first = HomeViewModel(history: history), second = HomeViewModel(history: history)
    history.setEnabled(true)
    first.inputText = "第一窗 鼠标"
    second.inputText = "第二窗 头发"
    first.translate(); second.translate()
    try await until { history.entries.count == 2 && !first.isLoading && !second.isLoading }
    var ids = history.entries.map(\.id)
    let originalConsent = history.consent
    let sourceA = first.inputText, resultA = first.resultText, exportA = first.exportSnapshot
    let sourceB = second.inputText, resultB = second.resultText, exportB = second.exportSnapshot
    let file = folder.appendingPathComponent("history-v1.plist")
    let marker = folder.appendingPathComponent("record-on-this-device")
    var originalBytes = try Data(contentsOf: file)
    func unchangedWorkspaces() {
      precondition(first.inputText.utf8.elementsEqual(sourceA.utf8) && first.resultText.utf8.elementsEqual(resultA.utf8) && first.exportSnapshot == exportA)
      precondition(second.inputText.utf8.elementsEqual(sourceB.utf8) && second.resultText.utf8.elementsEqual(resultB.utf8) && second.exportSnapshot == exportB)
    }

    // Hold an older real refresh until a later synchronous opt-out has failed.
    queue.suspend()
    var suspended = true
    defer { if suspended { queue.resume() } }
    let accepted = ConversionDiffSnapshot(source: "accepted before opt-out", result: "saved", configuration: first.conversion)
    let over = ConversionDiffSnapshot(source: oversized, result: "x", configuration: first.conversion)
    var oversizeNotices = 0
    history.record(accepted, consent: originalConsent) { _ in preconditionFailure("Small accepted entry must save") }
    history.record(over, consent: originalConsent) { key in
      precondition(key == "history_oversize")
      oversizeNotices += 1
    }
    history.refresh()
    // A file in place of the directory reliably produces ENOTDIR, even for a
    // privileged CI user. Keep the actual archive intact beside the obstruction.
    let held = folder.appendingPathExtension("held")
    try manager.moveItem(at: folder, to: held)
    try Data("not a directory".utf8).write(to: folder)
    history.setEnabled(false)
    precondition(history.enabled && history.consent == originalConsent && history.unavailable,
                 "A failed opt-out must not claim it changed persisted consent")
    precondition(history.entries.map(\.id) == ids)
    unchangedWorkspaces()
    try manager.removeItem(at: folder)
    try manager.moveItem(at: held, to: folder)
    queue.resume()
    suspended = false
    // The queue's completion posts its main-queue callback before this barrier.
    await withCheckedContinuation { continuation in
      queue.async { DispatchQueue.main.async { continuation.resume() } }
    }
    precondition(history.enabled && history.consent == originalConsent && history.unavailable,
                 "An older successful refresh cannot clear a newer opt-out write error")
    unchangedWorkspaces()
    ids = [accepted.id] + ids
    precondition(history.entries.map(\.id) == ids && oversizeNotices == 1,
                 "Protecting the newer error cannot swallow an accepted append or oversize notice")
    originalBytes = try Data(contentsOf: file)
    history.retry()
    precondition(!history.enabled && history.consent == nil && !manager.fileExists(atPath: marker.path))
    try FileHandle.standardError.write(contentsOf: Data("CHECK: successful history opt-out must refresh the prior storage error\n".utf8))
    try await until { !history.unavailable }
    precondition(history.entries.map(\.id) == ids)
    let retryBytes = try Data(contentsOf: file)
    precondition(retryBytes == originalBytes)
    unchangedWorkspaces()
    let rejected = ConversionDiffSnapshot(source: "stale consent", result: "must not save", configuration: first.conversion)
    history.record(rejected, consent: originalConsent) { _ in preconditionFailure("Revoked consent must not enqueue history") }

    // A failed enable must remain off through automatic foreground refresh.
    try manager.moveItem(at: folder, to: held)
    try Data("not a directory".utf8).write(to: folder)
    history.setEnabled(true)
    precondition(!history.enabled && history.consent == nil && history.unavailable)
    try manager.removeItem(at: folder)
    try manager.moveItem(at: held, to: folder)
    history.refresh()
    await withCheckedContinuation { continuation in
      queue.async { DispatchQueue.main.async { continuation.resume() } }
    }
    precondition(!history.enabled && history.consent == nil && history.unavailable,
                 "Automatic refresh cannot enable recording or hide a failed opt-in")
    history.retry()
    try await until { history.enabled && !history.unavailable }
    history.setEnabled(false)
    try await until { !history.enabled && !history.unavailable }
    unchangedWorkspaces()

    // The opt-in marker can succeed while the separate archive remains invalid.
    let corrupt = Data("not a property list".utf8)
    try corrupt.write(to: file, options: .atomic)
    history.setEnabled(true)
    precondition(history.enabled && history.consent != nil && manager.fileExists(atPath: marker.path))
    try await until { history.unavailable && history.entries.isEmpty }
    let unreadableBytes = try Data(contentsOf: file)
    precondition(unreadableBytes == corrupt)
    unchangedWorkspaces()
    history.setEnabled(false)
    precondition(!history.enabled && history.consent == nil && !manager.fileExists(atPath: marker.path))
    // A successful flag write must not clear a real archive read error.
    history.retry()
    try await until { history.unavailable && history.entries.isEmpty }
    let stillUnreadableBytes = try Data(contentsOf: file)
    precondition(stillUnreadableBytes == corrupt)
    try originalBytes.write(to: file, options: .atomic)
    history.retry()
    try await until { !history.unavailable && history.entries.map(\.id) == ids }
    unchangedWorkspaces()

    // A genuine subsequent workspace conversion stays usable with recording off.
    first.inputText = "关闭后 软件"
    first.translate()
    try await until { !first.isLoading }
    await withCheckedContinuation { continuation in
      queue.async { DispatchQueue.main.async { continuation.resume() } }
    }
    let reread = try HistoryArchive(directory: folder).update(.refresh, now: Date())
    let finalBytes = try Data(contentsOf: file)
    precondition(reread.entries.map(\.id) == ids && finalBytes == originalBytes)
    precondition(second.inputText.utf8.elementsEqual(sourceB.utf8) && second.resultText.utf8.elementsEqual(resultB.utf8) && second.exportSnapshot == exportB)
    print("PASS: failed history toggles, explicit retry versus automatic refresh/readback, corrupt archive remains unavailable, repair, revoked consent and two live workspace snapshots")
  }

  private static func until(_ predicate: () -> Bool) async throws {
    for _ in 0..<500 {
      if predicate() { return }
      try await Task.sleep(nanoseconds: 10_000_000)
    }
    preconditionFailure("Timed out waiting for conversion history")
  }
}
