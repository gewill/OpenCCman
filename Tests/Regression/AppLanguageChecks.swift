import Foundation
import SwiftUI

// Test-only definitions for the actual app constants and an isolated preferences domain.
protocol Pickable: Identifiable { var title: LocalizedStringKey { get } }
private let suite = "OpenCCman.AppLanguageChecks.\(UUID())"
enum UserDefaults {
  static let standard = Foundation.UserDefaults(suiteName: suite)!
}

@main
enum AppLanguageChecks {
  static func main() {
    defer { UserDefaults.standard.removePersistentDomain(forName: suite) }

    // Launched with `-AppleLanguages`, the argument domain is real for this
    // process, so the injected path is checked in a run of its own.
    if ProcessInfo.processInfo.arguments.contains("-AppleLanguages") {
      checkInjectedLanguageWins()
      print("PASS: a language injected by launch argument is read as an explicit choice and outranks stored ones")
      return
    }

    for (choice, path) in [(LocaleConstants.en, "en"), (.zh_Hans, "zh-Hans"), (.zh_Hant, "zh-Hant"),
                           (.zh_Hant_HK, "zh-Hant"), (.ja, "ja")] {
      precondition(["en", "zh-Hans", "zh-Hant", "ja"].contains(path))
      precondition(choice.helpUrl == "https://openccman.gewill.org/\(path)/support.html")
      precondition(choice.privacyUrl == "https://openccman.gewill.org/\(path)/privacy.html")
    }
    for (tag, expected) in [("zh-Hans-CN", "zh-Hans"), ("zh-Hant-TW", "zh-Hant"),
                            ("en-US", "en"), ("ja-JP", "ja"), ("zh-HK", "zh-Hant")] {
      let resolved = LocaleConstants.match(tag: tag)
      precondition(resolved?.helpUrl == "https://openccman.gewill.org/\(expected)/support.html")
      precondition(resolved?.privacyUrl == "https://openccman.gewill.org/\(expected)/privacy.html")
    }
    checkLanguageTags()
    checkAppleLanguagesSync()
    checkLegacySelectionSurvives()
    checkTagMatching()

    print("PASS: BCP-47 tags, AppleLanguages writes and removal, legacy selection fallback and tag matching")
  }

  /// `AppleLanguages` and bundle lookup need hyphens; `identifier` stays underscored.
  private static func checkLanguageTags() {
    precondition(LocaleConstants.zh_Hans.languageTag == "zh-Hans")
    precondition(LocaleConstants.zh_Hant.languageTag == "zh-Hant-TW")
    precondition(LocaleConstants.en.languageTag == "en")
    precondition(LocaleConstants.zh_Hans.identifier == "zh_Hans",
                 "The SDK bridge and its regression check expect the underscore form")
    precondition(LocaleConstants.zh_Hans.locale.identifier == "zh-Hans")
  }

  /// Read the app's own domain, never the merged search list: that one also
  /// serves `NSGlobalDomain`, so it reports the system languages as if the app
  /// had stored them.
  private static var storedAppleLanguages: [String]? {
    UserDefaults.standard.persistentDomain(forName: suite)?[LocaleConstants.appleLanguagesKey] as? [String]
  }

  private static func checkAppleLanguagesSync() {
    for choice in LocaleConstants.allCases where choice != .system {
      LocaleConstants.syncToUserDefaults(choice)
      precondition(storedAppleLanguages == [choice.languageTag],
                   "A language choice must be stored as a single BCP-47 tag")
    }

    LocaleConstants.syncToUserDefaults(.system)
    precondition(storedAppleLanguages == nil,
                 "Following the system must remove the override, not store a resolved language")
  }

  /// Existing installs keep their choice in the legacy key. Reading the app's own
  /// domain keeps it visible; a plain `AppleLanguages` lookup would instead return
  /// the system languages and silently discard it.
  private static func checkLegacySelectionSurvives() {
    LocaleConstants.syncToUserDefaults(.system)
    for legacy in [LocaleConstants.en, .zh_Hans, .zh_Hant] {
      UserDefaults.standard.set(legacy.rawValue, forKey: UserDefaultsKeys.selectedLocale.rawValue)
      precondition(LocaleConstants.savedSelection == legacy,
                   "A stored legacy choice must survive until it is migrated")
    }

    UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.selectedLocale.rawValue)
    precondition(LocaleConstants.savedSelection == .system,
                 "No stored choice must read as following the system")
  }

  /// `-AppleLanguages` is how Apple sets the language for one run, and how UI
  /// tests inject it. It lives in the argument domain, which a persistent-domain
  /// read cannot see: the app then treats the run as following the system.
  private static func checkInjectedLanguageWins() {
    precondition(LocaleConstants.appDomainAppleLanguages == ["zh-Hans"],
                 "The argument domain must be read as an explicit choice")

    // A stored legacy choice must not outrank the language chosen for this run.
    UserDefaults.standard.set(LocaleConstants.en.rawValue, forKey: UserDefaultsKeys.selectedLocale.rawValue)
    precondition(LocaleConstants.savedSelection == .zh_Hans,
                 "A language injected for this run must outrank a stored choice")
  }

  private static func checkTagMatching() {
    let expectations: [(String, LocaleConstants)] = [
      ("zh-Hant", .zh_Hant), ("zh_Hant", .zh_Hant), ("zh-Hant-TW", .zh_Hant),
      ("zh-Hans", .zh_Hans), ("zh-Hans-CN", .zh_Hans),
      ("en", .en), ("en-US", .en),
      ("zh_HK", .zh_Hant_HK), ("zh-Hant-HK", .zh_Hant_HK), ("zh-MO", .zh_Hant_HK),
      ("zh-Hans-HK", .zh_Hans), ("zh-Hant-CN", .zh_Hant), ("ja-JP", .ja),
      ("zh-CN", .zh_Hans), ("zh-SG", .zh_Hans), ("zh", .zh_Hans), ("en-HK", .en),
    ]
    precondition(LocaleConstants.match(tag: "fr") == nil)
    precondition(LocaleConstants.resolve(preferences: ["fr-CA", "zh-HK", "ja-JP"]) == .zh_Hant_HK)
    precondition(LocaleConstants.resolve(preferences: ["de", "ja"]) == .ja)
    precondition(LocaleConstants.resolve(preferences: ["fr"]) == .en)
    for (tag, expected) in expectations {
      precondition(LocaleConstants.match(tag: tag) == expected,
                   "Tag \(tag) must resolve to \(expected.rawValue)")
    }
  }
}
