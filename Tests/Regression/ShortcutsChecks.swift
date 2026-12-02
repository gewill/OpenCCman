import Foundation

@available(macOS 13.0, *)
enum ShortcutsChecks {
  static func run() async throws {
    let homepageUsesBefore = coreQuotaCount
    precondition(homepageUsesBefore == FreeFeature.maxTestNumber,
                 "Exercise Shortcuts with the free homepage quota already exhausted")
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
}
