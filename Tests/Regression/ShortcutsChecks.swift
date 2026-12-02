import AppKit
import Combine
import Foundation

@available(macOS 13.0, *)
enum ShortcutsChecks {
  static func run() async throws {
    let homepageUsesBefore = coreQuotaCount
    precondition(homepageUsesBefore == FreeFeature.maxTestNumber,
                 "Exercise Shortcuts with the free homepage quota already exhausted")
    try await checkRequestIsolation()
    let unchanged = "👩🏽‍💻 e\u{301}/é\0\r\n\rX\n\u{2028}\u{2029}\u{FEFF}"
    let fixtures = [
      unchanged,
      "",
      "鼠标\r\n\r\n台湾",
      "👨‍👩‍👧‍👦 e\u{301} \0头发\0干杯\n",
    ]
    let editorPresets: [ShortcutConversionPreset: ConversionConfiguration.Preset] = [
      .simplified: .simplified, .traditional: .traditional, .taiwan: .taiwan, .hongKong: .hongKong,
    ]
    precondition(Set(editorPresets.keys) == Set(ShortcutConversionPreset.allCases))
    for (preset, editorPreset) in editorPresets {
      for text in fixtures {
        let intent = ConvertChineseTextIntent()
        intent.text = text
        intent.preset = preset
        let result = try await intent.perform()
        let expected = try await ChineseConversionService.shared.convert(
          text, configuration: editorPreset.configuration.official)
        precondition(result.value?.utf8.elementsEqual(expected.utf8) == true,
                     "Shortcuts must return the same complete text as the matching app preset")
        if text == unchanged {
          precondition(result.value?.utf8.elementsEqual(unchanged.utf8) == true,
                       "Every preset must preserve the bytes of the non-Chinese sample")
        }
      }
    }

    // A real Swift String retains its leading U+FEFF; compare against a literal
    // oracle, independently of the editor converter and the system file chain.
    let leadingBOM = ConvertChineseTextIntent()
    leadingBOM.text = "\u{FEFF}Q26 头发\r\n鼠标\r里面\ne\u{301} 👩🏽‍💻\0干杯\u{2028}软件\u{2029}二极管\t  \n"
    leadingBOM.preset = .traditional
    let mixedExpected = "\u{FEFF}Q26 頭髮\r\n鼠標\r裏面\ne\u{301} 👩🏽‍💻\0乾杯\u{2028}軟件\u{2029}二極管\t  \n"
    precondition(leadingBOM.text.utf8.count == 80 && mixedExpected.utf8.count == 80)
    let mixedResult = try await leadingBOM.perform()
    precondition(mixedResult.value?.utf8.elementsEqual(mixedExpected.utf8) == true,
                 "Direct perform must preserve leading U+FEFF, NUL, separators and trailing whitespace")

    let boundaryPrefix = String(repeating: "a", count: TextFileService.maximumBytes - "头发".utf8.count)
    let boundary = ConvertChineseTextIntent()
    boundary.text = boundaryPrefix + "头发"
    boundary.preset = .traditional
    precondition(boundary.text.utf8.count == TextFileService.maximumBytes)
    let boundaryResult = try await boundary.perform()
    precondition(boundaryResult.value?.utf8.elementsEqual((boundaryPrefix + "頭髮").utf8) == true,
                 "Exactly 10 MiB of UTF-8 text must be accepted and converted completely")

    let oversized = ConvertChineseTextIntent()
    oversized.text = String(repeating: "a", count: TextFileService.maximumBytes - 2) + "中"
    oversized.preset = .traditional
    precondition(oversized.text.count < TextFileService.maximumBytes &&
                 oversized.text.utf8.count == TextFileService.maximumBytes + 1,
                 "Capacity must be measured in UTF-8 bytes rather than characters")
    do {
      _ = try await oversized.perform()
      preconditionFailure("Shortcuts must reject text beyond the declared capacity")
    } catch ShortcutConversionError.textTooLarge {
      // The action returns a specific, localized error to Shortcuts.
    }

    // Cancel inside the child before entering perform(), independently of scheduling.
    let cancelled = Task {
      let intent = ConvertChineseTextIntent()
      intent.text = "头发"
      intent.preset = .traditional
      withUnsafeCurrentTask { $0?.cancel() }
      _ = try await intent.perform()
    }
    do {
      try await cancelled.value
      preconditionFailure("An already-cancelled action must not return a result")
    } catch is CancellationError {}

    let next = ConvertChineseTextIntent()
    next.text = "软件"
    next.preset = .taiwan
    let nextResult = try await next.perform()
    precondition(nextResult.value?.utf8.elementsEqual("軟體".utf8) == true,
                 "The next action must convert its own input with its own preset")
    precondition(coreQuotaCount == homepageUsesBefore,
                 "Shortcuts must remain free without charging the homepage quota")
    print("PASS: free Shortcuts action runs at the exhausted homepage quota, matches four presets, preserves UTF-8 bytes, accepts exactly 10 MiB, rejects oversized input and handles a new request after cancellation")
  }

  @MainActor private static func drainIntentNotifications() async {
    await withCheckedContinuation { continuation in
      DispatchQueue.main.async { continuation.resume() }
    }
  }

  @MainActor private static func checkRequestIsolation() async throws {
    _ = NSApplication.shared
    let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    defer { window.close() }
    let model = HomeViewModel()
    model.window = window
    // Positive control: the hidden, explicitly targeted model must accept routing.
    NotificationCenter.default.post(name: .textServiceDidReceiveText, object: window,
                                    userInfo: ["originalText": "notification positive control"])
    await drainIntentNotifications()
    precondition(model.inputText == "notification positive control")
    let originalPro = UserDefaults.standard.object(forKey: UserDefaultsKeys.isPro.rawValue)
    UserDefaults.standard.set(true, forKey: UserDefaultsKeys.isPro.rawValue)
    model.replaceSource("Workspace 原稿\0\r\n", sourceFilename: "isolation.txt")
    model.conversion = .Preset.traditional.configuration
    model.translate()
    if model.isLoading {
      await withCheckedContinuation { continuation in
        var observation: AnyCancellable?
        observation = model.$isLoading.filter { !$0 }.first().sink { _ in
          continuation.resume()
          observation?.cancel()
          observation = nil
        }
      }
    }
    if let originalPro {
      UserDefaults.standard.set(originalPro, forKey: UserDefaultsKeys.isPro.rawValue)
    } else {
      UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.isPro.rawValue)
    }
    precondition(!UserDefaults.standard.bool(forKey: UserDefaultsKeys.isPro.rawValue))
    precondition(!model.resultText.isEmpty && model.exportSnapshot != nil)
    let source = model.inputText, result = model.resultText
    let export = model.exportSnapshot, configuration = model.conversion
    let filename = model.sourceFilename, revision = model.sourceRevision
    let quota = coreQuotaCount
    precondition(quota == FreeFeature.maxTestNumber)
    let notifications = IntentNotificationCount()
    let names: [Notification.Name] = [.textConversionServiceDidReceiveText,
      .globalShortcutDidConvertText, .textServiceDidReceiveText, .convertTextFromMenu]
    let observations = names.map { name in
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in
        notifications.increment()
      }
    }
    defer { for observation in observations { NotificationCenter.default.removeObserver(observation) } }
    // Missing payloads cannot alter the workspace; prove every observer is live.
    for name in names { NotificationCenter.default.post(name: name, object: NSObject()) }
    await drainIntentNotifications()
    precondition(notifications.take() == names.count)
    func checkWorkspace() async {
      await drainIntentNotifications()
      precondition(notifications.take() == 0, "Intent requests must not publish workspace routing notifications")
      precondition(model.inputText.utf8.elementsEqual(source.utf8) &&
                   model.resultText.utf8.elementsEqual(result.utf8) &&
                   model.exportSnapshot == export && model.conversion == configuration &&
                   model.sourceFilename == filename && model.sourceRevision == revision &&
                   !model.isLoading && !model.showingProAlert && model.error == nil &&
                   coreQuotaCount == quota,
                   "Independent Intent requests cannot change a live workspace or exhausted quota")
    }

    // Each task owns its Intent and literal oracle. All five reach the gate
    // before any perform() starts; only the fifth is cancelled at that point.
    let cases: [(ShortcutConversionPreset, String, String)] = [
      (.simplified, "S 頭髮\0\r\n", "S 头发\0\r\n"),
      (.traditional, "T 头发干杯 e\u{301}\n", "T 頭髮乾杯 e\u{301}\n"),
      (.taiwan, "W 软件鼠标 👩🏽‍💻", "W 軟體滑鼠 👩🏽‍💻"),
      (.hongKong, "H 软件鼠标\r", "H 軟件鼠標\r"),
      (.taiwan, "CANCEL 软件", "CANCEL 軟體"),
    ]
    let gate = IntentRequestGate(total: cases.count)
    let tasks = cases.map { preset, input, expected in
      Task {
        let intent = ConvertChineseTextIntent()
        intent.text = input
        intent.preset = preset
        await gate.arriveAndWait()
        let output = try await intent.perform()
        precondition(output.value?.utf8.elementsEqual(expected.utf8) == true,
                     "Each request must return only its own independently expected UTF-8 bytes")
      }
    }
    await gate.waitForAll()
    tasks[4].cancel()
    await gate.release()
    for (index, task) in tasks.enumerated() {
      do {
        try await task.value
        precondition(index != 4, "The request cancelled before perform must not return a value")
      } catch is CancellationError {
        precondition(index == 4, "Cancelling one request cannot cancel its peers")
      }
      await checkWorkspace()
    }
    let next = ConvertChineseTextIntent()
    next.text = "NEXT 鼠标"
    next.preset = .taiwan
    let output = try await next.perform()
    precondition(output.value?.utf8.elementsEqual("NEXT 滑鼠".utf8) == true)
    await checkWorkspace()
    print("PASS: five independently gated Intent requests, four literal preset oracles, one pre-perform cancellation, next-request isolation and no workspace notifications and unchanged bound workspace/export/exhausted quota")
  }

}


/// Test-only rendezvous; it never controls the production conversion service.
private actor IntentRequestGate {
  let total: Int
  private var waiters: [CheckedContinuation<Void, Never>] = []
  private var allArrived: CheckedContinuation<Void, Never>?
  init(total: Int) { self.total = total }
  func arriveAndWait() async {
    await withCheckedContinuation { continuation in
      waiters.append(continuation)
      if waiters.count == total { allArrived?.resume(); allArrived = nil }
    }
  }
  func waitForAll() async {
    if waiters.count == total { return }
    await withCheckedContinuation { allArrived = $0 }
  }
  func release() {
    precondition(waiters.count == total)
    let pending = waiters
    waiters.removeAll()
    for waiter in pending { waiter.resume() }
  }
}

private final class IntentNotificationCount: @unchecked Sendable {
  private let lock = NSLock()
  private var count = 0
  func increment() { lock.lock(); defer { lock.unlock() }; count += 1 }
  func take() -> Int {
    lock.lock(); defer { lock.unlock() }
    let value = count
    count = 0
    return value
  }
}
