import Combine
import Foundation
import OpenCC

@main enum CoreChecks {
  @MainActor static func main() async throws {
    defer {
      appDefaults.defaults.removePersistentDomain(forName: coreSuite)
      UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.lastVersionPromptedForReview.rawValue)
    }
    try await checkConfigurationPreview()
    try await checkStreamingPump()
    try await checkMobileFileJobs()
    try await checkMobileCoordinator()
    await checkWindowNotifications()
    let fixtures = [
      "", "\n\n前段\n\n后段\n\n", "\r\n鼠标\r\n\r\n台湾\r\n",
      "前段\n\n" + String(repeating: "汉", count: 4001),
      String(repeating: "a", count: 3999) + "鼠标",
      "\n\n" + String(repeating: "甲\n\n", count: 1500) + "\n\n",
      "👨‍👩‍👧‍👦🇹🇼e\u{301} 简体中文\t鼠标\u{2028}台湾",
      "\0鼠标\0\0汉字\0 😀 e\u{301}\r\n",
      "\0\0\0", "前段\0" + String(repeating: "汉", count: 4001) + "\0后段",
      String(repeating: "鼠标里面的硅二极管坏了，导致光标分辨率降低。\n\n", count: 5000)
    ]
    // Every configuration the source × target settings offer (#305).
    let allConfigurations: [ChineseConverter.Configuration] = [
      .s2t, .t2s, .s2tw, .s2twp, .s2hk, .s2hkp, .tw2s, .tw2sp, .hk2s, .hk2sp, .t2tw, .t2hk, .tw2t, .hk2t
    ]
    for configuration in allConfigurations {
      let converter = try ChineseConversionService.converter(configuration)
      let reusedConverter = try ChineseConversionService.converter(configuration)
      precondition(converter === reusedConverter, "Reuse the compiled converter")
      for fixture in fixtures {
        let result = try await ChineseConversionService.shared.convert(fixture, configuration: configuration)
        precondition(result == converter.convert(fixture), "Full-text conversion must preserve OpenCC semantics")
      }
      let input = "\0鼠标\0\0汉字\0 😀 e\u{301}\r\n"
      // The input is Simplified, so only conversions from Simplified change it.
      let expected: String
      switch configuration {
      case .s2t, .s2tw, .s2hk: expected = "\0鼠標\0\0漢字\0 😀 e\u{301}\r\n"
      case .s2twp, .s2hkp: expected = "\0滑鼠\0\0漢字\0 😀 e\u{301}\r\n"
      default: expected = input
      }
      // Also exercise an input decoded by Foundation, rather than a Swift literal.
      let cocoaInput = NSString(data: Data(input.utf8), encoding: String.Encoding.utf8.rawValue)! as String
      let synchronous = try ChineseConversionService.convertSynchronously(cocoaInput, configuration: configuration)
      let asynchronous = try await ChineseConversionService.shared.convert(input, configuration: configuration)
      precondition(Data(synchronous.utf8) == Data(expected.utf8), "Every NUL and suffix must survive the byte-length bridge")
      precondition(Data(asynchronous.utf8) == Data(expected.utf8), "Background conversion shares the NUL contract")
    }
    let phrase = try await ChineseConversionService.shared.convert(fixtures[4], configuration: .s2twp)
    precondition(phrase == String(repeating: "a", count: 3999) + "滑鼠", "Do not split a phrase at the old 4000-character boundary")
    let formatting = "\n\nASCII\n\n\n\r\n" + String(repeating: "x", count: 8001) + "\n\n"
    let unchanged = try await ChineseConversionService.shared.convert(formatting, configuration: .s2t)
    precondition(unchanged == formatting, "No insertion, deletion or reordering of separators")
    let nullDelimited = "\0鼠标\0\0汉字\0"
    let nullConverted = try await ChineseConversionService.shared.convert(nullDelimited, configuration: .s2twp)
    precondition(nullConverted == "\0滑鼠\0\0漢字\0", "The byte-length bridge must not truncate text at U+0000")
    let synchronousNullConverted = try ChineseConversionService.convertSynchronously(nullDelimited, configuration: .s2twp)
    precondition(synchronousNullConverted == nullConverted)
    print("PASS: \(allConfigurations.count) configurations × \(fixtures.count) fixtures; fixed NUL contracts, phrase boundaries, whitespace, Unicode and converter reuse")

    let diffConfiguration = ChineseConverter.Configuration.s2twp
    let diffSample = "鼠标里面的硅二极管坏了，导致光标分辨率降低。"
    let diffResult = try await ChineseConversionService.shared.convert(diffSample, configuration: diffConfiguration)
    precondition(diffResult.utf8.elementsEqual("滑鼠裡面的矽二極體壞了，導致游標解析度降低。".utf8))
    for separator in ["", "\r\n", "\r", "\u{2028}", "\u{2029}", "\0", "\u{FEFF}"] {
      let source = separator + diffSample + separator
      let result = try await ChineseConversionService.shared.convert(source, configuration: diffConfiguration)
      precondition(result.utf8.elementsEqual((separator + diffResult + separator).utf8))
      guard case let .computed(hunks) = ConversionDiff.compute(
        source: source, result: result, limits: .init(characters: 1000, cells: 100_000, hunks: 100)) else {
        fatalError("Real OpenCC sample must have a complete diff")
      }
      let a = Array(source), b = Array(result)
      var restored = "", cursor = 0
      for h in hunks {
        restored += String(a[cursor..<h.source.lowerBound]) + String(b[h.result])
        cursor = h.source.upperBound
      }
      restored += String(a[cursor...])
      precondition(restored.utf8.elementsEqual(result.utf8))
    }
    print("PASS: live pinned OpenCC diff oracle, separator preservation and byte-exact hunk reconstruction")

    weak var releasedModel: HomeViewModel?
    autoreleasepool {
      let model = HomeViewModel()
      releasedModel = model
    }
    precondition(releasedModel == nil, "Combine subscriptions must not retain the view model")

    let exampleModel = HomeViewModel()
    precondition(exampleModel.inputText.isEmpty && exampleModel.resultText.isEmpty && exampleModel.exportSnapshot == nil)
    precondition(exampleModel.canFillExample && coreQuotaCount == 0)
    exampleModel.fillExampleIfEmpty()
    precondition(exampleModel.inputText == HomeViewModel.exampleSourceText && coreQuotaCount == 0,
                 "Trying the example only fills the source and does not reserve quota")
    exampleModel.inputText = "My own draft"
    exampleModel.fillExampleIfEmpty()
    precondition(exampleModel.inputText == "My own draft", "The example cannot overwrite a draft")
    exampleModel.inputText = ""
    exampleModel.resultText = "Previous result"
    exampleModel.fillExampleIfEmpty()
    precondition(exampleModel.inputText.isEmpty && exampleModel.resultText == "Previous result",
                 "The example cannot discard a result")

    let clearModel = HomeViewModel()
    let otherWindow = HomeViewModel()
    otherWindow.inputText = "Another window's draft"
    precondition(!clearModel.canClearSource)
    clearModel.fillExampleIfEmpty()
    precondition(clearModel.canClearSource)
    clearModel.clearSource()
    precondition(clearModel.inputText.isEmpty && !clearModel.canClearSource && coreQuotaCount == 0,
                 "Clearing an example leaves an empty, uncharged draft")
    clearModel.replaceSource(String(repeating: "鼠标", count: 100_000), sourceFilename: "pending.txt")
    clearModel.translate()
    precondition(clearModel.isLoading)
    clearModel.clearSource()
    _ = try await ChineseConversionService.shared.convert("", configuration: .t2s)
    await Task.yield()
    precondition(clearModel.inputText.isEmpty && clearModel.resultText.isEmpty && clearModel.exportSnapshot == nil)
    precondition(clearModel.sourceFilename == nil && !clearModel.isLoading && coreQuotaCount == 0,
                 "Clearing a running conversion releases its reservation and ignores late output")
    precondition(otherWindow.inputText == "Another window's draft", "Clear must affect only its window")

    let pendingImport = FileManager.default.temporaryDirectory.appendingPathComponent("openccman-clear-\(UUID().uuidString).txt")
    try Data("Imported draft".utf8).write(to: pendingImport)
    defer { try? FileManager.default.removeItem(at: pendingImport) }
    clearModel.replaceSource("Draft before import", sourceFilename: "old.txt")
    clearModel.importFile(pendingImport)
    precondition(clearModel.isImporting)
    clearModel.clearSource()
    precondition(!clearModel.isImporting && clearModel.inputText.isEmpty && clearModel.sourceFilename == nil,
                 "Clear cancels an import and removes the previous filename")

    do {
      UserDefaults.standard.set(true, forKey: UserDefaultsKeys.isPro.rawValue)
      defer { UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.isPro.rawValue) }
      clearModel.replaceSource("鼠标", sourceFilename: "draft.txt")
      clearModel.translate()
      await waitUntilIdle(clearModel)
      precondition(clearModel.exportSnapshot?.filename == "draft-converted.txt")
      clearModel.clearSource()
      precondition(clearModel.inputText.isEmpty && clearModel.resultText.isEmpty && clearModel.sourceFilename == nil)
      precondition(clearModel.exportSnapshot == nil && clearModel.resultConfiguration == nil,
                   "Clear removes result provenance and the exportable snapshot")
      precondition(coreQuotaCount == 0, "Clearing and Pro conversion do not consume free quota")
    }

    let model = HomeViewModel()
    var nonemptyResults = 0
    let observation = model.$resultText.sink { if !$0.isEmpty { nonemptyResults += 1 } }
    model.inputText = fixtures[3]
    model.translate()
    model.translate()
    await waitUntilIdle(model)
    precondition(coreQuotaCount == 1, "Repeated taps must not overlap or consume two uses")
    precondition(nonemptyResults == 1, "Publish the final text once")
    precondition(model.resultText.hasPrefix("前段\n\n"), "Do not drop the paragraph preceding a long paragraph")
    precondition(model.localProgress == 1 && model.error == nil)
    observation.cancel()
    precondition(!model.resultConfigurationChanged)
    let resultBeforeSettings = model.resultText
    let configBeforeSettings = model.configuration
    model.applyPreset(.hongKong)
    precondition(model.resultConfigurationChanged)
    precondition(model.resultText == resultBeforeSettings && coreQuotaCount == 1,
                 "Changing settings retains prior result without charging")
    model.conversion = configBeforeSettings
    precondition(!model.resultConfigurationChanged)

    let previousExport = model.exportSnapshot
    precondition(previousExport != nil)
    model.translate()
    model.cancelConversion()
    precondition(model.exportSnapshot == previousExport, "Cancellation keeps the latest successful export")
    model.inputText = fixtures.last!
    model.translate()
    model.cancelConversion()
    model.inputText = "鼠标"
    model.conversion = ConversionConfiguration(source: .simplified, target: .taiwan, phrases: .taiwan)
    model.translate()
    await waitUntilIdle(model)
    precondition(model.resultText == "滑鼠", "Cancelled work must not overwrite its replacement")
    precondition(coreQuotaCount == 2, "Cancelled work must not consume quota")
    model.inputText = ""
    model.translate()
    precondition(!model.isLoading && coreQuotaCount == 2)
    model.inputText = "鼠标"
    model.conversion = ConversionConfiguration(official: .s2t)!
    let previewRows = try await ChineseConversionService.shared.preview(model.inputText)
    let choice = ConversionConfiguration(official: .s2twp)!
    model.conversion.applyPreview(choice)
    precondition(coreQuotaCount == 2 && model.resultText.isEmpty)
    model.translate()
    await waitUntilIdle(model)
    precondition(coreQuotaCount == 3 && model.resultText == "滑鼠")
    for _ in 3..<12 { TestNumbersPerDayManager.reserve()!.commit() }
    let exhaustedRows = try await ChineseConversionService.shared.preview(model.inputText)
    precondition(exhaustedRows.map(\.text) == previewRows.map(\.text))
    model.conversion.applyPreview(ConversionConfiguration(official: .s2t)!)
    precondition(coreQuotaCount == 12 && !model.showingProAlert && model.resultText == "滑鼠")
    model.inputText = "汉"
    model.translate()
    model.translate()
    precondition(model.showingProAlert && !model.isLoading, "A repeated limit action must not hide the alert")
    precondition(coreQuotaCount == 12)
    print("PASS: preview and configuration selection remain free at the daily limit; only an eligible workspace conversion consumes a use")
    print("PASS: model release, repeated taps, single publication, cancellation/replacement, empty input and quota guard")
    try await ConversionHistoryChecks.run()
    try await checkPresetsAndFiles()
    try await checkProviders()
    try await checkStreamingFiles()
    try await LargeFileCoordinatorChecks.run()
    try await BatchCoordinatorChecks.run()
    if #available(macOS 13.0, *) {
      try await ShortcutsChecks.run()
    }
    try await TextActionChecks.run()
    precondition(clearModel.inputText.isEmpty && clearModel.resultText.isEmpty && clearModel.exportSnapshot == nil,
                 "A cancelled import or conversion cannot republish after other checks complete")
    try await checkDiffLifecycle()
  }

  @MainActor private static func checkDiffLifecycle() async throws {
    UserDefaults.standard.set(true, forKey: UserDefaultsKeys.isPro.rawValue)
    defer { UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.isPro.rawValue) }
    let model = HomeViewModel()
    model.applyPreset(.taiwan)
    model.inputText = HomeViewModel.exampleSourceText
    model.translate()
    await waitUntilIdle(model)
    let snapshot = model.diffSnapshot!
    let exported = model.exportSnapshot
    let quota = coreQuotaCount
    precondition(!model.showsDifferences && model.diffDisplay == nil && !model.diffComputing,
                 "Successful conversion must not calculate differences by default")
    precondition(snapshot.source == HomeViewModel.exampleSourceText && snapshot.result == model.resultText)
    precondition(snapshot.configuration == model.configuration)
    model.showsDifferences = true
    await waitForDiff(model)
    precondition(model.diffDisplay?.id == snapshot.id && !(model.diffDisplay?.sourceRanges.isEmpty ?? true))
    precondition(model.currentDiffIndex == nil, "Showing decoration alone must not request a selection change")
    model.navigateDiff(by: 1)
    precondition(model.currentDiffIndex == 0 && model.diffNavigationID != nil)
    model.navigateDiff(by: -1)
    precondition(model.currentDiffIndex == model.diffDisplay!.sourceRanges.count - 1)
    precondition(model.exportSnapshot == exported && coreQuotaCount == quota,
                 "Showing and navigating differences cannot change export or consume quota")
    model.showsDifferences = false
    model.showsDifferences = true
    precondition(model.diffComputing)
    model.inputText = "互联网"
    precondition(model.diffSnapshot == nil && model.diffDisplay == nil && !model.diffComputing)
    model.translate()
    await waitUntilIdle(model)
    await waitForDiff(model)
    precondition(model.diffSnapshot?.id != snapshot.id && model.diffDisplay?.id == model.diffSnapshot?.id)
    precondition(model.diffSnapshot?.source == "互联网", "Old worker must not overwrite the replacement snapshot")
    let replacementExport = model.exportSnapshot
    model.conversion.phrases = .notConvert
    precondition(model.diffSnapshot == nil && model.diffDisplay == nil)
    precondition(model.exportSnapshot == replacementExport, "Configuration invalidation preserves export semantics")
    model.translate()
    await waitUntilIdle(model)
    await waitForDiff(model)
    model.replaceSource(model.inputText)
    precondition(model.diffSnapshot == nil, "Import/paste of identical text still invalidates provenance")
    model.inputText = "e\u{301}汉"
    model.translate()
    await waitUntilIdle(model)
    model.inputText = "é汉"
    precondition(model.diffSnapshot == nil && model.resultText.isEmpty, "Canonical equality cannot hide a byte change")
    model.inputText = "e\u{301}\u{323}汉"
    model.translate()
    await waitUntilIdle(model)
    model.inputText = "e\u{323}\u{301}汉"
    precondition(model.resultText.isEmpty, "Equal length and canonical equality cannot hide a byte change")
    model.translate()
    await waitUntilIdle(model)
    let unchangedResult = model.resultText
    model.inputText = String(decoding: Array(model.inputText.utf8), as: UTF8.self)
    precondition(!unchangedResult.isEmpty && model.resultText == unchangedResult,
                 "Writing identical bytes again is not an edit")
    #if os(macOS)
      // The Mac editor's writes (#352): an unreported edit is compared, so
      // identical bytes keep the result and the revision; a reported change is
      // applied without comparing, and both editors see a new revision.
      let sourceRevision = model.sourceEditorText.revision
      let resultRevision = model.resultEditorText.revision
      model.sourceEditorText.publish(String(decoding: Array(model.inputText.utf8), as: UTF8.self), changed: false)
      precondition(model.resultText == unchangedResult && model.sourceEditorText.revision == sourceRevision
                   && model.resultEditorText.revision == resultRevision, "An unreported identical edit is not a change")
      precondition(model.sourceEditorText.value.utf8.elementsEqual(model.inputText.utf8))
      model.sourceEditorText.publish("e\u{323}\u{301}字", changed: true)
      precondition(model.inputText == "e\u{323}\u{301}字" && model.resultText.isEmpty
                   && model.sourceEditorText.revision == sourceRevision + 1
                   && model.resultEditorText.revision == resultRevision + 1, "A reported change clears the result")
      model.sourceEditorText.publish("e\u{323}\u{301}汉", changed: false)
      precondition(model.inputText == "e\u{323}\u{301}汉" && model.sourceEditorText.revision == sourceRevision + 2,
                   "An unreported equal-length edit is still found by comparison")
      model.resultEditorText.publish("ignored", changed: true)
      precondition(model.resultText.isEmpty, "The read-only result pane has no writer")
    #endif
    model.inputText = String(repeating: "汉", count: 50_001)
    model.translate()
    await waitUntilIdle(model)
    await waitForDiff(model)
    precondition(model.diffTooLarge && model.diffDisplay == nil && model.exportSnapshot != nil)
    model.cancelConversion()
    precondition(model.diffSnapshot == nil && !model.diffTooLarge && !model.diffComputing)
    print("PASS: real diff snapshot lifecycle, default-off, navigation, unchanged quota/export, stale worker rejection and over-limit UI state")
  }

  @MainActor private static func waitForDiff(_ model: HomeViewModel) async {
    for _ in 0..<5000 {
      if !model.diffComputing { return }
      try? await Task.sleep(nanoseconds: 1_000_000)
    }
    preconditionFailure("Difference computation did not settle within five seconds")
  }

  @MainActor private static func waitUntilIdle(_ model: HomeViewModel) async {
    guard model.isLoading else { return }
    await withCheckedContinuation { continuation in
      var observation: AnyCancellable?
      observation = model.$isLoading.filter { !$0 }.first().sink { _ in
        continuation.resume()
        observation?.cancel()
        observation = nil
      }
    }
  }
}

private func checkConfigurationPreview() async throws {
  for preference in ConversionConfiguration.Region.allCases {
    for official in ChineseConverter.Configuration.allCases {
      let choice = ConversionConfiguration(official: official)!
      var current = ConversionConfiguration(source: .simplified, target: .taiwan, phrases: preference)
      current.applyPreview(choice)
      precondition(current.official == official)
      let expectedPreference = choice.offersPhrases ? choice.phrases : preference
      precondition(current.phrases == expectedPreference, "Preview must preserve an unavailable phrase preference")
      current.select(source: .simplified)
      current.target = .taiwan
      precondition(current.official == (expectedPreference == .taiwan ? .s2twp : .s2tw))
    }
  }
  let service = ChineseConversionService.shared
  let sample = "鼠标裏面・舊字體 e\u{301} 🧑🏽‍💻\0\r\n"
  let padding = ChineseConversionService.previewByteLimit - sample.utf8.count
  let input = sample + String(repeating: "a", count: padding)
  let rows = try await service.preview(input)
  precondition(rows.map(\.configuration) == ChineseConverter.Configuration.allCases)
  for row in rows {
    let expected = try await service.convert(input, configuration: row.configuration)
    precondition(row.text.utf8.elementsEqual(expected.utf8))
  }
  do {
    _ = try await service.preview(input + "a")
    preconditionFailure("An oversized preview must be rejected as a whole")
  } catch ChineseConversionService.PreviewError.inputTooLarge {}
  let longDraft = input + sample
  let suffixRange = NSRange(location: input.utf16.count, length: sample.utf16.count)
  let selected = try await service.preview(longDraft, selection: suffixRange)
  for row in selected {
    let expected = try await service.convert(sample, configuration: row.configuration)
    precondition(row.text.utf8.elementsEqual(expected.utf8))
  }
  do {
    _ = try await service.preview(longDraft, selection: NSRange(location: 0, length: 0))
    preconditionFailure("A caret compares the whole draft")
  } catch ChineseConversionService.PreviewError.inputTooLarge {}
  let cancelled = Task {
    withUnsafeCurrentTask { $0?.cancel() }
    return try await service.preview(sample)
  }
  do {
    _ = try await cancelled.value
    preconditionFailure("A cancelled preview must not return rows")
  } catch is CancellationError {}
  print("PASS: all preview rows match individual conversions at 16 KiB, including NUL and Unicode; over-limit and cancelled previews return no rows")
}
