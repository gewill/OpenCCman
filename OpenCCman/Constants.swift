import CoreGraphics
import Foundation
import Neumorphic
import SwiftUI

enum LocaleConstants: String, CaseIterable, Identifiable, Pickable {
  case system
  case en
  case zh_Hans
  case zh_Hant // Legacy raw value for Taiwan Traditional Chinese.
  case zh_Hant_HK
  case ja

  var identifier: String {
    switch self {
    case .system: return Self.systemPreferredLocale.identifier
    default: return rawValue
    }
  }

  /// BCP-47 tag for `AppleLanguages` and bundle lookup; `identifier` keeps the
  /// underscore form the SDK bridge and its regression check already expect.
  var languageTag: String {
    if self == .system { return Self.systemPreferredLocale.languageTag }
    if self == .zh_Hant { return "zh-Hant-TW" }
    return identifier.replacingOccurrences(of: "_", with: "-")
  }

  var locale: Locale {
    Locale(identifier: languageTag)
  }

  static var systemPreferredLocale: LocaleConstants {
    let global = Foundation.UserDefaults(suiteName: ".GlobalPreferences")?
      .array(forKey: appleLanguagesKey) as? [String]
    return resolve(preferences: global ?? Locale.preferredLanguages)
  }

  static func resolve(preferences: [String]) -> LocaleConstants {
    preferences.lazy.compactMap { match(tag: $0) }.first ?? .en
  }

  // MARK: - AppleLanguages

  static let appleLanguagesKey = "AppleLanguages"

  /// Persist the choice into `AppleLanguages` so `Bundle.main` itself resolves
  /// every localized resource. Sheets, AppKit and system-provided UI then follow
  /// the in-app language without per-presentation environment plumbing.
  static func syncToUserDefaults(_ locale: LocaleConstants) {
    switch locale {
    case .system:
      UserDefaults.standard.removeObject(forKey: appleLanguagesKey)
    default:
      UserDefaults.standard.set([locale.languageTag], forKey: appleLanguagesKey)
    }
    UserDefaults.standard.synchronize()
  }

  /// An explicit language for this app: the argument domain, then the app's
  /// persistent domain, never `NSGlobalDomain`. Read domain by domain because
  /// `UserDefaults.standard` also searches the global one, so a plain lookup
  /// returns the system languages and makes every launch look already migrated.
  ///
  /// The argument domain comes first: `-AppleLanguages` is Apple's way to set
  /// the language for one run, and UI tests inject it there. Reading only the
  /// persistent domain treats such a run as following the system and removes
  /// the stored key at launch. `Foundation.` is spelled out because the storage
  /// checks shadow `UserDefaults` to isolate their preferences.
  static var appDomainAppleLanguages: [String]? {
    let arguments = UserDefaults.standard.volatileDomain(forName: Foundation.UserDefaults.argumentDomain)
    if let injected = arguments[appleLanguagesKey] as? [String], injected.isEmpty == false {
      return injected
    }
    guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
    return UserDefaults.standard.persistentDomain(forName: bundleID)?[appleLanguagesKey] as? [String]
  }

  /// The stored choice, without migrating or writing anything, so callers on the
  /// launch path can read it before the migration runs.
  static var savedSelection: LocaleConstants {
    if let matched = appDomainAppleLanguages?.lazy.compactMap({ match(tag: $0) }).first {
      return matched
    }
    if let rawValue = UserDefaults.standard.string(forKey: UserDefaultsKeys.selectedLocale.rawValue),
       let legacy = LocaleConstants(rawValue: rawValue) {
      return legacy
    }
    return .system
  }

  static func match(tag: String) -> LocaleConstants? {
    let locale = Locale(identifier: tag.replacingOccurrences(of: "_", with: "-"))
    switch locale.languageCode?.lowercased() {
    case "en": return .en
    case "ja": return .ja
    case "zh", "yue":
      if locale.scriptCode == "Hans" { return .zh_Hans }
      switch locale.regionCode {
      case "HK", "MO": return .zh_Hant_HK
      case "TW": return .zh_Hant
      case "CN", "SG": return locale.scriptCode == "Hant" ? .zh_Hant : .zh_Hans
      default:
        if locale.languageCode == "yue" { return .zh_Hant_HK }
        return locale.scriptCode == "Hant" ? .zh_Hant : .zh_Hans
      }
    default: return nil
    }
  }

  var title: LocalizedStringKey {
    switch self {
    case .system: return "Follow system"
    case .en: return "English"
    case .zh_Hans: return "简体中文"
    case .zh_Hant: return "繁體中文（台灣）"
    case .zh_Hant_HK: return "繁體中文（香港）"
    case .ja: return "日本語"
    }
  }

  private var websiteLanguage: String {
    switch self {
    case .system: return Self.systemPreferredLocale.websiteLanguage
    case .zh_Hant, .zh_Hant_HK: return "zh-Hant"
    case .ja: return "ja"
    case .en: return "en"
    case .zh_Hans: return "zh-Hans"
    }
  }

  var helpUrl: String {
    "https://openccman.gewill.org/\(websiteLanguage)/support.html"
  }

  var privacyUrl: String {
    "https://openccman.gewill.org/\(websiteLanguage)/privacy.html"
  }

  var id: LocaleConstants { self }
}

enum Theme: String, CaseIterable, Identifiable, Pickable {
  case system, light, dark

  var colorScheme: ColorScheme? {
    switch self {
    case .system:
      return nil
    case .light:
      return .light
    case .dark:
      return .dark
    }
  }

  var title: LocalizedStringKey {
    switch self {
    case .system: return "Follow system"
    case .light: return "Light"
    case .dark: return "Dark"
    }
  }

  var id: Theme { self }
}

enum Constant {
  #if os(macOS)
    static let padding: CGFloat = 12
    static let smallButtonSize: CGSize = .init(width: 30, height: 30)
  #elseif targetEnvironment(macCatalyst)
    static let padding: CGFloat = 12
    static let smallButtonSize: CGSize = .init(width: 30, height: 30)
  #else
    static let padding: CGFloat = 12
    static let smallButtonSize: CGSize = .init(width: 40, height: 40)
  #endif
  static let cornerRadius: CGFloat = 20
  static let maxiPhoneScreenWidth: CGFloat = 428
  static let maxiPhoneScreenHeight: CGFloat = 926
  static let tabBarHeight: CGFloat = 94
}

enum Padding {
  static let verySmall: CGFloat = 3
  static let small: CGFloat = 6
  static let normal: CGFloat = 12
  static let large: CGFloat = 18
  static let verLarge: CGFloat = 24
}

enum UserInterfaceIdiom: Int {
  case unspecified = -1
  case phone = 0
  case pad = 1
  case tv = 2
  case carPlay = 3
  case mac = 5
  case watch = 6

  static var current: UserInterfaceIdiom {
    #if targetEnvironment(macCatalyst)
      return .mac
    #elseif os(iOS)
      UserInterfaceIdiom(rawValue: UIDevice.current.userInterfaceIdiom.rawValue) ?? .unspecified
    #elseif os(macOS)
      return .mac
    #elseif os(watchOS)
      return .watch
    #elseif os(tvOS)
      return .tv
    #else
      return .unspecified
    #endif
  }
}
